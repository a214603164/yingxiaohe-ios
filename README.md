# 映小盒 · iOS 原生客户端（巨魔/TrollStore 安装版）

用原生 Swift 写的局域网视频客户端，**深色竖滑范式（快手橙 #ff4906）**：底部五 Tab（播放器 / 视频库 /（中间刷新）/ 列表 / 设置），首屏即全屏竖滑播放器。连接局域网视频服务器（默认 `192.168.1.15:8080`），通过 GitHub Actions 云编译出**无签名 IPA**，用巨魔（TrollStore）永久安装，无需开发者账号、无需签名、无需 7 天重签。

## 界面与功能

| 页面 | 内容 |
| --- | --- |
| **播放器（首屏）** | 全屏竖屏上下滑动切换、点击画面暂停/播放、右侧收藏（橙色）/ 上一个 / 下一个 / 视频库、顶部进度计数、自动记录观看历史 |
| **视频库** | 搜索框、排序（默认/名称/大小/最新）、文件夹横滑筛选、下拉刷新、分页视频网格（上拉加载更多），深色双列竖版卡片 |
| **列表** | 三段切换「收藏 / 观看历史 / 文件夹」，支持清空；点文件夹跳视频库对应筛选 |
| **设置** | 服务器地址与端口、连接状态与重连、视频库统计、默认排序、数据管理、关于（深色分组卡片） |
| **中间按钮** | 一键刷新视频库（重新拉取 `/api/videos`） |

- **封面**：服务端 `/thumb/` 当前返回 404，因此采用三级降级——稳定渐变占位 → 尝试服务端封面 → 客户端 `AVAssetImageGenerator` 截取视频首帧。失败不影响界面，且带缓存与并发限制（最多 4 路）。
- **大列表**：6271 个视频不会一次性渲染，筛选/排序在后台线程完成，视图只渲染当前页（默认 60 条），上拉继续加载。
- **本地持久化**：收藏、观看历史（最多 200 条）、服务器地址端口均存 `UserDefaults`。

## 目录结构

```
yingxiaohe-ios/
├── .github/workflows/build.yml   # 云编译（macOS 编译 + 构建号递增 + 打包无签名 IPA）
├── project.yml                   # XcodeGen 工程定义
├── entitlements.plist            # 备用权限文件（主流程用不到）
└── YingXiaoHe/
    ├── Sources/
    │   ├── YingXiaoHeApp.swift   # App 入口
    │   ├── ContentView.swift     # 主容器：自定义深色底栏（5 Tab）+ 播放器首屏 + 统一播放入口
    │   ├── LibraryPage.swift     # 视频库：搜索 / 排序 / 文件夹筛选 / 分页网格
    │   ├── ListPage.swift        # 列表：收藏 / 观看历史 / 文件夹 三段
    │   ├── SettingsPage.swift    # 设置：服务器 / 视频库 / 偏好 / 数据管理 / 关于
    │   ├── LibraryStore.swift    # 数据中心：筛选/排序/分页/收藏/历史/播放器序列
    │   ├── ServerConfig.swift    # 地址配置 + 网络请求 + 数据模型
    │   ├── Theme.swift           # 视觉规范：深色 + 快手橙
    │   ├── VideoCard.swift       # 封面/卡片/网格/下拉刷新/空状态
    │   ├── ThumbnailLoader.swift # 封面异步加载与首帧截取
    │   ├── VideoFeedView.swift   # SwiftUI ↔ UIKit 桥接（播放器 Tab）
    │   ├── VideoFeedViewController.swift  # 竖屏滑动播放（常驻 Tab，复用 cell）
    │   └── VideoCell.swift       # 单个视频播放器（AVPlayer）
    └── Resources/Info.plist      # 允许 http 局域网访问 + 白色状态栏
```

## 一、编译出 IPA（GitHub Actions）

