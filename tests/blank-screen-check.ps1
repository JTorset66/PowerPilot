# Read-only integration check for Screen saver mode and the current Windows saver.
$ErrorActionPreference = 'Stop'
$state = Join-Path $env:APPDATA 'PowerPilot\blank-screen.ini'
if (!(Test-Path $state) -or !(Select-String -LiteralPath $state -Pattern '^Ready=1$' -Quiet)) {
    throw 'Enable Screen saver mode first.'
}
$desktop = Get-ItemProperty 'HKCU:\Control Panel\Desktop'
if (!$desktop.'SCRNSAVE.EXE' -or $desktop.ScreenSaveActive -ne '1' -or [int]$desktop.ScreenSaveTimeOut -le 0) {
    throw 'Choose a screen saver and a positive wait time in Windows.'
}
"Windows screen saver $([IO.Path]::GetFileName($desktop.'SCRNSAVE.EXE')), delay $($desktop.ScreenSaveTimeOut) seconds"
$schemes = powercfg.exe /list
foreach ($plan in 'Maximum', 'Balanced', 'Battery') {
    $match = [regex]::Match(($schemes -join ' '), "([0-9a-fA-F-]{36})\s+\(PowerPilot $plan\)")
    if (!$match.Success) { throw "PowerPilot $plan is missing" }
    $guid = $match.Groups[1].Value
    foreach ($timer in 'VIDEOIDLE', 'VIDEOCONLOCK') {
        $details = powercfg.exe /qh $guid SUB_VIDEO $timer
        if ($LASTEXITCODE) { throw "Cannot read $plan $timer" }
        # The last two hexadecimal values are AC and DC, independent of UI language.
        $values = @($details | Where-Object { $_ -match '0x[0-9a-f]+\s*$' } | Select-Object -Last 2)
        if ($values.Count -ne 2 -or ($values -notmatch '0x0+\s*$')) {
            throw "$plan $timer must be Never on AC and DC"
        }
    }
    "$plan idle and locked display timers passed on AC and DC"
}
