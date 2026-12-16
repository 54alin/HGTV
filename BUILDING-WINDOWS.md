# 红果短剧 TV：Windows 本地构建 Android 安装包（含 502 修复）

记录时间：2026-12-16（Asia/Shanghai）
本次构建结果：**成功生成可安装的 debug APK**（不是官方签名正式版，详见第 3 节）。

## 1. 产物

| 项目 | 值 |
| --- | --- |
| APK | [hongguo-tv-0.2.188-502fix-debug.apk](https://github.com/54alin/HGTV/releases/download/v0.2.188-502fix-debug/hongguo-tv-0.2.188-502fix-debug.apk) |
| 大小 | 34,352,356 bytes |
| SHA-256 | `23ef4014435d4b8eb62f365f6483aa59e0b09677831b93cc8b57fe3aadfcf95c` |
| 校验文件 | [SHA256SUMS.txt](https://github.com/54alin/HGTV/releases/download/v0.2.188-502fix-debug/SHA256SUMS.txt) |
| 应用 ID | `rocks.aston.hongguotv.debug` |
| versionName / versionCode | `0.2.188-debug` / `187` |
| minSdk / targetSdk / compileSdk | 23 / 35 / 36 |
| 签名 | Android Debug 证书，apksigner 验证 v1、v2 通过 |
| 原生库 ABI | `arm64-v8a`、`armeabi-v7a`、`x86_64` |
| Core version | `0.2.188-889dab3cb15248f91ae5f12bd04784b3ee600474` |

源码基线：`aston314/hongguo-tv` 的 `main` 提交 `889dab3cb15248f91ae5f12bd04784b3ee600474`（PR #120 合并后的提交，已含单剧详情回退修复）。
本地产物不修改上游业务代码；只是编译时把生成的 `libhongguotv.so` 放进快照的 `android/app/src/main/jniLibs`，并复制 Gradle 输出到 `dist/`。

## 2. 本次实际用到的工具

| 工具 | 版本 | 实际位置（本机） |
| --- | --- | --- |
| 源码（短路径 junction） | main `889dab3cb1` | `E:\hg-src` → `E:\DeepSeek Harness\hongguoTV\hongguo-tv-main` |
| Go | 1.25.5 windows/amd64 | `E:\hg-toolchain\go-root\go\bin\go.exe` |
| JDK | Azul Zulu 17.0.17+10-LTS（17.0.17） | `E:\hg-toolchain\jdk\zulu17.62.17-ca-jdk17.0.17-win_x64` |
| Gradle | 8.13 | `E:\hg-toolchain\gradle-root\gradle-8.13\bin\gradle.bat` |
| Android 命令行工具 | 13114758 | `E:\hg-toolchain\android-sdk\cmdline-tools\latest` |
| Android SDK Platform | android-36 | `E:\hg-toolchain\android-sdk\platforms\android-36` |
| Android Build-Tools | 35.0.0 | `E:\hg-toolchain\android-sdk\build-tools\35.0.0` |
| Android Platform-Tools | 已安装（仅 adb 等） | `E:\hg-toolchain\android-sdk\platform-tools` |
| Android NDK | 27.2.12479018（r27c） | `E:\hg-toolchain\android-sdk\ndk\27.2.12479018` |
| Android 用户目录 | 隔离使用 | `E:\hg-toolchain\android-user` |
| Gradle 缓存 | 隔离使用 | `E:\hg-toolchain\gradle-home` |
| Go 缓存 | 隔离使用 | `E:\hg-toolchain\go-cache`、`E:\hg-toolchain\gopath` |

磁盘占用：工具链解压及缓存后约 **5.5 GiB**（主要在 `E:\hg-toolchain`），源码加构建输出约 **328 MiB**。实测下载速度较好的来源：Go/Android SDK/NDK 用 `dl.google.com`，Gradle 用 Tencent 镜像，JDK 用 Azul CDN。

## 3. 这个安装包是什么、能怎么装

**它是标准版（非 MPV）的 debug 测试包**：

- 使用 Android 默认 debug keystore 签名（证书主题 `CN=Android Debug`），`applicationId` 带 `.debug` 后缀；
- 因此不能覆盖安装官方正式版 v0.2.188，也不应与正式版的登录/设置混用；两者**可以共存**（包名不同）；
- 它没有走正式签名流程，不应当作为官方发布或自动更新渠道，也不包含 MPV/Android 5 兼容版；
- 没有连接到 Android 设备/模拟器（`adb devices` 为空），所以本次只完成了编译与静态校验，**尚未在电视真机安装播放验收**。

安装方式（任选其一）：

```powershell
# 有 adb 且电视已开 USB/网络调试时：
E:\hg-toolchain\android-sdk\platform-tools\adb.exe install -r `
  "E:\DeepSeek Harness\hongguoTV\dist\hongguo-tv-0.2.188-502fix-debug.apk"

# 或把 APK 拷到 U 盘/电视，在电视文件管理器中允许安装未知来源应用后安装。
```

如果电视已有官方版，可先保留；debug 包启动后相当于一个独立安装，账号需重新登录，历史/设置会另存一份。

## 4. 从零开始的本地构建步骤

以下步骤在 Windows x64、普通 PowerShell 5.1 中实际执行。建议所有工具放在短且无空格的 ASCII 路径，例如 `E:\hg-toolchain`；源码用 `E:\hg-src` junction 指向真实目录，避免 Go/CGO/NDK 对含空格路径的兼容问题。

### 4.1 准备固定源码

源码仓库是 <https://github.com/aston314/hongguo-tv>，**不是** releases 仓库。

本次用 GitHub 的 `main` 源码压缩包（`889dab3cb1` 当时已包含）：<https://codeload.github.com/aston314/hongguo-tv/zip/refs/heads/main>，解压后放到工作区 `hongguo-tv-main`。有 Git 时可等价执行：

```powershell
git clone https://github.com/aston314/hongguo-tv.git E:\hg-src
git -C E:\hg-src checkout 889dab3cb15248f91ae5f12bd04784b3ee600474
```

本机没有 git，因此用 `curl.exe` 下载源码 zip、`tar.exe -xf` 解压（也可以直接使用已解压好的 `hongguo-tv-main`）。随后创建短路径 junction：

```powershell
New-Item -ItemType Junction -Path E:\hg-src `
  -Target 'E:\DeepSeek Harness\hongguoTV\hongguo-tv-main'
```

确认源码已含修复：

```powershell
Select-String E:\hg-src\core\cmd\hongguotv\series_directory.go -Pattern seriesDetailSinglePath
Select-String E:\hg-src\webos\service\provider.js -Pattern 'video_detail/v1/'
```

> 注意：v0.2.188 的正式 Release 源码/安装包早于修复；要用上述包含回退的 `main` 或之后版本。

### 4.2 安装工具链

#### (a) 下载并解压

本次下载的归档（`E:\hg-toolchain\downloads`）：

| 文件 | 下载地址 | 本地大小 | 本地 SHA-256 |
| --- | --- | ---: | --- |
| Go 1.25.5 | <https://go.dev/dl/go1.25.5.windows-amd64.zip> | 67,442,664 | `ae756cce1cb80c819b4fe01b0353807178f532211b47f72d7fa77949de054ebb` |
| Zulu JDK 17 | <https://cdn.azul.com/zulu/bin/zulu17.62.17-ca-jdk17.0.17-win_x64.zip> | 196,564,135 | `bd8a942bb543f109a28d3eadf3ec2f29a3ee28ab53506e31d2858292f63c6949` |
| Gradle 8.13 | <https://mirrors.cloud.tencent.com/gradle/gradle-8.13-bin.zip>（官方：<https://services.gradle.org/distributions/gradle-8.13-bin.zip>） | 136,983,045 | `20f1b1176237254a6fc204d8434196fa11a4cfb387567519c61556e8710aed78`（与官方校验一致） |
| Android cmdline-tools | <https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip> | 143,040,480 | `98b565cb657b012dae6794cefc0f66ae1efb4690c699b78a614b4a6a3505b003` |
| Android NDK r27c | <https://dl.google.com/android/repository/android-ndk-r27c-windows.zip> | 781,511,249 | `27e49f11e0cee5800983d8af8f4acd5bf09987aa6f790d4439dda9f3643d2494` |

下载命令形式（本机实际用 `curl.exe -fsSL --retry 5 -o ...`）：

```powershell
$t = 'E:\hg-toolchain'
New-Item -ItemType Directory -Force -Path "$t\downloads" | Out-Null
curl.exe -fsSL --retry 5 -o "$t\downloads\go1.25.5.windows-amd64.zip" https://go.dev/dl/go1.25.5.windows-amd64.zip
curl.exe -fsSL --retry 5 -o "$t\downloads\zulu17.zip" https://cdn.azul.com/zulu/bin/zulu17.62.17-ca-jdk17.0.17-win_x64.zip
curl.exe -fsSL --retry 5 -o "$t\downloads\gradle-8.13-bin.zip" https://mirrors.cloud.tencent.com/gradle/gradle-8.13-bin.zip
curl.exe -fsSL --retry 5 -o "$t\downloads\commandlinetools-win-13114758_latest.zip" https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip
curl.exe -fsSL --retry 5 -o "$t\downloads\android-ndk-r27c-windows.zip" https://dl.google.com/android/repository/android-ndk-r27c-windows.zip
```

解压并布置目录（Windows 自带 `tar.exe` 能解 zip）：

```powershell
$t = 'E:\hg-toolchain'
foreach ($d in 'jdk','go-root','gradle-root','android-sdk\cmdline-tools','android-sdk\ndk','android-extract','ndk-extract') {
  New-Item -ItemType Directory -Force -Path "$t\$d" | Out-Null
}
tar.exe -xf "$t\downloads\zulu17.zip" -C "$t\jdk"                 # 得到 zulu17.62.17-ca-jdk17.0.17-win_x64
tar.exe -xf "$t\downloads\go1.25.5.windows-amd64.zip" -C "$t\go-root"  # 得到 go
tar.exe -xf "$t\downloads\gradle-8.13-bin.zip" -C "$t\gradle-root"     # 得到 gradle-8.13

# cmdline-tools 压缩包根是 cmdline-tools/；SDK 要求放在 cmdline-tools/latest 下
tar.exe -xf "$t\downloads\commandlinetools-win-13114758_latest.zip" -C "$t\android-extract"
Move-Item "$t\android-extract\cmdline-tools" "$t\android-sdk\cmdline-tools\latest"

# NDK r27c 压缩包根是 android-ndk-r27c；放到 SDK 的 ndk/<revision> 目录
tar.exe -xf "$t\downloads\android-ndk-r27c-windows.zip" -C "$t\ndk-extract"
Move-Item "$t\ndk-extract\android-ndk-r27c" "$t\android-sdk\ndk\27.2.12479018"
```

#### (b) 安装 SDK 包与接受许可

```powershell
$t = 'E:\hg-toolchain'
$env:JAVA_HOME = "$t\jdk\zulu17.62.17-ca-jdk17.0.17-win_x64"
$env:ANDROID_HOME = "$t\android-sdk"
$env:ANDROID_SDK_ROOT = "$t\android-sdk"
$env:Path = "$env:JAVA_HOME\bin;$t\android-sdk\cmdline-tools\latest\bin;" + $env:Path

$sdkmanager = "$t\android-sdk\cmdline-tools\latest\bin\sdkmanager.bat"
$yes = ((1..80 | ForEach-Object { 'y' }) -join "`r`n")
$yes | & $sdkmanager --sdk_root="$t\android-sdk" --licenses
& $sdkmanager --sdk_root="$t\android-sdk" 'platforms;android-36' 'platform-tools' 'build-tools;35.0.0'
```

本次已安装版本：`platforms;android-36`、`build-tools;35.0.0`、`platform-tools` 以及手动解压的 `ndk;27.2.12479018`。（如果使用 `sdkmanager "ndk;27.2.12479018"` 也可，但当时为节省时间用了官方 zip。）

### 4.3 构建：一键脚本（推荐）

仓库不包含 gradle wrapper，本次使用已安装的 Gradle 8.13。Windows 上没有可用的 bash，所以我把官方的 `scripts/build_android_binaries.sh` 等价改写为 PowerShell 脚本：

- [build_android_windows.ps1](build_android_windows.ps1)

运行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File `
  'E:\DeepSeek Harness\hongguoTV\analysis\build_android_windows.ps1'
```

脚本会为本次进程设置 `JAVA_HOME`、`ANDROID_HOME`/`ANDROID_SDK_ROOT` 和隔离的 Gradle/Go 缓存，并直接使用 `android-sdk\ndk\27.2.12479018` 下的 clang，然后依次：

1. `go test ./...`（加 `-SkipGoTests` 可跳过）；
2. 用 NDK clang 为 `arm64-v8a`、`armeabi-v7a`、`x86_64` 编译 `./core/cmd/hongguotv` 到 `android/app/src/main/jniLibs/<abi>/libhongguotv.so`；
3. 运行 `gradle --no-daemon --max-workers=1 -p android :app:assembleStandardDebug`；
4. 复制 Gradle 输出到 `dist/hongguo-tv-0.2.188-502fix-debug.apk` 并打印 SHA-256。

脚本是纯 ASCII（避免 Windows PowerShell 5.1 把无 BOM UTF-8 误读）；直接执行 `.ps1` 若被执行策略阻止，使用上面的 `-ExecutionPolicy Bypass -File` 形式即可。

### 4.4 构建：手工命令（脚本内部等价步骤）

```powershell
$t = 'E:\hg-toolchain'; $src = 'E:\hg-src'
$env:JAVA_HOME = "$t\jdk\zulu17.62.17-ca-jdk17.0.17-win_x64"
$env:ANDROID_HOME = "$t\android-sdk"; $env:ANDROID_SDK_ROOT = "$t\android-sdk"
$env:ANDROID_USER_HOME = "$t\android-user"; $env:GRADLE_USER_HOME = "$t\gradle-home"
$env:HONGGUO_CORE_VERSION = '0.2.188-889dab3cb15248f91ae5f12bd04784b3ee600474'
$env:GO111MODULE = 'on'; $env:GOTOOLCHAIN = 'local'
$env:GOPROXY = 'https://goproxy.cn,direct'
$env:GOCACHE = "$t\go-cache"; $env:GOPATH = "$t\gopath"
$env:Path = "$t\go-root\go\bin;$env:JAVA_HOME\bin;$t\gradle-root\gradle-8.13\bin;" + $env:Path

Set-Location $src
go test ./...

$ndkBin = "$t\android-sdk\ndk\27.2.12479018\toolchains\llvm\prebuilt\windows-x86_64\bin"
$version = '0.2.188-889dab3cb15248f91ae5f12bd04784b3ee600474'

$env:GOOS = 'android'; $env:GOARCH = 'arm64'; $env:CGO_ENABLED = '1'
$env:CC = "$ndkBin\aarch64-linux-android23-clang.cmd"
go build -trimpath -buildmode=pie -ldflags "-s -w -X main.version=$version" `
  -o android\app\src\main\jniLibs\arm64-v8a\libhongguotv.so ./core/cmd/hongguotv

$env:GOARCH = 'arm'; $env:GOARM = '7'; $env:CC = "$ndkBin\armv7a-linux-androideabi23-clang.cmd"
go build -trimpath -buildmode=pie -ldflags "-s -w -X main.version=$version" `
  -o android\app\src\main\jniLibs\armeabi-v7a\libhongguotv.so ./core/cmd/hongguotv
Remove-Item Env:GOARM

$env:GOARCH = 'amd64'; $env:CC = "$ndkBin\x86_64-linux-android23-clang.cmd"
go build -trimpath -buildmode=pie -ldflags "-s -w -X main.version=$version" `
  -o android\app\src\main\jniLibs\x86_64\libhongguotv.so ./core/cmd/hongguotv

gradle.bat --no-daemon --max-workers=1 --console=plain -p android :app:assembleStandardDebug
```

关键点：

- 官方 `scripts/build_android_binaries.sh` 是给 Linux/macOS 的 bash 用的，Windows 下直接用 NDK 的 `*.cmd` clang 包装器执行同一组 `GOOS=android`、`CGO_ENABLED=1`、`-buildmode=pie` 命令。
- `HONGGUO_CORE_VERSION` 是 Gradle 给 `BuildConfig.CORE_VERSION` 的值；`-X main.version=...` 是 Go 核心内的版本，两者保持一致，便于界面/诊断确认 core 构建来源。
- 首次冷构建会下载 AGP 8.13.2、AndroidX/Media3 等 Maven 依赖；本次冷构建耗时 **13 分 05 秒**（36 个 task），第二次全缓存 **10 秒**。依赖下载量较大，但只在首次发生。
- `Unable to strip libhongguotv.so. packaging them as they are.` 是 NDK strip 对 Go 产物的非致命警告；APK 仍成功打包，签名验证通过。

## 5. 校验与测试结果

### 5.1 已通过

- **Go 完整测试**：`go test ./...` 全部通过（`core/cmd/hongguotv` 约 32.6s，其余包也通过）。
  - 其中 502 相关的 `TestSeriesDirectorySingleFallback`、`TestSeriesDirectorySingleEnvelope`、V5 endpoint isolation 等在 `core/cmd/hongguotv` 内通过。
- **Gradle 构建**：`:app:assembleStandardDebug` → `BUILD SUCCESSFUL`。
- **APK ZIP/CRC**：115 个条目，CRC 检查通过。
- **原生库**：APK 中三个 ABI 的 `libhongguotv.so` 与构建目录产物 SHA-256 一致；三个二进制都包含 `/novel/player/video_detail/v1/`（单剧回退）和 `/novel/player/multi_video_detail/preload/v1` 路径字符串，以及预期的 core version 字符串。
- **APK 签名**：`apksigner verify --verbose --print-certs` 返回 0；v1、v2 通过；证书为 Android Debug。
- **Manifest**：`aapt2 dump badging` 显示：
  - `package: name='rocks.aston.hongguotv.debug' versionCode='187' versionName='0.2.188-debug'`
  - `minSdkVersion:'23'`、`targetSdkVersion:'35'`、`platformBuildVersionCode='36'`（compileSdk 36）。

### 5.2 一项与 Windows 有关的 JVM 单测失败（不影响本次 APK 打包）

另外运行了 `:app:testStandardDebugUnitTest`：90 个测试中 89 个通过，失败的是：

```text
UpdateFilesTest > savingToDownloadsKeepsTheExistingFileAndUsesASeparateName FAILED
java.io.IOException at UpdateFilesTest.java:64
```

原因是 `UpdateFiles.saveVerified()` 先用 `file.createNewFile()` 占住目标文件名，再调用 `temporary.renameTo(destination)`；Windows 的 `renameTo` 不会覆盖已存在的目标而返回 false（Unix 上 rename 会覆盖，所以上游 Ubuntu CI 是绿的）。它属于 Windows 主机上跑 JVM 单测的文件系统语义差异，**与 502 修复无关，也不改变 APK 内的 Android 运行逻辑**。本次未为它改动上游源码；相关修复后的 502 路径由 Go 测试、JS 回归及真实接口复核覆盖。

### 5.3 尚未做的验收

- `adb devices` 为空：**没有把 APK 安装到真实电视或模拟器**，因此未做真机 UI、播放器解码、遥控器操作验收。
- 没有构建 MPV 变体（需要额外准备 libmpv AAR/JAR 和源码包）；没有构建 Android 5 兼容 channel（需要 `ANDROID_API=21` 的 Go 核心及 `android5Compat` Gradle 属性）。
- 没有构建**官方签名 release**：官方 release 流程需要四项签名 Secrets（`ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`），本地没有也不应伪造这些材料；缺签名时 Gradle 会按设计拒绝生成 release 包。详见 `.github/workflows/release.yml` 与 `docs/release-runtime.md`。

## 6. 验证命令（拿到 APK 后）

```powershell
$t = 'E:\hg-toolchain'; $apk = 'E:\DeepSeek Harness\hongguoTV\dist\hongguo-tv-0.2.188-502fix-debug.apk'
$env:JAVA_HOME = "$t\jdk\zulu17.62.17-ca-jdk17.0.17-win_x64"; $env:ANDROID_HOME = "$t\android-sdk"
& "$t\android-sdk\build-tools\35.0.0\apksigner.bat" verify --verbose --print-certs $apk
& "$t\android-sdk\build-tools\35.0.0\aapt2.exe" dump badging $apk | Select-Object -First 4
(Get-FileHash $apk -Algorithm SHA256).Hash.ToLower()
Get-Content 'E:\DeepSeek Harness\hongguoTV\dist\SHA256SUMS.txt'
```

预期哈希：`23ef4014435d4b8eb62f365f6483aa59e0b09677831b93cc8b57fe3aadfcf95c`。

## 7. 常见问题

- **PowerShell 拒绝运行脚本**：使用 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File ...`，只影响本次进程。
- **路径含空格导致 cgo/NDK 报错**：把源码放到无空格的短路径，或用 `New-Item -ItemType Junction -Path E:\hg-src -Target <真实源码目录>`。
- **SDK 许可/找不到 Java**：先设置 `$env:JAVA_HOME` 并加到 `$env:Path`，再运行 `sdkmanager.bat`；`ANDROID_HOME`/`ANDROID_SDK_ROOT` 都指向 SDK 根目录。
- **首次构建很慢**：主要是 Gradle 下载 Maven 依赖；缓存位于 `E:\hg-toolchain\gradle-home`，后续增量构建很快（本次 10s）。
- **正式版覆盖安装失败**：正常现象。debug APK 的包名带 `.debug`、签名也不同，只能作为并行测试包；要正式覆盖更新，需要维护者用官方密钥构建并发布包含 PR #120 的新版本。
- **想从 Git 重新复现**：固定到 `889dab3cb15248f91ae5f12bd04784b3ee600474` 或之后包含 PR #120 的提交；不要用 v0.2.188 tag（不含修复）。

## 8. 相关文件

- [上游 Issue #341](https://github.com/aston314/hongguo-tv-releases/issues/341)
- [上游 PR #120 补丁](fix-502.patch)
- [Windows 构建脚本](build_android_windows.ps1)
- [APK 产物](https://github.com/54alin/HGTV/releases/download/v0.2.188-502fix-debug/hongguo-tv-0.2.188-502fix-debug.apk)、[SHA256SUMS](https://github.com/54alin/HGTV/releases/download/v0.2.188-502fix-debug/SHA256SUMS.txt)
- 上游构建参考：[docs/build-plan.md](https://github.com/aston314/hongguo-tv/blob/889dab3cb15248f91ae5f12bd04784b3ee600474/docs/build-plan.md)、[release.yml](https://github.com/aston314/hongguo-tv/blob/889dab3cb15248f91ae5f12bd04784b3ee600474/.github/workflows/release.yml)、[build_android_binaries.sh](https://github.com/aston314/hongguo-tv/blob/889dab3cb15248f91ae5f12bd04784b3ee600474/scripts/build_android_binaries.sh)

