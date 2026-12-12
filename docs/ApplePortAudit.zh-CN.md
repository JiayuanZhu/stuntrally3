# Stunt Rally 3 原生 iPhone 与 Mac 移植审计

**结论：建议立项做一车一赛道的真机原型。** 用现有 C++、Ogre-Next、VDrift 和 Bullet 可以保留游戏本身。首轮工作集中在 Apple 构建、窗口与主循环、Metal 材质、资源定位。将游戏和编辑器完整移到 Mac、将触控和持续性能做到可玩，是后续两项独立工作。本文记录上游源码的初始状态。fork 的构建结果、复现步骤和设备验收记录见[移植工作清单](ApplePort.zh-CN.md)。

## 审计对象与复核范围

| 对象 | 本次检查 |
|---|---|
| 主仓库 | 默认 main 的浅克隆，工作树完整。提交 `5252a03adf73be6bed4a9d9150466d2607dd16ce`，4,759 个跟踪文件。下文主仓库链接固定到此提交。 |
| 赛道仓库 | 提交 `6c33f891e7749602d8039f42b5f0a3254f72f81b`。单独稀疏检出 Test1-Flat、TestC1-Circle 和 For1-Slippery；均检查了实际文件。游戏运行时需要把选定赛道放进数据目录的 tracks/。 |
| GUI 依赖 | 检查了上游构建脚本所指 cryham/mygui-next 的 ogre3 分支，取样提交 `a1490ffe01d503c31a00d8277007ffcb27a4258e`。这是源码构建路线的样本，不当作 Conan 二进制配方的同一提交。 |
| 本机构建探测 | Linux x86_64，CMake 3.28、Ninja。用默认根 CMake、仅启用游戏执行依赖探测，编译器和 Threads 检测成功，停在缺失 Boost 头文件。该结果只验证了本机依赖发现顺序，不能推断后面的库成功或失败。未使用 Xcode、Apple SDK 或 iPhone。 |

## 1. 构建与依赖清单

