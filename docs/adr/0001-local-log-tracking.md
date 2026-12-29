# ADR-0001 · 用本机日志驱动实时记牌和棋盘回放

| 状态 | 记录日期 | 适用范围 |
| --- | --- | --- |
| 已采纳，按现有实现补录 | 2026-12-28 | 雨石 2.7（构建 22），macOS 13+，传统对战 |

[功能清单](../features.md) · [使用与构建](../../README.md)

## 背景

同一次发现可能同时改变手牌、牌库底、发现记录和额外获得。对手选择的来源可能已经公开，选到的牌仍然保密。实时浮窗和赛后回放都需要遵守这些规则，且不能因为用户切换页面、账号或手动指定套牌而改变历史事实。

## 决策

**实时记牌与历史导入分别读取本机日志，共用 `PowerGame` 解析规则。** 实时界面展示当前状态，历史按动作保存当时可见的棋盘快照。应用不操作游戏，不依赖录屏或远端对局服务。

```mermaid
flowchart TD
    L["Power.log 和 Decks.log"] --> S["实时跟随 · LogMonitor / Session"]
    L --> I["历史扫描 · ReplayImporter"]
    S --> P["共用解析规则 · PowerGame / TurnClock / DeckLog"]
    I --> P
    P --> T["实时 · TrackerState.scoped"]
    T --> B["Board · 双方牌表和卡池上下文"]
    C["本地卡表 · Catalog / CardPools"] --> B
    B --> V["主窗口、浮窗、小组件和卡池"]
    P --> R["历史 · ReplayRecorder"]
    R --> A["ReplayArchive · 每局一个文件"]
    A --> H["HistoryModel · 按账号筛选"]
    H --> U["棋盘回放和套牌胜率"]
```

两条路径各自创建解析实例。图中共用的是代码，回放进度不会改变正在进行的对局。

## 实现约定

### 1. 日志决定对局边界

- [Logs.swift](../../Sources/Logs.swift) 的 `LogTail` 只提交完整行，保留末尾半行。文件替换、截短或会话目录变化时重新读取对应数据。实时路径跟随最新会话，空闲时可从旧日志补最近一次结算预览。
- [Power.swift](../../Sources/Power.swift) 识别排位、休闲、好友对战和本地玩家。进行中的对局再次收到 `CREATE_GAME` 时，若能确认相同的 `GAME_SEED`，沿用已有状态。缺少关键日志时允许信息不完整。
- [Deck.swift](../../Sources/Deck.swift) 按开局时间匹配此前最近一次排队的套牌。手动固定仅影响记牌展示，历史胜率以开局代码为准。

### 2. 先追踪实体，再按卡牌 ID 汇总

同名牌可以来自原套牌、发现或洗入。按本局实体 ID 跟踪区域、来源和公开状态，用卡牌 ID 查卡面，用 DBF 编号解码套牌。[Board.swift](../../Sources/Board.swift) 将实体汇总为我方和对手两个 `Side`，向卡池分别提供 `PoolContext`。

| 必须保持的行为 | 出错时先查 |
| --- | --- |
| 牌库底是剩余牌库的子集。已知余牌加未公开洗入数量应与牌库总数一致，失配时保留日志计数并告警 | 原牌离库、回库、重复置底和洗牌事件 |
| 发现记录回答“当时选了什么”，额外获得回答“哪些新牌进入过手牌或牌库”。回溯保留选择过程，排除被回溯及重抽结果 | `confirmDiscovery`、`rewind` 和实体来源 |
| 对手公开来源与实际牌名分开。手动导入的推测牌表不能填入暗牌、对手本局牌库池或回放 | `opponentHandDetails`、`replaySide` 和对手的 `PoolContext` |

### 3. 界面共享结果，输入由窗口层处理

[Ember.swift](../../App/Ember.swift) 在串行队列读取日志，主线程按当前账号生成 `Board`。对局或预览时约每 0.18 秒轮询一次，空闲时约每秒一次。主窗口和浮窗共用 [PanelLayout.swift](../../App/PanelLayout.swift) 的分区、分页和命中区域。

[Overlay.swift](../../App/Overlay.swift) 依据炉石前台窗口定位浮窗。普通牌行左键穿透，交互控件单独接收点击。浮窗可见时监听全局右键，隐藏时注销。监听不会吞掉游戏的右键，改动交互后需在游戏前台验收。

### 4. 将卡表规则和对局事实分开

