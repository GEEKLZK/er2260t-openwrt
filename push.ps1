# 把本目录推送到 GitHub
#
# 用法:
#   .\push.ps1 -RepoUrl https://github.com/你的用户名/er2260t-openwrt.git -Token ghp_xxx
#   .\push.ps1 -RepoUrl https://github.com/你的用户名/er2260t-openwrt.git     # 凭据助手已就绪时
#
# Token 需要 repo + workflow 权限（Settings → Developer settings → Tokens (classic)）
# 推完 origin 会被改回不含 token 的干净地址。

param(
    [Parameter(Mandatory = $true)][string]$RepoUrl,
    [string]$Token = "",
    [string]$Branch = "main",
    [string]$UserName = "TL-ER2260T Builder",
    [string]$UserEmail = "builder@users.noreply.github.com"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$git = "C:\Program Files\Git\cmd\git.exe"

# ---- 1) 初始化（必须先做，否则 git config --local 报 "not in a git directory"）----
if (-not (Test-Path (Join-Path $PSScriptRoot ".git"))) {
    & $git init -b $Branch
    if ($LASTEXITCODE -ne 0) { throw "git init 失败" }
}

# ---- 2) 本机 TLS：Schannel 报 SEC_E_NO_CREDENTIALS，必须走 OpenSSL ----
& $git config http.sslBackend openssl

# ---- 3) 提交者身份 ----
& $git config user.name  $UserName
& $git config user.email $UserEmail

# ---- 4) 提交 ----
& $git add -A
if ($LASTEXITCODE -ne 0) { throw "git add 失败" }
& $git commit --allow-empty -m "init: TL-ER2260T GitHub Actions build"
if ($LASTEXITCODE -ne 0) { throw "git commit 失败" }

# ---- 5) 推送 ----
if ($Token) {
    $authUrl = $RepoUrl -replace '^https://', "https://x-access-token:$Token@"
    & $git push $authUrl "HEAD:$Branch"
    if ($LASTEXITCODE -ne 0) {
        throw "推送失败：请检查 token 权限(repo+workflow)、仓库是否已创建、以及用户名是否匹配"
    }
    & $git remote remove origin
    & $git remote add origin $RepoUrl
} else {
    & $git remote remove origin
    & $git remote add origin $RepoUrl
    & $git push -u origin $Branch
    if ($LASTEXITCODE -ne 0) {
        throw "推送失败：请检查凭据、仓库是否存在"
    }
}

$web = $RepoUrl -replace '\.git$', ''
Write-Host ""
Write-Host "推送完成 ✔" -ForegroundColor Green
Write-Host "下一步：打开 $web/actions" -ForegroundColor Cyan
Write-Host "  → 选择 'Build OpenWrt · TP-Link TL-ER2260T' → Run workflow → Run workflow" -ForegroundColor Cyan
Write-Host "  （source 留空即可，会自动挑选带 tl-er2260t 设备定义的源码）" -ForegroundColor Cyan
