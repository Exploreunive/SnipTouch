# 性能与测试 · Performance

[简体中文](README.md) · [English measurements](#english) · [English guide](README.en.md)

## 1.4.1 测了什么

在 Apple M4、macOS 27.2 上用 Clang 的 `-O2` 构建。对默认按压模式的手势判断逻辑连续运行五轮，每轮生成 1,000 万步模拟事件，另做 1,000 轮异常接触与丢失松开事件测试。五轮耗时依次为 0.11、0.11、0.10、0.10、0.10 秒，**中位数 0.10 秒，断言失败 0 次**。每轮使用同一种子，重复测量用于观察耗时。该测试不经过真实触控板、窗口系统或 Snipaste，无法表示实际截图延迟。

- 测试覆盖 12 种预设、2 万次模式切换、丢失松开、拖动、重复事件、睡眠与会话切换、超时和延迟回调。设置窗口的中英文状态在离屏环境检查。
- 静态分析、AddressSanitizer 和 UndefinedBehaviorSanitizer 检查通过。通用二进制包含 arm64、x86_64。没有在 Intel Mac 或外接 Magic Trackpad 上完成实机验收。
- 稳定运行时按事件处理，每次只识别一个预设。暂停、睡眠、缺少授权或没有可用的 Snipaste 时卸下手势监听。按压松开检查、命令超时和有限的重试只在需要时安排。实现见 [SnipTouch.m](SnipTouch.m) 和 [GestureGate.h](GestureGate.h)。

## 实机记录

1.4.1 在已授权的 Mac 上实测了双指按压一次。60 秒内发起 9 次 Snipaste 调用，计数器未报告命令错误或事件监听超时。该数字统计调用，不统计保存的图片。另行配置的 launchd 登录任务在进程收到终止信号后自动恢复，权限和手势监听正常。未进行整机重启测试，标准安装包不附带此任务。

CPU 按单核计，内存为采样结束时进程的物理占用。功率根据 macOS 进程能量计数之差除以采样时长计算，不含 Snipaste 进程或整机其他负载。数据不能换算成电池续航，也不能代表 1.4.1 长期占用。

| 版本及场景 | 时长 | CPU | 内存 | 空闲唤醒 | 磁盘写入 | 进程估计功率 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1.4.1 交互使用，调用 9 次 | 60 秒 | 0.315% | 13.3 MiB | 0 | 16 KiB | 3.21 mW |
| 1.3 启动后首段 | 45 秒 | 0.993% | 22.5 MiB | 116 | 0 B | 6.66 mW |
| 1.3 随后三段，未识别到手势 | 3 × 20 秒 | 0.066% | 22.5 MiB | 合计 1 | 0 B | 0.68 mW |
| 1.3 独立复测，手势计数未变 | 60 秒 | 0.078% | 24.9 MiB | 2 | 0 B | 0.40 mW |
| 1.2 混合手势，触发两次 | 35 秒 | 0.752% | 14.0 MiB | — | — | — |

## English

### What the 1.4.1 test measures

On an Apple M4 with macOS 27.2 and Clang `-O2`, five runs of the default click logic each processed 10 million simulated steps plus 1,000 malformed-contact and missing-release probes. Elapsed times were 0.11, 0.11, 0.10, 0.10 and 0.10 seconds. **Median time was 0.10 seconds with zero assertion failures.** Each run used the same seed to compare timings. This measures the test program only. It excludes the trackpad, window server and Snipaste, so it cannot predict capture latency.

- Tests cover 12 presets, 20,000 mode changes, missing releases, drags, duplicate events, sleep and session changes, timeouts and late callbacks. English and Chinese setup states were tested offscreen.
- Static analysis, AddressSanitizer and UndefinedBehaviorSanitizer checks passed. The app contains arm64 and x86_64 slices. Intel hardware and an external Magic Trackpad have yet to be verified in person.
- One gesture is active at a time. The app responds to events and removes its gesture hooks while paused, asleep, missing permission or waiting for a usable copy of Snipaste. Release checks, timeouts and bounded retries run on demand. See [SnipTouch.m](SnipTouch.m) and [GestureGate.h](GestureGate.h).

### Measurements on real hardware

The 1.4.1 two-finger click test on an authorized Mac launched the Snipaste command nine times in 60 seconds. Counters showed no command errors or event tap timeouts. The count tracks launches, not saved images. A separate launchd job successfully recovered the app after a termination signal with permission and gesture monitoring active. A full Mac restart was not tested. The standard download does not include that job.

CPU is expressed as a percentage of one core. Footprint is the process’s physical memory at the end of the sample. Estimated power uses the change in the macOS task energy counter divided by elapsed time. It excludes Snipaste and other system loads. These short historical samples cannot predict battery life or sustained 1.4.1 usage.

| Version and workload | Duration | CPU | Footprint | Idle wakeups | Writes | Estimated task power |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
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
for i in 1 2 3 4 5; do /usr/bin/time -p build/StressTests; done
./status.sh
./build/impact "$(pgrep -x -u "$(id -u)" SnipTouch)" 60
./status.sh
```

[测量代码 · Measurement source](Impact.c) · [压力测试 · Stress test](StressTests.c) · [Apple Energy Efficiency Guide](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/Timers.html)
