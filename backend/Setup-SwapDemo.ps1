param([switch]$Reset, [switch]$Preview)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$runner = if (Test-Path '.\mvnw.cmd') { '.\mvnw.cmd' } else { 'mvn' }
$applicationArguments = if ($Preview) { '--mybav.swap-demo.apply=false' } else { '--mybav.swap-demo.apply=true' }
if ($Reset) { $applicationArguments += ' --mybav.swap-demo.reset=true' }
Write-Host 'Dung 2 tai khoan sinh vien demo da co; khong doi mat khau.'
Write-Host 'Sau READY, nhan Ctrl+C va khoi dong backend binh thuong.'
& $runner 'spring-boot:run' '-Dspring-boot.run.profiles=seed-swap-demo' "-Dspring-boot.run.arguments=$applicationArguments"
if ($LASTEXITCODE -ne 0) { throw "Backend exited with code $LASTEXITCODE" }
