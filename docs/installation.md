# 雨石安装手册

适用于 macOS 13 及以上版本。最新下载仍为稳定版 v2.13.0（构建 46）。如需试用 v3.0.0 测试版（构建 47），请[从源码安装](#从源码安装)。

[返回项目首页](../README.md) · [首次打开未公证的雨石](#首次打开未公证的雨石) · [使用手册](usage.md) · [安装排错](#安装排错)

> **安装前请注意**　雨石按现状提供，不保证数据准确或账号安全。使用未经授权的工具可能导致账号受限。请先阅读[无担保与责任限制](../LICENSE)、[游戏与素材风险](legal.md)和[隐私说明](../PRIVACY.md)。只想研究代码时，可停在编译和测试环节，无需启动游戏。

## 下载安装包

1. 前往 [GitHub Releases](https://github.com/KingCesc/Rainstone/releases/latest)，在 Assets 中下载 [Rainstone-macOS.zip](https://github.com/KingCesc/Rainstone/releases/latest/download/Rainstone-macOS.zip)。同一文件支持 Apple Silicon 和 Intel。私有仓库需先登录有访问权限的 GitHub 账号。
2. 如需核验，将同一版本的 `Rainstone-macOS.zip.sha256` 也下载到同一目录，在该目录运行 `shasum -a 256 -c Rainstone-macOS.zip.sha256`，应显示 `OK`。校验失败请勿打开。
3. 升级前先[备份并退出旧版](#升级与卸载)。双击 ZIP 解压，在访达按 ⇧⌘G，输入 `~/Applications/`，将「Rainstone」拖入该目录，再双击打开。若目录不存在，可在个人主目录中创建 `Applications`。无需安装开发工具。
4. 如果雨石正常启动，直接[检查安装](#检查安装)。如果 macOS 提示无法验证开发者，请按下方步骤处理。

### 首次打开未公证的雨石

雨石 2.13.0 使用临时签名，未经过 Apple 公证。只有在系统提示**无法验证开发者**或 **Apple 无法检查是否包含恶意软件**，且你已确认下载来源可信、安装包校验通过时，才考虑按以下步骤单独允许雨石运行。

1. 在访达中双击「Rainstone」。出现上述提示时，点「完成」或「好」关闭提示。
2. 在尝试打开后的 **1 小时内**，从屏幕左上角苹果菜单进入「系统设置」→「隐私与安全性」（部分版本显示为「隐私与安全」），向下滚动到「安全性」。
3. 找到明确写着「Rainstone」的拦截提示，点「仍要打开」。部分系统会先显示「打开」，再让你确认「仍要打开」。
4. 按系统提示验证身份并确认打开。macOS 会记住这次选择，以后通常可直接双击打开同一版本。

找不到按钮时，先重新双击一次「Rainstone」，再回到「安全性」查看。公司或学校管理的 Mac 可能限制此操作，请联系设备管理员。

**如果提示「已损坏」「将损坏你的电脑」或检测到恶意软件，请停止打开。** 校验失败或来源不明时也请停止安装。不要关闭系统安全保护。可参阅 Apple 的[安全警告说明](https://support.apple.com/zh-cn/102445)和[首次打开步骤](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)。

### Apple 公证费用

**普通用户无需付费或注册开发者账号。** 维护者若要为 GitHub 安装包使用 Developer ID 签名并提交 Apple 公证，通常需要加入 Apple Developer Program。标准年费为 **99 美元**，当地价格以注册页面为准。公证包含在会员服务中，按当前规则无需为每次发版另付公证费。详见 Apple 的[年费说明](https://developer.apple.com/cn/help/account/membership/program-enrollment/)、[会员服务](https://developer.apple.com/cn/help/account/access/resolving-access-issues/)和 [Mac 软件分发说明](https://developer.apple.com/cn/macos/distribution/)。

### 权限与日志

- 安装到个人目录通常无需管理员权限。雨石需要读取 `/Applications/Hearthstone/Logs/` 中的对局日志，在个人资料库写入设置、回放和缓存。没有日志时先[核对游戏日志](#核对游戏日志)。
- 应用读取前台进程、窗口位置和大小，使用全局右键监听判断是否点击了浮窗中的卡池入口。v2.13.0 与当前源码的监听条件见[隐私说明](../PRIVACY.md)。它不截取屏幕、不监听全局键盘输入、不向游戏发送操作。正常使用无需主动授予辅助功能、录屏、输入监控或完全磁盘访问权限。不同系统版本和受管理设备可能另有限制。
- 卡表与卡图分别需要访问 `api.hearthstonejson.com` 和 `art.hearthstonejson.com`。只有下载私有安装包时需要 GitHub 仓库权限。运行和更新卡表无需 GitHub 登录或令牌。

## 选择安装方式

| 你手里有什么 | 从哪里开始 |
| --- | --- |
| 已经装好雨石 | 在访达按 ⇧⌘G，输入 `~/Applications/`，打开「Rainstone」，跳到[检查安装](#检查安装) |
| 从维护者取得的 `Rainstone-source.zip`，解压后有 Makefile | 按下方步骤[从源码安装](#从源码安装)。构建时无需下载卡表 |
| 来源可信且适合本机的 `Rainstone.app` | 退出旧版，把应用复制到个人目录 `~/Applications/`，双击打开。系统阻止启动时见[安装排错](#安装排错) |

## 从源码安装

### 1. 确认工具可用

打开「终端」，依次执行以下命令。每行都应显示版本信息或工具路径。

```sh
sw_vers -productVersion
xcrun swiftc --version
command -v make curl sips iconutil codesign
```

构建需要 Apple 命令行开发工具，应用首次启动需要联网。若缺少 Apple 开发工具，运行 `xcode-select --install`，完成系统安装提示后重新检查。无需安装其他记牌器。

### 2. 进入项目目录

双击解压源码包。在终端输入 `cd` 和一个空格，把含有 `Makefile` 的文件夹拖进终端，再按回车。执行以下命令确认当前位置。

```sh
ls Makefile Resources/Info.plist Sources/CatalogDownload.swift
```

应列出三个文件。如果提示找不到，先检查是否还要再进入一层 `Rainstone` 文件夹。

### 3. 安装并启动

若有旧版在运行，等待对局结束后按 ⌘Q 退出。需要保留旧程序时请先按[升级与卸载](#升级与卸载)备份。回到刚才的终端运行。

```sh
make run
```

默认安装到 `~/Applications/Rainstone.app`，完成本机临时签名及校验后自动打开。下次从访达启动即可。若只想安装，运行 `make app`。若只想在临时目录试构建，运行 `make app APP="$(mktemp -d)/Rainstone.app"`。

开发者可以单独运行 `make test`。首次测试会自动执行 `make data`，按需把测试用 JSON 和 XML 下载到 `.build/data/260747/`。测试在临时目录生成卡表，不影响安装、应用缓存或对局档案。

## 检查安装

首次打开请保持联网。雨石从 HearthstoneJSON 获取卡牌数据。英文界面会等待完整的双语卡表，只有旧版中文缓存的用户首次切换英文时也需要联网。中文界面先载入标准系列，进入主界面后，左下角会显示「正在补齐狂野和卡池」。提示消失即表示完整卡表已就绪。再次启动时优先读取已校验的本地缓存。无需运行额外命令。

1. 打开雨石，点击左侧「关于」或按 ⌘5。确认名称、应用版本、卡表版本和免责声明，点「GPL-3.0-only」可打开本机许可全文。
2. 按 ⌘4 进入卡牌库，搜索「火球术」（英文界面搜索 Fireball）。能看到卡牌名称与费用即可确认卡表已载入。卡图需联网或已有缓存。
3. 返回「设置」，点「预览浮窗」，确认左右浮窗可见，再点「结束预览」。未开始对局时，等待日志或账号识别的提示不影响以上检查。

![左侧选中关于，右侧显示版本、项目链接、GPL 许可与免责声明](images/about.png)

## 核对游戏日志

仅在已确认游戏协议和所在场景允许时使用日志功能。雨石不会自动更改游戏配置。首次启动就可能导入本机已有的完整对局。

1. 在访达按 ⇧⌘G，前往 `/Applications/Hearthstone/Logs/`。在最新的 `Hearthstone_…` 会话目录中检查 `Power.log` 和 `Decks.log`。如需在 v3.0.0 测试版查看[竞技场剩余牌表和抽牌概率](usage.md#竞技场)，还要检查同目录的 `Arena.log`。已有文件且对局事件能正常更新时，无需修改配置。
2. 若没有输出，完全退出游戏。前往 `~/Library/Preferences/Blizzard/Hearthstone/`，先备份已有的 `log.config`。用纯文本编辑器核对下方区段。`[Arena]` 为可选项，设置与 `[Decks]` 相同。文件不存在时可创建同名纯文本文件，避免附加 `.txt`。
3. 仅补齐或更新对应键。保留其他区段，不要重复添加同名区段。具体选项可能随游戏版本变化。

```ini
[Power]
LogLevel=1
FilePrinting=true
ConsolePrinting=false
ScreenPrinting=false
Verbose=true

[Decks]
LogLevel=1
FilePrinting=true
ConsolePrinting=false
ScreenPrinting=false

[Arena]
LogLevel=1
FilePrinting=true
ConsolePrinting=false
ScreenPrinting=false
```

4. 重启游戏，检查新会话的日志。雨石只读取上面的固定日志目录。若游戏安装在其他位置，当前版本没有自定义目录选项。结束研究后，可退出游戏并恢复此前备份的配置。

## 安装排错

| 现象 | 建议操作 |
| --- | --- |
| 找不到 `make` 或 `swiftc` | 重新检查开发工具安装和当前工具链。若已安装多个 Xcode，先用 `xcode-select -p` 确认当前路径 |
| 找不到 Makefile 或没有 `data` 目标 | 进入项目根目录，确认使用的是包含本手册的源码版本 |
| 无法载入标准卡牌 | 检查网络和磁盘空间，确认可访问 `api.hearthstonejson.com` 后点击「重试」。校验失败时不要用其他版本的文件替代 |
| 狂野和卡池未就绪 | 已下载的标准牌仍可用。联网后点左下角「重试」，或重新打开应用自动补齐 |
| 仅开发测试时下载失败 | 检查网络。若本地测试数据损坏，移走 `.build/data/260747/` 后重跑 `make test` |
| 签名提示 `resource fork, Finder information` | 使用上面的临时目录试构建，或将项目解压到非同步目录后重试。避免在云盘目录中直接签名 |
| 无法验证开发者或无法检查是否包含恶意软件 | 核实来源和校验值后，参阅[首次打开未公证的雨石](#首次打开未公证的雨石) |
| 提示已损坏、将损坏电脑或检测到恶意软件 | 停止安装，不要放行。核对下载来源和校验值，联系维护者 |
| 已打开但没有浮窗、套牌或回放 | 参照[使用手册的状态排查](usage.md#状态排查)，区分日志、档案和显示设置 |

## 升级与卸载

**从中文文件名升级**　从雨石 2.12.4（构建 45）起，应用名改为 `Rainstone.app`，中文界面仍显示「雨石」。新版不会覆盖旧的 `雨石.app`。从构建 44 升级时，退出并移走旧应用，再安装新版即可沿用设置、套牌和回放。更早的版本请先按下方说明备份。

**从旧标识升级**　自雨石 2.12.4（构建 44）起使用通用应用标识 `local.rainstone.tracker`。从更早的安装包升级时，回放目录不变。旧标识下的设置与套牌不会自动转移，卡表和卡图可重新下载。

若要沿用旧设置和套牌，先按 ⌘Q 退出雨石，在替换旧应用前执行以下命令。命令会读取已安装应用的标识，把偏好备份到 `~/Library/Application Support/local.rainstone.tracker/Backups/`，并且只在新偏好域尚不存在时导入。若旧应用安装在其他目录，请先修改第一行路径。备份可能含账号标识和套牌，请勿上传。

```sh
app="$HOME/Applications/雨石.app"
(
    umask 077
    old_id=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist") || exit 1
    defaults read "$old_id" >/dev/null || exit 1
    new_id=local.rainstone.tracker
    backups="$HOME/Library/Application Support/$new_id/Backups"
    mkdir -p "$backups" || exit 1
    backup="$backups/Rainstone-$(date +%Y%m%d-%H%M%S).plist"
    defaults export "$old_id" "$backup" || exit 1
    if [ "$old_id" != "$new_id" ] && ! defaults read "$new_id" >/dev/null 2>&1; then
        defaults import "$new_id" "$backup"
    fi
)
```

- **升级**　备份旧应用和 `~/Library/Application Support/炉边记牌/Replays/`，然后替换应用或在新源码目录执行 `make run`。不要同时启动新旧版本。若需回退，先退出新版，再恢复备份的应用。
- **卸载**　退出后把 `~/Applications/Rainstone.app` 移到废纸篓。卸载应用会保留历史、设置、卡表和卡图缓存和游戏原始日志。各自位置见[隐私说明](../PRIVACY.md)。曾手动改过游戏日志配置的，可单独恢复备份。
- **迁移后的清理**　确认不再需要回退后，可清理旧应用标识对应的偏好和上述备份目录中的迁移文件。若曾按旧手册操作，也请检查桌面上的 `Rainstone-日期-时间.plist` 及同步副本。新旧应用标识相同时共用设置，请勿误删。
