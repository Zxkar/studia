param([ValidateSet('start','stop','status')] [string]$Action='status')
$ErrorActionPreference='Stop'
$base=Join-Path $env:LOCALAPPDATA 'StudiaReminders'
New-Item -ItemType Directory -Force -Path $base | Out-Null
$path=Join-Path $base 'worker.pid'
$scriptPath=Join-Path $PSScriptRoot 'worker.mjs'
$active=$null
if(Test-Path $path){
  $number=[int](Get-Content -LiteralPath $path -Raw)
  $active=Get-CimInstance Win32_Process -Filter "ProcessId=$number AND Name='node.exe'" | Where-Object { $_.CommandLine.Contains($scriptPath) }
}
if($active){
 if($Action -eq 'stop'){
   Stop-Process -Id $active.ProcessId
   Remove-Item -LiteralPath $path
   'Studia stopped'
 }else{ "Studia running, PID $($active.ProcessId)" }
}elseif($Action -eq 'start'){
 $node=(Get-Command node.exe).Source
 $process=Start-Process -FilePath $node -ArgumentList ('"'+$scriptPath+'"') -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $base 'worker.log') -RedirectStandardError (Join-Path $base 'error.log')
 Set-Content -LiteralPath $path -Value $process.Id
 "Studia started, PID $($process.Id)"
}else{ 'Studia stopped' }
