# Runs an installer in a docker build step and waits for that process only.
# Not Start-Process -Wait: it also waits for every process the installer started, so one that stays
# behind in the background hangs the build.
param(
    [Parameter(Mandatory)][string]$FilePath,
    [Parameter(Mandatory)][string[]]$ArgumentList,
    [Parameter(Mandatory)][int]$TimeoutMinutes
)
$ErrorActionPreference = 'Stop'
# Load these before the installer runs: after the VS Build Tools install, this session can no longer
# load them on first use ('Write-Host' is not recognized).
Import-Module Microsoft.PowerShell.Utility, CimCmdlets

function Show-Processes {
    Get-CimInstance Win32_Process |
        Sort-Object CreationDate |
        Format-Table ProcessId, ParentProcessId, CreationDate, CommandLine -Wrap |
        Out-String -Width 200 | Write-Host
}

$name = Split-Path $FilePath -Leaf
$process = Start-Process -FilePath $FilePath -ArgumentList $ArgumentList -PassThru
# Without a handle taken while the process runs, ExitCode is empty after it exits.
$null = $process.Handle

if (-not $process.WaitForExit($TimeoutMinutes * 60000)) {
    Write-Host "$name is still running after $TimeoutMinutes minutes. Processes:"
    Show-Processes
    Get-ChildItem "$env:TEMP\dd_*.log" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime |
        Select-Object -Last 3 | ForEach-Object {
            Write-Host "----- $($_.FullName)"
            Get-Content $_.FullName -Tail 50 | Write-Host
        }
    throw "$name timed out"
}

Write-Host "$name exited with code $($process.ExitCode). Processes at exit:"
Show-Processes
# 3010 = installed, reboot required
if ($process.ExitCode -notin 0, 3010) { throw "$name failed with exit code $($process.ExitCode); see the logs in $env:TEMP" }
