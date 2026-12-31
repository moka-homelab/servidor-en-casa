#Requires -Version 5.1
#Requires -RunAsAdministrator
# Quita lo que agregó Instalar.ps1. No borra videos, ni desinstala Docker, WSL o Plex.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Instalar.ps1') -SoloCargar
$estado = Leer-Estado

Write-Host "`n  Esto quita los vigilantes, el panel, Portainer y Watchtower que puso el instalador,"
Write-Host '  y devuelve la suspensión de la PC a como estaba.'
Write-Host "  NO borra sus videos ni desinstala Docker o Plex.`n"
if ((Read-Host '  Escriba SI para continuar') -ne 'SI') { Write-Host '  No se cambió nada.'; exit 0 }

Quitar-Tarea
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$quitar = @{ PlexWatchdog = 'plex-watchdog\Install-PlexWatchdog.ps1'; DockerWatchdog = 'docker-watchdog\Install-DockerWatchdog.ps1' }
foreach ($v in @($estado.Vigilantes)) {
    if ($quitar.ContainsKey($v)) { $null = Ejecutar $ps @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Copia "herramientas\$($quitar[$v])"), '-Uninstall') }
}
if ($estado.Panel) { $null = Ejecutar $ps @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Copia 'herramientas\panel\Instalar-Panel.ps1'), '-Desinstalar') }
$pendiente = $false
$exe = Ruta-Docker
if ($exe -and @($estado.Contenedores).Count) {
    $script:DockerBin = Join-Path (Split-Path $exe -Parent) 'resources\bin'
    foreach ($c in @($estado.Contenedores)) {
        $r = Docker @('compose', '-f', (Join-Path $Opciones.Carpeta "docker\$c\docker-compose.yml"), 'down')
        if ($r.Codigo -eq 0) { Write-Host "  $c quitado. Sus datos se conservan en Docker." }
        else { $pendiente = $true; Write-Host "  No se pudo quitar $c. Abra Docker Desktop y ejecute esto otra vez." -ForegroundColor Yellow }
    }
}
if ($null -ne $estado.Suspension) { $null = Ejecutar 'powercfg.exe' @('/change', 'standby-timeout-ac', [string][int]($estado.Suspension / 60)) }
if (-not $pendiente) { Remove-Item -LiteralPath $Raiz -Recurse -Force }

Write-Host "`n  Listo. Si también quiere quitar Docker Desktop o Plex: Configuración > Aplicaciones." -ForegroundColor Green
Write-Host "  Sus archivos siguen en $($Opciones.Carpeta). El límite de memoria está en $env:USERPROFILE\.wslconfig"
