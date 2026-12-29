# 用场攻做第一个自定义浮窗

雨石接受 SwiftUI 组件源码。维护者审查 PR 后，组件随应用一起编译。场攻示例就是实战中显示双方攻击力的两个圆形浮窗。改它的样式只需编辑 [AttackCounter.swift](../App/AttackCounter.swift)。

## 在本机预览

在 macOS 的仓库根目录运行以下命令。只需 Apple 命令行开发工具，无需启动游戏、下载卡表或安装雨石。

```sh
make check-components
open .build/attack-preview.png
```

[预览程序](../Tests/Components/AttackPreview.swift) 用虚构数据绘制 0、3、9 和 12 点场攻，并检查每个浮窗的尺寸。试着把 `AttackCounter.body` 中的闪电图标改成下面三行，再运行同一组命令。零场攻显示灰色闪电，其余显示绿色，数字保留原色。

```swift
Image(systemName: "bolt.fill")
    .font(.system(size: diameter * 0.3))
    .foregroundStyle(input.attack == 0 ? Color.mist : Color.jade)
```

## 宿主和组件各做什么

| 位置 | 职责 |
| --- | --- |
| [PowerGame](../Sources/Power.swift) → [Board](../Sources/Board.swift) | 核心决定可见信息并计算场攻。视图无需读取实体或猜测对手的手牌。 |
| [AttackComponent](../App/PanelLayout.swift) | 宿主检查开关，选择双方锚点，计算默认尺寸和位置。只把场攻、直径和本地化无障碍文本放进只读的 `AttackInput`。 |
| [AttackCounter](../App/AttackCounter.swift) | 根据输入和[配色](../App/Palette.swift)绘制一个圆形浮窗。保留无障碍标签，内容不能超出指定尺寸。 |
| [Widgets.show](../App/Widgets.swift) | 将 `AttackInput` 交给 `AttackCounter`，输入变化时重绘。宿主负责显示、关闭、透明度、预览拖动和位置恢复。 |

实战缺少数值时隐藏，已知为零时显示 0。设置里的「预览浮窗」优先沿用已有数值，缺数据时用我方 9、对手 3 作为示例。关闭「双方场攻」后两侧都隐藏。按住 ⇧ 拖动场攻可分别调整位置。

组件不接收完整的 `Board`、`Side`、账号、日志、存档路径或 `PanelCommand`。如需更多信息，先在 PR 中说明最小字段和可见条件。不要自行访问文件、网络、剪贴板，或注册事件监听。独立编译能发现误用应用类型，无法隔离同进程原生代码。维护者仍须检查源码，雨石不加载外部脚本或动态插件。

## 接入另一个组件

1. 在 `App/` 顶层添加 SwiftUI 视图和只读输入。把绘制文件加入 [Makefile](../Makefile) 的 `COMPONENTS`，用合成数据独立编译和预览。
2. 在 [OverlayOptions](../Sources/OverlayOptions.swift) 声明稳定的开关和位置 ID，明确默认状态。场攻沿用 `attack`、`friendlyAttack` 和 `opponentAttack`。翻译只改显示名。读取时会跳过未知开关，重新保存时只写入已识别的开关，其他位置和透明度保留。
3. 参照 `AttackComponent` 在宿主中准备输入和布局。在 [设置页](../App/Dashboard.swift) 接入开关，在 [Widgets](../App/Widgets.swift) 显式接入渲染和关闭路径。日常样式调整无需修改这些文件。
4. 按[贡献指南](../CONTRIBUTING.md)提交独立 PR。运行 `make test` 和 `make .build/Ember`，记录中英文、缺数据、禁用和不同窗口尺寸下的结果。对手隐藏牌的身份改变时，组件输入必须相同。可参考[场攻布局](../Tests/PanelTests.swift)、[隐藏选择](../Tests/PowerTests.swift)和[设置兼容](../Tests/OverlayOptionsTests.swift)用例。
