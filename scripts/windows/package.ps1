$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot/../.."
$base = 'dist/Bloodio-Windows-x86_64'
$work = Join-Path $PWD ".build/check-$([guid]::NewGuid())"
function Run($program, [string[]]$arguments) {
    $result = Start-Process -FilePath $program -ArgumentList $arguments -PassThru -Wait
    if ($result.ExitCode -ne 0) { throw "$program exited with $($result.ExitCode)" }
}
try {
    Compress-Archive .build/portable/Bloodio "$base.zip" -Force
    Expand-Archive "$base.zip" "$work/portable"
    Run "$work/portable/Bloodio/Bloodio.exe" @('--snapshot', "`"$work/zip.png`"", 'profiles')
    Run "$work/portable/Bloodio/Bloodio.exe" @('--player-check')
    & "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" /Qp scripts/windows/Bloodio.iss
    if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed" }
    Run "$base-Setup.exe" @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/NOICONS', "/DIR=`"$work\installed`"")
    Run "$work/installed/Bloodio.exe" @('--snapshot', "`"$work/setup.png`"", 'home')
    Run "$work/installed/Bloodio.exe" @('--player-check')
    foreach ($image in 'zip.png', 'setup.png') {
        if ((Get-Item "$work/$image").Length -lt 1024) { throw "Empty snapshot: $image" }
    }
    Run "$work/installed/unins000.exe" @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART')
    if (Test-Path "$work/installed/Bloodio.exe") { throw "Uninstall failed" }
} finally {
    if (Test-Path $work) { Remove-Item -Recurse -Force $work }
}
