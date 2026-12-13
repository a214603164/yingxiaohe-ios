# 映小盒 · iOS 原生客户端（巨魔/TrollStore 安装版）

用原生 Swift 写的 iOS 短视频客户端，连接你局域网里的视频服务器（192.168.1.15:8080），竖屏上下滑动全屏播放。通过 GitHub Actions 云编译出**无签名 IPA**，用巨魔（TrollStore）永久安装，无需开发者账号、无需签名、无需 7 天重签。

## 目录结构

```
yingxiaohe-ios/
├── .github/workflows/build.yml   # 云编译配置（macOS 编译 + 打包 IPA）
├── project.yml                   # XcodeGen 工程定义
├── entitlements.plist            # 备用权限文件（主流程用不到）
└── YingXiaoHe/
    ├── Sources/                  # 全部 Swift 源码
    │   ├── YingXiaoHeApp.swift   # App 入口
    │   ├── ContentView.swift     # 连接页（输入地址 + 连接）
    │   ├── ServerConfig.swift    # 地址配置 + 网络请求 + 数据模型
    │   ├── VideoFeedView.swift   # SwiftUI ↔ UIKit 桥接
    │   ├── VideoFeedViewController.swift  # 竖屏滑动播放（复用 cell）
    │   └── VideoCell.swift       # 单个视频播放器（AVPlayer）
    └── Resources/Info.plist      # 允许 http 局域网访问
```

## 一、编译出 IPA（GitHub Actions）

### 1. 上传工程到 GitHub

1. 在 GitHub 新建一个公开或私有仓库（比如 `yingxiaohe-ios`）。
2. 把本目录所有文件上传到仓库根目录（含 `.github` 隐藏目录——用 `git add -A` 或在网页端上传时注意包含隐藏文件夹）。

命令行方式（在本目录执行）：
```bash
git init
git add -A
git commit -m "init"
git remote add origin https://github.com/你的用户名/yingxiaohe-ios.git
git branch -M main
git push -u origin main
```

### 2. 触发编译

- 方式 A：push 到 main/master 会自动编译（workflow 已配置 `push` 触发）。
- 方式 B：进仓库 **Actions** 标签 → 左边选 **Build TrollStore IPA** → 右边 **Run workflow** → 手动触发。

### 3. 下载 IPA

编译完成后（约几分钟），在 Actions 该次运行页面往下拉到 **Artifacts**，下载 `YingXiaoHe-TrollStore-IPA`（是个 zip，解压得到 `YingXiaoHe-TrollStore.ipa`）。

> 如果 Artifacts 打不开，用手机浏览器访问该 run 页面下载也行；或本地装 `gh` 后用 `gh run download`。

## 二、用巨魔安装

前提：你的 iPhone 已安装 TrollStore 2，且系统版本在支持范围内（**iOS 14.0–16.6.1 / 16.7 RC / 17.0**；16.7.x 正式版和 17.0.1+ 不支持）。

1. 把 `YingXiaoHe-TrollStore.ipa` 传到手机（Airdrop / 网盘 / 邮件 / 本地服务器都行）。
2. 打开「文件」App，找到该 IPA → 长按 → 共享 → 用 TrollStore 打开（或点「打开方式」选 TrollStore）。
3. TrollStore 里点右下角 **+**，选择 IPA → 自动安装，图标出现在桌面。
4. 若图标在但打不开：TrollStore → Settings → **Install Persistence Helper** → 选一个系统 App 做持久化助手；或重装一次。

## 三、连接服务器

1. 手机与服务器电脑连**同一个 WiFi**。
2. 打开「映小盒」，地址填 `192.168.1.15`，端口 `8080`（已预填默认值），点「连接服务器」。
3. 连接成功后自动进入竖屏播放页；上下滑动切换视频，点视频区域暂停/播放。
4. 服务器换 IP 时，在连接页改地址即可（自动保存到本地）。

> 若连接失败：确认服务器 exe 正在运行；确认手机和电脑在同一网段；Windows 防火墙放行 8080 端口；在手机 Safari 访问 `http://192.168.1.15:8080/api/videos` 能返回 JSON 就说明网络通了。

## 四、常见问题

**Q：一定要 GitHub 编译吗？本地 Mac 行不行？**
行。把工程拖进 Xcode，用 XcodeGen 生成工程（`brew install xcodegen && xcodegen generate`），Framework 里选 "Signing" → 取消自动签名，Archive 后导出为无签名包即可。但云编译最省事。

**Q：为什么是无签名包？巨魔能装吗？**
巨魔的核心能力就是绕过代码签名，安装的正是无签名 IPA（包内不含 `_CodeSignature`）。workflow 里已用 `CODE_SIGNING_ALLOWED=NO` 编译并移除了签名目录，正是巨魔需要的格式。

**Q：6271 个视频会不会卡/闪退？**
播放页用 UICollectionView 垂直分页 + cell 复用，任意时刻只保留当前及相邻几个 AVPlayer，滑走就暂停并释放，几千个视频也不会一次性加载，内存可控。

**Q：能改 App 名字 / 图标 / Bundle ID 吗？**
- 名字：改 `project.yml` 里 `CFBundleDisplayName`（两处：settings 和 info.properties）。
- Bundle ID：改 `project.yml` 里 `CFBundleIdentifier`。
- 图标：目前用系统占位（SwiftUI 默认）。要自定义图标，把 PNG 放进 `YingXiaoHe/Resources/Assets.xcassets/AppIcon.appiconset/` 并在 project.yml 的 target 里加 `icon: ...` 配置（见 XcodeGen 文档）。

**Q：想改用 https 公网服务器？**
连接页已兼容填 `域名` 或 `域名:端口`，但代码里 baseURL 固定拼 `http://`。如需 https，把 `ServerConfig.baseURL` 里的 `"http://"` 改成支持协议输入即可。

## 五、技术说明

- **语言/框架**：Swift 5 + SwiftUI（界面）+ UIKit（UICollectionView 播放器）+ AVFoundation（AVPlayer 播放）。
- **最低系统**：iOS 14.0（覆盖巨魔全部支持区间）。
- **网络**：URLSession 请求 `/api/videos`，解析 JSON；Info.plist 已开 `NSAllowsArbitraryLoads` + `NSAllowsLocalNetworking` 以允许 http 局域网访问。
- **播放控制**：`willDisplay` 播放、`didEndDisplaying` 暂停、`scrollViewDidEndDecelerating` 只让当前 cell 播放；AVPlayerItem 播完自动 seek 到 0 循环。
- **编译**：XcodeGen 生成工程 → xcodebuild 无签名编译 → 打包成标准 IPA 结构（Payload/xxx.app）。
