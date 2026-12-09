# 免费云构建：GitHub Actions

本工程含 `.github/workflows/ios-build.yml`。部署目标为 iOS 18.0；上传到公开 GitHub 仓库后，可在标准 macOS runner 上构建未签名 IPA。GitHub 官方说明，公开仓库使用标准托管 runner 免费；私有仓库按套餐额度及费率计算：https://docs.github.com/en/actions/reference/runners/github-hosted-runners

## Windows 操作
1. 登录 GitHub，新建 Public 仓库。
2. 解压 ZIP，将工程内所有文件（包括隐藏的 `.github` 文件夹）上传到仓库根目录。
3. 打开 Actions，启用工作流。
4. 运行 `iOS unsigned build`，点击 Run workflow。
5. 完成后在 Artifacts 下载 `PulsarIOS-unsigned-ipa`。

## 关键限制
此工作流只能生成未签名 IPA，不能直接安装到 iPhone。Apple 免费 Personal Team 的签名资产由 Xcode 管理；个人团队的 App ID、设备及描述文件需要定期重新配置，相关有效期为 7 天：https://developer.apple.com/help/account/basics/about-your-developer-account/

因此，最终安装仍需要一次可信任的 Mac/Xcode 交互式签名（借用 Mac 最稳妥）。不要把 Apple ID 密码、验证码、私钥或证书上传到公开仓库或交给第三方。
