param([switch]$Reset, [switch]$Preview)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$runner = if (Test-Path '.\mvnw.cmd') { '.\mvnw.cmd' } else { 'mvn' }
$previousPassword = $env:MYBAV_DEMO_PASSWORD
try {
    $applicationArguments = '--mybav.demo.apply=false'
    if (-not $Preview) {
        $secret = Read-Host 'Mat khau cho tai khoan moi: sinh vien va giang vien (it nhat 8 ky tu, co chu va so)' -AsSecureString
        $env:MYBAV_DEMO_PASSWORD = [System.Net.NetworkCredential]::new('', $secret).Password
        $applicationArguments = '--mybav.demo.apply=true'
    }
    if ($Reset) { $applicationArguments += ' --mybav.demo.reset=true' }
    Write-Host 'Sau dong READY, nhan Ctrl+C va khoi dong lai backend nhu binh thuong.'
    & $runner 'spring-boot:run' '-Dspring-boot.run.profiles=seed-registration-demo' "-Dspring-boot.run.arguments=$applicationArguments"
    if ($LASTEXITCODE -ne 0) { throw "Backend exited with code $LASTEXITCODE" }
} finally {
    if ($null -eq $previousPassword) { Remove-Item Env:MYBAV_DEMO_PASSWORD -ErrorAction SilentlyContinue }
    else { $env:MYBAV_DEMO_PASSWORD = $previousPassword }
}
