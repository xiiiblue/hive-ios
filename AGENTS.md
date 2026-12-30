# HiveMobile iOS 协作与维护入口

Director 负责方向与正式发版确认。对用户的说明、文档和提交摘要使用普通中文，先讲结果与原因。

## 1. 仓库定位与边界

- 本仓维护 **HiveMobile iOS** 客户端（iOS 17+，多环境管理、WKWebView 独立数据区隔离、主屏幕长按切环境与轻触觉反馈桥）。
- 本仓只负责 iOS 原生壳与端侧能力，不修改 HiveOS 服务端逻辑；涉及移动网页或原生桥契约变更时，同步核对 `hive-os` 与 `hive-android`。

## 2. 先读入口与环境要求

- 先读本文件、[README.md](README.md) 与 `.github/workflows/build.yml`，动手前检查分支、工作树与差异。
- 运行环境：macOS + Xcode 及 iOS Simulator 运行时；运行前设置 `export TMPDIR=/tmp`。

## 3. 构建与验证命令

```sh
export TMPDIR=/tmp
xcodebuild -project ios/HiveMobile.xcodeproj -scheme HiveMobile \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath dist/ios-build build
git diff --check
```

如需运行 UI / 集成测试，按 [README.md](README.md#本地联调) 启动 `node scripts/fixture.mjs` 并在专用测试模拟器执行 `xcodebuild test`。

## 4. 版本、分发与脱敏红线

- 本仓为公开仓库，严禁提交 Apple 签名证书、描述文件、私钥、公司内网真实 IP 或真实业务地址；示例地址统一用 `https://hive.example.com/` 或 `http://192.0.2.10/`。
- 当前处于内部调试阶段，暂通过 CI 模拟器包与本机签名真机安装；后续达到 TestFlight 或正式分发条件时，统一采用语义化标签 **`vX.Y.Z`**，须经 Director 明确确认后创建，并同步更新 `hive-os-site` 下载页。

## 5. 品牌图标来源

- `ios/HiveMobile/Assets.xcassets/AppIcon.appiconset` 须由 `hive-os/packages/employee-shared/src/assets/` 唯一品牌母版导出，不在本仓另绘标志。
