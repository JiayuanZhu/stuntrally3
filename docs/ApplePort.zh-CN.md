# Stunt Rally 3：在 MacBook 和 iPhone 上运行的工作清单

目标是把原版 C++ 游戏编译为原生 macOS 和 iOS 应用，保留车辆物理、画面、车模及赛道格式。首选验证环境是 Apple Silicon MacBook 和一台支持 Metal 的真实 iPhone。Intel Mac 需要另行验证。

**当前进度。** 已接入 Apple bundle 的 CMake 配置、UIKit 游戏入口和 Metal 选择。Xcode 16.4 的 macOS runner 已运行游戏的 `PATHS` 模块，在模拟的应用包内读取默认配置和 HI 的物理参数，并成功写入用户记录。相同模块用 iPhoneOS 18.5 SDK 链接为 arm64 iOS 可执行文件，最低系统版本 15.0，游戏的 Main.storyboard 编译通过。该测试只链接资源路径模块，完整游戏、编辑器、Metal 首帧与真机操控仍待验证。[Apple SDK 测试日志](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48952556208) · [源码与依赖审计](ApplePortAudit.zh-CN.md)

## 1. 在 MacBook 上准备源码和内容

安装含 macOS、iOS SDK 的完整 Xcode，打开一次并完成组件安装。另需 Git、Python 3、CMake（Xcode generator）。以下命令可确认实际使用的工具与 SDK。

```sh
xcodebuild -version
xcrun --sdk macosx --show-sdk-path
xcrun --sdk iphoneos --show-sdk-path
cmake --version
```

在工作目录下执行一次。赛道数据是上游的第二个仓库。固定的提交和三条样本用于在两台设备上做一致的对照。

```sh
git clone https://github.com/JiayuanZhu/stuntrally3.git
git init tracks3
git -C tracks3 remote add origin https://github.com/stuntrally/tracks3.git
git -C tracks3 sparse-checkout init --cone
git -C tracks3 sparse-checkout set Test1-Flat TestC1-Circle For1-Slippery
git -C tracks3 fetch --depth=1 --filter=blob:none origin 6c33f891e7749602d8039f42b5f0a3254f72f81b
git -C tracks3 checkout --detach FETCH_HEAD
python3 stuntrally3/tools/apple/stage-content.py tracks3 apple-content
```

输出包含 `apple-content/config/`、`apple-content/data/`、三条赛道和许可证。它保持共享模型、纹理与音频完整，数据约 1.5 GiB；这便于排查漏资源，后续需要按加载记录裁剪手机安装包。只修改输出副本的三个设置：默认赛道改为 TestC1-Circle，并关闭暂缺 Metal delegate 的阳光光束和镜头光晕。首辆车沿用原版默认的 HI。若要重复准备，传入新的输出目录。

## 2. Apple 构建开发清单

