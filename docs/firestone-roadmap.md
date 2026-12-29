# 传统对战 · Firestone 功能对照与迭代计划

2026-12-29 · 对照基线 2.7（构建 22）· 进展更新至 2.11.1（构建 32）· [现有功能 F01–F41](features.md) · [架构约束](adr/0001-local-log-tracking.md)

按用户能完成的操作归纳出 **18 组差距，其中 11 组已有部分能力，7 组尚未提供**。这是本次对照的工作项数，无法据此推算功能覆盖率。

**2.11 进展**　下方差距表和原始样本统计保留 2.7 对照基线。2.8 已实现 R01 手牌来源候选与右键参考池、R02 顶底分区及 Q02 未来 N 抽命中率。Q01 已修复混合洗入后同名副本跨区域费用误判。死亡之翼仍缺真实日志，新交互待游戏前台复核，详见[回归与待验证](features.md#回归与待验证)。

2.9 至 2.11 已完成 R03–R11 的首轮实现，涵盖奥秘排除依据、场面与资源、历史筛选、构筑战绩、悬停关联、组件设置、版本对比和个人单卡表现。19 局旧档根据原始日志补齐了起手与先后手，已有记录不足以提供环境推荐。统计范围及回放兼容性见 [ADR-0002](adr/0002-replay-statistics.md)。下一步优先验证 R12 的大厅选中事件。

## 范围与证据

对照传统排位、休闲和好友对战，包含对局浮窗、套牌、复盘和与构筑直接相关的统计。酒馆战棋、竞技场、乱斗、直播和成就不计入差距。按实战误判风险、使用频率、可用数据、实现成本排序。版本号仅表示建议顺序。

- 参考 [Firestone 官方功能手册][wiki]、[当前官网的构筑功能说明][plans]及 [2026-02-08 公开源码快照][snap]。手册正文标注 2025-05-28，源码链接固定到同一提交或具体更新。官网对部分统计浮窗区分免费额度与订阅。没有在 Windows 客户端逐项实测，源码有实现也不能证明当前默认开启。
- 本地以当前源码、测试和只读回放抽样为准。**缺失**表示本地未提供这项操作，**部分**表示本地已有相关能力但缺少表中的环节。**本地改进**及**待核实**单列，不计作 Firestone 已证实的优势。

### 已经可以用的部分

| 场景 | 雨石现状 | 后续保留 |
| --- | --- | --- |
| 基础记牌 F01–F09、F14 | 自动识别套牌、双方牌表和坟场、场攻、回合倒计时、可锁定穿透浮窗 | 正常牌行左键穿透，锁定不弹卡池。场攻不当作斩杀线 |
| 选择与来源 F10–F25 | 发现、未选项、回溯、额外获得、已知底牌、对手入手回合及来源、奥秘、克苏恩进度、511 个卡池来源 | 记录只反映公开信息，概率保留计算假设。蛙生默认关闭 |
| 局外工具 F26–F36 | 中文卡牌库和衍生牌、本地棋盘回放、套牌同步导入和精确构筑胜率、按账号分组 | 保留旧回放和分账号偏好，保留 260 pt 预览宽度。构建 36 增加独立的「关于」页 |

### 为什么暂缓起手推荐

2.7 对照时用 [ReplayArchive](../Sources/ReplayArchive.swift) 只读统计本机 **29 局**回放，其中狂野 22、标准 7。20 局有账号，23 局有可解码套牌，28 局胜负明确。三项同时满足的有 **19 局**。按账号和 [Deck.Build](../Sources/Deck.swift) 分组后只有 7 组，最大一组 7 局。数据是本机样本快照，不能代表天梯环境。

这 19 局里，14 局有发现结果帧，仅 1 局记录到对手挂奥秘。均有起手帧，但当时的[我方回放手牌](../Sources/Power.swift) 未保存明确的留换标记。单看起手画面无法准确区分保留、换入、硬币和第一抽。2.11 依据明确的留换事件展示样本数和胜负，避免用几场对局生成留牌建议。

## 功能差距与优先级（2.7 对照基线）

### P0 · 优先减少对局中的信息缺口

| 编号 | Firestone 依据 | 雨石的差距 | 首次交付与验收 |
| --- | --- | --- | --- |
| R01 | [对手手牌候选和同批序号][hand] | **部分** F17、F21。现在悬停显示来源卡，查候选需另找来源 | 悬停牌位看来源、入手回合和可限定的候选，右键可展开完整池。先支持固定职业、费用、种族等明确限制。使用对手视角，未知只显示来源，绝不填入推测牌名 |
| R02 | [顶底分区][position]、[探底后置顶][dredge] | **部分** F12。可列已知底牌，缺顶牌和位置顺序 | 增加「牌库顶」，先支持日志能确认的探底选择。顶、其余、底合计等于牌库总数。同名副本按实体区分，抽走、洗牌和位置失效时清除对应标记。无法确认的同批顺序保持未知 |
| R03 | [按创造来源缩小奥秘范围][filters]、[按事件排除][secrets] | **部分** F19。内置 74 个奥秘名称，[自动排除逻辑](../Sources/Power.swift) 直接列出 16 个，集中在施法、下随从和攻击 | 先补可确认的来源派系、英雄技能、受伤和死亡，再补抽牌次数、出牌次数、资源与回合条件。按每个奥秘实体保留证据，可查看排除原因。满场、未结算或多个奥秘有歧义时保留候选 |

**同版回归项 Q01 · 本地改进。** F11–F13 继续核对洗入、离库和额外获得。死亡之翼「奴役」已有 [模拟测试](../Tests/TrackerTests.swift)，缺真实来源样本。实战验收看洗入 5 张、抽走后余 4 张、公开后显示真名与实际费用、未选奴役不增加。用「艾萨拉的胜利」混合洗入和后续洗牌作对照。没有样本时保留待验证标记。

### P1 · 补全场面提示和个人复盘

| 编号 | Firestone 依据 | 雨石的差距 | 首次交付与验收 |
| --- | --- | --- | --- |
| R04 | [我方效果与手牌顺序][my]、[机制计数器][counter]、[下次疲劳][fatigue] | **部分** F06、F09、F20。已有对手效果、克苏恩和资源，我方手牌按卡牌 ID 合并后按费用排列。疲劳显示日志原值 | 展示我方当前与持续效果，区分影响方、次数和到期。先补下次疲劳、过载、已消耗尸体，按套牌启用发掘、法术派系等。可选按实际牌位展开手牌。无相关效果时不占位 |
| R05 | [随从入场顺序][overlay]、[武器顺序开关][order] | **缺失** F05、F14。场上列表和场攻无法说明登场先后 | 提供可关闭的入场序号，先做随从。左右换位不改顺序，离场重入重新编号。不把入场顺序描述成所有效果的确定结算顺序 |
| R06 | [历史筛选与对手搜索][replays]、[回放复制牌表][replaycopy] | **部分** F29–F31。可播放和定位动作，缺组合筛选、对手搜索、局内套牌入口 | 当前账号内按日期、赛制、胜负、套牌、对手职业过滤，支持复制有记录的我方套牌。新摘要可选存对手显示名，旧档缺字段仍能播放，未归属不混入 |
| R07 | [套牌及对职业胜负浮窗][stats]、[套牌页最近回放][plans] | **部分** F32–F34。仅有相同构筑整体胜率 | 套牌页显示分职业胜负、样本数和最近对局，点击直达回放。可选在对局显示本构筑对该职业战绩。零样本显示暂无，少量样本先列胜负 |
| R08 | [悬停关联及配合高亮][overlay] | **部分** F14、F27。主卡详情和少数本局履历已有，记牌器缺通用联动 | 从记牌器牌行悬停看衍生牌及明确受影响的牌，先复用现有主从关系。区分固定衍生物和实际套牌配合，不能只凭文本相似高亮 |
| R09 | [分组件设置][prefs]、[回合通知][general] | **部分** F03、F04、F36。已支持拖动、锁定和三档行高，缺位置记忆、单独显隐、透明度和提醒 | 按账号保存组件位置与可见性，提供透明度和一键复位。屏幕变化后能找回浮窗。可选在游戏失焦时用 Dock 提醒，不抢焦点 |

### P2 · 本地统计与套牌管理

| 编号 | Firestone 依据 | 雨石的差距 | 首次交付与验收 |
| --- | --- | --- | --- |
| R10 | [版本切换和拆分][versions]、[按卡名查套牌][cardfind] | **部分** F32–F34。构筑改一张就拆开统计，无法主动归组，也不能搜含某张牌的套牌 | 支持按卡名查套牌、手动归为同系列、切换版本、拆分及对比换牌。默认保留精确构筑统计，合并后同一局只计一次 |
| R11 | [单卡、起手、对局分析][constructed]、[发现统计][discover] | **缺失** F10、F29、F34。能看一局发生了什么，缺按卡聚合的实际表现 | 新局显式记录我方留换、先后手及选择来源。按构筑显示起手见到、保留、发现选取、打出等次数与对应胜负。排除硬币、首抽、已回溯选择和缺字段的记录。展示各自分母 |
| R12 | [大厅套牌预览和个人战绩][constructed]、[排队前留牌概览][plans] | **部分** F02、F32。应用内能看牌表，尚不能随游戏大厅选中项变化 | 先验证切换选中套牌是否有可靠日志。可观测时预览牌表、战绩和近期对局。只有排队事件时，保留应用内入口，不能用上局套牌冒充当前选中项 |
| R13 | [应用内组牌与协同提示][constructed] | **缺失** F26、F33。能导入和复制，不能编辑生成新构筑 | 从本地副本换牌，显示费用曲线并校验职业、赛制、数量和备选牌，导出代码后重新解析得到相同构筑。暂不写回游戏收藏 |
| R14 | [可在浏览器查看回放][replays] | **部分** F30、F31。回放只在本机查看 | 若有分享需求，优先做脱敏文件导出和离线打开。上传与公开链接单独决策。默认移除账号标识、昵称和用户自定义套牌名 |

### P3 · 等数据来源明确后再做

| 编号 | Firestone 依据 | 雨石的差距 | 启动条件与验收 |
| --- | --- | --- | --- |
| R15 | [留牌率及胜率影响][mulligan]、[先后手过滤][split] | **缺失** F09、F34。没有大样本起手指导 | 先取得可使用的、标明版本和样本量的统计。支持按职业对局、先后手和赛制切换，数据不足不推荐。与 R11 个人样本分开 |
| R16 | [构筑发现统计浮窗][overlaystats]、[发现后胜率][discover] | **缺失** F22、F23。现有概率回答“能否出现”，无法回答“拿到后历史表现如何” | 有足够同口径样本再在候选旁显示历史胜率、样本和来源。区分抽到后胜率、发现后胜率、选取率和出现概率，不把相关性当因果 |
| R17 | [环境套牌、分段与排名走势][constructed] | **缺失** F32–F34。缺环境榜单、对局矩阵和天梯趋势 | 环境数据需可用的版本、赛制、段位及时间范围。个人走势需真实段位快照，不能用胜负反推。数据过期显示日期 |
| R18 | [按个人收藏计算缺卡和奥术之尘][constructed] | **缺失** F26–F28。卡牌库是完整卡表，未掌握个人拥有数量 | 先确认可导入的账号收藏快照，处理核心版、同名版本与备选牌。没有收藏数据时显示未知，不能把缺图当作缺卡 |

Firestone 要求使用其 API 或数据集前先申请许可。R15–R17 不预设可以接入其统计服务，也不默认上传本机历史。若没有合适数据，个人统计仍可独立交付。[官方数据使用说明][auth]

### 大厅预览与起手指导的接入调研（2026-12-28）

**R12 可以独立做。** 理想交互是在炉石大厅切换套牌时，浮窗立即切换到对应牌表、个人胜负和最近对局。进入换牌阶段后才知道对手职业、先后手和实际起手，可进一步缩小留牌统计范围。[Firestone 大厅预览说明](https://github.com/Zero-to-Heroes/firestone/wiki/Premium-features#constructed)

本机 6 个日志会话里，20 次 [开始匹配的套牌事件](../Sources/Deck.swift)都能对应到匹配开始，其中 19 次进入对局、1 次取消。未观察到单击切换就能可靠确认选中套牌的事件。建议先在开始匹配时显示牌表，取消时收起，进入对局时切回记牌器。新会话尚未确认账号时不显示个人战绩。点选即预览仍需在大厅受控切换验证。

| 来源 | 能确认的能力 | 对雨石的意义 |
| --- | --- | --- |
| HSReplay | [第三方 API 文档](https://github.com/HearthSim/hsreplaynet-api-docs)明确不公开全服或聚合统计。[OAuth2 文档](https://github.com/HearthSim/hsreplaynet-api-docs/blob/master/docs/oauth2.md)列出收藏读写权限，密钥由 contact@hsreplay.net 逐案审批 | R15 需另谈数据许可。[标准 G‑V2 与狂野统计](https://hsreplay.net/zh-hans/mulligan-gv2/)是不同功能。标准 G‑V2 还考虑整手组合，估计高手的留换行为。R18 可另评估用户授权的[收藏快照](https://github.com/HearthSim/hsreplaynet-api-docs/blob/master/docs/collection.md) |
| Firestone | [开发者入口][auth]列出可申请的构筑套牌、流派统计接口和每日对局数据。个人项目也需先获许可、注明来源，禁止用于公开应用或商业项目 | 优先经该页 Discord 申请只读聚合统计。[客户端数据模型](https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/constructed/common/src/lib/models/mulligan-advice.ts#L4-L23)包含先后手、对手职业、样本量等维度，对外可用字段、国服及狂野覆盖、配额和缓存权限仍待确认 |

**R15 的首选指标。** [Firestone 公开计算逻辑](https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/constructed/common/src/lib/services/constructed-mulligan-guide.service.ts#L573-L615)将主动保留次数除以调度前见到次数。起手胜率差则用调度后持有该牌的胜率减去同口径的对局基准胜率，以百分点表示，包含换入。两者都不能直接说明留牌会让胜率提高多少。[HSReplay 指标解释](https://articles.hsreplay.net/2020/07/23/card-mulligan-data/)

2.11 的[起手记录](../Sources/Replay.swift)只保存最初见到和主动保留的牌。29 局本机回放中，19 局有账号、有效构筑、胜负、先后手及起手记录，其中狂野 12 局、标准 7 局。按账号、精确构筑、对手职业和先后手分组，每组仅 1 局。可展示个人记录，暂不生成留换建议。

**申请时需要确认**　优先询问狂野和标准能否按补丁、时间窗、段位、构筑或流派、对手职业和先后手返回每张牌的见到数、保留数、调度后持有局数及胜场，以及对应基准局数和胜场。另确认能否在个人 Mac 浮窗内展示、允许的缓存期限、署名方式与限流。R16 的发现选项、选取数及胜负需单独询问。当前未申请或接入第三方数据。

### 两项不计入对标缺口的想法

- **本地改进 Q02 · 未来几抽的命中率。** 本次未核实 Firestone 是否提供相同功能。2.8 已接入 [F37](features.md) 和[抽牌概率计算](../Sources/DrawOdds.swift)。按实际副本数、不放回计算，单独处理已知顶牌和底牌。10 张全随机余牌中有 2 张目标时，下一抽 20%，前两抽至少一次约 37.78%。牌库失配或存在未公开的洗入牌时隐藏精确数字。
- **待核实 · 真人对手自动套牌预测。** [官方手册][overlay]确认支持已知牌表导入和部分 AI 自动加载。[自动匹配真人套牌的提议][asked]本身不能证明已经上线。保留 F18 手动推测，暂不排期，避免将生成牌或少量公开牌当成完整构筑。

## 交付进度与后续顺序

| 轮次 | 范围与顺序 | 交付检查 |
| --- | --- | --- |
| 2.8 · 牌库和手牌 | R01、R02、Q02 已实现，Q01 待补实战 | [对手手牌](../App/Overlay.swift) 不泄露暗牌，候选随实体离手清除。用 [TrackerTests](../Tests/TrackerTests.swift) 和 [PanelTests](../Tests/PanelTests.swift) 对账，再在游戏前台核对悬停、右键与左键穿透 |
| 2.9 · 奥秘和场面 | R03、R04、R05 及 R09 中的开关已实现 | [PowerTests](../Tests/PowerTests.swift) 覆盖应排除、不可排除和多奥秘场景。真实日志仅验证一局双奥秘，其他条件以模拟为主 |
| 2.10 · 个人复盘 | R06–R09 已实现 | [回放导入](../Tests/ReplayTests.swift)、[存档测试](../Tests/ReplayArchiveTests.swift) 覆盖旧档补录和组合筛选。已检查测试窗口的组件开关、位置及预览。实战仍需核对随从序号位置与失焦回合提醒 |
| 2.11 · 构筑与单卡 | R10、R11 已实现 | [套牌测试](../Tests/DeckTests.swift) 覆盖归组、拆分、版本增减、样本分母及胜负去重。安装后 29 局回放帧保持原样。19 局补录统计，起手保留牌与原日志逐局一致 |
| 2.11.1 · 测试版图标 | 应用改用折页猫头鹰，双方牌表改用九点拖动图标 | 本机升级保留原有账号和设置。测试包单独构建，不包含本机对局、账号设置或卡图缓存 |
| 2.12 · 大厅联动（计划） | R12 优先实现开始匹配时显示牌表和个人战绩 | 验证点选、排队、取消及开局时机。账号未确认时不显示个人战绩。可独立于第三方统计交付 |
| 2.13 · 第三方统计 API（暂定） | 首批 R15 传统对战起手留牌统计。优先评估 Firestone，其次询问 HSReplay 合作许可。R16 发现统计另行确认 | 先取得涵盖朋友测试及浮窗展示的许可，确认赛制、字段、配额、缓存和署名条件。默认关闭，区分个人与环境数据，显示来源、补丁、样本和分母。未获许可则顺延，断网、缺数据或配额用尽时仍可本地记牌 |
| 后续 | R13 组牌、R14 离线分享、R17 环境分析和 R18 收藏按需求和数据条件评估 | 新增数据来源时注明范围和样本，涉及联网、存档格式或迁移时补 ADR |

每轮先执行 `make test`，再验证涉及的实际窗口和日志。完成后把已交付项回填到[功能清单](features.md)，附测试入口与真实样本覆盖范围。R 编号用于关联计划，不改变原 F 编号。

[wiki]: https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features
[overlay]: https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features#in-game-deck-tracker-and-overlays
[constructed]: https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features#constructed
[general]: https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features#general
[replays]: https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features#replays
[plans]: https://www.firestoneapp.com/premium
[auth]: https://www.firestoneapp.com/docs/developer-resources
[snap]: https://github.com/Zero-to-Heroes/firestone/commit/0a30f066eb77a417637d95cec86444456f607ba1
[hand]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/legacy/feature-shell/src/lib/js/components/overlays/opponenthand/opponent-card-info-id.component.ts#L171-L252
[position]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/legacy/feature-shell/src/lib/js/components/decktracker/overlay/deck-list-by-zone.component.ts#L335-L355
[dredge]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/game-state/src/lib/services/game-events/event-parser/card-dredged-parser.ts#L22-L75
[filters]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/game-state/src/lib/services/secrets/secret-config.service.ts#L167-L205
[secrets]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/game-state/src/lib/services/game-events/event-parser/secrets/secrets-parser.service.ts#L80-L96
[counter]: https://github.com/Zero-to-Heroes/firestone/tree/0a30f066eb77a417637d95cec86444456f607ba1/libs/game-state/src/lib/counters/impl
[fatigue]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/game-state/src/lib/counters/impl/fatigue.ts#L19-L43
[order]: https://github.com/Zero-to-Heroes/firestone/commit/4e17a3ded2c2139ee39686a41e90da40a0ef9d7a
[my]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/legacy/feature-shell/src/lib/js/components/decktracker/overlay/decktracker-overlay-player.component.ts#L40-L59
[stats]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/legacy/feature-shell/src/lib/js/components/decktracker/overlay/decktracker-winrate-recap.component.ts#L72-L92
[versions]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/legacy/feature-shell/src/lib/js/components/decktracker/main/decktracker-deck-details.component.ts#L40-L83
[replaycopy]: https://github.com/Zero-to-Heroes/firestone/commit/da680c31f9e081c1fc200bf28457865d4fe665f7
[cardfind]: https://github.com/Zero-to-Heroes/firestone/commit/5a8fbe33f4b238494e789727c5a684a8e17c6eb8
[mulligan]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/constructed/view/src/lib/components/mulligan-hand-view.component.ts#L16-L41
[split]: https://github.com/Zero-to-Heroes/firestone/commit/130aeb41b54c86d0ac5abd46c21a45a2338c9e53
[discover]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/legacy/feature-shell/src/lib/js/components/decktracker/main/constructed-meta-deck-details-discover-stats.component.ts#L45-L75
[overlaystats]: https://github.com/Zero-to-Heroes/firestone/commit/6e3f576f99c1a1dd62ea55decd5b136f29adce5e
[prefs]: https://github.com/Zero-to-Heroes/firestone/blob/0a30f066eb77a417637d95cec86444456f607ba1/libs/shared/common/service/src/lib/models/preferences.ts#L281-L340
[asked]: https://github.com/Zero-to-Heroes/firestone/issues/1589
