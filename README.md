# Ripple · 涟漪

点开一颗球，与它上下左右相连的同色球就会依次亮起。只斜向接触的球不会一起打开，已揭开的球留在原位。当前版本只实现棋盘和揭开操作，没有步数、得分或胜负判定。

## 运行

| 平台 | 构建命令 | 打开方式 |
| --- | --- | --- |
| Web | `make web` | 用浏览器打开 `target/Ripple.html`，也可以将这个文件单独复制到其他设备离线运行 |
| macOS | `make macos` | 双击 `target/Ripple.app` 或执行 `open target/Ripple.app` |

在项目根目录执行构建命令。需要 Rust 1.82 或更新版本和 Make。Web 构建还需要 rustup 和 Node.js 18+，首次缺少 `wasm32-unknown-unknown` 目标时会自动安装。macOS 构建使用 Xcode 的 Swift 编译器和系统 SDK，应用为本机架构，使用本地临时签名。

两个客户端以同一张 8×8 棋盘开局，种子为 4。点击左上角可以看到 8 颗粉色球分 5 波揭开。点「换一盘」或切换尺寸可随机生成新棋盘。网页版也支持用 Tab 进入棋盘、方向键移动、空格或回车揭开。

## 引擎和界面

- [Rust 引擎](engine/src/lib.rs) 负责生成棋盘、保存已揭开状态和执行四向广度优先搜索。每次操作一次性完成，事件中包含格子下标、颜色和到点击位置的最短同色路径长度。重复点击和越界点击返回空事件列表。
- [公共接口](engine/include/ripple.h) 同时导出到 Wasm 和动态库。坐标从 0 开始，按行排列，`index = row * size + column`。每次调用 `ripple_reveal` 都会覆盖上次的事件缓冲区，界面会在播放动画之前复制结果。未打开的格子通过 `ripple_cell` 读取时返回 0。
- [Web](apps/web/app.js) 使用 JavaScript 和 Canvas 2D 绘制。[macOS](apps/macos/RippleApp.swift) 使用 SwiftUI，通过 C 接口链接随应用打包的 `libripple.dylib`。两个界面共用 [图形资源](assets/)，各自负责输入、音效和每波间隔 85 毫秒的动画。

## 测试

- `cargo test` 验证 Rust 的连通区域、绕行、边界、重复点击和导出接口。
- `make test` 编译 Web 版，运行 Rust 和 Wasm 适配层测试。
- `make test-macos` 在 6×6、8×8、10×10 各 100 张棋盘上依次点击每个格子，逐次对照 JavaScript 与 Swift 收到的格子、颜色和波次。
- `make test-e2e` 构建 Web 版并运行 [Playwright 端到端测试](tests/e2e/board.spec.mjs)。浏览器离线打开 `target/Ripple.html`，逐波检查 Canvas 上的变化，并验证鼠标、键盘、模拟触屏、换盘和尺寸切换。失败时截图和追踪文件保存在 `target/e2e/`。
- `make test-e2e-macos` 构建并单独启动 `target/Ripple.app`，运行 [macOS 原生端到端测试](tests/macos/RippleE2E.swift)。测试通过辅助功能接口操作 SwiftUI 控件，对照每颗球的标签和窗口画面检查颜色，覆盖四向传播、重复与连续点击、帮助弹窗、音效开关、换盘和三种尺寸。
- `make test-e2e-all` 运行 Web 和 macOS 两套端到端测试。

Web E2E 测试首次运行会在 `tests/e2e/` 安装依赖。默认优先使用 macOS 上的 Google Chrome。没有安装 Chrome 时，先执行 `(cd tests/e2e && npm ci && npx playwright install chromium)`，再运行 `make test-e2e`。

原生 E2E 测试需要 macOS 14 或更高版本、已登录的图形桌面，以及运行终端的辅助功能和屏幕录制权限。测试只截取本次启动的 Ripple 窗口，失败时将截图保存到 `target/RippleE2E-failure.png`。测试完成后关闭该实例。
