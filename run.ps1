param([switch]$ProfileMachine, [switch]$Cinematic, [string]$Scene, [switch]$Dev, [int]$Screen = -1)
$ErrorActionPreference = 'Stop'
$enginePath = Join-Path $PSScriptRoot '..\game\tools\Godot_v4.6-stable_win64.exe'
if (!(Test-Path -LiteralPath $enginePath)) { throw 'Godot 4.6 is missing from the shared game tools.' }
$gameArgs = @('--path',('"'+$PSScriptRoot+'"'),'--maximized')

if ($Screen -ge 0) { $gameArgs += @('--screen', $Screen) }
if ($Scene) { $gameArgs += $Scene }
if ($Cinematic) { $gameArgs += @('--rendering-method','forward_plus') }
if ($Dev) { $gameArgs += @("--","--dev") }
# Give Windows a stable, game-specific audio session when running from source.
$runtimeDir = Join-Path $PSScriptRoot '.godot\runtime'
$null = New-Item -ItemType Directory -Path $runtimeDir -Force
$runtime = Join-Path $runtimeDir 'VolleyballPractice.exe'
if (!(Test-Path -LiteralPath $runtime) -or (Get-FileHash -LiteralPath $runtime).Hash -ne (Get-FileHash -LiteralPath $enginePath).Hash) {
    Copy-Item -LiteralPath $enginePath -Destination $runtime -Force
}
$gameProcess = Start-Process -PassThru -FilePath $runtime -ArgumentList $gameArgs -WorkingDirectory $PSScriptRoot

# Keep live input and simulation responsive when background jobs are busy.
if (!$gameProcess.HasExited) {
    try { $gameProcess.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::AboveNormal }
    catch { Write-Warning "Could not raise game scheduling priority. Continuing at normal priority." }
}

# In-game frame telemetry always runs. System-wide counters are diagnostic only.
if (!$ProfileMachine) { return }
$profiler = Join-Path $PSScriptRoot 'tools/profile_machine.ps1'
Start-Process pwsh.exe -WindowStyle Hidden -ArgumentList @('-NoProfile','-File',('"'+$profiler+'"'),'-GameProcessId',$gameProcess.Id)
