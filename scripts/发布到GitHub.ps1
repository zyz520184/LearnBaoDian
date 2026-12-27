# 学习宝典 - 发版同步到 GitHub
# 用法示例：
#   .\发布到GitHub.ps1 -Version 1.0.6 -Apk "D:\包\学习宝典-1.0.6-android.apk" -Hap "D:\包\学习宝典-1.0.6-鸿蒙调试包.hap" -Notes "修复续期提示"
# 只传一个平台也行，另一个参数留空即可。
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$Apk = "",
    [string]$Hap = "",
    [string]$Notes = "",
    [switch]$Draft
)

$ErrorActionPreference = "Stop"
$gh     = "D:\DevTools\gh\bin\gh.exe"
$owner  = "zyz520184"
$repo   = "LearnBaoDian"
$dist   = Join-Path $PSScriptRoot "dist"
$tag    = "v$Version"

if (-not (Test-Path $gh)) { throw "找不到 gh.exe：$gh" }
if (-not (Test-Path $dist)) { New-Item -ItemType Directory -Path $dist -Force | Out-Null }

$files = @()
function Publish-Asset($src, $suffix) {
    if ([string]::IsNullOrWhiteSpace($src)) { return }
    if (-not (Test-Path $src)) { throw "找不到安装包：$src" }
    $ext  = [IO.Path]::GetExtension($src)
    $dest = Join-Path $dist ("LearnBaoDian-$Version-" + $suffix + $ext)
    Copy-Item -LiteralPath $src -Destination $dest -Force
    $h = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
    $size = (Get-Item -LiteralPath $dest).Length
    Write-Host ("  {0}  {1} 字节  sha256={2}" -f (Split-Path $dest -Leaf), $size, $h)
    return $dest
}

Write-Host "准备上传 v$Version ..."
if ($Apk) { $a = Publish-Asset $Apk "android"; $files += $a }
if ($Hap) { $b = Publish-Asset $Hap "harmony"; $files += $b }
if ($files.Count -eq 0) { throw "没指定任何安装包（-Apk / -Hap）" }

if ([string]::IsNullOrWhiteSpace($Notes)) { $Notes = "版本 $Version" }

$body = @"
## 学习宝典 v$Version

$Notes

### 安装方式
- 安卓：安装 `LearnBaoDian-$Version-android.apk`，已装旧版可在应用内自动更新，无需卸载。
- 鸿蒙：下载 `LearnBaoDian-$Version-harmony.hap`，用轻启·安装器在本机签装（需登录华为开发者账号）。

### 校验
$(($files | ForEach-Object { "- ``$(Split-Path $_ -Leaf)``  " + (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash }) -join "`n")
"@

$notesFile = Join-Path $env:TEMP "gh-release-notes-$Version.md"
[IO.File]::WriteAllText($notesFile, $body, (New-Object Text.UTF8Encoding $false))

$createArgs = @("release", "create", $tag, "--repo", "$owner/$repo", "--title", "学习宝典 v$Version", "--notes-file", $notesFile)
if ($Draft) { $createArgs += "--draft" }
$createArgs += $files

Write-Host "创建 Release $tag 并上传 ..."
& $gh @createArgs
if ($LASTEXITCODE -ne 0) { throw "gh release create 失败，退出码 $LASTEXITCODE" }

Write-Host "校验线上附件 ..."
& $gh release view $tag --repo "$owner/$repo" --json tagName,name,assets,url | Out-Host

$url = "https://github.com/$owner/$repo/releases/tag/$tag"
Write-Host ""
Write-Host "完成：$url"
Write-Host "加速下载前缀（国内打不开时加在链接前）：https://gh-proxy.com/"
foreach ($f in $files) {
    $n = Split-Path $f -Leaf
    Write-Host "  https://github.com/$owner/$repo/releases/download/$tag/$n"
    Write-Host "  https://gh-proxy.com/https://github.com/$owner/$repo/releases/download/$tag/$n"
}
