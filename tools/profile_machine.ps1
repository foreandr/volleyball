param([int]$GameProcessId = 0, [int]$Seconds = 300)
# With a game PID, follow that instance. Without one, capture a machine baseline.
$dir = Join-Path $env:APPDATA 'Godot/app_userdata/Volleyball/interaction_logs'
[IO.Directory]::CreateDirectory($dir) | Out-Null
$path = Join-Path $dir $(if ($GameProcessId) {'machine_last_5_minutes.json'} else {'machine_baseline.json'})
$utf8 = New-Object Text.UTF8Encoding($false)
$rows = New-Object Collections.Queue
$deadline = [datetime]::UtcNow.AddSeconds($Seconds)
$cores = [Environment]::ProcessorCount
$gameProcess = $null
$previousCycles = $null
$lastIncident = 0L
$incidentSlot = 0
$frameLog = Join-Path $dir "performance_last_5_minutes.json"
if ($GameProcessId) {
 $gameProcess = Get-Process -Id $GameProcessId -ErrorAction Stop
 # The initial Windows thread generally hosts the Godot main loop. Keep its identity explicit.
 $gameProcess.Refresh()
 $initialThreadId = ($gameProcess.Threads | Sort-Object StartTime | Select-Object -First 1).Id
 $threadClock = [Diagnostics.Stopwatch]::StartNew()
 $previousThreadCpu = $null
 Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class VolleyballCycleCounter { [DllImport("kernel32.dll")] public static extern bool QueryProcessCycleTime(IntPtr process, out ulong cycles); }'
}
$counters = @('\Processor(*)\% Processor Time','\Memory\Available MBytes','\Memory\Pages Input/sec',
 '\PhysicalDisk(_Total)\Disk Bytes/sec','\PhysicalDisk(_Total)\Avg. Disk sec/Transfer',
 '\Process(*)\% Processor Time','\Process(*)\ID Process','\Process(*)\Working Set - Private','\Process(*)\IO Data Bytes/sec')
