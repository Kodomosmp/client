# Zenith Launcher installer
# Usage (PowerShell):  irm https://raw.githubusercontent.com/Kodomosmp/client/main/install.ps1 | iex

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# ---- change these 2 lines ----
$Owner = 'Kodomosmp'     # your GitHub username
$Repo  = 'client'        # your repo name
# ------------------------------

$AssetName  = 'ZenithLauncher-Windows.zip'
$InstallDir = Join-Path $env:LOCALAPPDATA 'ZenithLauncher'
$TmpZip     = Join-Path $env:TEMP $AssetName

Write-Host '== Zenith Launcher installer ==' -ForegroundColor Magenta

# Find the zip in the latest GitHub Release
$api     = "https://api.github.com/repos/$Owner/$Repo/releases/latest"
$release = Invoke-RestMethod -Uri $api -Headers @{ 'User-Agent' = 'ZenithInstaller' }
$asset   = $release.assets | Where-Object { $_.name -eq $AssetName } | Select-Object -First 1
if (-not $asset) { throw "Could not find $AssetName in the latest release ($($release.tag_name))." }

Write-Host "Downloading $($release.tag_name) ($([math]::Round($asset.size / 1MB, 1)) MB)..."
$ProgressPreference = 'SilentlyContinue'   # makes Invoke-WebRequest much faster
Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $TmpZip -UseBasicParsing

# Close a running launcher so files can be replaced
Get-Process -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path.StartsWith($InstallDir, 'OrdinalIgnoreCase') } |
    Stop-Process -Force -ErrorAction SilentlyContinue

Write-Host "Installing to $InstallDir ..."
if (Test-Path $InstallDir) { Remove-Item $InstallDir -Recurse -Force }
Expand-Archive -Path $TmpZip -DestinationPath $InstallDir -Force
Remove-Item $TmpZip -Force

# Find the launcher exe (works even if the zip has a subfolder inside)
$exe = Get-ChildItem $InstallDir -Recurse -Filter '*.exe' |
       Where-Object { $_.Name -like '*Zenith*' } | Select-Object -First 1
if (-not $exe) { $exe = Get-ChildItem $InstallDir -Recurse -Filter '*.exe' | Select-Object -First 1 }
if (-not $exe) { throw 'No .exe found inside the zip.' }

# Desktop + Start menu shortcuts
$shell = New-Object -ComObject WScript.Shell
foreach ($dir in @([Environment]::GetFolderPath('Desktop'),
                   (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'))) {
    $lnk = $shell.CreateShortcut((Join-Path $dir 'Zenith Launcher.lnk'))
    $lnk.TargetPath       = $exe.FullName
    $lnk.WorkingDirectory = $exe.DirectoryName
    $lnk.IconLocation     = $exe.FullName
    $lnk.Save()
}

Write-Host 'Done! Starting Zenith Launcher...' -ForegroundColor Green
Start-Process -FilePath $exe.FullName -WorkingDirectory $exe.DirectoryName