游戏使用 C++17。根构建文件给游戏和编辑器链接 13 个具名目标，Vorbis 与 vorbisfile 分别链接。下表的精确版本来自 Conan 默认配方，手工 Linux 构建另走系统库和源码分支。两套路线不能混作同一份锁文件。[链接目标](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/CMakeLists.txt#L180) · [依赖发现](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/CMake/DependenciesConfig.cmake#L1) · [Conan 配方](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/conanfile.py#L13) · [手工构建脚本](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/build-sr3-Linux.py#L25)

| 依赖与版本（如已指定） | 实际用途或证据 | Apple 端待办及验收 |
|---|---|---|
| Ogre-Next 3.0.0，自定义 Conan 配方；手工路线 v3-0 | 场景、窗口、材质、阴影；游戏含自改 Terra 地形、PBS 材质。另有 HlmsUnlit、Overlay、PlanarReflections、ParticleFX 等组件。 | 分别为 macOS 和 iphoneos 构建兼容的库；真机先验 Metal 建窗、出帧、绘制网格。即使先关水面反射，也要检查现有目标是否还链接 PlanarReflections。[Ogre 链接逻辑](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/CMakeManual/Dependencies/OGRE.cmake#L307) · [Ogre 官方 iOS 指南](https://ogrecave.github.io/ogre-next/api/3.0/_setting_up_ogre_i_o_s.html) |
| MyGUI-next 2024.01；手工路线 cryham/mygui-next:ogre3 | 游戏菜单、HUD、编辑器都依赖；本分支的 Ogre2 后端通过 HlmsUnlit 创建界面材质。 | 用与游戏同一套 Ogre 头文件和库；先显示字体、透明控件、可点击按钮，再测完整菜单、横屏与安全区。[游戏 GUI 初始化](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/common/AppGui_Init.cpp) · [MyGUI 后端](https://github.com/cryham/mygui-next/blob/a1490ffe01d503c31a00d8277007ffcb27a4258e/Platforms/Ogre2/Ogre2Platform/include/MyGUI_Ogre2Texture.h) |
| Bullet 3.25，patched，extras 开启 | 负责碰撞与刚体。实际场景代码继承 btBulletWorldImporter；系统包兼容目标还列出 BulletXmlWorldImporter。 | 确认标量精度、头文件与库的 ABI 一致，保留所需 Extras。验收包括撞护栏、复位和加载带物体的赛道；只跑无障碍平地容易漏问题。[真实调用](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/common/App_SceneObjects.cpp#L29) · [链接补全](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/CMake/AddMissingTargets.cmake#L11) |
| VDrift 派生代码、btOgre2，随仓库 | 引擎、离合器、差速器、悬挂、轮胎与刹车都在源码中，直接参与游戏构建。 | 保留驾驶模型及其模拟步长，独立测不同渲染帧率下的制动、滑移与复位。记录相同输入与相同初态，不要求跨平台逐比特相等。[车辆源码](https://github.com/stuntrally/stuntrally3/tree/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/vdrift) · [游戏和物理时间步](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/vdrift/game.cpp#L41) · [Bullet 步进](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/vdrift/collision_world.cpp#L172) |
| SDL 2.30.7、内置 OICS | 桌面窗口、键鼠和手柄输入。仓库中游戏动作已经有转向、油门、刹车、手刹等通道。 | Mac 保留桌面输入；iPhone 明确选择 UIKit 接管窗口还是接通 SDL 的 UIKit 窗口路径。多指操控映射到原动作通道，测试油门＋转向＋手刹同时输入。[动作定义](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/game/CInput.cpp) · [到物理层的映射](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/vdrift/carcontrolmap_local.cpp#L93) |
| OpenAL Soft 1.22.2，patched | 打开音频设备并创建上下文，查询 EFX，动态取得效果函数。 | 核对所选音频构建的后端和 EFX，提供无混响路径。除听到发动机外，还需测耳机切换、音频中断、回到前台。[设备与 EFX](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/sound/SoundBaseMgr.cpp#L62) |
| Ogg 1.3.5、Vorbis 1.3.7（含 vorbisfile） | 音频容器与解码，和 OpenAL 播放层分别链接。 | 构建目标架构的库；用原版音频测解码、循环播放和换赛道后释放。 |
| Boost 1.83.0、Threads | 系统依赖适配层会查 system、thread、filesystem；Threads 是独立必需目标。 | 在每个 SDK 下验证发现和链接；特别避免 Mac 主机库被误连入 iPhone。此次本机配置实际停在 Boost。[Boost 补全](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/CMake/AddMissingTargets.cmake#L1) |
| ENet 1.3.17 | 游戏目标直接链接；桌面单线程启动代码即使进入单人游戏也创建 ENetContainer。 | 首轮可以保留库、仅测离线比赛；若要裁掉库，必须同时移走启动、客户端及链接引用。关闭独立服务器开关不足以移除游戏端 ENet。[启动调用](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/System/Desktop/MainLoopSingleThreaded.cpp#L86) |
| TinyXML2 9.0.0、RapidJSON cci.20230929 | XML 解析用于游戏配置等；RapidJSON 类型出现在 Terra 材质加载接口。 | 随目标构建或供应兼容头文件；用实际 scene.xml、road.xml 和地形材质启动测试。[XML 使用](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/common/data/TracksXml.cpp) · [JSON 使用](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/Terra/Hlms/OgreHlmsJsonTerra.h) |
| 传递依赖与平台专属项 | Conan 另列 libpng、libwebp、zlib、libalsa 版本覆盖；Debian 文档还列 FreeType、FreeImage、zzip 及桌面 X11/GL 包。 | 记录 Apple 构建中实际启用的字形与图片解码器。ALSA、X11 等属于 Linux 路线。Conan 的 override 本身不能证明最终 iOS 包会使用该库。[配方](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/conanfile.py#L38) · [Linux 文档](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/docs/Building.md) |

### Conan 实际解析结果与 Apple 二进制缺口

对本仓库的 conanfile.py 分别用 macOS arm64（13.0）和 iphoneos arm64（15.0）作为 host，指定 Apple Clang 16、C++17、libc++，并注册上游 CI 的 rigs-of-rods-deps 远端。用 `conan graph info` 加 `--build='*'` 在 Linux 上做源码构建方案解析，两端各得到 35 个目标库节点，名称和版本一致。构建工具在 Linux build profile 下解析，实际 Xcode 构建应在 Mac 上重新解析。此次记录于 2026-12-12，上游配方中的版本范围会随时间变化。[上游 Conan 配方](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/conanfile.py) · [上游 CI 的远端配置](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/.github/workflows/build-game.yml)

| 用途 | 解析得到的库和版本 |
|---|---|
| 引擎、UI、输入、物理、联网 | ogre3d-next 3.0.0、mygui-next 2024.01、sdl 2.30.7、bullet3 3.25、enet 1.3.17 |
| 音频 | openal-soft 1.22.2、ogg 1.3.5、vorbis 1.3.7 |
| 字体、配置及通用库 | freetype 2.15.0、rapidjson cci.20230929、tinyxml 2.6.2、tinyxml2 9.0.0、boost 1.83.0、libbacktrace cci.20210118、libiconv 1.17 |
| 图像解码、颜色与数学 | freeimage 3.18.0、libpng 1.6.40、libjpeg 9f、openjpeg 2.5.4、libwebp 1.3.2、openexr 3.5.5、imath 3.2.3、openjph 0.33.0、libtiff 4.7.2、libraw 0.22.3、lcms 2.19.1、jasper 4.2.9、jxrlib cci.20170615 |
| 压缩与归档 | zziplib 0.13.80、zlib 1.3、bzip2 1.0.8、brotli 1.2.1、libdeflate 1.27、xz_utils 5.8.5、zstd 1.5.7 |

已下载上游私有命名空间下的公开配方。Ogre 配方修订 `db502413a166e4e37500f38f0742f1ed` 在该远端只列出 Windows x86_64 预编译包。MyGUI 配方修订 `05c2536001c087067c0f3859e1e3c9c8` 只列出 Linux 和 Windows 包。两份配方均用 collect_libs 生成链接清单；Ogre 配方缺少对 `OGRE_BUILD_PLATFORM_APPLE_IOS` 的显式设置。MyGUI 还请求较早的 Ogre 版本，游戏根配方用 force=True 将其统一到 3.0.0。需要在同一 SDK 下从源码构建、显式启用 Metal、传递静态插件与系统 frameworks，并用真实链接结果验证符号。[Ogre 配方仓库](https://github.com/AnotherFoxGuy/conan-OGRE) · [Ogre 3.0.0 引擎源码](https://github.com/OGRECave/ogre-next/tree/v3.0.0)

复查时使用独立 Conan 缓存，并从游戏仓库根目录运行下列命令。若要记录真实可下载的预编译包，将 graph info 的强制源码构建参数换成 `--build=missing`。

```sh
export CONAN_HOME="$(mktemp -d)"
conan profile detect
conan remote add rigs-of-rods-deps https://conan.cloudsmith.io/rigs-of-rods/deps/
conan list 'ogre3d-next/3.0.0@anotherfoxguy/stable:*' -r rigs-of-rods-deps
conan list 'mygui-next/2024.01@anotherfoxguy/stable:*' -r rigs-of-rods-deps
for platform in mac iphone; do
  if [ "$platform" = mac ]; then
    set -- -s:h os=Macos -s:h os.version=13.0
  else
    set -- -s:h os=iOS -s:h os.sdk=iphoneos -s:h os.version=15.0
  fi
  conan graph info . "$@" -s:h arch=armv8 -s:h compiler=apple-clang \
    -s:h compiler.version=16 -s:h compiler.libcxx=libc++ -s:h compiler.cppstd=17 \
    --build='*' --format=json --out-file="$CONAN_HOME/$platform.json"
done
```

## 2. 源码逐项移植清单

P0 为首次在真机画出原车和道路之前要处理的工作；P1 为达到可玩、可定制原型的工作；P2 为验证通过后再扩展的功能。表中“观察”取自代码，“验收”是本次建议。

| 顺序 | 模块与源码观察 | 移植工作与验收 |
|---|---|---|
| P0-1 | **Apple 构建目标。** 根 CMake 默认收集 .c/.cpp/.h，源目录含 Desktop 和 Android。iOS/OSX 的 .mm 文件不在该游戏目标中；安装资源的主流程面向 Windows。老 iOS 工具链仍指定 armv7/armv7s 和 i386 模拟器。[根目标](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/CMakeLists.txt#L79) · [旧工具链](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/CMake/iOS.cmake#L189) | 建立 macOS、iphoneos 两套构建配置；启用 Objective-C++、Apple bundle 和资源复制，区分桌面/手机入口。先只建游戏。验收为两套目标分别链接，日志显示正确 SDK 与架构。 |
| P0-2 | **游戏启动。** 桌面先创建 App、加载设置，再把 App 指针及四个输出参数传给 createSystems；现有 iOS 控制器仍按四个参数调用。UIApplicationMain 在当前未纳入构建的 .mm 中。[桌面调用](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/System/Desktop/MainLoopSingleThreaded.cpp#L86) · [游戏实现](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/common/Main.cpp#L139) · [旧 iOS 调用](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/System/iOS/GameViewController.mm#L88) | 将共有初始化提给两端使用；由 iOS 生命周期管理 App 和 CADisplayLink 的所有权。验证冷启动、退出比赛、重新载入，避免重复初始化或悬空指针。 |
| P0-3 | **窗口与渲染器。** iOS 已有选择 Metal 的代码，但排在 restoreConfig/showConfigDialog 之后；若启用 OGRE_USE_SDL2，窗口句柄 switch 只有 Windows、WinRT、Cocoa、X11 分支。Mac 的 Cocoa helper 在独立 .mm 和 Demo 命名空间。[渲染初始化](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/GraphicsSystem.cpp#L215) · [窗口分支](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/GraphicsSystem.cpp#L320) · [Mac helper](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/System/OSX/OSXUtils.mm#L6) | 首次启动直接建立可用的 Metal 配置；明确原生窗口所有者，修正对应编译单元、符号作用域和句柄传递。用无历史配置的安装测试首帧、设备旋转及返回前台。 |
| P0-4 | **插件注册。** 桌面发布配置列 GL3Plus、Vulkan、ParticleFX；游戏里也有 static plugin loader；手工 CMake 路径有 Metal 链接逻辑。[插件配置](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/bin/Release/plugins.cfg) · [注册位置](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/GraphicsSystem.cpp#L167) · [Metal 链接](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/CMakeManual/Dependencies/OGRE.cmake#L347) | 选定并显式注册匹配的 Metal 与必要插件，记录启动时实际可用的 renderer、codec、particle 列表。通过标准为打包后的 App 脱离开发目录也能启动。 |
| P0-5 | **资源与可写目录。** Ogre 包含 Apple bundle 路径分支；游戏 PATHS 另按可执行文件相对路径、环境变量与 XDG 查找数据和配置。两者要一致。[Ogre 资源根](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/GraphicsSystem.cpp#L105) · [游戏路径](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/vdrift/paths.cpp#L149) | 只读数据和默认配置入 bundle；设置、用户赛道和回放放持久可写目录，着色器缓存另存。验收为首次安装、修改设置、保存、清缓存、重启后重新载入。 |
| P0-6 | **Metal 着色器。** PBS 和 Terra 有 Metal 文件；共享的车漆代码由 HLMS 模板插入。resources3.cfg 注册了部分 Metal 路径，但 Common 材质列表列出 GLSL/HLSL；SunBeams、LensFlare 的 unified delegate 列表没有 Metal。[PBS Metal](https://github.com/stuntrally/stuntrally3/tree/5252a03adf73be6bed4a9d9150466d2607dd16ce/data/Hlms/Pbs/Metal) · [车漆](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/data/Hlms/Pbs/Any/SR3_Paint_piece_ps.any) · [资源注册](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/config/resources3.cfg) · [阳光](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/data/materials/Common/SR3_SunBeams.material#L28) · [镜头光晕](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/data/materials/Common/SR3_LensFlare.material#L28) | 审核资源发现路径与实际 compositor pass；首次绕过两个可选效果，再逐个补 Metal 实现。验收需看车漆、玻璃、道路、地形和天空，并检查实际 Metal 编译日志。 |
| P0-7 | **最小资源包。** 主仓库 data 实测约 1.5 GiB，其中模型 643 MiB、纹理 481 MiB、车辆 207 MiB、幽灵回放 96 MiB；赛道另库。图形系统会初始化已注册的资源组。[资源初始化](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/GraphicsSystem.cpp#L574) | 选一车一图，列出其共享材质、纹理、轮胎、天空、GUI、声效及对象引用。按实际加载日志补全；不能把一辆车加一个地图文件夹当作自足资源包。 |
| P1-1 | **触控漂移。** 动作层和物理层已有接口，输入循环主要处理桌面事件。[事件](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/SdlInputHandler.cpp) · [手刹映射](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/vdrift/carcontrolmap_local.cpp#L93) | 增加转向、油门、刹车、手刹，可分别跟踪手指；松开、滑出、系统取消都清状态。两指持续给油转向时第三指点手刹，车辆能进入并退出侧滑。 |
| P1-2 | **时间步与中断。** 游戏频率和 Bullet 步长各有设置；已有 iOS delegate 有显示定时器的中断处理。它没有证明当前比赛状态、输入、音频能成套恢复。[时间步](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/vdrift/game.cpp#L41) · [iOS 回调](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/OgreCommon/System/iOS/AppDelegate.mm#L44) | 切后台同时暂停模拟、清输入、处理音频；回前台重置计时基准。测试持续转向时锁屏、解锁，车不跳位、不持续刹车、不补算整个后台时长。 |
| P1-3 | **写实画面的持续性能。** 车漆、车辆反射、阴影、草木和后处理有独立代码与设置，最低配置跑通不能预测森林赛道成绩。[反射](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/common/AppGui_CubeReflect.cpp) · [阴影](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/common/AppGui_Shadows.cpp) · [植被](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/common/CScene_Veget.cpp) | 用同一辆车先测圆环，再测雨林。记录机型、系统、分辨率、画质、冷启动时间、峰值内存及连续 10 分钟的帧时间分布；对比关/开反射、阴影、植被距离。以结果决定画质预算。 |
| P1-4 | **Mac 编辑与 iPhone 内容导入。** 编辑器是独立目标，仍复用渲染、GUI、物理和资源模块。车外观资源与 .car 驾驶参数分开，赛道由多种文件组成。[编辑器目标](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/CMakeLists.txt#L129) · [车辆制作](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/docs/VehicleModeling.md) · [赛道编辑](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/docs/Editor.md) | 先在 Mac 改一块车身贴图、移动一个弯，重新打包验证 iPhone 显示和碰撞都改变。需要免重编译导入时，再实现内容包导入、资源引用检查与版本处理。 |
| P2 | **扩展范围。** 多人、全赛道与车库、完整桌面特效、手机上的赛道编辑器都增加测试组合。上游也单独记录了部分素材来源待厘清。[网络模块](https://github.com/stuntrally/stuntrally3/tree/5252a03adf73be6bed4a9d9150466d2607dd16ce/src/network) · [资产备注](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/docs/data.md) | 首轮只交付本地单人原型；扩大内容范围时逐车逐图记录来源和署名。未来公开分发另做发行核查。 |

## 3. 用哪辆车、哪条赛道验收

| 样本 | 为什么选它 | 应看到什么 |
|---|---|---|
| **HI / Hyena** | 实际目录有车身、玻璃、内饰、车轮四个 .mesh 和独立贴图；车辆元数据列为 Gravel，模型有单独的 about.txt。normal 档物理文件实际是 `data/carsim/normal/cars/HI.car`。[模型](https://github.com/stuntrally/stuntrally3/tree/5252a03adf73be6bed4a9d9150466d2607dd16ce/data/cars/HI) · [参数](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/data/carsim/normal/cars/HI.car) · [来源](https://github.com/stuntrally/stuntrally3/blob/5252a03adf73be6bed4a9d9150466d2607dd16ce/data/cars/HI/about.txt) | 同一车从 Mac 到 iPhone，车轮、透明玻璃、车漆与碰撞位置正确；改车漆后物理手感保持一致。 |
| **Test1-Flat** | 已取到 road.xml、scene.xml、heightmap.f32 和附属文件。[赛道目录](https://github.com/stuntrally/tracks3/tree/6c33f891e7749602d8039f42b5f0a3254f72f81b/Test1-Flat) | 第一次在手机看到原车、地面和天空，能起步、刹停、复位。 |
| **TestC1-Circle** | road.xml 明确为约 569 米的闭合练习环，附宽度、倾角和检查点。[道路定义](https://github.com/stuntrally/tracks3/blob/6c33f891e7749602d8039f42b5f0a3254f72f81b/TestC1-Circle/road.xml) | 测持续转向、手刹起漂与回正，记录完成一圈的过程。Mac 修改弯道后，核对 iPhone 画面与可行驶表面都改变。 |
| **For1-Slippery** | road.xml 标注为大雨森林湿滑赛道，约 1.60 公里；实际含第二份高度图。[赛道目录](https://github.com/stuntrally/tracks3/tree/6c33f891e7749602d8039f42b5f0a3254f72f81b/For1-Slippery) | 检测较重的场景、湿路表现与持续性能；和圆环用同一手机及画质对比。 |

## 4. 建议执行顺序与决策点

1. **把 SDK 和依赖打通。** 在 Mac 上分别产出 macOS 与 iphoneos 的 Ogre/Metal、MyGUI、Bullet 及其余游戏库。记录实际提交、补丁、所用组件和架构。产物通过链接，能加载 Metal 并在真机绘制一帧。
2. **把原游戏画出来。** 修初始化接口、bundle 路径和着色器发现，在真机装入 HI 与 Test1-Flat。输出一次无资源缺失、可稳定复现的启动日志。
3. **把漂移开起来。** 在 TestC1-Circle 完成一圈；验证多指手刹、暂停恢复、音频，以及屏幕刷新率变化时的物理表现。
4. **把内容改动送到手机。** Mac 编辑器保存一个新弯，更换 HI 贴图，验证同一版资源在两端显示和碰撞一致。先走重新打包，之后再决定是否投资手机端文件导入。
5. **决定画质与范围。** 用 For1-Slippery 的连续实测决定目标机型和特效档位。第 2、3 项未通过之前，无法可靠估算整库兼容或承诺帧率。

## 复现本次 Linux 配置探测

在主仓库根目录执行下列命令。上游源码、生成文件和本机依赖应分开；探测停在 CMake/DependenciesConfig.cmake 第 5 行的 Boost 头文件检查。此探测只检查当前主机直接使用系统依赖的路径。

```sh
git rev-parse HEAD
cmake -S . -B /tmp/sr3-configure -G Ninja \
  -DBUILD_GAME=ON -DBUILD_EDITOR=OFF \
  -DBUILD_GAME_SERVER=OFF -DBUILD_TRANSL_TOOL=OFF
```
