#requires -Version 5.1
<#
.SYNOPSIS
Build the 502 + continuous-playback fixed standard debug Android APK on Windows x64.

.DESCRIPTION
Expected toolchain layout (all installed under E:\hg-toolchain by the previous session):
  jdk\zulu17.62.17-ca-jdk17.0.17-win_x64
  go-root\go\bin\go.exe
  gradle-root\gradle-8.13\bin\gradle.bat
  android-sdk\{platforms\android-36,build-tools\35.0.0,ndk\27.2.12479018}
Defaults use E:\hg-toolchain and the short-path junction E:\hg-src pointing to the source snapshot.
The script only sets environment variables for its own process. It performs a clean Gradle build
so AGP's incremental packager cannot leave stale local-entry gaps from previous APKs.
#>
[CmdletBinding()]
param(
    [string]$ToolchainRoot = 'E:\hg-toolchain',
    [string]$SourceRoot = 'E:\hg-src',
    [string]$CoreVersion = '0.2.189-502fix4-cb9ed0ef64',
    [string]$OutputApk = '',
    [switch]$SkipGoTests
)

$ErrorActionPreference = 'Stop'
if (-not $OutputApk) {
    $OutputApk = Join-Path $PSScriptRoot '..\dist\hongguo-tv-0.2.189-502fix4-debug.apk'
}

function Require-File([string]$Path, [string]$Label) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Missing ${Label}: $Path" }
    return (Resolve-Path -LiteralPath $Path).Path
}
function Require-Dir([string]$Path, [string]$Label) {
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { throw "Missing ${Label}: $Path" }
    return (Resolve-Path -LiteralPath $Path).Path
}

$ToolchainRoot = Require-Dir $ToolchainRoot 'toolchain root'
$SourceRoot = Require-Dir $SourceRoot 'source root'
$jdk = Require-Dir (Join-Path $ToolchainRoot 'jdk\zulu17.62.17-ca-jdk17.0.17-win_x64') 'JDK 17'
$go = Require-File (Join-Path $ToolchainRoot 'go-root\go\bin\go.exe') 'Go 1.25.5'
$gradle = Require-File (Join-Path $ToolchainRoot 'gradle-root\gradle-8.13\bin\gradle.bat') 'Gradle 8.13'
$sdk = Require-Dir (Join-Path $ToolchainRoot 'android-sdk') 'Android SDK'
$ndkBin = Require-Dir (Join-Path $sdk 'ndk\27.2.12479018\toolchains\llvm\prebuilt\windows-x86_64\bin') 'Android NDK 27.2.12479018'
Require-Dir (Join-Path $sdk 'platforms\android-36') 'Android SDK Platform 36'
Require-Dir (Join-Path $sdk 'build-tools\35.0.0') 'Android Build-Tools 35.0.0'

if (-not (Test-Path -LiteralPath (Join-Path $SourceRoot 'core\cmd\hongguotv\series_directory.go') -PathType Leaf)) {
    throw "SourceRoot does not look like hongguo-tv source: $SourceRoot"
}

$env:JAVA_HOME = $jdk
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
$env:ANDROID_USER_HOME = Join-Path $ToolchainRoot 'android-user'
$env:GRADLE_USER_HOME = Join-Path $ToolchainRoot 'gradle-home'
$env:HONGGUO_CORE_VERSION = $CoreVersion
$env:GRADLE_OPTS = '-Xmx3g -Dfile.encoding=UTF-8'
$env:GO111MODULE = 'on'
$env:GOTOOLCHAIN = 'local'
$env:GOPROXY = 'https://goproxy.cn,direct'
$env:GOCACHE = Join-Path $ToolchainRoot 'go-cache'
$env:GOPATH = Join-Path $ToolchainRoot 'gopath'
$env:Path = "$(Split-Path -Parent $go);$jdk\bin;$(Join-Path $ToolchainRoot 'gradle-root\gradle-8.13\bin');" + $env:Path

New-Item -ItemType Directory -Force -Path $env:ANDROID_USER_HOME, $env:GRADLE_USER_HOME, $env:GOCACHE, $env:GOPATH | Out-Null

Push-Location $SourceRoot
try {
    & $go version
    if ($LASTEXITCODE -ne 0) { throw 'go version failed' }

    if (-not $SkipGoTests) {
        Write-Host '== Go full test suite ==' -ForegroundColor Cyan
        & $go test ./...
        if ($LASTEXITCODE -ne 0) { throw 'go test ./... failed' }
    }

    Write-Host '== Cross-compile Go core for three Android ABIs ==' -ForegroundColor Cyan
    $targets = @(
        @{ Abi = 'arm64-v8a';   Arch = 'arm64'; Clang = 'aarch64-linux-android23-clang.cmd';  GoArm = $null },
        @{ Abi = 'armeabi-v7a'; Arch = 'arm';   Clang = 'armv7a-linux-androideabi23-clang.cmd'; GoArm = '7' },
        @{ Abi = 'x86_64';      Arch = 'amd64'; Clang = 'x86_64-linux-android23-clang.cmd';    GoArm = $null }
    )
    foreach ($target in $targets) {
        $relativeOut = "android\app\src\main\jniLibs\$($target.Abi)\libhongguotv.so"
        $absoluteOut = Join-Path $SourceRoot $relativeOut
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $absoluteOut) | Out-Null
        $env:GOOS = 'android'
        $env:GOARCH = $target.Arch
        $env:CGO_ENABLED = '1'
        $env:CC = Join-Path $ndkBin $target.Clang
        if ($target.GoArm) { $env:GOARM = $target.GoArm } else { Remove-Item Env:GOARM -ErrorAction SilentlyContinue }
        Write-Host "  $($target.Abi) ($($target.Arch))"
        & $go build -trimpath -buildmode=pie -ldflags "-s -w -X main.version=$CoreVersion" -o $absoluteOut ./core/cmd/hongguotv
        if ($LASTEXITCODE -ne 0) { throw "$($target.Abi) Go core build failed" }
    }

    Write-Host '== Gradle clean ==' -ForegroundColor Cyan
    & $gradle --no-daemon --max-workers=1 --console=plain -p android :app:clean
    if ($LASTEXITCODE -ne 0) { throw 'Gradle clean failed' }

    Write-Host '== Gradle assembleStandardDebug ==' -ForegroundColor Cyan
    & $gradle --no-daemon --max-workers=1 --console=plain -p android :app:assembleStandardDebug
    if ($LASTEXITCODE -ne 0) { throw 'Gradle build failed' }

    $built = Join-Path $SourceRoot 'android\app\build\outputs\apk\standard\debug\app-standard-debug.apk'
    $built = Require-File $built 'Gradle APK output'
    $outputDir = Split-Path -Parent $OutputApk
    New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
    Copy-Item -LiteralPath $built -Destination $OutputApk -Force
    $hash = (Get-FileHash -LiteralPath $OutputApk -Algorithm SHA256).Hash.ToLowerInvariant()
    Write-Host ''
    Write-Host "APK: $OutputApk"
    Write-Host "Size: $((Get-Item -LiteralPath $OutputApk).Length) bytes"
    Write-Host "SHA256: $hash"
} finally {
    Pop-Location
}
