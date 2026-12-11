[CmdletBinding()]
param([string]$DiscImage, [switch]$Quiet)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.IO.Compression.FileSystem
$dest=Join-Path $env:LOCALAPPDATA 'Twilit Rewired'
$partial=$null
function Show-Notice([string]$message) {
    if ($Quiet) {Write-Host $message}
    else {[void][Windows.Forms.MessageBox]::Show($message,'Rewired')}
}
function New-PlayShortcut {
    $shell=New-Object -ComObject WScript.Shell
    $link=$shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) 'Twilight Princess - Rewired.lnk'))
    $link.TargetPath="$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $link.Arguments=('-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}\Play.ps1"' -f $dest)
    $link.WorkingDirectory=$dest
    $link.IconLocation=(Join-Path $dest 'Runtime\dusklight.exe')+',0'
    $link.Save()
}
try {
    if (![Environment]::Is64BitProcess -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {throw 'This kit needs a Windows PC with a 64-bit Intel or AMD processor.'}
    if (Test-Path -LiteralPath $dest) {
        if (!(Test-Path -LiteralPath (Join-Path $dest 'rewired-installed.txt'))) {throw "Another folder already exists at $dest. Setup left it intact."}
        New-PlayShortcut
        Show-Notice 'Already installed. Use Twilight Princess - Rewired on your desktop.'
        return
    }
    if (!$DiscImage) {
        $pick=New-Object Windows.Forms.OpenFileDialog
        $pick.Title='Choose your Twilight Princess disc image'
        $pick.Filter='Twilight Princess game files|*.rvz;*.iso;*.gcm;*.wbfs;*.wia;*.ciso;*.gcz|All files|*.*'
        if ($pick.ShowDialog() -ne 'OK') {return}
        $DiscImage=$pick.FileName
    }
    $disc=Get-Item -LiteralPath $DiscImage
    $list=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'kit.json') -Raw | ConvertFrom-Json
    $needed=($list | Measure-Object bytes -Sum).Sum+$disc.Length+200MB
    if ((New-Object IO.DriveInfo([IO.Path]::GetPathRoot($dest))).AvailableFreeSpace -lt $needed) {
        throw ('Setup needs {0:N1} GB free on your Windows drive.' -f ($needed/1GB))
    }
    $partial=Join-Path $env:LOCALAPPDATA ('Rewired-setup-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
    [void][IO.Directory]::CreateDirectory($partial)
    foreach ($part in $list) {
        $file=Join-Path $PSScriptRoot $part.file
        Write-Host "Checking and installing $($part.file) ..."
        if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $part.sha256) {throw "The USB copy of $($part.file) is damaged. Copy the kit to the USB drive again."}
        $target=Join-Path $partial $part.target
        [void][IO.Directory]::CreateDirectory($target)
        [IO.Compression.ZipFile]::ExtractToDirectory($file,$target)
    }
    Write-Host 'Copying your game to this computer ...'
    [void][IO.Directory]::CreateDirectory((Join-Path $partial 'Game'))
    [IO.File]::Copy($disc.FullName,(Join-Path $partial ('Game\Twilight Princess'+$disc.Extension)))
    [IO.File]::WriteAllText((Join-Path $partial 'rewired-installed.txt'),'Windows x64 - revision 33')
    [IO.Directory]::Move($partial,$dest)
    $partial=$null
    New-PlayShortcut
    Show-Notice 'Ready. You can remove the USB drive. Plug in your PS5 controller and open Twilight Princess - Rewired on your desktop.'
} catch {
    Write-Host $_.Exception.Message
    Show-Notice $_.Exception.Message
    exit 1
} finally {
    if ($partial -and (Test-Path -LiteralPath $partial)) {Remove-Item -LiteralPath $partial -Recurse -Force}
}
