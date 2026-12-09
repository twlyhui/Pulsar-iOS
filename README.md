# Pulsar iOS — 移植工程起始版

这是根据用户提供的 `Pulsar+-v1.14.2_build_298-Mod_yxssp.com.apk` 静态结构线索建立的 SwiftUI 原生 iOS 工程起始版。它不是 APK 的自动转换，也不是已经完成的完整复刻。

## 当前实现（本轮 iOS 18 优先更新）
- SwiftUI 原生标签导航、歌曲列表、搜索、专辑/艺术家分组
- Files 文件选择器导入音频；复制到 App 沙盒，读取标题/艺术家/专辑/时长元数据
- SwiftData 持久化歌曲记录，重启后保留音乐库
- AVAudioPlayer 本地播放、进度拖动、上一首/下一首、播放队列
- 锁屏/控制中心 Now Playing 信息、耳机/车载远程播放命令
- 后台音频会话配置与中断处理
- 迷你播放器和全屏播放页
- 删除歌曲时同步删除沙盒音频文件

## 尚未完成（不能视为完整复刻）
- 5 段均衡器尚未接入实际音频处理链
- 歌单创建/编辑、智能歌单、文件夹浏览尚未完成
- 专辑封面提取与缓存、歌词、标签编辑、Last.fm、Chromecast、无缝播放/淡入淡出尚未完成
- 未在 Xcode 16 / iOS 18 真机上完成编译和运行验证；需要 GitHub Actions 构建日志和 iPhone 实测继续修正
- 受 AVFoundation 支持范围限制，受 DRM 保护或系统无法解码的音频文件不能保证播放；从云盘导入时需先确保文件可下载到本机

## 环境
- Xcode 16 或更新版本
- iOS 18.0+（本工程当前最低部署版本）
- Swift 5.9+
- 需要 macOS 才能使用 Xcode 构建和签名

## 打开
1. 在 Mac 上安装 Xcode。
2. 新建 iOS App 项目，产品名 `PulsarIOS`，Interface 选 SwiftUI，Language 选 Swift。
3. 将 `Sources` 目录中的文件加入项目，勾选 Copy items if needed。
4. 在项目设置中将 Deployment Target 设为 iOS 18.0。
5. 在 Signing & Capabilities 中选择自己的 Team 和唯一 Bundle Identifier。
6. 连接 iPhone，选择该设备并 Run。

## 免费 Apple ID 的限制
免费 Personal Team 通常只适合个人设备开发测试，签名有效期和可用能力有限；并不等于可长期分发 IPA。最终限制以当前 Apple Developer/Xcode 页面为准。若没有 Mac，可租用可信的 macOS 云构建环境，但必须由你本人登录 Apple ID 完成签名，切勿把密码或验证码交给陌生代签服务。

## 尚未完成的原版功能
完整功能仍需逐项实现与真机验证：完整标签读写、智能歌单规则、歌词、Last.fm、Chromecast、Android 主题细节、专辑封面缓存、无缝播放/淡入淡出、播放统计、耳机/车载控制等。Chromecast 在 iOS 上需重新集成 Google Cast SDK，并受其平台支持约束。

## 重要
APK 中发现的 AndroidX Media3/ExoPlayer、FFmpeg JNI 和 Android Activity/Receiver 不能直接在 iOS 运行。本工程使用 iOS 原生 API 重写播放层。不要把 APK 内的二进制库复制到 iOS 工程。
