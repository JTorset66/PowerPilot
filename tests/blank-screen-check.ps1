# Read-only integration check. Select Blank & stay on in the tray app first.
$ErrorActionPreference = 'Stop'
$state = Join-Path $env:APPDATA 'PowerPilot\blank-screen.ini'
if (!(Test-Path $state) -or !(Select-String -LiteralPath $state -Pattern '^Ready=1$' -Quiet)) {
    throw 'Select Blank & stay on first.'
}
$desktop = Get-ItemProperty 'HKCU:\Control Panel\Desktop'
if ($desktop.'SCRNSAVE.EXE' -notlike '*\scrnsave.scr' -or $desktop.ScreenSaveActive -ne '1' -or [int]$desktop.ScreenSaveTimeOut -le 0) {
    throw 'Windows Blank screen saver is not active with a positive delay.'
}
"Blank screen saver delay $($desktop.ScreenSaveTimeOut) seconds"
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
