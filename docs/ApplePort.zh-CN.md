# Stunt Rally 3：在 MacBook 和 iPhone 上运行的工作清单

目标是把原版 C++ 游戏编译为原生 macOS 和 iOS 应用，保留车辆物理、画面、车模及赛道格式。首选验证环境是 Apple Silicon MacBook 和一台支持 Metal 的真实 iPhone。Intel Mac 需要另行验证。

**当前进度。** Apple Silicon 的虚拟 Mac 和 iPhone 17 Pro 模拟器（iOS 26.2）均已从主菜单启动，并用 HI 载入 TestC1-Circle。两端比赛日志都出现了 `Track ready: TestC1-Circle / HI`。iPhone 模拟器的比赛截图可见车身、弯道、仪表和驾驶触控按钮。本次真机 arm64 包已通过构建检查，安装到自己的 iPhone 需在 Xcode 签名。实体 MacBook 和 iPhone 的驾驶手感、完整一圈及持续帧率待测。

![iPhone 模拟器中，蓝色 HI 位于圆环赛道上，画面显示油门、刹车和手刹按钮](images/apple-iphone-circle.jpg)

[iPhone 模拟器原始截图和比赛日志](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48960261363/artifacts/16611039297) · [iPhone 真机无签名包](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48960805979/artifacts/16610804834) · [Mac 比赛日志](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48957938257/artifacts/16610136810) · [源码与依赖审计](ApplePortAudit.zh-CN.md)

| 已验证的开发步骤 | Mac arm64 | iPhoneOS arm64 |
|---|---|---|
| 游戏路径模块和 UIKit 触控代码的 SDK 检查 | 运行路径读写检查 | 触控代码链接、storyboard 编译；真机输入待测。[日志](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48953907830) |
| 游戏通用库（物理、音频、输入、网络、配置） | 已按目标 SDK 构建 | 已按目标 SDK 构建。使用 Bullet 3.25（extras）、SDL 2.30.9、OpenAL Soft 1.23.1、Ogg 1.3.5、Vorbis 1.3.7、ENet 1.3.18、Boost 1.86.0、TinyXML2 10.0.0。旧尝试最后停在下载引擎包，依赖编译步骤均通过。[两端构建记录](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48953498926) |
| Ogre-Next 和 MyGUI 静态库 | 15 个库共 1,098 个 Mach-O 对象，全部为 arm64 macOS | 15 个库共 1,100 个 Mach-O 对象，全部为 arm64 iOS。[引擎产物](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48954140274) |
| 游戏插件加载器与 Metal | 已运行原生测试程序，Ogre 成功注册 Metal Rendering Subsystem | 相同测试程序已链接；Mach-O 平台标识为 IOS。[插件测试日志，见两个任务最后一步](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48954470225) |
| 游戏内容包 | 三条赛道有原版预览图；实际检查配置列出的 56 个资源目录，以及程序脚本引用的 38 个不同的 Metal 源文件 | 使用同一套资源；还需在手机上实际编译着色器、绘制画面。 |

整游戏已修复系统头文件的作用域、HUD 比较器、平面反射的重复链接，以及 UIKit 的 Objective-C 自动引用计数配置。Mac 的游戏和赛道编辑器分别构建和打包。[含 Mac 比赛验证和编辑器的完整构建](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48958221594)

对地形阴影初始化另做了独立的 AddressSanitizer 检查。使用同一版 Ogre 的像素转换代码和 128 × 128 贴图，旧代码在模拟器选用的 8 字节 RGBA16_UNORM 格式上会越界读取。修复后对 RGBA16_UNORM、RGBA16_FLOAT、RGB10A2_UNORM 和 RGBA8_UNORM 四种格式逐像素核对颜色，行尾填充也保持完整。此检查覆盖像素转换；比赛启动以设备运行日志为准。

## 1. 在 MacBook 上准备源码和内容

