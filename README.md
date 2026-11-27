# HiveMobile · iOS

HiveMobile是HiveOS工作台的开源iOS客户端。首次打开时填写团队提供的HiveOS HTTPS地址，App会打开相应的`/m/`页面。可保存多套环境，并分别保留登录状态。

iOS版处于调试阶段，系统要求iOS 17或更新版本。Android安装包和使用说明见[HiveMobile Android仓库](https://github.com/xiiiblue/hive-android)。

## 从源码构建

使用装有Xcode和iOS模拟器运行时的Mac。在仓库根目录运行：

```sh
TMPDIR=/tmp xcodebuild -project ios/HiveMobile.xcodeproj -scheme HiveMobile \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath dist/ios-build build
```

模拟器App位于`dist/ios-build/Build/Products/Debug-iphonesimulator/HiveMobile.app`，可用`xcrun simctl install <模拟器UDID> <应用路径>`安装。iPhone真机安装需要配置Apple签名资料。

## 本地联调

在一个终端中运行`node scripts/fixture.mjs`启动本地测试服务器。测试服务器通过网页存储模拟登录，并生成下载样本。调试构建允许模拟器通过`localhost`访问测试服务器。

在全新的专用测试模拟器上运行：

```sh
TMPDIR=/tmp xcodebuild -project ios/HiveMobile.xcodeproj -scheme HiveMobile \
  -destination 'platform=iOS Simulator,id=<模拟器UDID>' \
  -parallel-testing-enabled NO test
```

测试会添加、切换及编辑环境，检查登录状态隔离，并操作系统保存面板。

## 反馈与许可

通过[GitHub Issues](https://github.com/xiiiblue/hive-ios/issues)提交iOS问题。请附上iOS版本和复现步骤，并遮盖截图中的服务器地址、账号及聊天内容。

HiveMobile源码采用[MIT许可证](LICENSE)。应用图标沿用HiveOS的蜂巢标志。
