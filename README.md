<p align="center"><img src="Resources/SnipTouch.png" width="112" alt="SnipTouch"></p>
<h1 align="center">SnipTouch</h1>
<p align="center">两根手指按一下触控板，松开就能用 Snipaste 框选截图。</p>
<p align="center"><b>简体中文</b> · <a href="README.en.md">English</a> · <a href="https://github.com/Exploreunive/SnipTouch/releases/tag/v1.4.3">下载预览版</a> · <a href="docs/PERFORMANCE.md">性能与测试</a> · <a href="LICENSE">MITNA-1.0</a></p>

SnipTouch 是一个独立开发的 macOS 菜单栏工具。它识别你选的那一个手势，再调用已运行的 [Snipaste](https://zh.snipaste.com/) 进入截图模式。你原来的截图快捷键可以继续用。

1.4.3 保留原有的手势判定。连接到 Snipaste 后，SnipTouch 会停止观察整个应用列表，只等 Snipaste 退出。退出后再等待它启动。暂停或睡眠时停止观察，恢复时重新检查。

## 1.4.3 双指按压实测

本轮测试中，测试者每次双指按压都看到了 Snipaste 选区（自报成功率 **100%**）。约 45 秒的采样包含按压和间歇，SnipTouch 识别了 6 次按压，6 次都成功启动了截图命令。

SnipTouch 在这段时间平均占用单核 CPU 的 **0.79%**，进程估算功率平均为 **3.19 mW**，内存占用为 **13.77–13.88 MiB**。另一次 60 秒静置测试中，进程估算功率平均为 **0.018 mW**。[查看测试方法和数据范围](docs/PERFORMANCE.md)

## 从安装到第一次截图

需要 macOS 13 或更高版本、Mac 内置触控板或 Apple Magic Trackpad。安装包包含 Apple 芯片和 Intel 两种架构。实测范围见[测试记录](docs/PERFORMANCE.md)。

> **1.4.3 是未公证预览版。** App 采用本地临时签名，没有 Apple Developer ID 签名和公证。macOS 可能阻止打开。请核对文件来源和校验值，遵循 [Apple 的安全提示](https://support.apple.com/zh-cn/102445)。也可以审阅源码后在本机编译。无需关闭系统安全保护。

1. 单独安装官方 **Snipaste** 到 `/Applications/Snipaste.app`，打开它，先确认 Snipaste 自己能截图。
2. 下载 [SnipTouch 通用版 DMG](https://github.com/Exploreunive/SnipTouch/releases/download/v1.4.3/SnipTouch-1.4.3-universal.dmg) 和 [SHA256SUMS.txt](https://github.com/Exploreunive/SnipTouch/releases/download/v1.4.3/SHA256SUMS.txt)。在这两个文件所在的目录执行 `shasum -a 256 -c SHA256SUMS.txt`。校验失败请停止安装。
3. 打开 DMG，把 **SnipTouch** 拖到「应用程序」。推出磁盘映像，从「应用程序」打开它。
4. 点「请求授权」，在「系统设置 → 隐私与安全性」中找到「辅助功能」或「设备控制和数据访问」，只允许你信任的 App。回到 SnipTouch，按需勾选「登录时启动 SnipTouch」。Snipaste 需单独设置登录启动。
5. 两根手指并排放在触控板中间，**按到有一次咔哒感就松开**，拖动框选。按 Esc 取消。默认轻点不会触发。

<p align="center"><img src="docs/images/Setup-zh.png" width="484" alt="首次设置示例，Snipaste 已连接，正在等待系统授权"></p>

## 登录 Mac 后自动启动

1. 点菜单栏取景框 →「设置与使用说明」→ 勾选「登录时启动 SnipTouch」。取消勾选即可关闭。
2. 如果系统要求批准，进入「系统设置 → 通用 → 登录项与扩展」确认允许。登录项名称因 macOS 版本而异。如果 App 读不到状态，可在系统的「登录时打开」中直接添加已安装的 SnipTouch。
3. 让 **Snipaste** 也在登录时打开。可以用 Snipaste 自己的设置，或在系统的「登录时打开」中添加它。每个 App 选一种启动方式即可。两个 App 的启动顺序没有要求。

如果复选框已勾选且下方显示「由外部启动代理管理」，说明当前进程由单独配置的系统任务启动。请在该任务中管理登录启动。标准 DMG 不会自动安装额外的启动代理。

## 换手势或找回图标

点击菜单栏里的取景框，进入「截图手势」。双指、三指、四指都可选轻点或按压，每种又分一次和两次。共 12 种，同时只启用一种，重开时记住选择。

| 想做的事 | 怎么选 | 需要留意 |
| --- | --- | --- |
| 保留轻点和双指捏合 | 默认的双指按压一次 | 如果弹出右键菜单，系统可能把两指按压当成辅助点按。可改选其他手势 |
| 不按下触控板也能截图 | 双指轻点两次 | 该模式会尝试接管智能缩放。暂停或退出后恢复 |
| 避开双指操作 | 三指或四指轻点、按压 | 可能和查询、三指拖移、调度中心或切换桌面冲突 |

SnipTouch 不改系统手势设置。部分手势可能被系统优先处理，轻点也可能同时触发应用本身的操作。按压模式会拦截符合条件的点击，选双次按压时，第一次按压也可能被拦截。双手同时操作鼠标和触控板时，系统事件无法始终区分点击来源。

- **隐藏后找回来**。从「应用程序」或聚焦搜索再次打开 SnipTouch。若之前已退出且图标仍隐藏，再打开一次。
- **停用外部启动任务**。如果你自行配置过 launchd，卸载时也需移除对应的登录启动任务。自行配置的任务可将环境变量 `SNIPTOUCH_MANAGED_LOGIN` 设为 `1`，让 App 显示由外部管理，避免重复注册。
- **手势没反应**。先点菜单中的「直接调用 Snipaste 测试」。如果能截图，确认手势、暂停状态和权限，再点「重新检查权限和手势」。如果不能，检查 Snipaste 是否来自官网、安装位置是否正确、是否正在运行。
- **按压没触发**。两指可以先后落下，按出咔哒声时两指都要已经接触。默认手势在松开时触发。静止时，明确标为触控板的双指按压可接受最近 1.2 秒内的有效触点。按住超过 0.9 秒、使用修饰键、出现滚动或刚触发过截图都可能取消本次截图。
- **落指就按时偶尔漏掉**。系统有时会短暂把双指报成单指。默认模式会检查按下前 55 毫秒内的稳定双指记录，且距丢失一指不超过 35 毫秒。留在原位的手指必须属于原来那一对，松开前同一块触控板还要再次报告双指。若始终只有一指且没有拖动或其他手势，原点击会在松开时交还窗口。只有单指记录时不会等待另一指。
- **连续按压**。默认手势下，两指保持稳定也可再次按下。系统需要发来一个独立的触控板点击，且距离上一次触发超过 0.25 秒。其他预设仍保留 0.48 秒防重复间隔。
- **滚动和拖动**。滚动、缩放、旋转和轻扫事件会继续传给原窗口。符合按压条件时，App 会在内存里暂存一次按下动作。收到拖动事件且指针离开起点至少 2 个屏幕点后，App 将原始按下事件交还系统，随后让拖动和松开通过。极小位移与按压难以区分。需要精细拖动时，可用单指按住拖动或已有的三指拖移。
- **更新与卸载**。更新前先退出旧版，替换同名 App。签名变化后可能需要重新授权。卸载前取消登录启动，在菜单中退出，再移除系统授权，把 SnipTouch 移到废纸篓。

## 它能看到什么

系统授权范围包括控制其他 App。SnipTouch 处理手势、滚动和相关指针事件，不监听键盘输入，不读取剪贴板，不保存截图，不上传使用数据。匹配成功后，它检查 Snipaste 的路径和签名，并通过[公开命令行](https://github.com/Snipaste/feedback/wiki/命令行选项)调用 `snip`。截图及其屏幕录制权限由 Snipaste 管理。访问官网会打开浏览器。

设置保存在本机。菜单显示本次运行的识别、调用和失败次数。开发者主动运行 `./Tools/status.sh` 时才会生成临时计数文件，脚本读取后删除。性能数据和测量局限见[性能与测试](docs/PERFORMANCE.md)。

## 源码结构

| 目录 | 从哪里开始 |
| --- | --- |
| [Sources/SnipTouch](Sources/SnipTouch/) | [应用入口](Sources/SnipTouch/SnipTouch.m)、[手势判定](Sources/SnipTouch/GestureGate.h)、[Snipaste 进程监听](Sources/SnipTouch/TargetMonitor.m) |
| [Resources](Resources/) | 应用信息、图标和本地化文本 |
| [Tests](Tests/) | 手势、进程状态与设置窗口测试 |
| [Tools](Tools/) | 运行状态、功耗测量和手势基准测试 |
| [packaging](packaging/) | 制作 DMG 和检查发布文件 |
| [docs](docs/) | [性能与测试](docs/PERFORMANCE.md)、[发布说明](docs/RELEASE.md)和界面截图 |

## 从源码构建

在 Mac 上安装 Xcode 命令行工具，下载并解压对应版本的源码，在项目根目录执行以下命令。

```sh
./build.sh
./audit.sh
open build
```

第一条命令运行测试并生成 `build/SnipTouch.app`，第二条执行静态分析和运行时检查。需要制作 DMG 时，安装 [uv](https://docs.astral.sh/uv/) 后在干净的源码目录运行 `./packaging/Release.sh`。它会调用 Swift 和固定版本的 dmgbuild，校验镜像并写入 `dist/`，不会上传文件。

## 许可与兼容性

本项目按 [MITNA-1.0 全文](LICENSE) 公开源码，采用[上游模板](https://github.com/Learnmore-smart/mitna/tree/8aa90e8bf7b7dfa25a3311cc9b0eb29ea1aeee5c)。这是一份带使用限制的源码可见许可，不属于标准 MIT 或 [OSI 定义的开源许可](https://opensource.org/osd)。

普通用户可以独立运行 App。第 2 节排除 Anthropic、条款所列关联方及相关服务。不得把代码、素材、文档或衍生内容交给 Claude、Claude Code 或经第三方转接的 Anthropic 模型处理，包括公司内部分析、训练、评测、收费服务和转售。其他合规使用者仍可依许可使用、修改和分发，须完整保留通知和限制。仓库中的爬虫声明用于表达权利保留，不能阻止所有访问。

本项目与 Snipaste 无隶属或背书关系。安装包不含 Snipaste。其名称仅用于说明兼容性，使用受[官方许可](https://zh.snipaste.com/eula.html)约束。Snipaste 2.x 免费版仅供个人非商业使用，商业使用请查阅其[官方说明](https://zh.snipaste.com/)。
