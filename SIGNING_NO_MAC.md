# Windows + 免费 Apple ID：签名与安装说明

## 构建和签名是两件事
- GitHub Actions 的 macOS runner 可负责编译并生成未签名 IPA。
- 未签名 IPA 不能直接安装到 iPhone。
- 免费 Apple ID（Personal Team）主要用于个人设备开发测试；签名通常约 7 天需要刷新，且有 App ID、设备和同时安装数量限制。

## 可尝试的 Windows 侧载流程
1. 在公开 GitHub 仓库运行 Actions，下载 `PulsarIOS-unsigned-ipa` artifact。
2. 从 Sideloadly 官方网站 `https://sideloadly.io/` 下载 Windows 版本。
3. 在自己的电脑上选择 IPA，并按 Sideloadly 的官方说明使用自己的 Apple ID 完成签名和安装。
4. 免费签名到期后通常需要重新侧载/刷新。iOS 可能要求在“设置 > 隐私与安全性”启用开发者模式。

Sideloadly 是第三方工具，不是 Apple 官方产品。请自行评估信任风险，只从其官方网站获取软件；不要把 Apple ID 密码、验证码、恢复密钥或私钥交给陌生代签网站/个人。若不愿使用第三方签名工具，选择可信任的 Mac + Xcode 是更稳妥的方案。

## 当前工程状态
本仓库已加入 iOS 18 优先的原生 SwiftUI 音乐库、导入、元数据、播放队列和锁屏控制实现；仍未通过 Xcode 编译、真机测试或签名。必须在 macOS + Xcode 环境完成构建验证。免费 Apple ID 不等于永久签名或长期分发。
