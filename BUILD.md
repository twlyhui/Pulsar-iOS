# 构建提示

## 生成 Xcode 工程
需要 macOS、Xcode Command Line Tools 和 XcodeGen：

```bash
brew install xcodegen
cd PulsarIOS
xcodegen generate
open PulsarIOS.xcodeproj
```

在 Xcode：
- 选择 PulsarIOS target > Signing & Capabilities
- 打开 Automatically manage signing
- 选择自己的 Personal Team
- 把 `com.example.PulsarIOS` 改成唯一 Bundle ID
- 选择已注册的 iPhone 作为运行设备
- Product > Run

## 导出 IPA
免费 Personal Team 主要用于连接设备的开发安装。不要假设它支持可长期分享的通用 IPA。若需要长期分发或 TestFlight，加入 Apple Developer Program 后按 Xcode Organizer 的分发流程导出/上传。
