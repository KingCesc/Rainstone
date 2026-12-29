# 雨石 · 第三方声明

雨石（Rainstone）是独立的非官方项目，与 Blizzard Entertainment、网易、HearthSim、HSTracker 和 Firestone 无隶属或合作关系。项目的 GPL-3.0-only 许可只覆盖贡献者有权授权的内容。

## 游戏与数据

- 《炉石传说》、Hearthstone、相关名称和标识的权利归相应权利人所有。Hearthstone 是 Blizzard Entertainment, Inc. 在美国及其他地区的商标或注册商标。名称用于说明兼容性。[暴雪商标指南](https://www.blizzard.com/en-us/legal/38fd0408-8431-469a-99bc-2cd9eb9462c8/blizzard-entertainment-trademark-usage-guidelines)
- [HearthstoneJSON](https://hearthstonejson.com/) 提供中文卡牌数据和包含英文卡名与效果的 CardDefs.base.xml。应用定期检查上游版本，测试基准为 260747。其网站标注 CC0，同时明确 JSON 含暴雪保留版权的数据。卡牌名称、效果文本、原画、渲染图及其他游戏内容不属于雨石许可的授权范围。
- [卡图服务](https://hearthstonejson.com/docs/images.html)用于请求英雄原画及中文或英文卡面。服务方允许使用 API，提示商业用途先联系 HearthSim。请单独确认游戏素材的使用和再分发权限。
- README 中的对战截图（`docs/images/live-match.png`）仅用于展示雨石浮窗，已隐藏双方昵称。截图中的《炉石传说》画面归相应权利人所有，不在雨石的 GPL 许可范围内。应用安装包不含该截图。
- 源码包和应用均不附带上述数据文件、五张生成表或卡图缓存。首次启动时，应用直接从 HearthstoneJSON 下载数据，在本机生成卡表。图片按需获取。请勿将本机缓存作为已获授权的素材再分发。

## 兼容与参考

- 套牌编解码参考 [HearthSim 的 Deckstrings 规范](https://hearthsim.info/docs/deckstrings/)。
- 若本机已有 HSTracker，雨石可读取其语言设置与卡图缓存。无需安装 HSTracker，源码包不含其程序或缓存。
- 雨石的对局浮窗与手牌标记参考了 [Firestone 公开手册](https://github.com/Zero-to-Heroes/firestone/wiki/Firestone-features)和[公开实现](https://github.com/Zero-to-Heroes/firestone)，具体链接见仓库中的 docs/firestone-roadmap.md。致谢不代表项目关联或授权，也不授予复制其实现或素材的权利。

## 项目图标

雨石图标由 OpenAI 图像生成工具辅助制作，以蓝色皮面秘籍、金色书页和雨滴宝石为主题。图标由文字生成，未使用游戏标志或卡背作为输入。贡献者对该图标享有的可许可权利适用 GPL-3.0-only。该声明不授予第三方商标权，也不保证生成图形具有独占性。
