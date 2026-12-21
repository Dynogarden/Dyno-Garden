<#
Starts the Funky Dino World test server by itself when you log in to Windows.

    .\tools\autostart.ps1           set it up (and start the server now if none is running)
    .\tools\autostart.ps1 -Remove   stop it starting at login (a running server keeps going)

It puts a shortcut in your Startup folder that runs tools\test_server.py with
pythonw, so there's no window. To see what it's doing, open
http://localhost:8060/status or read web_build\server.log. To stop it, end
"pythonw.exe" in Task Manager (or run tools\autostart.ps1 -Stop).
#>
param([switch]$Remove, [switch]$Stop)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$link = Join-Path ([Environment]::GetFolderPath('Startup')) 'Funky Dino World test server.lnk'

function Get-ServerProcess {
    $c = Get-NetTCPConnection -LocalPort 8060 -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue }
}

if ($Stop) {
    $p = Get-ServerProcess
    if ($p) { Stop-Process -Id $p.Id -Confirm:$false; "Stopped the test server ($($p.ProcessName), process $($p.Id))." }
    else { 'No test server is running.' }
    return
}

if ($Remove) {
    if (Test-Path $link) { Remove-Item $link -Confirm:$false; 'The test server will no longer start at login.' }
    else { 'It was not set to start at login.' }
    return
}

$python = Get-Command python.exe -ErrorAction SilentlyContinue | Where-Object { $_.Source -notlike '*WindowsApps*' } | Select-Object -First 1
if (-not $python) { throw "Couldn't find Python (python.exe) on the PATH." }
$pythonw = Join-Path (Split-Path $python.Source) 'pythonw.exe'
if (-not (Test-Path $pythonw)) { throw "Couldn't find $pythonw." }

$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
$shortcut.TargetPath = $pythonw
$shortcut.Arguments = '"' + (Join-Path $root 'tools\test_server.py') + '"'
$shortcut.WorkingDirectory = $root
$shortcut.Description = 'Funky Dino World test server (port 8060)'
$shortcut.Save()
"The test server will start at login: $link"

if (Get-ServerProcess) {
    'A test server is already running on port 8060, so none was started now.'
} else {
    # Opened through Explorer, so the server isn't tied to this window: closing
    # the terminal (or the app it runs in) would otherwise end it too.
    Start-Process -FilePath "$env:WINDIR\explorer.exe" -ArgumentList ('"' + $link + '"')
    'Started it now (no window). Status: http://localhost:8060/status'
}