- push 到 main/master 会自动编译，或进仓库 **Actions** 标签 → **Build TrollStore IPA** → **Run workflow** 手动触发。
- 每次编译会把 `CURRENT_PROJECT_VERSION` / `CFBundleVersion` 自动设为本次 GitHub 运行号，**构建号自动递增**。
- 编译完成后在该次运行页面下拉到 **Artifacts**，下载 `YingXiaoHe-TrollStore-IPA`（zip），解压得 `YingXiaoHe-TrollStore.ipa`。

## 二、用巨魔安装

前提：iPhone 已装 TrollStore 2，系统 iOS 14.0–16.6.1 / 16.7 RC / 17.0。

1. 把 IPA 传到手机，用「文件」App 长按 → 共享 → 用 TrollStore 打开。
2. TrollStore 里点 + 选 IPA 安装，桌面出现「映小盒」。
3. 若图标在但打不开：TrollStore → Settings → **Install Persistence Helper** → 选一个系统 App 做持久化助手。

## 三、连接服务器

1. 手机与服务器电脑连**同一 WiFi**。
2. 打开 App，默认 `192.168.1.15:8080` 会自动连接；换 IP 时到「设置 → 服务器」改地址端口，点「保存并重新连接」。
3. 首屏即播放器；到「视频库」点任意视频卡片切回播放器竖滑，点画面暂停/播放，右侧可收藏或切上/下一个，底部中间按钮刷新视频库。

> 连不上时：确认服务端正在运行、手机电脑同网段、Windows 防火墙放行 8080；手机 Safari 访问 `http://192.168.1.15:8080/api/videos` 能返回 JSON 即网络通了。

## 四、常见问题

**Q：为什么封面有些是渐变色块？**
服务端 `/thumb/` 返回 404（缩略图生成失败），客户端会尝试截视频首帧；若该视频取帧也失败就显示稳定渐变占位。视频播放本身不受影响（实测 `/media/` 返回 206 可播）。

**Q：6271 个视频会不会卡/闪退？**
网格分页渲染（每页 60 条），播放页用 UICollectionView 垂直分页 + cell 复用，任意时刻只保留当前及相邻几个 AVPlayer，滑走即暂停并释放。

**Q：一定要 GitHub 编译吗？本地 Mac 行不行？**
行。`brew install xcodegen && xcodegen generate`，Xcode 里取消自动签名，Archive 导出无签名包即可。云编译最省事。

**Q：能改 App 名字 / 图标 / Bundle ID 吗？**
- 名字：`project.yml` 里 `CFBundleDisplayName`。
- Bundle ID：`project.yml` 里 `CFBundleIdentifier`。
- 图标：把 PNG 放进 `Assets.xcassets/AppIcon.appiconset/` 并在 project.yml 的 target 里加 `icon:` 配置。

**Q：想改用 https 公网服务器？**
`ServerConfig.baseURL` 固定拼 `http://`，如需 https 改这里即可。

## 五、技术说明

- **语言/框架**：Swift 5 + SwiftUI（界面）+ UIKit（UICollectionView 播放器）+ AVFoundation（AVPlayer / 首帧截取）。
- **最低系统**：iOS 14.0（覆盖巨魔全部支持区间）；未使用 `AsyncImage` / `.searchable` / `.refreshable` / `NavigationStack` 等 iOS 15+ API，下拉刷新与图片加载均为自研兼容实现。
- **网络**：URLSession 请求 `/api/videos`，解析 JSON；Info.plist 已开 `NSAllowsArbitraryLoads` + `NSAllowsLocalNetworking` 允许 http 局域网访问。
- **播放控制**：`willDisplay` 播放当前、`didEndDisplaying` 暂停、滑动结束只让当前 cell 播放；AVPlayerItem 播完自动 seek 到 0 循环。
- **编译**：XcodeGen 生成工程 → xcodebuild 无签名编译 → 打包成标准 IPA 结构（`Payload/YingXiaoHe.app`），移除 `_CodeSignature` 与 `embedded.mobileprovision`。
