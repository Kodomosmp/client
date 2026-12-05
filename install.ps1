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
$curl = Get-Command curl.exe -ErrorAction SilentlyContinue
if ($curl) {
    # curl.exe ships with Windows 10/11: fast and shows a progress bar
    & $curl.Source -L --fail --progress-bar -o $TmpZip $asset.browser_download_url
    if ($LASTEXITCODE -ne 0) { throw "Download failed (curl exit code $LASTEXITCODE)." }
} else {
    $ProgressPreference = 'SilentlyContinue'   # makes Invoke-WebRequest much faster
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $TmpZip -UseBasicParsing
}

# Close a running launcher (and its WebView2 helper processes) so files can be replaced
Write-Host 'Closing Zenith Launcher if it is running...'
Get-Process -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path.StartsWith($InstallDir, 'OrdinalIgnoreCase') } |
    Stop-Process -Force -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -and $_.CommandLine.IndexOf($InstallDir, [StringComparison]::OrdinalIgnoreCase) -ge 0 } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 2

# Extract to a temp folder first, then copy over the install folder.
# Files the launcher made itself (settings, WebView cache, instances) are kept.
Write-Host "Installing to $InstallDir ..."
$Stage = Join-Path $env:TEMP ('ZenithStage_' + [guid]::NewGuid().ToString('N'))
Expand-Archive -Path $TmpZip -DestinationPath $Stage -Force
New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null

$copied = $false
for ($i = 1; $i -le 5 -and -not $copied; $i++) {
    try {
        Copy-Item -Path (Join-Path $Stage '*') -Destination $InstallDir -Recurse -Force -ErrorAction Stop
        $copied = $true
    } catch {
        Write-Host "Files still in use, retrying ($i/5)..." -ForegroundColor Yellow
        Start-Sleep -Seconds 2
    }
}
Remove-Item $Stage -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item $TmpZip -Force -ErrorAction SilentlyContinue
if (-not $copied) { throw 'Could not replace launcher files. Close Zenith Launcher completely and run this again.' }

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
