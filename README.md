# HiveMobile · iOS

HiveMobile是HiveOS工作台的开源iOS客户端。首次打开时填写团队提供的HiveOS HTTPS地址，App会打开相应的`/m/`页面。可保存多套环境，并分别保留登录状态。

iOS版处于调试阶段，系统要求iOS 17或更新版本。Android安装包和使用说明见[HiveMobile Android仓库](https://github.com/xiiiblue/hive-android)。

## 连接和切换环境

1. 首次打开时点击「添加环境」，填写名称和团队提供的HTTPS地址，再登录HiveOS。地址可以带部署路径，例如 `https://hive.example.com/workspace/`。
2. 需要换环境时，回到iPhone主屏幕，长按HiveMobile图标，点「切换环境」。面板会标出当前环境，直接点想打开的服务器即可。
3. 在切换面板底部点「管理服务器」，可添加环境，也可以从卡片的「⋯」入口编辑或移除环境。改名保留登录，换地址会使用新的网页数据区。
4. 连接失败时，可直接「重试」或「更换服务器」。

## GitHub模拟器测试包

在[Build iOS构建记录](https://github.com/xiiiblue/hive-ios/actions/workflows/build.yml)中打开有构建产物的成功记录，下载`HiveMobile-iOS-Simulator`。解压内层的`HiveMobile-iOS-Simulator.zip`后，可用`xcrun simctl install booted HiveMobile.app`把App安装到已启动的iOS模拟器。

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

测试通过主屏幕长按菜单切换环境，检查添加、编辑、移除、连接失败恢复和登录状态隔离，并操作系统保存面板。

## 反馈与许可

通过[GitHub Issues](https://github.com/xiiiblue/hive-ios/issues)提交iOS问题。请附上iOS版本和复现步骤，并遮盖截图中的服务器地址、账号及聊天内容。

HiveMobile源码采用[MIT许可证](LICENSE)。应用图标沿用HiveOS的蜂巢标志。

## TestFlight内部测试

仅限内部测试的构建允许显式填写HTTP地址，例如`http://192.168.1.20:8080`。不写协议时仍使用HTTPS。HTTP会明文传输登录信息和会话，请只在可信网络中使用。普通Release构建仍只接受HTTPS。

在已登录开发者帐号的Mac上，设置团队编号和未使用的构建号后运行以下命令。脚本只归档，首行输出本次目录。核对后将该目录填入下方的`OUT`变量再上传。上传配置限定为TestFlight内部测试，不能用于外部测试或上架。

```sh
export TMPDIR=/tmp
DEVELOPMENT_TEAM="$TEAM_ID" scripts/internal-testflight.sh "$BUILD_NUMBER"
OUT="本次输出目录"
xcodebuild -exportArchive -archivePath "$OUT/Internal.xcarchive" \
  -exportPath "$OUT/upload" -exportOptionsPlist "$OUT/Upload.plist" -allowProvisioningUpdates
```

在Mac上验证内测、正式和调试三种地址规则：

```sh
set -e
export TMPDIR=/tmp
out=$(mktemp -d)
for mode in INTERNAL_TESTFLIGHT RELEASE DEBUG; do
  swiftc -D "$mode" ios/HiveMobile/Connections.swift scripts/AddressTests.swift -o "$out/check"
  "$out/check"
done
```
