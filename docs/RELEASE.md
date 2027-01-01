## 中文

1.4.3 保留现有的双指按压识别、滚动和拖动规则。连接 Snipaste 后，SnipTouch 停止观察整个应用列表，只在 Snipaste 退出后重新等待它启动。暂停或睡眠时停止观察，恢复时重新检查。源码、测试、工具和文档已按用途分目录。升级前请退出旧版，替换 App 后可能需要重新授权。

**双指按下触控板一次，松开后用 Snipaste 框选截图。** 菜单里可选 12 种手势、设置登录启动或隐藏图标。再次打开 SnipTouch 可恢复图标。选择双指轻点两次会与智能缩放冲突。

1. 需要 macOS 13 或更高版本。单独安装并运行[官方 Snipaste](https://zh.snipaste.com/)，放在「应用程序」中。
2. 下载下方的 **SnipTouch-1.4.3-universal.dmg** 和 **SHA256SUMS.txt**，在下载目录运行 `shasum -a 256 -c SHA256SUMS.txt`。校验通过后打开镜像，拖入「应用程序」。
3. 从「应用程序」启动 SnipTouch，按提示授予「辅助功能」或「设备控制和数据访问」权限。该权限可控制其他 App，仅授权给信任的程序。
4. 想在登录 Mac 后直接使用，请在「设置与使用说明」里勾选「登录时启动 SnipTouch」，并单独为 Snipaste 开启登录启动。已有外部启动任务时无需重复设置。

**未公证预览版**。包含 Apple 芯片及 Intel 架构，采用临时签名。没有 Developer ID 签名或 Apple 公证，macOS 可能拦截。你也可以审阅随附源码后在本机编译。实机覆盖范围和各版本功耗样本已逐项标明。

**双指按压实测**　本轮测试中，测试者每次双指按压都看到了 Snipaste 选区（自报成功率 **100%**）。约 45 秒的采样包含按压和间歇，SnipTouch 识别了 6 次按压，6 次都成功启动了截图命令。同期 SnipTouch 平均占用单核 CPU 的 0.79%，进程估算功率平均为 3.19 mW，内存占用为 13.77–13.88 MiB。另一次 60 秒静置测试中，进程估算功率平均为 0.018 mW。

[安装与使用](https://github.com/Exploreunive/SnipTouch/blob/v1.4.3/README.md) · [性能与验证](https://github.com/Exploreunive/SnipTouch/blob/main/docs/PERFORMANCE.md)

## English

Version 1.4.3 keeps the existing rules for two-finger clicks, scrolling and dragging. Once connected, SnipTouch stops observing the list of running apps. It waits for Snipaste to quit before watching for its next launch. Monitoring stops during pause or sleep and resumes with a fresh check. Source, tests, tools and docs now have separate directories. Quit the previous version before replacing it. You may need to renew permission.

**Click the trackpad once with two fingers and release to select an area in Snipaste.** Choose from 12 presets, opt into login launch or hide the menu bar icon. Reopen SnipTouch to restore the icon. Two-finger double tap can override Smart Zoom.

1. Requires macOS 13 or later. Install [official Snipaste](https://www.snipaste.com/) separately in Applications and keep it running.
2. Download **SnipTouch-1.4.3-universal.dmg** and **SHA256SUMS.txt** below. Run `shasum -a 256 -c SHA256SUMS.txt` in the download directory. After verification, open the image and drag the app to Applications.
3. Launch SnipTouch from Applications. Follow the prompts for Accessibility or Device Control & Data Access. This permission can control other apps. Grant it only to software you trust.
4. For automatic startup, choose **Open SnipTouch at login** in **Setup & Help** and configure Snipaste separately. Skip this step if a launch agent already handles startup.

**Unnotarized preview** for Apple silicon and Intel. The app has an ad hoc signature without a Developer ID signature or Apple notarization. macOS may block it. You can also review and build the source locally. See the test notes for coverage and power samples by version.

**Two-finger click test** — The tester saw the Snipaste selection overlay on every two-finger click in this session (**100% reported success**). During a 45-second sample with pauses between clicks, SnipTouch recognized 6 clicks and launched the capture command 6 times. SnipTouch averaged 0.79% of one CPU core and 3.19 mW of estimated process power. Its memory footprint ranged from 13.77 to 13.88 MiB. In a separate 60-second idle test, estimated process power averaged 0.018 mW.

[Setup guide](https://github.com/Exploreunive/SnipTouch/blob/v1.4.3/README.en.md) · [Performance and tests](https://github.com/Exploreunive/SnipTouch/blob/main/docs/PERFORMANCE.md#english)

## 许可 · License

[MITNA-1.0 · LICENSE](https://github.com/Exploreunive/SnipTouch/blob/v1.4.3/LICENSE) 允许一般用户独立使用。第 2 节排除 Anthropic、指定关联方及通过 Claude、Claude Code 和第三方转接模型处理本项目的用途，包括公司分析、训练和收费服务。Snipaste 单独发行并遵循其自身许可。

The source-available terms allow independent use by ordinary users. Section 2 excludes Anthropic, covered affiliates and use of Claude or Claude Code, including via third-party routing for corporate analysis, training or paid services. Snipaste is separate and subject to its own license.
