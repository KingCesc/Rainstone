# 雨石隐私说明

雨石没有自己的账号服务、遥测或云端回放。应用不向项目维护者上传日志、套牌或对局记录。卡表和图片下载、用户点击的外部链接会联网。

| 场景 | 读取、保存或发送的内容 |
| --- | --- |
| 识别对局 | 从 `/Applications/Hearthstone/Logs/Hearthstone_*/` 读取 Power.log、Decks.log，包括账号标识、玩家昵称、套牌、时间和对局事件。应用不修改原始日志 |
| 账号和套牌 | 在标准版的 macOS 偏好域 `local.rainstone.tracker` 保存账号标识、昵称、套牌和设置。切换档案用于过滤显示，同一 macOS 用户仍可查看其他档案 |
| 对战历史 | 在 `~/Library/Application Support/炉边记牌/Replays/` 按局保存明文 JSONL，可能含本方账号标识、双方昵称、套牌代码、时间、战绩和回放帧。沿用旧目录，无定时清理 |
| 卡表 | 启动时及运行期间每 6 小时向 `api.hearthstonejson.com` 请求最新卡表的 XML 文件头。首次使用、发现新版或缓存失效时下载对应版本的中文 JSON 与含英文卡牌资料的 XML。请求包含版本、语言或字节范围，服务方可见 IP 与请求时间。生成的标准与完整卡表保存在 `~/Library/Application Support/local.rainstone.tracker/Catalog/`，不写入应用包 |
| 卡图 | 读取本机缓存，也可能读取 HSTracker 的语言偏好和已有图片。展示英雄、浏览卡牌库及公开卡池时会按需向 `art.hearthstonejson.com` 发送含卡牌 ID 的请求，完整卡面请求还包含所选语言代码。服务方可见 IP、请求时间等常规连接信息。图片缓存于 `~/Library/Caches/local.rainstone.tracker/CardArt/` |
| 系统交互 | 根据前台应用和窗口位置摆放浮窗。浮窗可见时监听全局右键按下事件以命中卡牌，隐藏时移除监听。复制或导入套牌时使用系统剪贴板 |
| 测试与联系 | `make test` 或 `make data` 在缺少测试数据时 从 `api.hearthstonejson.com` 下载固定版本的卡牌数据。点击 GitHub 或邮箱链接会打开系统浏览器或邮件应用，提交内容由用户决定 |

退出应用后，可备份并移走回放目录、清理卡表或卡图缓存，或重置上述偏好域。重置会影响该域中所有档案的设置与套牌。旧版可能共用这些数据。原始游戏日志仍在时，重新启动可能再次导入对局。卸载应用本身不会清除这些文件。

反馈请使用合成数据。涉及隐私或删除公开内容的请求请联系 [zhouwei3339@gmail.com](mailto:zhouwei3339@gmail.com)，只需提供相关页面地址和问题描述。
