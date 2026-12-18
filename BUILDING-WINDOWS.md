# Windows 本地构建 fix4（Android 标准版 debug）

## 产物

- `dist/hongguo-tv-0.2.189-502fix4-debug.apk`
- 34,363,550 bytes；SHA-256 `b46794827606395e58fb13231e930163b1ae4191968aeabdaf3ac4a109e2f7ca`
- package `rocks.aston.hongguotv.debug`；versionName `0.2.189-debug`；versionCode 188；minSdk 23 / targetSdk 35 / compileSdk 36
- core version `0.2.189-502fix4-cb9ed0ef64`；ABI arm64-v8a / armeabi-v7a / x86_64；Android Debug v1/v2 签名

源码基线：`aston314/hongguo-tv` `main@cb9ed0ef64a4a4f022e07090270518e6176848d7`，另加 `fix-for-0.2.189.patch`（6 个 Go 文件）。上游 `main` 已含 v0.2.189 的详情 502 修复与 PR #124 的播放取源修复；补丁增加 video_tab 第三详情目录回退与移动 V5 身份刷新。

## 工具链

Windows x64；本次复用 `E:\hg-toolchain`（约 5.5 GiB）：

| 工具 | 版本 | 路径 |
| --- | --- | --- |
| Go | 1.25.5 windows/amd64 | `E:\hg-toolchain\go-root\go\bin\go.exe` |
| JDK | Zulu 17.0.17 | `E:\hg-toolchain\jdk\zulu17.62.17-ca-jdk17.0.17-win_x64` |
| Gradle | 8.13 | `E:\hg-toolchain\gradle-root\gradle-8.13\bin\gradle.bat` |
| Android cmdline-tools | 13114758 | `E:\hg-toolchain\android-sdk\cmdline-tools\latest` |
| SDK Platform / Build-Tools | android-36 / 35.0.0 | `E:\hg-toolchain\android-sdk\platforms\android-36`、`build-tools\35.0.0` |
| NDK | 27.2.12479018 (r27c) | `E:\hg-toolchain\android-sdk\ndk\27.2.12479018` |
| 缓存 | Gradle / Go | `E:\hg-toolchain\gradle-home`、`go-cache`、`gopath` |

原始下载归档与 SHA-256（曾记录在旧 fix1 构建记录中）：
- Go <https://go.dev/dl/go1.25.5.windows-amd64.zip>
- JDK <https://cdn.azul.com/zulu/bin/zulu17.62.17-ca-jdk17.0.17-win_x64.zip>
- Gradle <https://mirrors.cloud.tencent.com/gradle/gradle-8.13-bin.zip>（SHA-256 `20f1b1176237254a6fc204d8434196fa11a4cfb387567519c61556e8710aed78`）
- cmdline-tools <https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip>
- NDK <https://dl.google.com/android/repository/android-ndk-r27c-windows.zip>

SDK 安装：`sdkmanager.bat --licenses`，然后 `sdkmanager.bat "platforms;android-36" "platform-tools" "build-tools;35.0.0"`。cmdline-tools 压缩包内容放到 `cmdline-tools/latest`；NDK 压缩包根 `android-ndk-r27c` 放到 `android-sdk/ndk/27.2.12479018`。

## 源码准备

工作区（被清空后重拉）：

```powershell
$ws = 'E:\DeepSeek Harness\hongguoTV'
curl.exe -fsSL --retry 5 -o "$ws\hongguo-tv-main.zip" https://codeload.github.com/aston314/hongguo-tv/zip/refs/heads/main
Expand-Archive "$ws\hongguo-tv-main.zip" -DestinationPath $ws -Force
# 用补丁应用两处自定义 Go 修复
# git apply analysis/fix-for-0.2.189.patch  （或已使用本仓库源码 zip）
```

本次实际使用已应用补丁的 `E:\DeepSeek Harness\hongguoTV\hongguo-tv-main`；短路径 junction 为 `E:\hg-src`（指向该目录）。源码 zip 已包含补丁，解压即可，不需重新 `git apply`。

## 一键构建

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File `
  "E:\DeepSeek Harness\hongguoTV\analysis\build_android_windows.ps1"
```

脚本步骤：
1. 设置本次进程的 `JAVA_HOME`、`ANDROID_HOME`、缓存路径、`HONGGUO_CORE_VERSION`；
2. `go test ./...`（`-SkipGoTests` 可跳过）；
3. 用 NDK clang 为 arm64-v8a、armeabi-v7a、x86_64 编译 `./core/cmd/hongguotv`（`CGO_ENABLED=1`、`-buildmode=pie`、`-ldflags "-s -w -X main.version=$CoreVersion"`）到 `android/app/src/main/jniLibs/<abi>/libhongguotv.so`；
4. `gradle :app:clean`，然后 `gradle :app:assembleStandardDebug`；
5. 复制 APK 到 dist 并打印 SHA-256。

fix4 本次运行结果：targeted/full Go 测试通过；Gradle `BUILD SUCCESSFUL in 21s`；APK 34,363,550 bytes，SHA-256 如上。

> 构建脚本先执行 clean：AGP 增量打包在只替换 native 库时曾留下旧本地条目空隙，导致 APK 虚增约 10MB；clean 后体积正常。

## 验证命令

```powershell
$t='E:\hg-toolchain'; $apk='E:\DeepSeek Harness\hongguoTV\dist\hongguo-tv-0.2.189-502fix4-debug.apk'
$env:JAVA_HOME="$t\jdk\zulu17.62.17-ca-jdk17.0.17-win_x64"; $env:ANDROID_HOME="$t\android-sdk"
& "$t\android-sdk\build-tools\35.0.0\apksigner.bat" verify --verbose --print-certs $apk
& "$t\android-sdk\build-tools\35.0.0\aapt2.exe" dump badging $apk | Select-Object -First 4
(Get-FileHash $apk -Algorithm SHA256).Hash.ToLower()
Get-Content 'E:\DeepSeek Harness\hongguoTV\dist\SHA256SUMS.txt'
```

结果：签名 exit 0（v1/v2 true，CN=Android Debug）；包名 rocks.aston.hongguotv.debug，versionCode 188，versionName 0.2.189-debug；minSdk 23/targetSdk 35/compileSdk 36；ZIP CRC 通过；三个原生库与 jniLibs 的 SHA-256 一致，且都含 core version、myDouyinProto、video_tab 第三目录路径字符串。

## 实网验证摘要（构建前用宿主 Go core）

- 新播放规则 revision3 / 2026.12.18.1：`/api/v1/play/info?...mode=range` → HTTP 200，1080P，range，约 1.1s；下一集约 0.85s。
- 详情：`/api/v1/series/detail?series_id=7687919221593885758` → HTTP 200、76 集；`7704857878514895896` → HTTP 200、193 集。
- 注意：实网测试使用本机数据目录已启用自动修复并下载了作者签名规则；APK 安装后的新用户数据仍是上游默认关闭，需要按 README 在「设置 → 播放保障」启用并检查更新。

## 已知限制

- 未连接 Android 电视/模拟器，因此没有真机安装/解码/播放验证。
- 本次为 Android 标准版 debug 测试包，不含 MPV 版、Android 5 兼容版或官方正式签名版；不能覆盖官方正式版。
- 若之后再遇 502，先检查签名规则是否仍为上游最新 revision；上游协议仍可能继续变化。
