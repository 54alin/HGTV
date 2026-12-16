# HGTV — 红果短剧 TV 502 修复源码与测试安装包

本仓库公开保存 **红果短剧 TV**（上游源码：[aston314/hongguo-tv](https://github.com/aston314/hongguo-tv)）的 502 修复源码快照，以及据此在本机构建的 Android debug 测试包。项目为第三方非官方客户端，代码遵循上游的 GPL-3.0 许可；与红果短剧官方无隶属、合作或授权关系。

## 修复内容

对应上游 Issue：[aston314/hongguo-tv-releases#341](https://github.com/aston314/hongguo-tv-releases/issues/341)

- 现象：进入任意短剧详情/播放页都显示「集数加载失败：详情 HTTP 502」，所有剧集无法播放，标准版和 MPV 版同样受影响。
- 根因：上游详情 preload 接口 `/novel/player/multi_video_detail/preload/v1` 返回 HTTP 200 空正文；客户端把详情错误统一包装为本地 502。官网仍能提供封面/简介，所以元数据显示正常。
- 上游修复：PR [#120](https://github.com/aston314/hongguo-tv/pull/120)，提交 `98f76753c5`，合并提交 `889dab3cb15248f91ae5f12bd04784b3ee600474`。preload 返回空正文/非法 JSON/不完整目录/超时时，回退到单剧详情接口 `POST /novel/player/video_detail/v1/`，并保持严格目录校验、匿名身份与 V5 签名端点隔离。Go 核心与 webOS provider 同步修复。
- 在线 JS/JSON 播放规则只负责播放取源，不能修复此详情目录问题；需要更新客户端。

## 下载

本仓库的 Release 附件提供：

- [`hongguo-tv-0.2.188-502fix-debug.apk`](https://github.com/54alin/HGTV/releases/download/v0.2.188-502fix-debug/hongguo-tv-0.2.188-502fix-debug.apk) — 修复源码构建的 Android 标准版 debug APK（三 ABI：arm64-v8a / armeabi-v7a / x86_64）。
- `SHA256SUMS.txt` — 校验值。
- `hongguo-tv-source-889dab3cb1.zip` — 同一份修复源码快照的副本。

APK 信息：

| 项目 | 值 |
| --- | --- |
| 大小 | 34,352,356 bytes |
| SHA-256 | `23ef4014435d4b8eb62f365f6483aa59e0b09677831b93cc8b57fe3aadfcf95c` |
| 包名 | `rocks.aston.hongguotv.debug` |
| versionName / versionCode | `0.2.188-debug` / 187 |
| minSdk / targetSdk / compileSdk | 23 / 35 / 36 |
| 签名 | Android Debug 证书（apksigner v1、v2 验证通过） |

> **这是 debug 测试包，不是官方正式版。** 它使用 Android Debug 签名，包名带 `.debug`，因此**不能覆盖安装官方 v0.2.188**；可以与官方版并存，但账号、历史、设置各自独立。此仓库不是官方发布渠道，未获得、未使用官方签名密钥。

安装方式：

```powershell
adb install -r "hongguo-tv-0.2.188-502fix-debug.apk"
```

也可以把 APK 拷到 U 盘/电视后在文件管理器里允许安装未知来源应用再安装。上游文档记录修复版本在 webOS 生产 provider 和真实媒体验证中可取得完整目录并播放；本次本地构建只完成编译与静态校验，**尚未在真实电视上安装播放验收**。

## 本仓库内容

| 文件 | 说明 |
| --- | --- |
| `README.md` | 本文件 |
| `hongguo-tv-source-889dab3cb1.zip` | 修复后源码快照（`aston314/hongguo-tv@889dab3cb15248f91ae5f12bd04784b3ee600474`，zip 根目录 `hongguo-tv-main/`），12,637,001 bytes |
| `BUILDING-WINDOWS.md` | Windows 本地构建步骤、工具版本、校验结果与已知限制 |
| `build_android_windows.ps1` | 可复跑的一键 PowerShell 构建脚本（三 ABI Go 交叉编译 + Gradle） |
| `fix-502.patch` | 上游 PR #120 完整补丁（Go core + webOS + 测试 + 文档） |

源码 zip SHA-256：`73ab82c3a9ed03a07edaac2e53765c8dda76379254b6b82cc5bf5b8311efe75e`。

> 由于通过 GitHub 网页 UI 上传（未使用 Token/Git 客户端），main 分支以**源码压缩包**而不是展开的 1200+ 文件提供；解压后即恢复完整目录结构。上游完整 git 历史请访问 [aston314/hongguo-tv](https://github.com/aston314/hongguo-tv)。

## 本地构建概要

工具链版本：Go 1.25.5、JDK 17 (Zulu 17.0.17)、Gradle 8.13、Android SDK Platform 36、Build-Tools 35.0.0、NDK 27.2.12479018 (r27c)、Android cmdline-tools 13114758。

```powershell
# 1) 从源码 zip 解压到无空格短路径 E:\hg-src，或 git clone 上游并切到 889dab3cb1
# 2) 按 BUILDING-WINDOWS.md 安装工具链，全部放在 E:\hg-toolchain
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\build_android_windows.ps1
```

详细步骤（下载地址、校验值、环境变量、命令、排错）见 [BUILDING-WINDOWS.md](BUILDING-WINDOWS.md)。

## 验证摘要

- `go test ./...` 全部通过；含 502 修复的 Go 目录回退与签名端点隔离测试。
- Gradle `:app:assembleStandardDebug` 成功；首次冷构建约 13 分钟，缓存后约 10 秒。
- APK ZIP/CRC、v1/v2 签名、Manifest、APK 内三个 ABI 的 `libhongguotv.so` 均已校验；原生库与构建产物哈希一致，且都含单剧详情回退路径。
- 此前用含修复的 webOS provider 复核真实详情接口，四个样本分别取得 76、419、193、209 集完整有序目录；仍走旧 preload 的互动统计路径返回「红果接口返回空响应」，说明回退确有必要。本地未连接设备，未做电视真机验收。
- Android JVM 单测在 Windows 上 89/90 通过；唯一失败是 `UpdateFilesTest` 依赖 Unix `renameTo` 覆盖语义，属于 Windows 主机测试差异，与本次 502 修复无关；上游 Ubuntu CI 通过。

## 来源与声明

- 上游项目：[https://github.com/aston314/hongguo-tv](https://github.com/aston314/hongguo-tv)（GPL-3.0）
- 本仓库内容为上游修复源码快照、构建脚本/说明及本地 debug 测试包，不是官方发布。
- 修复根因与验证细节见上游 [docs/series-directory-single-fallback.md](https://github.com/aston314/hongguo-tv/blob/main/docs/series-directory-single-fallback.md) 和 [PR #120](https://github.com/aston314/hongguo-tv/pull/120)。
- 请遵守适用法律法规、平台服务条款及权利人授权要求；勿用于绕过付费或其他保护措施。