[下载器](../../Sources/CatalogDownload.swift) 优先读取通过校验的完整缓存。首次获取和后续更新直接访问 [HearthstoneJSON](https://hearthstonejson.com/)，不依赖 GitHub 仓库的可见性。启动后及运行期间每 6 小时，向 `v1/latest/CardDefs.base.xml` 请求前 256 字节，读取构建号。只升级至更高版本。两份原始数据都用具体构建号请求，避免在上游切换版本时混用文件。

首次使用中文界面时，基准版本 260747 可按已知字节范围优先获取含标准系列的片段，并校验预先记录的 SHA-256。后续版本的文件偏移会变化，改为获取整份中文 JSON，先在本地生成标准卡表，再下载 XML 补全狂野和卡池。英文界面直接获取完整数据。完整卡表从同一版本的 XML 读取英文卡名和效果，保留中文规则字段。旧版单语缓存仍可用于中文界面。已有完整缓存时保持旧版可用，待新表就绪后一次切换。对局中延迟到结算后切换。

完整更新会核对 XML 构建号、JSON 中 ID 和 DBF 编号的唯一性及其与 XML 的对应关系。五张表在临时目录生成，按 cards、secrets、traits、related、discovery 顺序拼接计算摘要，经 [Catalog.swift](../../Sources/Catalog.swift) 解析成功后替换。新版缓存存放在 `Catalog/updated/`，本地摘要用于检查损坏，上游传输依赖 HTTPS。保留 `Catalog/260747/` 中已有的基准缓存作为回退。

卡牌库首页使用 `libraryCards`，保留完整索引给记牌、卡池和回放。主卡关系部分来自同系列 ID 推断，不能用它推断本局实际生成来源。

| 数据 | 维护入口 |
| --- | --- |
| `cards.tsv`、`secrets.tsv`、`traits.tsv`、`related.tsv` | [CatalogBuilder.swift](../../Sources/CatalogBuilder.swift) 生成卡表、奥秘、特征和衍生关系 |
| `discovery.tsv` | [DiscoveryRules.swift](../../Sources/DiscoveryRules.swift) 生成发现、随机获取、职业与阵营规则 |
| 本局候选、拼装与概率 | [CardPools.swift](../../Sources/CardPools.swift) 结合赛制、职业和已知对局数据计算。已揭晓选项与概率估算分开展示 |

### 5. 本机保存，按账号筛选

| 数据 | 保存与兼容约定 |
| --- | --- |
| 账号、偏好和套牌 | [Accounts.swift](../../Sources/Accounts.swift) 从日志识别游戏账号。首个账号沿用旧的无前缀键，其余以 `BattleAccount.<id>.` 区分。行高、双侧锁定、蛙生开关及两类套牌保存在 `UserDefaults` |
| 对战历史 | [Replay.swift](../../Sources/Replay.swift) 按会话目录和开局时间去重。[ReplayArchive.swift](../../Sources/ReplayArchive.swift) 在 `~/Library/Application Support/炉边记牌/Replays/` 原子写入每局的 `.jsonl`。首行是摘要，第二行是整个帧数组。旧目录名保留以兼容存档 |
| 战绩 | [HistoryModel.swift](../../App/HistoryModel.swift) 先按账号过滤，再以 [Deck.Build](../../Sources/Deck.swift) 匹配英雄、赛制、主牌数量与按所属牌分组的备选牌。未归属记录可由主账号单独查看 |
| 卡图 | [CardTip.swift](../../App/CardTip.swift) 和 [TrackerViews.swift](../../App/TrackerViews.swift) 共用本机缓存，并可读取 HSTracker 已有图片。卡牌库及公开参考池可按卡牌 ID 请求 HearthstoneJSON 中文图。主窗口按双方当前英雄的卡牌 ID 获取无框原画，单独缓存在 `CardArt/heroes`，避免用横条图裁掉面部。对局浮窗与本局候选只读本地图片 |

账号切换只影响本应用的视图和设置。所有账号共享本机存档目录，文件可含账号标识和套牌代码，分享样本前需脱敏。应用不上传对局日志或套牌代码。

## 取舍与后果

| 方案 | 取舍 |
| --- | --- |
| 日志加动作快照，当前采用 | 可以从留存日志导入旧局，支持逐步前后跳转。受日志格式和公开信息限制，无法还原游戏动画、音频或缺失事件 |
| 每次回放重新解析原日志 | 新规则可直接作用于旧局，但日志清理后无法再播放。现有存档仅在原日志仍在时补齐缺失的账号和套牌代码，修正解析器不会自动改写旧帧 |
| 保存屏幕录像 | 可以保留画面和声音，但无法从视频直接取得结构化的卡牌来源、每回合状态和构筑战绩，且需要额外录屏权限与空间 |

## 后续修改怎么验证

新卡特例先补最小日志样本，分别断言实体、牌表和受影响的回放帧。新增存档字段要能读取旧文件。变更账号、数据来源或存档格式时，记录迁移方案及对旧数据的影响。若替换本决策，新增 ADR 并在这里链接替代记录。

2.11 对回放摘要的扩展、旧档补录条件和统计口径见 [ADR-0002](0002-replay-statistics.md)。测试入口和手工验收路径见[功能清单](../features.md)。
