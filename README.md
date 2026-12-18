# HGTV — 红果短剧 TV 502 修复与测试安装包

本仓库保存第三方非官方客户端 **红果短剧 TV**（上游源码：[aston314/hongguo-tv](https://github.com/aston314/hongguo-tv)）的修复源码快照，以及据此本地构建的 Android debug 测试包。代码遵循上游 GPL-3.0；与红果短剧官方无隶属、合作或授权关系。

## 当前版本：`v0.2.189-502fix4-debug`（2026-12-18）

**请使用最新 [fix4 Release](https://github.com/54alin/HGTV/releases/tag/v0.2.189-502fix4-debug)。** 较早的 `v0.2.188-502fix-debug` 仅用于历史对照，不能应对 2026-12-18 晚的两次上游变化。

2026-12-18 晚同时出现两层空响应，fix4 分别处理：

### 1. 播放取源 502（上游 PR #124 + 新签名规则）

- 上游已在 `main` 合并 **PR [#124](https://github.com/aston314/hongguo-tv/pull/124)**（`fix(playback): add MyDouyin V5 profile fallback`，提交 `cb9ed0ef64a4a4f022e07090270518e6176848d7`），并在 release 仓库推送 **已签名播放规则 `2026.12.18.1` / revision 3**。
- 原 `video_tab` 和两个 mobile V5 域都返回 HTTP 200 空正文时，新规则用 MyDouyin 7.4.3.32 V5 profile 再试主/备域，然后在已注册官方身份上重试，再进入原恢复链。
- **必须让 App 启用并使用该签名规则**：设置 → 播放保障 → 打开「自动修复播放解析」→ 点「检查解析更新」→ 确认版本 `2026.12.18.1`。上游此开关默认关闭；fix4 也遵循该默认，因此安装后需开启一次。
- 实测：规则开启前 `/api/v1/play/info` 返回 502 `VIDEO_MODEL_EMPTY`；下载并验签 `2026.12.18.1` 后同一集返回 HTTP 200、1080P、range，约 1.1s，下一集约 0.85s。

### 2. 选集/详情 HTTP 502（本次自研第三目录回退）

- 官方 `main@cb9ed0`（即使启用新播放规则）仍无法解决当前详情空响应：官网只返回 3 个 `v1_` 预览 VID；`POST /novel/player/multi_video_detail/preload/v1` 与 `POST /novel/player/video_detail/v1/` 都返回 HTTP 200 / 0 字节（多个主备域相同）。
- fix4 在 Go core `seriesDirectory` 增加第三回退：存在错误且未超时时，用现有签名 Passport GET 调用  
  `GET /reading/bookapi/video_tab/multi_video_detail/v/?video_series_id=<id>&vs_id_type=1&...`；
  解析 `data.video_detail_data[seriesID].video_data.video_list`，复用同一严格目录校验（系列身份、`episode_cnt`、完整列表、连续 `vid_index`、唯一数字 VID、`has_more`、专辑排除等），保留官网元数据。
- 实测本机真实上游：两部剧 `/api/v1/series/detail` 恢复 HTTP 200，分别 76 集和 193 集且 VID 顺序完整；随后 `/api/v1/play/info` 恢复 HTTP 200 / 1080P / range。

### 3. 连续播放身份刷新（上一轮 fix2 补丁，保留）

之前官方版/mobile V5 身份连续使用若干集后失效，导致重试也一直 502、重启 App 才恢复。fix4 保留自定义 Go 修复：主域、备域与 video_tab GET 都是确认空正文时，只轮换一次匿名身份并复用新身份；`Retry-After`、非集或非空响应不轮换；30 秒下限防注册风暴。本次上游 PR #124 只覆盖新空响应的播放路径，不包含此项。

## 下载

- **最新 APK（fix4）**：[`hongguo-tv-0.2.189-502fix4-debug.apk`](https://github.com/54alin/HGTV/releases/download/v0.2.189-502fix4-debug/hongguo-tv-0.2.189-502fix4-debug.apk)
  - 大小：34,363,550 bytes
  - SHA-256：`b46794827606395e58fb13231e930163b1ae4191968aeabdaf3ac4a109e2f7ca`
  - 包名：`rocks.aston.hongguotv.debug`；versionName `0.2.189-debug`；versionCode 188
  - 内置 core version（播放诊断可见）：**`0.2.189-502fix4-cb9ed0ef64`**
  - minSdk 23 / targetSdk 35 / compileSdk 36；ABI：`arm64-v8a`、`armeabi-v7a`、`x86_64`
  - Android Debug 证书（apksigner v1/v2 通过）
- 最新 Release 附件还包括：`hongguo-tv-source-0.2.189-502fix4.zip`、`fix-for-0.2.189.patch`、`SHA256SUMS.txt`。

> **这是 debug 测试包，不是官方正式版，不能覆盖官方 v0.2.188/0.2.189。** 可覆盖旧的 `.debug` fix1（同 debug 签名，versionCode 187→188），也可与官方正式版并存（账号/历史/设置各自独立）。安装后请在「播放诊断」确认内置核心为 `0.2.189-502fix4-cb9ed0ef64`。

安装：

```powershell
adb install -r "hongguo-tv-0.2.189-502fix4-debug.apk"
# 或拷到 U 盘/电视，在文件管理器允许安装未知来源应用后安装。
```

**安装后必须做**：设置 → 播放保障 → 打开「自动修复播放解析」→ 检查解析更新 → 确认 `2026.12.18.1`（revision 3）→ 重启/重试播放。

## 本仓库当前文件

| 文件 | 说明 |
| --- | --- |
| `README.md` | 本文件（fix4 最新说明） |
| `hongguo-tv-source-0.2.189-502fix4.zip` | 完整源码快照：上游 `main@cb9ed0` + 自定义连续播放身份刷新 + video_tab 详情回退 |
| `fix-for-0.2.189.patch` | 相对上游 `main@cb9ed0` 的补丁（6 个 Go 文件，含回归测试） |
| `build_android_windows.ps1` | Windows 一键构建脚本（clean + 三 ABI Go 交叉编译 + Gradle） |
| `BUILDING-WINDOWS.md` | fix4 的本地构建步骤、工具链版本、校验摘要 |
| `fix-502.patch`、`hongguo-tv-source-889dab3cb1.zip`、旧 `BUILDING-WINDOWS.md` 内容 | 旧 fix1 历史文件，仍供对照，不再是当前修复 |

> 源码快照 SHA-256：`22896a0a06f04814dcd3ad1e711ee1788b9875aa2e3c3bb68c150d639adbf22f`。通过 GitHub 网页上传，源码以 zip 保存，解压后得到 `hongguo-tv-main/` 完整目录。上游 git 历史见 [aston314/hongguo-tv](https://github.com/aston314/hongguo-tv)。

## 验证摘要

- `go test ./...` 全部通过，包括上游 PR #124 新增 resolver 测试、原目录/单剧回退测试、新增 `TestSeriesDirectoryVideoTabFallbackAfterEmptyDetailProfiles`、新增 `TestMiniReelMobileV5RefreshesIdentityAfterConfirmedEmptyChain`。
- Gradle clean 后 `:app:assembleStandardDebug` 成功；ZIP/CRC、v1/v2 签名、Manifest 通过；三 ABI 原生库与构建产物哈希一致，且均含 `myDouyinProto`、`/reading/bookapi/video_tab/multi_video_detail/v/` 和 core version。
- 真实上游实测：新播放规则下播放接口 200/1080P/range；补丁后详情接口 200、76/193 集完整。
- **未在真实电视安装验收**；本机结果不代表所有解码器/设备必过。若 fix4 后仍失败，请提供电视「播放诊断」截图（内置核心、规则版本、错误码/阶段、HTTP 状态/字节数）。

## 来源与声明

- 上游项目：[aston314/hongguo-tv](https://github.com/aston314/hongguo-tv)（GPL-3.0）
- 上游播放修复：[PR #124](https://github.com/aston314/hongguo-tv/pull/124)；签名播放规则在 [aston314/hongguo-tv-releases](https://github.com/aston314/hongguo-tv-releases) 的 `resolver-js`。
- 本仓库为社区修复快照与本地 debug 构建，不是官方发布；请遵守适用法律法规与平台条款，勿用于绕过付费或其他保护措施。
