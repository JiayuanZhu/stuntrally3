# Stunt Rally 3：在 MacBook 和 iPhone 上运行的工作清单

目标是把原版 C++ 游戏编译为原生 macOS 和 iOS 应用，保留车辆物理、画面、车模及赛道格式。首选验证环境是 Apple Silicon MacBook 和一台支持 Metal 的真实 iPhone。Intel Mac 需要另行验证。

**当前进度。** 已接入 Apple bundle 的 CMake 配置、UIKit 游戏入口和 Metal 选择。Xcode 16.4 的 macOS runner 已运行游戏的 `PATHS` 模块，在模拟的应用包内读取默认配置和 HI 的物理参数，并成功写入用户记录。相同模块用 iPhoneOS 18.5 SDK 链接为 arm64 iOS 可执行文件，最低系统版本 15.0，游戏的 Main.storyboard 编译通过。完整游戏、编辑器、Metal 首帧与真机操控见下表与设备验收记录。[Apple SDK 测试日志](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48952556208) · [源码与依赖审计](ApplePortAudit.zh-CN.md)

| 已验证的开发步骤 | Mac arm64 | iPhoneOS arm64 |
|---|---|---|
| 游戏路径模块和 UIKit 触控代码的 SDK 检查 | 运行路径读写检查 | 触控代码链接、storyboard 编译；真机输入待测。[日志](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48953907830) |
| 游戏通用库（物理、音频、输入、网络、配置） | 已按目标 SDK 构建 | 已按目标 SDK 构建。使用 Bullet 3.25（extras）、SDL 2.30.9、OpenAL Soft 1.23.1、Ogg 1.3.5、Vorbis 1.3.7、ENet 1.3.18、Boost 1.86.0、TinyXML2 10.0.0。旧尝试最后停在下载引擎包，依赖编译步骤均通过。[两端构建记录](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48953498926) |

引擎安装包已生成。两个 SDK 各包含 15 个静态库，其中有 OgreMain、Metal、PBS、Unlit、Overlay、PlanarReflections、ParticleFX、MyGUI、FreeType 和 FreeImage。逐一检查包内的 Mach-O 对象，macOS 的 1,098 个对象与 iPhoneOS 的 1,100 个对象均为 arm64 且平台标记正确。两个 SDK 都已用这些静态库链接出包含游戏插件加载器的测试程序。原引擎任务最后在 lipo 命令参数顺序处报错，修复后的命令已加入整游戏构建。[两套安装包与链接日志](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48954140274)

游戏和编辑器的 Xcode 工程已能够配置，首轮整游戏编译在两个平台都发现了同一处源码错误。原 numprocessors.h 把系统头放在 C++ 命名空间内，导致物理模块访问不到 gettimeofday。fork 已修复并启动整游戏复测。能否进入菜单、载入赛道和完成一圈仍需要分别验证。[首轮整游戏编译](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48954034215) · [修复后构建](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48954470225)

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
git -C tracks3 sparse-checkout set Test1-Flat TestC1-Circle For1-Slippery _previews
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
| 6 ☐ | Mac 先出游戏和桌面输入；iPhone 已接入 UIKit 菜单触摸、横屏安全区、方向滑杆、油门、刹车、手刹和复位，仍需完整游戏和设备实测。 | 在两端用同一辆 HI 起步、刹停、复位、通过检查点；手机能同时给油、转向、拉/放手刹，来电与切后台后不残留输入。 |
| 7 ☐ | 分项验证车漆、玻璃、阴影、地形、植被、湿路与音频。选配特效需要 Metal 实现或设备画质开关。 | 同一相机位置截图做两端对照，记录缺失材质与着色器日志。通过湿滑弯道，能听见引擎、轮胎，并在音频中断后恢复。 |
| 8 ☐ | 在 Mac 单独构建 SR-Editor3，检查编辑器共享的渲染、GUI 和资源路径。修改一个赛道弯、保存为用户赛道；更换一辆车的贴图，带到 iPhone。 | 两端能加载同一份改动；新弯的位置、碰撞边界和车辆外观一致。保留原赛道副本。初版可重新打包，后续可加文件导入。 |

## 3. 两端的构建、启动与交付

从克隆目录运行 `tools/apple/check-sdk.sh` 可以重做资源路径和 iPhone SDK 测试。完整移植采用上游手工构建使用的 Ogre v3-0、MyGUI ogre3 两个分支的固定提交。构建脚本分别生成静态库，游戏直接使用同一套头文件和库。资源读写使用 Ogre 配套的 FreeImage。其余依赖由独立的 Apple vcpkg manifest 管理，目标包含 Bullet 文件导入、SDL2、OpenAL Soft 和 Boost.Thread。上文第 2 节的空框由完整目标和真机测试决定。

以下命令从第 1 节克隆目录的父目录执行。需要 Apple Silicon Mac、完整 Xcode、Python 3、CMake 3.31 及 Ninja。CI 固定 CMake 3.31.6；可在单独的 Python 虚拟环境安装 `cmake==3.31.6 ninja==1.11.1.4`。首次构建要从源码编译引擎和依赖，完成后可增量构建。

```sh
git clone --depth 1 --branch 2024.11.16 https://github.com/microsoft/vcpkg.git apple-vcpkg
export VCPKG_ROOT="$PWD/apple-vcpkg"
"$VCPKG_ROOT/bootstrap-vcpkg.sh" -disableMetrics

# apple-content 由第 1 节的 stage-content.py 生成。
for sdk in macosx iphoneos; do
    stuntrally3/tools/apple/build-ogre.sh "$sdk" "$PWD/apple-work/engine"
    prefix="$PWD/apple-work/engine/$sdk/install"
    stuntrally3/tools/apple/build-mygui.sh "$sdk" "$prefix" "$PWD/apple-work/gui"
    stuntrally3/tools/apple/build-game.sh "$sdk" "$prefix" "$PWD/apple-content" "$PWD/apple-work/game"
done
open apple-work/game/iphoneos/StuntRally3.xcodeproj
```

Mac 的构建目标含游戏和 SR-Editor3。iPhone 默认执行无签名编译，以便 CI 检查 arm64、SDK、storyboard 和资源。通过 Xcode 安装到手机时，在 Signing & Capabilities 设置自己的 Team 和唯一的 Bundle Identifier；命令行重建支持 `SR_DEVELOPMENT_TEAM`。各阶段的记录和可下载产物位于 fork 的 [引擎构建](https://github.com/JiayuanZhu/stuntrally3/actions/workflows/apple-engine.yml) 和 [游戏构建](https://github.com/JiayuanZhu/stuntrally3/actions/workflows/apple-game.yml)。仅成功上传的 ZIP 才是该次构建产物，支持的机型和驱动效果以第 4 节实测为准。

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
