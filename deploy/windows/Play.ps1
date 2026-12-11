$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
$root = $PSScriptRoot
$runtime = Join-Path $root 'Runtime'
$profile = Join-Path $root 'Profile'
$configPath = Join-Path $profile 'config.json'
$mutex = New-Object Threading.Mutex($false, 'Local\TwilitRewiredPlayer')
$owned = $false
try {
    try { $owned = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned = $true }
    if (!$owned) { throw 'Rewired is already running. Switch to its game window.' }
    $disc = Get-ChildItem -LiteralPath (Join-Path $root 'Game') -File | Select-Object -First 1
    if (!$disc) { throw 'Your disc image is missing. Copy your Twilight Princess game file into the Game folder beside Play.ps1.' }
    $cfg = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $prefix = 'mod.com_dusklight_twilit__essentials.'
    $modern = $cfg.'mod.local_twilit__rewired_controls.modern-controls'
    $keys = @{collectionAdvancedDpadItems=$false; collectionAdvancedScreen=$true; customZButtonEnabled=$true}
    $statePath = Join-Path $root 'Menu mode.json'
    $state = if (Test-Path -LiteralPath $statePath) { Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json } else {
        [pscustomobject]@{modern=$true; baseline=[pscustomobject]@{collectionAdvancedDpadItems=$true;collectionAdvancedScreen=$true;customZButtonEnabled=$null}}
    }
    if ($modern -and !$state.modern) {
        foreach ($k in $keys.Keys) { $state.baseline.$k = $cfg.($prefix+$k) }
    }
    $changed = $false
    if ($modern -or $state.modern) {
        foreach ($k in $keys.Keys) {
            $name=$prefix+$k
            $value=if ($modern) {$keys[$k]} else {$state.baseline.$k}
            if ($null -eq $value) { if ($cfg.PSObject.Properties[$name]) {$cfg.PSObject.Properties.Remove($name);$changed=$true} }
            elseif ($cfg.$name -ne $value) { $cfg | Add-Member NoteProperty $name $value -Force; $changed=$true }
        }
    }
    if ($changed) {
        [IO.File]::WriteAllText("$configPath.tmp",($cfg|ConvertTo-Json -Depth 20))
        [IO.File]::Replace("$configPath.tmp",$configPath,"$configPath.bak")
    }
    $state.modern=$modern
    [IO.File]::WriteAllText("$statePath.tmp",($state|ConvertTo-Json))
    if (Test-Path -LiteralPath $statePath) {[IO.File]::Replace("$statePath.tmp",$statePath,"$statePath.bak")}
    else {[IO.File]::Move("$statePath.tmp",$statePath)}
    if ($modern) {
        Add-Type -Path (Join-Path $root 'Controller.cs')
        [RewiredPad]::Prepare($runtime,$profile,(Join-Path $root 'Controls\modern.controller'))
    }
    $game = Start-Process -FilePath (Join-Path $runtime 'dusklight.exe') -WorkingDirectory $runtime -ArgumentList ('--user-dir "{0}" "{1}"' -f $profile,$disc.FullName) -PassThru -Wait
    if ($game.ExitCode -ne 0) { throw ("Dusklight closed with code {0}. Its logs are in your Dusklight logs folder." -f $game.ExitCode) }
} catch {
    [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Twilight Princess - Rewired')
    exit 1
} finally {
    if ($owned) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
