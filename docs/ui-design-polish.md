# PinCard UI/UX 打磨说明（对齐参考视频 SmallWorks）

## 参考视频的核心气质
- **底色**：奶油白（`#FBF9F6`）+ 柔和暖紫/暖橙渐变光晕，去掉重边框和灰底，替代最初偏灰紫的原型风。
- **对话页极简**：不做气泡墙。顶部是可切换的 Bot 角色栏（Canvas 绘制角色 + 副标题）；对话内容左对齐纯文本旁白，用户指令用深色（`#241E24`）右对齐胶囊；生成结果收敛为一行 `▣ Make widget`。
- **半屏 Sheet「Your widget」**：点 `▣ Make widget` 弹出底部半屏面板（把手、×、居中深紫大卡片预览、轮播圆点、底部蓝色实心 `Add widget` 按钮）。内部嵌官方 `PinToDesktopButton` 实现一键加桌。
- **Thinking 点阵粒子**：全屏奶白覆盖层 + 左上 `← Cancel` + 中央 Canvas 40×40 点阵在「圆环 → 水滴 → 柱状图」之间循环变形 + 下方 `Thinking it through`。点 Cancel 立即收起并回到对话。
- **卡片与详情页**：
  - 卡片视觉：大圆角深紫渐变（`#6B1148` → `#2A0624`）、左上标题、左下大号数字 + 竖排 `of / 50` 小字、底部细进度条。
  - 单卡详情：顶部 `< Pages read`、居中大卡、白色胶囊 `+ Add 1`、底部 `Edit / Link bot / Home Screen` 三图标动作。
  - Widgets 网格：2 列方形缩略（2×4 卡在列表里也不拉伸），用主题色板区分颜色（深紫、暖橙、午夜蓝等），底部标注 `Draft / On screen` 与尺寸。
- **Onboarding**：`Index.ets` 首次进入展示欢迎页（错落卡片墙 + Continue）→ 选 Bot 页（角色主题渐变背景 + 超大角色名 Pip/Milo + 台词胶囊 + 大角色 + `+ Add / ✓ Added` + 底部角色选择圆环 + 黑色 `Done`）。测试/联调点 Skip 可直接跳过。

## 模拟数据模式（无需 API Key）
- 对话 Tab 右上角 `Demo` 徽标切换模拟 / 在线模式，默认开启模拟。
- `MockAgentEngine` 用本地规则模拟 4 个工具调用：
  - 新建计数/趋势/简报卡（自动按关键词选模板与色板）
  - 换色走 `update_widget` 增量 Patch，不丢 `current`
  - “刚喝了一杯”走 `log_widget_progress`，不误建新卡
  - 未授权 health/location/calendar 时先出权限申请卡

## 测试情况（如实说明）
- **ArkTS 编译**：`hvigor assembleHap` 零报错通过；本地单测 `hvigor test` 4/4 通过。
- **鸿蒙模拟器**：未能跑起来。机器上 `~/.Huawei/Emulator/deployed/*` 每个实例只有 8KB 配置文件，**没有下载系统镜像**（无 `.img`）。同时模拟器启动器校验 `TMPDIR` 下由 DevEco 写入的 SN 握手文件（`SnUtil::ReadSnFromDevManager`），命令行直接拉起会在该检查处挂起。要跑真机模拟器需在 DevEco Studio 登录华为账号并下载手机镜像。
- **Previewer 命令行**：Previewer 二进制依赖 DevEco IDE 的 local socket（`_commandPipe` / `_imagePipe`）和内部虚拟文件系统前缀，未公开独立 CLI 出图模式，放弃硬逆向。
- **UI 视觉与交互实测**：构建了与 ArkTS 布局/色板对应的 `docs/ui-mockup.html`，通过 Chrome DevTools Protocol（`--headless=new --remote-debugging-port`）执行真实 DOM 点击回归测试：
  - 验证路径：Continue → 选 Milo 并 Add → Done 进对话 → 点快捷胶囊触发生成与点阵动画 → 点 `▣ Make widget` 弹 Sheet → 点蓝色 `Add widget` 标记 On screen → 切 Widgets Tab → 点卡进详情 → 点 `+ Add 1`（断言 14 → 15 通过）→ 换色（断言不新增卡片）通过。
  - 测试中发现并修复了 3 个 UI 问题：对话里直接铺大块卡片过满（改为 `▣ Make widget` 动作行 + Sheet）、2×4 卡片在 2 列网格中被拉伸（列表统一方形缩略）、种子卡全部同色单调（加入暖橙与午夜蓝渐变区分）。
  - 该文件可用浏览器直接打开交互预览：`docs/ui-mockup.html`。
