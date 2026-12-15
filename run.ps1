param([switch]$ProfileMachine, [switch]$Cinematic, [string]$Scene, [switch]$Dev, [int]$Screen = -1, [switch]$LowSpec, [switch]$ResumeCareer, [switch]$MaxLobbyStats)
$ErrorActionPreference = 'Stop'
$enginePath = Join-Path $PSScriptRoot '..\game\tools\Godot_v4.6-stable_win64.exe'
if ($Scene -and $ResumeCareer) { throw "Choose either Scene or ResumeCareer." }
# Official release templates require project.godot beside the executable.
# Explicit development scenes still need the editor runtime's path overrides.
$template = Join-Path $env:APPDATA 'Godot\export_templates\4.6.stable\windows_release_x86_64.exe'
$fast = !$Scene -and !$Dev -and (Test-Path -LiteralPath $template)
if ($fast) {
    $enginePath = $template
    $gameArgs = @('--maximized')
} else {
    if (!(Test-Path -LiteralPath $enginePath)) { throw 'Godot 4.6 is missing from the shared game tools.' }
    $gameArgs = @('--path',('"'+$PSScriptRoot+'"'),'--maximized')
}

if ($Screen -ge 0) { $gameArgs += @('--screen', $Screen) }
if ($Scene) { $gameArgs += $Scene }
if ($Cinematic) { $gameArgs += @('--rendering-method','forward_plus') }
if ($LowSpec -and $Cinematic) { throw "Choose either LowSpec or Cinematic." }
if ($LowSpec) { $gameArgs += @('--rendering-method','mobile') }
if ($Dev -or $LowSpec -or $ResumeCareer -or $MaxLobbyStats) { $gameArgs += '--' }
if ($MaxLobbyStats) { $gameArgs += '--max-lobby-stats' }
if ($ResumeCareer) { $gameArgs += '--resume-career' }
if ($Dev) { $gameArgs += '--dev' }
if ($LowSpec) { $gameArgs += '--low-spec' }
# Give Windows a stable, game-specific audio session when running from source.
$runtimeDir = Join-Path $PSScriptRoot '.godot\runtime'
$null = New-Item -ItemType Directory -Path $runtimeDir -Force
$runtime = Join-Path $runtimeDir 'VolleyballPractice.exe'
if ($fast) { $runtime = Join-Path $PSScriptRoot 'VolleyballMatch.exe' }
if (!(Test-Path -LiteralPath $runtime) -or (Get-FileHash -LiteralPath $runtime).Hash -ne (Get-FileHash -LiteralPath $enginePath).Hash) {
    Copy-Item -LiteralPath $enginePath -Destination $runtime -Force
}
$gameProcess = Start-Process -PassThru -FilePath $runtime -ArgumentList $gameArgs -WorkingDirectory $PSScriptRoot
if ($fast) {
    try { $gameProcess.PriorityClass = 'AboveNormal' }
    catch { Write-Warning "Windows retained the default priority for this session." }
}

# In-game frame telemetry always runs. System-wide counters are diagnostic only.
if (!$ProfileMachine) { return }
$profiler = Join-Path $PSScriptRoot 'tools/profile_machine.ps1'
Start-Process pwsh.exe -WindowStyle Hidden -ArgumentList @('-NoProfile','-File',('"'+$profiler+'"'),'-GameProcessId',$gameProcess.Id)