$clockCounters = @('\Processor Information(_Total)\% Processor Performance','\Processor Information(_Total)\Processor Frequency')
$clockSet = Get-Counter -ListSet 'Processor Information' -ErrorAction SilentlyContinue
if ($clockSet) {
 $counters += $clockCounters
 foreach ($counter in '% Performance Limit','Performance Limit Flags','% DPC Time','% Interrupt Time') {
  if ($clockSet.Counter -contains "\Processor Information(*)\$counter") {
   $counters += "\Processor Information(_Total)\$counter"
  }
 }
}
$gpu = '\GPU Engine(*)\Utilization Percentage'
if (Get-Counter -ListSet 'GPU Engine' -ErrorAction SilentlyContinue) { $counters += $gpu }
Get-Counter -Counter $counters -SampleInterval 5 -Continuous -ErrorAction SilentlyContinue | ForEach-Object {
 if ($gameProcess -and $gameProcess.HasExited) { exit }
 $procs = @{}
 $engines = @{}
 $system = @{}
 if ($gameProcess) {
  $gameProcess.Refresh()
  $thread = $gameProcess.Threads | Where-Object Id -eq $initialThreadId | Select-Object -First 1
  if ($thread) {
   try {
    $cpu = $thread.TotalProcessorTime.TotalMilliseconds
    $wall = $threadClock.Elapsed.TotalMilliseconds
    if ($null -ne $previousThreadCpu -and $wall -gt $previousThreadWall) {
     $system.initial_thread_id = $initialThreadId
     $system.initial_thread_cpu_ms = [math]::Round($cpu-$previousThreadCpu,2)
     $system.thread_sample_wall_ms = [math]::Round($wall-$previousThreadWall,2)
    }
    $previousThreadCpu = $cpu
    $previousThreadWall = $wall
   } catch [InvalidOperationException] { }
  }
  [uint64]$cycles = 0
  if ([VolleyballCycleCounter]::QueryProcessCycleTime($gameProcess.Handle,[ref]$cycles)) {
   if ($null -ne $previousCycles) { $system.game_cpu_cycles_since_sample = $cycles - $previousCycles }
   $previousCycles = $cycles
  }
 }
 $perCore = @()
 foreach ($sample in $_.CounterSamples) {
  if ($sample.Status -notin 0,1) { continue }
  $value = $sample.CookedValue
  $name = $sample.InstanceName
  switch -Wildcard ($sample.Path) {
   '*\process(*)\*' {
    if ($name -in '_total','idle') { continue }
    if (!$procs.ContainsKey($name)) { $procs[$name] = @{name=$name} }
    $p = $procs[$name]
    switch ($sample.Path.Split('\')[-1]) {
     'id process' { $p.pid = [int]$value }
     '% processor time' { $p.cpu_pct = [math]::Round($value/$cores,1) }
     'working set - private' { $p.private_ws_mb = [math]::Round($value/1MB) }
     'io data bytes/sec' { $p.io_mb_s = [math]::Round($value/1MB,2) }
    }
   }
   '*\processor(*)\*' {
    if ($name -eq '_total') { $system.cpu_pct = [math]::Round($value,1) } else { $perCore += $value }
   }
   '*\gpu engine(*)\*' {
    if ($value -gt 0 -and $name -match 'pid_(\d+)_(.+_eng_\d+)_engtype_(.+)') {
     $engine = $Matches[2] + '_' + $Matches[3]
     $engines[$engine] += $value
     if ([int]$Matches[1] -eq $GameProcessId) {
      $system.game_busiest_gpu_engine_pct = [math]::Round([math]::Max([double]$system.game_busiest_gpu_engine_pct,$value),1)
     }
    }
   }
   '*processor information(_total)\% processor performance' { $system.processor_performance_pct = [math]::Round($value,1) }
   '*processor information(_total)\processor frequency' { $system.processor_frequency_mhz = [int]$value }
   '*processor information(_total)\% performance limit' { $system.processor_limit_pct = [math]::Round($value,1) }
   '*processor information(_total)\performance limit flags' { $system.processor_limit_flags = [int64]$value }
   '*processor information(_total)\% dpc time' { $system.driver_dpc_pct = [math]::Round($value,2) }
   '*processor information(_total)\% interrupt time' { $system.interrupt_pct = [math]::Round($value,2) }
   '*available mbytes' { $system.available_mb = [int]$value }
   '*pages input/sec' { $system.pages_in_s = [math]::Round($value,1) }
   '*disk bytes/sec' { $system.disk_mb_s = [math]::Round($value/1MB,2) }
   '*avg. disk sec/transfer' { $system.disk_latency_ms = [math]::Round($value*1000,2) }
  }
 }
 if ($perCore.Count) { $system.busiest_core_pct = [math]::Round(($perCore | Measure-Object -Maximum).Maximum,1) }
 $top = @{}
 foreach ($metric in 'cpu_pct','io_mb_s','private_ws_mb') {
  $top[$metric] = @($procs.Values | Sort-Object { $_[$metric] } -Descending | Select-Object -First 5)
 }
 $now = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
 $row = @{unix_ms=$now;system=$system;top=$top;gpu_engines=$engines;game_pid=$GameProcessId}
 $rows.Enqueue($row)
 while ($rows.Count -and $now-$rows.Peek().unix_ms -gt 300000) { $null=$rows.Dequeue() }
 $tmp = "$path.$PID.tmp"
 [IO.File]::WriteAllText($tmp,(ConvertTo-Json -InputObject @($rows.ToArray()) -Depth 7 -Compress),$utf8)
 [IO.File]::Move($tmp,$path,$true)
 # Preserve three recent focused slow-play captures independently of the live rolling files.
 if ($GameProcessId -and $now-$lastIncident -ge 60000 -and [IO.File]::Exists($frameLog)) {
  try {
   $rawFrames = [IO.File]::ReadAllText($frameLog)
   $latest = (ConvertFrom-Json -InputObject $rawFrames).latest
   if ($latest.pid -eq $GameProcessId -and $latest.focused -and
       [math]::Abs($now-$latest.unix_ms) -lt 12000 -and $latest.frames -gt 0 -and
       $latest.elapsed_ms/$latest.frames -gt 25) {
    $incident = Join-Path $dir "slow_play_$incidentSlot.json"
    $payload = '{"frames":' + $rawFrames + ',"machine":' + [IO.File]::ReadAllText($path) + '}'
    [IO.File]::WriteAllText("$incident.$PID.tmp",$payload,$utf8)
    [IO.File]::Move("$incident.$PID.tmp",$incident,$true)
    $incidentSlot = ($incidentSlot+1)%3
    $lastIncident = $now
   }
  } catch [System.ArgumentException] { } catch [System.IO.IOException] { }
 }
 if (!$GameProcessId -and [datetime]::UtcNow -ge $deadline) { exit }
}
