<img src="Resources/Rainstone.png" width="104" alt="雨石图标">

# 雨石 · Rainstone

**简体中文** · [English](README.en.md)

雨石是为 macOS 13 及以上版本设计的非官方《炉石传说》记牌器。它读取本机日志，提供对战浮窗、套牌管理、卡牌检索和赛后回放。

**[v3.0.0 正式版（构建 48）](https://github.com/KingCesc/Rainstone/releases/tag/v3.0.0)** · [下载与安装](#从这里开始)

> **免责声明**　作者分享本项目仅供学习交流。这一目的说明不限制 [GPL-3.0-only](LICENSE) 授予的权利，也不代表游戏运营方已授权使用雨石。
>
> 如果无法确认所在地区的游戏协议和适用的赛事规则允许读取游戏日志并提供实时提示，请勿在对局中使用雨石。详见[游戏与素材风险](docs/legal.md)。

## 切换语言

首次启动时，雨石按 macOS 首选语言选择简体中文或英语。在「设置 / Settings」（⌘,）的「语言 / Language」中选择 **简体中文** 或 **English**，按 ⌘Q 退出后重新打开雨石。语言设置对所有账号生效。

界面、卡名、卡牌效果、搜索和卡图随语言切换，账号名和套牌名保留原文。首次使用英文时，如果本机没有完整的双语卡表（包括只有旧版中文缓存的情况），请联网完成下载。

语言选项从 v2.13.0 开始提供。旧版用户可以[下载最新版本](#从这里开始)或[从源码构建](#构建)。

## 主要功能

v3.0.0 将实时记牌与回放从排位扩展到好友对战、休闲和竞技场（含地下竞技场）。在「对战历史」中可以按模式筛选对局。

- **构筑对战**　自动识别本局选用的套牌。好友对战或休闲缺少选牌记录时，若只有一副构筑匹配，浮窗会标为「推测」。也可在对战页手动选择。
- **竞技场**　若要查看剩余牌表和抽牌概率，请在选牌前[开启本机竞技场日志](docs/installation.md#核对游戏日志)。雨石会核对可选的 `Arena.log` 在开局前记录的完整 30 张牌，确认牌表已激活且与本局职业、已见的原始牌和牌库数量相符。否则牌表只列出已离库的牌。竞技场不套用固定构筑，不计入构筑战绩。仅显示公开信息和本局实际选项，不推算发现或奥秘候选。

| 功能 | 可以做什么 |
| --- | --- |
| [对战浮窗](docs/usage.md#对局提示) | 查看剩余牌库、抽牌概率、场攻和回合计时。根据已公开的动作标记对手手牌来源，查看奥秘候选和排除依据。 |
| [套牌管理](docs/usage.md#套牌管理) | 自动同步游戏内套牌或粘贴代码导入，对比换牌前后的构筑，按对手职业和先后手查看胜率。 |
| [对战历史与回放](docs/usage.md#对战历史与回放) | 按昵称、套牌、日期或胜负筛选对局。点击「回放」后，可逐步查看当时的场面和出牌顺序。 |
| [卡牌库与卡池](docs/usage.md#卡牌库) | 按名称、效果、系列等组合搜索，查看卡牌详情和支持的发现、随机获取卡池。 |
| [账号与设置](docs/usage.md#账号与设置) | 按账号分开查看套牌和战绩，预览浮窗，调整位置、透明度和显示内容。 |

### 功能截图

**对战浮窗**　左侧列出对手场上和坟场中的牌，右侧显示我方牌库、手牌和效果进度。对手手牌下方的数字标记入手回合，右侧计时器显示双方用时。双方昵称已隐藏。

![德鲁伊对阵潜行者，雨石在棋盘两侧显示牌表，在对手手牌下方标记入手回合](docs/images/live-match.png)

对战历史默认显示列表，绿色代表胜利，红色代表失败。图中使用模拟对局。

![对战历史列表，右侧可以单独打开每局回放](docs/images/history.png)

<details>
<summary>查看语言和浮窗设置</summary>

![设置页面中的语言、浮窗组件、透明度和预览选项](docs/images/settings.png)

</details>

## 为什么做雨石

我想在 Mac 上用 [Firestone](https://www.firestoneapp.com/) 记牌和复盘，当时没找到它的 macOS 版。于是我参考了它的对局浮窗和手牌标记，用 SwiftUI 和 AppKit 做了雨石。感谢 Firestone 团队公开的[功能手册](https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features)。

雨石是独立项目，与 Firestone、暴雪、网易无隶属或合作关系。

雨石采用 [GPL-3.0-only](LICENSE)，允许商用、修改和再发布。分发受 GPL 覆盖的衍生程序时，应遵循同一许可并按要求提供对应源码。

## 从这里开始

> **下载前请阅读免责声明**　雨石会自动从本地游戏日志导入历史对局，以明文保存可能含玩家昵称和账号标识的回放。共用同一 macOS 用户的人可切换档案查看回放。卸载应用不会删除回放。
>
> 下载卡表和卡图时会访问第三方服务。使用未经授权的工具可能导致账号受限，请先确认所在地区的游戏协议和赛事规则允许使用。
>
> 软件按现状提供，不保证统计准确、数据完整或账号安全。除法律另有规定或另有书面约定外，作者和版权人不对使用或无法使用本软件造成的损失承担责任。开源许可不涵盖第三方游戏内容和商标。详见[许可第 15–17 条](LICENSE)、[隐私说明](PRIVACY.md)和[游戏与素材风险](docs/legal.md)。

**[下载最新版雨石](https://github.com/KingCesc/Rainstone/releases/latest/download/Rainstone-macOS.zip)** · [SHA-256 校验文件](https://github.com/KingCesc/Rainstone/releases/latest/download/Rainstone-macOS.zip.sha256) · [所有版本](https://github.com/KingCesc/Rainstone/releases)

支持 macOS 13 及以上版本的 Apple Silicon 和 Intel Mac。解压后将 `Rainstone.app` 拖入 `~/Applications/`。当前应用采用临时签名，尚未经过 Apple 公证，请先阅读[安装与权限说明](docs/installation.md#下载安装包)。

首次启动会联网获取卡牌。中文界面优先加载标准系列，英文界面会等待完整卡表就绪。此后启动时及运行期间每 6 小时自动检测上游新构建。平衡调整和新卡数据通常无需更新应用。左侧「关于」可查看当前卡表版本。

- [安装手册](docs/installation.md)涵盖环境准备、源码编译、日志配置、安装检查、升级和卸载。
- [使用手册](docs/usage.md)涵盖首次预览、对战浮窗、套牌、卡牌库、回放、账号与常见问题。

## 项目资料

[风险评估](docs/legal.md) · [反馈与协作](CONTRIBUTING.md) · [安全报告](SECURITY.md) · [隐私说明](PRIVACY.md) · [第三方声明](THIRD_PARTY_NOTICES.md)

[功能清单与回归检查](docs/features.md) · [Firestone 对照与迭代计划](docs/firestone-roadmap.md) · [架构决策记录 ADR-0001](docs/adr/0001-local-log-tracking.md) · [回放与统计 ADR-0002](docs/adr/0002-replay-statistics.md)

对局面板参考 [Firestone 官方实机图](https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features#in-game-deck-tracker-and-overlays)、[B 站演示](https://www.bilibili.com/video/BV1Nm421E74Q/?t=12)和[对方手牌布局](https://github.com/Zero-to-Heroes/firestone/tree/master/libs/legacy/feature-shell/src/lib/js/components/overlays/opponenthand)。

## 构建

在 macOS 上准备好 Apple 命令行开发工具后，进入源码目录即可离线构建。

```sh
make app APP="$(mktemp -d)/Rainstone.app"
```

以上仅在临时目录生成应用。如需安装到 `~/Applications/` 并启动，请先退出正在运行的雨石，再运行 `make run`。详见[安装手册](docs/installation.md#从源码安装)。

源码包和应用均不附带卡表、原始游戏数据或独立卡图文件。首次启动会从 [HearthstoneJSON](https://hearthstonejson.com/docs/cards.html) 自动下载数据。完整卡表包含中英双语卡牌资料、标准与狂野卡牌、衍生关系和卡池，缓存后可离线使用。卡图按需加载。

想改浮窗样式，可从[场攻组件示例](docs/components.md)开始。运行 `make check-components` 即可在本地生成预览图。

开发者可运行 `make test`。首次测试会将固定版本的原始数据下载到 `.build/data/`，与应用缓存相互独立。

牌组解码遵循 [HearthSim 的牌组编码规范](https://hearthsim.info/docs/deckstrings/)，主牌表排除备牌。引入新机制或调整赛制时核对[标准系列](https://hearthstone.blizzard.com/en-us/expansions-adventures)，按需维护[卡表生成规则](Sources/CatalogBuilder.swift)、[发现与随机获取规则](Sources/DiscoveryRules.swift)，以及 `Sources/CardPools.swift` 的拼装和本局规则。

## 发布安装包

本地运行 `make package` 会生成通用包 `.build/Rainstone-macOS.zip` 和同名 `.sha256` 校验文件。维护者可在 GitHub Actions 手动运行「macOS 安装包」测试构建。正式发布时，在 `Resources/Info.plist` 更新版本和构建号，通过 PR 合并到 `main`，从验证通过的提交推送与版本号一致的标签，例如 `v3.0.0`。[工作流](.github/workflows/release.yml)会测试、打包、校验两个架构和签名，并在 GitHub Releases 附加安装包和校验文件。使用 Actions 自带的令牌，无需配置个人访问令牌。仓库可见性不会随发布改变。

## 许可与联系

Copyright © 2026 KingCesc 及贡献者。原创部分采用 [GNU 通用公共许可证第 3 版](LICENSE)（仅第 3 版）。在左侧「关于」（⌘5）可查看版本、许可全文及免责声明。

[GitHub 项目地址](https://github.com/KingCesc/Rainstone) · [zhouwei3339@gmail.com](mailto:zhouwei3339@gmail.com)。请勿附带真实对局日志、账号标识或未脱敏的回放。