安装含 macOS、iOS SDK 的完整 Xcode，打开一次并完成组件安装。另需 Git、Python 3、CMake（Xcode generator）。可下载的 Mac 游戏最低运行系统是 macOS 13。要复现本项目使用的 Xcode 16.4，Apple 列出的宿主系统范围是 macOS 15.3 至 26.1.x。以下命令可确认本机实际选用的 Xcode 与 SDK。[Apple 的 Xcode 系统要求](https://developer.apple.com/xcode/system-requirements)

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
| 1 ☑ | 使用固定的依赖版本清单；为 macosx/arm64 和 iphoneos/arm64 分配各自的构建目录和安装前缀。模拟器需要第三套库。逐一构建 Ogre-Next 3、MyGUI-next、Bullet＋Importer、SDL2、OpenAL Soft、Ogg/Vorbis、Boost、ENet、TinyXML2、RapidJSON；核对 Threads 和图片/字体依赖。 | 记录 Xcode、SDK、各依赖提交与补丁。用独立目标分别链接两套产物，用 `xcrun vtool -show-build` 检查最终 Mach-O 的平台。两个目标虽然都是 arm64，macOS 库仍然不能链接进 iPhone App。 |
| 2 ☐ | 先用对应 Ogre 版本的 Metal 示例验证两套依赖；保留项目实际需要的 PBS、Unlit、Overlay、ParticleFX 与地形相关组件。 | Mac 窗口和 iPhone 真机都出现第一帧，日志记录 Metal renderer 和设备名。这一步的截图只作为引擎验证。[Ogre iOS 构建](https://ogrecave.github.io/ogre-next/api/3.0/_setting_up_ogre_i_o_s.html) |
| 3 ☑ | 增加面向 Apple 的 CMake 游戏 bundle；启用 C++17 和 Objective-C++。Mac 纳入 Cocoa 窗口 helper 并核对其命名空间；iOS 单独纳入 UIKit 入口、视图控制器、plist、启动资源和所需系统 frameworks，排除冲突入口。更新老工具链中的 armv7/i386 设定。 | Xcode 能分别列出游戏 scheme 并产出 macOS .app 和 iphoneos .app。关闭独立服务器/编辑器时，游戏本身的 ENet 和 GUI 仍正确链接。[CMake Apple 工具链文档](https://cmake.org/cmake/help/latest/manual/cmake-toolchains.7.html#cross-compiling-for-ios-tvos-visionos-or-watchos) |
| 4 ☐ | 对齐 `App → LoadSettings → createSystems → initialize → createScene` 的生命周期。桌面和 UIKit 都向游戏提供现行 App 指针。iOS 使用显示定时器推进帧；在桌面配置对话框出现之前选好 Metal。 | 全新安装、无用户配置时能进入游戏，退出赛道并重新进入不崩溃；后台恢复不重复建引擎。 |
| 5 ☐ | 把步骤 1 的 config 和 data 一起作为只读 bundle 资源。集中处理 PATHS 和 Ogre 的资源根；用户设置、赛道和回放写持久目录，着色器缓存写可重建目录。排查插件和材质检索。 | 将 .app 移出源码目录再启动，日志能找到 resources3.cfg、车、天空、道路、声音和界面；保存和重启后，用户设置仍在。 |
| 6 ☐ | Mac 先出游戏和桌面输入；iPhone 已接入 UIKit 菜单触摸、横屏安全区、方向滑杆、油门、刹车、手刹和复位，仍需完整游戏和设备实测。 | 在两端用同一辆 HI 起步、刹停、复位、通过检查点；手机能同时给油、转向、拉/放手刹，来电与切后台后不残留输入。 |
| 7 ☐ | 分项验证车漆、玻璃、阴影、地形、植被、湿路与音频。选配特效需要 Metal 实现或设备画质开关。 | 同一相机位置截图做两端对照，记录缺失材质与着色器日志。通过湿滑弯道，能听见引擎、轮胎，并在音频中断后恢复。 |
| 8 ☐ | 在 Mac 单独构建 SR-Editor3，检查编辑器共享的渲染、GUI 和资源路径。修改一个赛道弯、保存为用户赛道；更换一辆车的贴图，带到 iPhone。 | 两端能加载同一份改动；新弯的位置、碰撞边界和车辆外观一致。保留原赛道副本。初版可重新打包，后续可加文件导入。 |

## 3. 两端的构建、启动与交付

GitHub Actions 会把可下载的应用保留 7 天。登录 GitHub，打开对应构建页的 Artifacts。先解压 GitHub 的压缩包，再解压里面的 `.zip`，即可得到 `.app`。Mac 游戏选择通过圆环比赛测试的版本；iPhoneOS 和 Mac 编辑器分别记录构建或验包结果。

| 构建产物 | 平台与运行方式 |
|---|---|
| [StuntRally3 macOS](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48957938257/artifacts/16610236578) | Apple Silicon，macOS 13.0 起，原生 arm64。已通过圆环赛道加载测试。解压后用 Finder 打开。这是采用 ad hoc 签名的开发构建；如需本机开发签名，可按下方步骤在 Xcode 运行。 |
| [StuntRally3 iPhoneOS](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48960805979/artifacts/16610804834) | 原生 iPhoneOS arm64，最低 iOS 15.0。已核对可执行文件、storyboard、HI 车和圆环赛道资源；包含模拟器通过比赛验证的修复。此包无签名，安装到自己的手机请按下方步骤构建并签名。 |
| [SR-Editor3](https://github.com/JiayuanZhu/stuntrally3/actions/runs/48958221594/artifacts/16610751246) | Mac 赛道编辑器单独打包；与游戏放在同一个目录可供游戏启动。 |

从克隆目录运行 `tools/apple/check-sdk.sh` 可以重做资源路径和 iPhone SDK 测试。完整移植采用上游手工构建使用的 Ogre v3-0、MyGUI ogre3 两个分支的固定提交。构建脚本分别生成静态库，游戏直接使用同一套头文件和库。资源读写使用 Ogre 配套的 FreeImage。其余依赖由独立的 Apple vcpkg manifest 管理，目标包含 Bullet 文件导入、SDL2、OpenAL Soft 和 Boost.Thread。上文第 2 节的空框由完整目标和真机测试决定。

以下命令从第 1 节克隆目录的父目录执行。需要 Apple Silicon Mac、完整 Xcode、Python 3、CMake 3.31 及 Ninja。CI 固定 CMake 3.31.6；可在单独的 Python 虚拟环境安装 `cmake==3.31.6 ninja==1.11.1.4`。首次构建要从源码编译引擎和依赖，完成后可增量构建。如先体验 Mac 版，下面的循环只填 `for sdk in macosx; do`；稍后单独执行 `iphoneos` 即可生成手机工程。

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
```

**在本机启动。** 完成 macosx 构建后，从同一目录执行以下任一命令。游戏和赛道编辑器是各自独立的应用。

```sh
open apple-work/game/macosx/bin/Release/StuntRally3.app
open apple-work/game/macosx/bin/Release/SR-Editor3.app
```

**部署到自己的 iPhone。** 完成 iphoneos 构建后，打开生成的工程，选择 StuntRally3 游戏 scheme。在 Product → Scheme → Edit Scheme → Run → Info 将 Build Configuration 设为 Release，与上面编译的依赖和验证过的游戏配置一致。选择签名 Team 和连接的 iPhone 后按 ⌘R。

```sh
open apple-work/game/iphoneos/StuntRally3.xcodeproj
```

Mac 的构建目标含游戏和 SR-Editor3。iPhone 默认执行无签名编译，以便 CI 检查 arm64、SDK、storyboard 和资源。通过 Xcode 安装到手机时，在 Signing & Capabilities 设置自己的 Team 和唯一的 Bundle Identifier；命令行重建时设置 `SR_DEVELOPMENT_TEAM` 为自己的 Team ID、`SR_APPLE_BUNDLE_PREFIX` 为自己的反向域名前缀，生成的标识为 `前缀.StuntRally3`。各阶段的记录和可下载产物位于 fork 的 [引擎构建](https://github.com/JiayuanZhu/stuntrally3/actions/workflows/apple-engine.yml) 和 [游戏构建](https://github.com/JiayuanZhu/stuntrally3/actions/workflows/apple-game.yml)。仅成功上传的 ZIP 才是该次构建产物，支持的机型和驱动效果以第 4 节实测为准。

- [ ] **MacBook。** 在 Xcode 选择 My Mac，运行 StuntRally3；从 Finder 单独打开构建的应用，再运行编辑器。检查用户目录和首场比赛日志。把 Release .app 打成保留目录结构的 ZIP；若对外发布再处理发行签名与公证。
- [ ] **iPhone。** 在游戏 target 的 Signing & Capabilities 选择自己的 Team、唯一 Bundle Identifier 和自动签名。连接并信任 iPhone，按系统提示开启 Developer Mode，在 Xcode 选该手机并运行。交付时记录 commit、机型、iOS 版本、签名渠道与所用资源版本。账号和签名材料保存在本机。[Apple 的设备运行说明](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)
- [ ] **后续重建。** 修改车模、贴图或赛道后，更新 apple-content，对两个应用执行 Xcode 的 Clean Build Folder 再 Build，使资源复制步骤重新执行，在两台设备上记录同样的测试段。对外分发前逐项核对模型、声音、贴图来源，保留随附署名。[上游资产说明](data.md)

### 把自己的车身涂装和赛道带到两端

- **改 HI 车身。** 在自己的 Git 分支修改 `data/cars/HI/textures/HI_body_red.png`。这是 `data/materials/Pbs/vehicle.material.json` 中 `HI_0` 的 diffuse 贴图。先添加一处醒目的车门标记，保留图片尺寸和透明通道。车身网格是同目录上一级的 `HI_body.mesh`；轮胎抓地力、悬挂等参数另存在 `data/carsim/normal/cars/HI.car`。先只改贴图，就能分别检验涂装及原车的漂移手感。
- **改圆环赛道。** 在 Mac 编辑器里把 TestC1-Circle 另存为 `My-Circle`，移动一个弯并保存预览。编辑器写入 `~/Library/Application Support/stuntrally3/tracks/My-Circle/`。随整个目录复制道路、场景、高度图、对象与预览；游戏界面扫描赛道目录中的 `scene.xml`。
- **重新打包。** 从第 1 节的父目录执行以下命令，为本次涂装和赛道生成新资源目录。将第 3 节两个 SDK 的 `build-game.sh` 内容参数改为 `"$PWD/apple-content-custom"`，在 Xcode 中清理并重建游戏。先在 Mac 选择 HI 和 My-Circle，再到签名安装的 iPhone 上核对同一标记、弯道和碰撞。此验收待设备实测。

```sh
python3 stuntrally3/tools/apple/stage-content.py tracks3 apple-content-custom
track_source="$HOME/Library/Application Support/stuntrally3/tracks/My-Circle"
cp -R "$track_source" apple-content-custom/data/tracks/
cp "$track_source/preview/view.jpg" apple-content-custom/data/tracks/_previews/My-Circle.jpg
```

## 4. 设备验收记录

下表由实际测试者填写。设备型号和 FPS 留空表示尚未测试。建议记录持续运行期间的帧时间和峰值内存，不用启动画面或模拟器 FPS 代替真机结果。

| 验收项 | MacBook（型号 / macOS / commit） | iPhone（型号 / iOS / commit） |
|---|---|---|
| 冷启动至主菜单，无缺失插件、资源或材质错误 | 虚拟 Mac 完成菜单初始化；精简版有未随包赛事内容的提示，实体 MacBook 待测 | iPhone 17 Pro 模拟器进入横屏菜单；真机待测 |
| HI 在 Test1-Flat 上起步、刹停、复位，音频正确 | 待测 | 待测 |
| TestC1-Circle 完成一圈；相同弯可控起漂、回正 | 虚拟 Mac 已载入圆环；键盘或手柄驾驶一圈待测 | 模拟器已显示 HI 和圆环赛道；真机多指触控和驾驶一圈待测 |
| 暂停、恢复、退出、再次载入；设置和记录持久化 | 待测 | 待测，含锁屏与解锁 |
| For1-Slippery 连续 10 分钟，记画质、分辨率、帧时间中位数/P95、内存及热状态 | 待测 | 待测 |
| Mac 编辑的新弯和自定义车漆在两端显示正确，碰撞与道路一致 | 待测 | 待测 |