| 顺序 | 工作 | 完成条件 |
|---|---|---|
| 1 ☐ | 在同一台 Mac 上建立共同的依赖版本清单；为 macosx/arm64 和 iphoneos/arm64 分配各自的构建目录和安装前缀。模拟器需要第三套库。逐一构建 Ogre-Next 3、MyGUI-next、Bullet＋Importer、SDL2、OpenAL Soft、Ogg/Vorbis、Boost、ENet、TinyXML2、RapidJSON；核对 Threads 和图片/字体依赖。 | 记录 Xcode、SDK、各依赖提交与补丁。用独立目标分别链接两套产物，用 `xcrun vtool -show-build` 检查最终 Mach-O 的平台。两个目标虽然都是 arm64，macOS 库仍然不能链接进 iPhone App。 |
| 2 ☐ | 先用对应 Ogre 版本的 Metal 示例验证两套依赖；保留项目实际需要的 PBS、Unlit、Overlay、ParticleFX 与地形相关组件。 | Mac 窗口和 iPhone 真机都出现第一帧，日志记录 Metal renderer 和设备名。这一步的截图只作为引擎验证。[Ogre iOS 构建](https://ogrecave.github.io/ogre-next/api/3.0/_setting_up_ogre_i_o_s.html) |
| 3 ☐ | 增加面向 Apple 的 CMake 游戏 bundle；启用 C++17 和 Objective-C++。Mac 纳入 Cocoa 窗口 helper 并核对其命名空间；iOS 单独纳入 UIKit 入口、视图控制器、plist、启动资源和所需系统 frameworks，排除冲突入口。更新老工具链中的 armv7/i386 设定。 | Xcode 能分别列出游戏 scheme 并产出 macOS .app 和 iphoneos .app。关闭独立服务器/编辑器时，游戏本身的 ENet 和 GUI 仍正确链接。[CMake Apple 工具链文档](https://cmake.org/cmake/help/latest/manual/cmake-toolchains.7.html#cross-compiling-for-ios-tvos-visionos-or-watchos) |
| 4 ☐ | 对齐 `App → LoadSettings → createSystems → initialize → createScene` 的生命周期。桌面和 UIKit 都向游戏提供现行 App 指针。iOS 使用显示定时器推进帧；在桌面配置对话框出现之前选好 Metal。 | 全新安装、无用户配置时能进入游戏，退出赛道并重新进入不崩溃；后台恢复不重复建引擎。 |
| 5 ☐ | 把步骤 1 的 config 和 data 一起作为只读 bundle 资源。集中处理 PATHS 和 Ogre 的资源根；用户设置、赛道和回放写持久目录，着色器缓存写可重建目录。排查插件和材质检索。 | 将 .app 移出源码目录再启动，日志能找到 resources3.cfg、车、天空、道路、声音和界面；保存和重启后，用户设置仍在。 |
| 6 ☐ | Mac 先出游戏和桌面输入；iPhone 先出菜单、横屏和安全区，再把转向、油门、刹车、手刹的多指输入接到原动作通道。 | 在两端用同一辆 HI 起步、刹停、复位、通过检查点；手机能同时给油、转向、拉/放手刹，来电与切后台后不残留输入。 |
| 7 ☐ | 分项验证车漆、玻璃、阴影、地形、植被、湿路与音频。选配特效需要 Metal 实现或设备画质开关。 | 同一相机位置截图做两端对照，记录缺失材质与着色器日志。通过湿滑弯道，能听见引擎、轮胎，并在音频中断后恢复。 |
| 8 ☐ | 在 Mac 单独构建 SR-Editor3，检查编辑器共享的渲染、GUI 和资源路径。修改一个赛道弯、保存为用户赛道；更换一辆车的贴图，带到 iPhone。 | 两端能加载同一份改动；新弯的位置、碰撞边界和车辆外观一致。保留原赛道副本。初版可重新打包，后续可加文件导入。 |

## 3. 两端的构建、启动与交付

在 Mac 上可先从克隆目录执行 `tools/apple/check-sdk.sh` 重跑已通过的 SDK 检查。下面的整游戏命令从克隆目录的父目录执行，假设第 1 节生成了 apple-content，MAC_DEPS 和 IOS_DEPS 各自指向已适配目标 SDK 的 CMake 依赖安装前缀。完整构建仍待实测。

```sh
cmake -S stuntrally3 -B build-mac -G Xcode \
  -DCMAKE_OSX_SYSROOT=macosx -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0 -DSR_APPLE_CONTENT_DIR="$PWD/apple-content" \
  -DCMAKE_PREFIX_PATH="$MAC_DEPS" -DBUILD_EDITOR=ON \
  -DBUILD_GAME_SERVER=OFF -DBUILD_TRANSL_TOOL=OFF
cmake -S stuntrally3 -B build-iphone -G Xcode \
  -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphoneos \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0 -DSR_APPLE_CONTENT_DIR="$PWD/apple-content" \
  -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_PREFIX_PATH="$IOS_DEPS" \
  -DBUILD_EDITOR=OFF -DBUILD_GAME_SERVER=OFF -DBUILD_TRANSL_TOOL=OFF
cmake --build build-mac --config Release --target StuntRally3 SR-Editor3
open build-iphone/StuntRally3.xcodeproj
```

- [ ] **MacBook。** 在 Xcode 选择 My Mac，运行 StuntRally3；从 Finder 单独打开构建的应用，再运行编辑器。检查用户目录和首场比赛日志。把 Release .app 打成保留目录结构的 ZIP；若对外发布再处理发行签名与公证。
- [ ] **iPhone。** 在游戏 target 的 Signing & Capabilities 选择自己的 Team、唯一 Bundle Identifier 和自动签名。连接并信任 iPhone，按系统提示开启 Developer Mode，在 Xcode 选该手机并运行。交付时记录 commit、机型、iOS 版本、签名渠道与所用资源版本。账号和签名材料保存在本机。[Apple 的设备运行说明](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)
- [ ] **后续重建。** 修改车模、贴图或赛道后，更新 apple-content，对两个应用执行 Xcode 的 Clean Build Folder 再 Build，使资源复制步骤重新执行，在两台设备上记录同样的测试段。对外分发前逐项核对模型、声音、贴图来源，保留随附署名。[上游资产说明](data.md)

## 4. 设备验收记录

下表由实际测试者填写。设备型号和 FPS 留空表示尚未测试。建议记录持续运行期间的帧时间和峰值内存，不用启动画面或模拟器 FPS 代替真机结果。

| 验收项 | MacBook（型号 / macOS / commit） | iPhone（型号 / iOS / commit） |
|---|---|---|
| 冷启动至主菜单，无缺失插件、资源或材质错误 | 待测 | 待测 |
| HI 在 Test1-Flat 上起步、刹停、复位，音频正确 | 待测 | 待测 |
| TestC1-Circle 完成一圈；相同弯可控起漂、回正 | 待测，键盘或手柄 | 待测，多指触控 |
| 暂停、恢复、退出、再次载入；设置和记录持久化 | 待测 | 待测，含锁屏与解锁 |
| For1-Slippery 连续 10 分钟，记画质、分辨率、帧时间中位数/P95、内存及热状态 | 待测 | 待测 |
| Mac 编辑的新弯和自定义车漆在两端显示正确，碰撞与道路一致 | 待测 | 待测 |
