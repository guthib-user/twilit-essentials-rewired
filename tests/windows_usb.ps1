# Exercise the shipped installer with a disposable profile on a Windows runner.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$testRoot=Join-Path $env:RUNNER_TEMP 'Rewired setup check'
$env:LOCALAPPDATA=Join-Path $testRoot 'Local'
$contents=Join-Path $testRoot 'contents'
$data=Join-Path $testRoot 'USB with spaces\Data'
foreach ($dir in ($env:LOCALAPPDATA,$contents,$data)) {[void][IO.Directory]::CreateDirectory($dir)}
Copy-Item -LiteralPath 'deploy/windows/Install.ps1' -Destination $data
Copy-Item -LiteralPath 'deploy/windows/Play.ps1' -Destination $contents
$archive=Join-Path $data 'Rewired.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($contents,$archive)
$manifest=@{file='Rewired.zip';target='.';sha256=(Get-FileHash -LiteralPath $archive).Hash;bytes=(Get-Item $archive).Length}
ConvertTo-Json -InputObject @($manifest) | Set-Content (Join-Path $data 'kit.json')
$disc=Join-Path $testRoot 'Sample (installer test).rvz'
[IO.File]::WriteAllText($disc,'Installer test fixture')
$script=Join-Path $data 'Install.ps1'
$installed=Join-Path $env:LOCALAPPDATA 'Twilit Rewired'
$original=$manifest.sha256
$manifest.sha256='damaged'
ConvertTo-Json -InputObject @($manifest) | Set-Content (Join-Path $data 'kit.json')
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -DiscImage $disc -Quiet
if ($LASTEXITCODE -ne 1 -or (Test-Path $installed)) {throw 'Damaged kit was accepted'}
$manifest.sha256=$original
ConvertTo-Json -InputObject @($manifest) | Set-Content (Join-Path $data 'kit.json')
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -DiscImage $disc -Quiet
if ($LASTEXITCODE -or !(Test-Path "$installed\rewired-installed.txt")) {throw 'Fresh install failed'}
if ((Get-FileHash $disc).Hash -ne (Get-FileHash "$installed\Game\Twilight Princess.rvz").Hash) {throw 'Game copy mismatch'}
$shortcut=(New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) 'Twilight Princess - Rewired.lnk'))
if (!$shortcut.Arguments.Contains("$installed\Play.ps1")) {throw 'Wrong shortcut target'}
[IO.File]::WriteAllText("$installed\save sentinel.txt",'keep')
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -DiscImage $disc -Quiet
if ($LASTEXITCODE -or !(Test-Path "$installed\save sentinel.txt")) {throw 'Repeat install lost local data'}
Add-Type -Path (Resolve-Path deploy/windows/Controller.cs)
[RewiredPad]::Prepare((Resolve-Path runtime),$testRoot,(Join-Path $testRoot 'controller preset'))
Write-Host 'Passed corrupt media, clean install, disc copy, desktop shortcut, repeat install and SDL initialization.'
