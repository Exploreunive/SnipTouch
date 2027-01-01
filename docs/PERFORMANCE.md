# 性能与测试 · Performance

[简体中文](../README.md) · [English measurements](#english) · [English guide](../README.en.md)

## 1.4.3 双指按压实测

一名测试者使用默认的双指按压一次手势，反馈每次都弹出了 Snipaste 选区（本轮自报成功率 **100%**）。测试没有独立记录实际按压总数，程序计数也无法反映未识别的动作，因此无法用下表计算所有按压的识别率。

| SnipTouch 计数器 | 采样前累计 | 采样后累计 | 本轮新增 |
| --- | ---: | ---: | ---: |
| 识别到按压并正常松开 | 8 | 14 | **6** |
| 成功启动 Snipaste 截图命令 | 8 | 14 | **6** |
| 其中，等待第二个触点恢复后确认 | 6 | 11 | 5 |
| 命令错误 / 事件监听超时 | 0 / 0 | 0 / 0 | 0 / 0 |

本轮 6 次识别中，有 5 次在按下时短暂缺少一个触点。触控板随后再次报告两个触点，SnipTouch 才确认这次按压。命令启动计数只记录系统成功启动 `snip` 的次数。选区是否出现由测试者观察，测试未统计保存的图片。

**操作期间的资源占用**　45.19 秒内包含按压和间歇。SnipTouch 平均占用单核 CPU 的 **0.79%**，进程估算功率平均为 **3.19 mW**。按约 1 秒分段，最高单段均值分别为 1.64% 和 9.06 mW。各次采样的物理内存占用为 13.77–13.88 MiB。采样期间读取了两次状态计数。功率仅覆盖 SnipTouch 进程，不含 Snipaste 和其他系统负载，无法据此推算单次截图耗电量或电池续航。

## 1.4.3 后台监听

Snipaste 运行时，[进程监听模块](../Sources/SnipTouch/TargetMonitor.m)确认退出通知已经就绪，再取消对运行中应用列表的观察。Snipaste 退出后恢复观察，等它下次启动。暂停和睡眠期间停止这两项观察。手势阈值、丢指确认、滚动和拖动的判断代码与 1.4.2 相同。

- **同机对照**。在同一台 Mac 并行测试两版的进程监听代码。两边连接同一个 Snipaste，预热 3 秒后，分三组启动并退出共 30 个无窗口测试进程。36 秒内，旧版收到 60 次应用列表变化通知，新版收到 0 次。测试进程累计 CPU 时间分别为 8.63 和 0.10 毫秒。这里只测进程监听，不含触控板和菜单栏，不能据此推算整款应用的省电比例。
- **安装后的整款应用**。同一台 Mac 接电，两版各测 60 秒。第 3 个 15 秒区间各启动并退出 10 个无窗口测试程序，其余时间没有主动施加负载。手势计数未变。1.4.2 和 1.4.3 的 CPU 时间分别为 6.73 和 3.93 毫秒，进程估计功率为 0.046 和 0.047 毫瓦。每版只测一轮，进程启动时长不同。观察到了 CPU 工作量下降，没有测出明确的省电幅度。
- **空闲测量的波动**。同一份未修改的 1.4.2 程序，先前 30 秒的进程估计功率为 1.15 毫瓦，另一次 120 秒测量为 0.075 毫瓦。后者同时运行了后台应用开关实验。两次手势计数都没变化。各版本的单次读数不足以判定功耗高低。
- **验证**。新增的[进程监听测试](../Tests/TargetMonitorTests.m)覆盖批量通知、反复暂停、目标进程在注册时退出、重启和重新发现。130 项按压检查、12 种手势预设、1,000 万步模拟压力测试、静态分析、地址和未定义行为检查均通过。

## 1.4.2 默认双指按压

实机快速按压时，系统有时会短暂报告从两指变成一指，再恢复成两指。新版本只在按下前 55 毫秒内有稳定双指、其中一指刚结束不超过 35 毫秒、另一指身份和位置一致时保留这次点击。松开前必须在同一设备再次看到双指。没有新增周期性定时器。手势和按压事件共用一个监听器。

- [按压测试](../Tests/PressTests.m) 的 130 项检查通过，覆盖暂时丢指、单指点击、滚动、捏合、拖拽交接、重复按压和丢失松开。拖动位移达到 2 个屏幕点时交还原按下事件，极小的位移仍可能被视为点击。静态分析、地址和未定义行为检查、1,000 万步模拟压力测试均通过。
- [模拟基准](../Tools/GestureBench.c) 用同一份脚本、同一编译选项交替测试 1.4.1 与 1.4.2，每版三组，每组七轮，每轮 2,820 万个事件。每组的中位数分别为 2.98、2.91、2.88 和 2.50、2.51、2.46 纳秒/事件。这里只测 C 语言手势判断与回放循环，不包括 AppKit 触点解析、临时丢指确认、窗口系统、Snipaste 或电池消耗。
- 终止进程后，测试机已有的登录任务自动重新启动应用。权限、默认手势和监听都正常。未测试整机重启。实机测试覆盖范围有限，不承诺每次均能触发。安装包不附带外部登录任务。

## 1.4.1 测了什么

在 Apple M4、macOS 27.2 上用 Clang 的 `-O2` 构建。对默认按压模式的手势判断逻辑连续运行五轮，每轮生成 1,000 万步模拟事件，另做 1,000 轮异常接触与丢失松开事件测试。五轮耗时依次为 0.11、0.11、0.10、0.10、0.10 秒，**中位数 0.10 秒，断言失败 0 次**。每轮使用同一种子，重复测量用于观察耗时。该测试不经过真实触控板、窗口系统或 Snipaste，无法表示实际截图延迟。

- 测试覆盖 12 种预设、2 万次模式切换、丢失松开、拖动、重复事件、睡眠与会话切换、超时和延迟回调。设置窗口的中英文状态在离屏环境检查。
- 静态分析、AddressSanitizer 和 UndefinedBehaviorSanitizer 检查通过。通用二进制包含 arm64、x86_64。没有在 Intel Mac 或外接 Magic Trackpad 上完成实机验收。
- 稳定运行时按事件处理，每次只识别一个预设。暂停、睡眠、缺少授权或没有可用的 Snipaste 时卸下手势监听。按压松开检查、命令超时和有限的重试只在需要时安排。实现见 [SnipTouch.m](../Sources/SnipTouch/SnipTouch.m) 和 [GestureGate.h](../Sources/SnipTouch/GestureGate.h)。

## 实机记录

1.4.1 在已授权的 Mac 上实测了双指按压一次。60 秒内发起 9 次 Snipaste 调用，计数器未报告命令错误或事件监听超时。该数字统计调用，不统计保存的图片。另行配置的 launchd 登录任务在进程收到终止信号后自动恢复，权限和手势监听正常。未进行整机重启测试，标准安装包不附带此任务。

CPU 按单核计，内存为采样结束时进程的物理占用。功率根据 macOS 进程能量计数之差除以采样时长计算，不含 Snipaste 进程或整机其他负载。数据不能换算成电池续航，也不能代表长期占用。1.4.2 的连续三段交互测试在打开过设置窗口的同一进程进行。不同版本的静置样本时间和系统负载不同，差值不足以确定改动对功耗的影响。

| 版本及场景 | 时长 | CPU | 内存 | 空闲唤醒 | 磁盘写入 | 进程估计功率 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1.4.3 双指按压，启动 6 次截图命令 | 45.19 秒 | 0.79% | 13.84 MiB | 2 | 8 KiB | 3.19 mW |
| 1.4.3 单独静置，手势计数未变 | 60 秒 | 0.002% | 12.6 MiB | 0 | 0 B | 0.018 mW |
| 1.4.3 后台程序启动和退出 | 60 秒 | 0.0066% | 12.6 MiB | 1 | 0 B | 0.047 mW |
| 1.4.2 后台程序启动和退出 | 60 秒 | 0.0112% | 23.1 MiB | 0 | 0 B | 0.046 mW |
| 1.4.2 复测，手势计数未变 | 120 秒 | 0.020% | 23.1 MiB | 0 | 0 B | 0.075 mW |
| 1.4.2 稳定后静置，手势计数未变 | 30 秒 | 0.105% | 13.8 MiB | 2 | 0 B | 1.15 mW |
| 1.4.2 自动恢复后首段，手势计数未变 | 30 秒 | 0.154% | 13.5 MiB | 28 | 0 B | 0.95 mW |
| 1.4.2 恢复后第二段，调用 2 次 | 30 秒 | 0.370% | 13.8 MiB | 2 | 0 B | 2.73 mW |
| 1.4.2 恢复后第三段，调用 3 次 | 30 秒 | 0.277% | 13.8 MiB | 1 | 0 B | 1.96 mW |
| 1.4.2 交互使用，调用 7 次 | 30 秒 | 0.719% | 29.4 MiB | 0 | 20 KiB | 5.92 mW |
| 1.4.2 交互使用，调用 2 次 | 30 秒 | 0.339% | 29.4 MiB | 0 | 0 B | 2.77 mW |
| 1.4.2 交互使用，调用 3 次 | 30 秒 | 0.312% | 29.3 MiB | 0 | 0 B | 2.50 mW |
| 1.4.1 手势计数未变 | 30 秒 | 0.054% | 22.5 MiB | 1 | 0 B | 0.34 mW |
| 1.4.1 交互使用，调用 9 次 | 60 秒 | 0.315% | 13.3 MiB | 0 | 16 KiB | 3.21 mW |
| 1.3 启动后首段 | 45 秒 | 0.993% | 22.5 MiB | 116 | 0 B | 6.66 mW |
| 1.3 随后三段，未识别到手势 | 3 × 20 秒 | 0.066% | 22.5 MiB | 合计 1 | 0 B | 0.68 mW |
| 1.3 独立复测，手势计数未变 | 60 秒 | 0.078% | 24.9 MiB | 2 | 0 B | 0.40 mW |
| 1.2 混合手势，触发两次 | 35 秒 | 0.752% | 14.0 MiB | — | — | — |

## English

### Two-finger click test in 1.4.3

One tester used the default single two-finger click and reported seeing the Snipaste selection overlay every time (**100% reported success** in this session). There was no independent count of physical clicks. Missed gestures do not appear in the counters, so the table cannot establish the recognition rate across all attempts.

| SnipTouch counter | Before sample | After sample | Change |
| --- | ---: | ---: | ---: |
| Recognized clicks with a normal release | 8 | 14 | **6** |
| Successful launches of the Snipaste capture command | 8 | 14 | **6** |
| Of those clicks, confirmed after the second contact returned | 6 | 11 | 5 |
| Command errors / event tap timeouts | 0 / 0 | 0 / 0 | 0 / 0 |

For 5 of the 6 recognized clicks, the trackpad briefly reported only one contact at press time. SnipTouch confirmed the click once the trackpad reported both contacts again. The launch counter records each successful start of the `snip` command. The tester checked for the overlay visually. The test did not count saved images.

**Resource use during the test** — The 45.19-second sample included clicks and pauses. SnipTouch averaged **0.79% of one CPU core** and **3.19 mW** of estimated process power. The highest averages over roughly one-second intervals were 1.64% and 9.06 mW, respectively. Physical memory footprint ranged from 13.77 to 13.88 MiB. The test queried the status counters twice during sampling. Power estimates cover SnipTouch alone, excluding Snipaste and other system loads. They cannot predict energy per screenshot or battery life.

### Background monitoring in 1.4.3

While Snipaste runs, the [process monitor](../Sources/SnipTouch/TargetMonitor.m) waits for the exit watcher to finish registering before dropping its subscription to application list changes. When Snipaste quits, the monitor resumes looking for the next launch. Pausing or sleeping stops both subscriptions. Gesture thresholds, contact recovery, scrolling and drag handling remain identical to 1.4.2.

- **Side-by-side test.** Both versions of the process monitor ran on one Mac with the same Snipaste instance. After three seconds of warm-up, 30 windowless test processes started and exited in three batches. Over 36 seconds the previous version received 60 application list changes and the new version received zero. Their test processes accumulated 8.63 and 0.10 milliseconds of CPU time respectively. This isolated test excludes trackpad and menu bar work and cannot establish a percentage reduction in overall energy consumption.
- **Installed app.** On the same Mac on AC power, each build ran for 60 seconds. Ten windowless test processes started and exited during the third 15-second interval. No workload was added in the other intervals. Gesture counters stayed unchanged. CPU times were 6.73 ms for 1.4.2 and 3.93 ms for 1.4.3, with estimated task power of 0.046 and 0.047 mW. Each build ran once and the two processes had different uptimes. Less CPU work was observed, with no clear change in power consumption.
- **Sampling variability.** An unchanged 1.4.2 build measured 1.15 mW over 30 seconds and 0.075 mW in a separate 120-second interval. The longer interval included a background application launch experiment. Gesture counters remained unchanged in both intervals. One sample per version cannot establish a power regression.
- **Verification.** New [monitor tests](../Tests/TargetMonitorTests.m) exercise notification bursts, repeated stops, exit during registration, relaunch and rediscovery. All 130 click checks, 12 presets, 10 million simulated steps, static analysis and sanitizer checks passed.

### Default two-finger click in 1.4.2

During a quick press, the system sometimes reports two touches, briefly shows one and then reports both again. The default preset can hold a click when the pair was stable within 55 ms, one contact ended within 35 ms and the remaining finger kept its identity and position. Both contacts must return on the same device before release. Clicks and gestures share one event tap. This change adds no periodic timer.

- All 130 [press checks](../Tests/PressTests.m) passed, including temporary contact loss, ordinary single clicks, scrolling, pinching, drag handoff, repeated presses and missing releases. A drag of two screen points returns the original press to the window. Smaller movements may look like clicks. Static analysis, AddressSanitizer, UndefinedBehaviorSanitizer and a 10-million-step stress test passed.
- The [synthetic benchmark](../Tools/GestureBench.c) alternated builds using identical drivers and flags. Each version ran three groups of seven trials with 28.2 million events per trial. Group medians were 2.98, 2.91 and 2.88 ns/event for 1.4.1 and 2.50, 2.51 and 2.46 for 1.4.2. These timings cover the C decision logic and replay loop only. They exclude AppKit parsing, temporary contact recovery, the window server, Snipaste and battery usage.
- After process termination, a separately configured login agent relaunched the app with permission, the default gesture and monitoring intact. A full reboot was not tested. Limited hardware testing cannot guarantee recognition on every press. The disk image does not install that agent.

### What the 1.4.1 test measures

On an Apple M4 with macOS 27.2 and Clang `-O2`, five runs of the default click logic each processed 10 million simulated steps plus 1,000 malformed-contact and missing-release probes. Elapsed times were 0.11, 0.11, 0.10, 0.10 and 0.10 seconds. **Median time was 0.10 seconds with zero assertion failures.** Each run used the same seed to compare timings. This measures the test program only. It excludes the trackpad, window server and Snipaste, so it cannot predict capture latency.

- Tests cover 12 presets, 20,000 mode changes, missing releases, drags, duplicate events, sleep and session changes, timeouts and late callbacks. English and Chinese setup states were tested offscreen.
- Static analysis, AddressSanitizer and UndefinedBehaviorSanitizer checks passed. The app contains arm64 and x86_64 slices. Intel hardware and an external Magic Trackpad have yet to be verified in person.
- One gesture is active at a time. The app responds to events and removes its gesture hooks while paused, asleep, missing permission or waiting for a usable copy of Snipaste. Release checks, timeouts and bounded retries run on demand. See [SnipTouch.m](../Sources/SnipTouch/SnipTouch.m) and [GestureGate.h](../Sources/SnipTouch/GestureGate.h).

### Measurements on real hardware

The 1.4.1 two-finger click test on an authorized Mac launched the Snipaste command nine times in 60 seconds. Counters showed no command errors or event tap timeouts. The count tracks launches, not saved images. A separate launchd job successfully recovered the app after a termination signal with permission and gesture monitoring active. A full Mac restart was not tested. The standard download does not include that job.

CPU is expressed as a percentage of one core. Footprint is the process’s physical memory at the end of the sample. Estimated power uses the change in the macOS task energy counter divided by elapsed time. It excludes Snipaste and other system loads. These short historical samples cannot predict battery life or sustained usage. The three consecutive interactive 1.4.2 samples used one process after opening the setup window. Settled samples were taken at different times with different system loads, so the difference cannot be attributed to this code change.

| Version and workload | Duration | CPU | Footprint | Idle wakeups | Writes | Estimated task power |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1.4.3 two-finger clicks, six command launches | 45.19 s | 0.79% | 13.84 MiB | 2 | 8 KiB | 3.19 mW |
| 1.4.3 separate idle test, unchanged counts | 60 s | 0.002% | 12.6 MiB | 0 | 0 B | 0.018 mW |
| 1.4.3 background app launches and exits | 60 s | 0.0066% | 12.6 MiB | 1 | 0 B | 0.047 mW |
| 1.4.2 background app launches and exits | 60 s | 0.0112% | 23.1 MiB | 0 | 0 B | 0.046 mW |
| 1.4.2 repeat, unchanged counts | 120 s | 0.020% | 23.1 MiB | 0 | 0 B | 0.075 mW |
| 1.4.2 settled, unchanged counts | 30 s | 0.105% | 13.8 MiB | 2 | 0 B | 1.15 mW |
| 1.4.2 first interval after relaunch, unchanged counts | 30 s | 0.154% | 13.5 MiB | 28 | 0 B | 0.95 mW |
| 1.4.2 second interval after relaunch, two launches | 30 s | 0.370% | 13.8 MiB | 2 | 0 B | 2.73 mW |
| 1.4.2 third interval after relaunch, three launches | 30 s | 0.277% | 13.8 MiB | 1 | 0 B | 1.96 mW |
| 1.4.2 interactive, seven launches | 30 s | 0.719% | 29.4 MiB | 0 | 20 KiB | 5.92 mW |
| 1.4.2 interactive, two launches | 30 s | 0.339% | 29.4 MiB | 0 | 0 B | 2.77 mW |
| 1.4.2 interactive, three launches | 30 s | 0.312% | 29.3 MiB | 0 | 0 B | 2.50 mW |
| 1.4.1 unchanged counts | 30 s | 0.054% | 22.5 MiB | 1 | 0 B | 0.34 mW |
| 1.4.1 interactive use, nine launches | 60 s | 0.315% | 13.3 MiB | 0 | 16 KiB | 3.21 mW |
| 1.3 initial interval | 45 s | 0.993% | 22.5 MiB | 116 | 0 B | 6.66 mW |
| 1.3 next three intervals, no recognized gestures | 3 × 20 s | 0.066% | 22.5 MiB | 1 total | 0 B | 0.68 mW |
| 1.3 repeat sample, gesture counts unchanged | 60 s | 0.078% | 24.9 MiB | 2 | 0 B | 0.40 mW |
| 1.2 mixed gestures, two triggers | 35 s | 0.752% | 14.0 MiB | — | — | — |

## 复测 · Reproduce

在 Mac 上从项目根目录运行。最后三条命令要求已安装且正在运行一个 SnipTouch 实例。建议分别测量空闲和手势操作，期间保持同一版本和电源状态。

Run in the project root on a Mac. The last three commands require one installed and running instance. Measure idle and active intervals separately with the same build and power conditions.

```sh
./build.sh
./audit.sh
./build/GestureBench
for i in 1 2 3 4 5; do /usr/bin/time -p build/StressTests; done
./Tools/status.sh
./build/impact "$(pgrep -x -u "$(id -u)" SnipTouch)" 60
./Tools/status.sh
```

[测量代码 · Measurement source](../Tools/Impact.c) · [压力测试 · Stress test](../Tests/StressTests.c) · [Apple Energy Efficiency Guide](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/Timers.html)
