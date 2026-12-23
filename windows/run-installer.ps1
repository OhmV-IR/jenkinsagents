# Runs an installer in a docker build step and waits for that process only.
# Not Start-Process -Wait: it also waits for every process the installer started, so one that stays
# behind in the background hangs the build.
param(
    [Parameter(Mandatory)][string]$FilePath,
    [Parameter(Mandatory)][string[]]$ArgumentList,
    [Parameter(Mandatory)][int]$TimeoutMinutes
)
$ErrorActionPreference = 'Stop'
# After the VS Build Tools install, this session can fail to load modules and DLLs it has not used yet
# ('Write-Host' is not recognized; then, from Write-Host, unable to load iphlpapi.dll). So load the
# modules first, and print with [Console]::WriteLine.
Import-Module Microsoft.PowerShell.Utility, CimCmdlets

function Show-Processes {
    Get-CimInstance Win32_Process |
        Sort-Object CreationDate |
        Format-Table ProcessId, ParentProcessId, CreationDate, CommandLine -Wrap |
        Out-String -Width 200 | ForEach-Object { [Console]::WriteLine($_) }
}

$name = Split-Path $FilePath -Leaf
$process = Start-Process -FilePath $FilePath -ArgumentList $ArgumentList -PassThru
# Without a handle taken while the process runs, ExitCode is empty after it exits.
$null = $process.Handle

if (-not $process.WaitForExit($TimeoutMinutes * 60000)) {
    [Console]::WriteLine("$name is still running after $TimeoutMinutes minutes. Processes:")
    Show-Processes
    Get-ChildItem "$env:TEMP\dd_*.log" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime |
        Select-Object -Last 3 | ForEach-Object {
            [Console]::WriteLine("----- $($_.FullName)")
            Get-Content $_.FullName -Tail 50 | ForEach-Object { [Console]::WriteLine($_) }
        }
    throw "$name timed out"
}

[Console]::WriteLine("$name exited with code $($process.ExitCode)")
# 3010 = installed, reboot required
if ($process.ExitCode -notin 0, 3010) { throw "$name failed with exit code $($process.ExitCode); see the logs in $env:TEMP" }
