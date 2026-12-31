# Prueba la lógica del instalador con un Windows imitado. No instala nada.
# Uso: powershell -ExecutionPolicy Bypass -File pruebas\Probar-Instalador.ps1
$ErrorActionPreference = 'Stop'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('servidor-prueba-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $tmp
$guardadas = @{}
foreach ($v in 'ProgramData', 'ProgramFiles', 'LOCALAPPDATA', 'USERPROFILE', 'SystemRoot', 'Path') { $guardadas[$v] = [Environment]::GetEnvironmentVariable($v) }
foreach ($v in 'ProgramData', 'ProgramFiles', 'LOCALAPPDATA', 'USERPROFILE', 'SystemRoot') { $d = Join-Path $tmp $v; $null = New-Item -ItemType Directory -Path $d; Set-Item "env:$v" $d }

. (Join-Path (Split-Path $PSScriptRoot -Parent) 'instalador/Instalar.ps1') -SoloCargar
$Opciones.Carpeta = Join-Path $tmp 'Servidor'
$fallas = 0
function Comprobar([string]$Que, [bool]$Bien) { if ($Bien) { Write-Host "ok     $Que" -ForegroundColor Green } else { $script:fallas++; Write-Host "FALLA  $Que" -ForegroundColor Red } }

function Nuevo-Windows {
    $script:W = @{ Wsl = $false; Docker = $false; Plex = $false; Motor = $false; PlexWeb = $false; Tareas = @{}; Contenedores = @(); Llamadas = @(); Respuesta = ''; Admin = $true; Winget = $true; WingetFalla = $false; WslFalla = $false; WslTardio = $false; PanelFalla = $false
        Eq = [pscustomobject]@{ Build = 26200; Edicion = 'Professional'; Arq = 'AMD64'; RamGB = 16; LibreGB = 200; Virtual = $true; Sesion = 'PC\ana'; Usuario = 'PC\ana'; Arranque = 'A' } }
    $script:Simular = $false; $script:Continuar = $false; $Avisos.Clear()
    foreach ($r in $Raiz, $Opciones.Carpeta, (Join-Path $env:USERPROFILE '.wslconfig')) { if (Test-Path $r) { Remove-Item $r -Recurse -Force } }
}
# --- imitaciones
function Escribir([string]$Texto, [string]$Color) { $script:Salida += "$Texto`n" }
function Write-Host { param([Parameter(Position = 0)]$Object, $ForegroundColor) if ("$Object" -match '^(ok  |FALLA|\n?Fallas)') { Microsoft.PowerShell.Utility\Write-Host $Object -ForegroundColor $ForegroundColor } else { $script:Pantalla += "$Object`n" } }
function Es-Administrador { $W.Admin }
function Leer-Equipo { $W.Eq }
function Ruta-Escritorio { $tmp }
function Hay-Winget { $W.Winget }
function Hay-Wsl { $W.Wsl }
function Ruta-Docker { if ($W.Docker) { Join-Path $tmp 'Docker/Docker Desktop.exe' } }
function Ruta-Plex { if ($W.Plex) { Join-Path $tmp 'OtroPlex/Plex Media Server.exe' } }
function Abrir([string]$Que) { $W.Llamadas += "abrir $Que"; if ($Que -match 'Docker Desktop') { $W.Motor = $true }; if ($Que -match 'Plex Media') { $W.PlexWeb = $true } }
function Responde-Web($Url) { $W.PlexWeb }
function Esperar([scriptblock]$Prueba, [int]$Segundos) { [bool](& $Prueba) }
function Preguntar { $W.Llamadas += 'pregunta'; $W.Respuesta }
function Proteger-Carpeta { $null = New-Item -ItemType Directory -Path $Raiz -Force }
function Crear-Tarea { $W.Tareas[$Tarea] = 1 }
function Quitar-Tarea { $W.Tareas.Remove($Tarea) }
function Existe-Tarea($n) { $W.Tareas.ContainsKey($n) }
function Iniciar-Tarea($n) { $W.Llamadas += "iniciar $n" }
function Reiniciar { $W.Llamadas += 'reiniciar' }
function Ejecutar([string]$Programa, [string[]]$Argumentos) {
    $l = "$(Split-Path $Programa -Leaf) $($Argumentos -join ' ')"; $W.Llamadas += $l
    if ($l -match '^wsl') { if ($W.WslFalla) { return 5 }; if ($W.WslTardio -and $W.Eq.Arranque -eq 'B') { $W.Wsl = $true }; return 0 }
    if ($l -match '^winget') { if ($W.WingetFalla) { return -1 }; if ($l -match 'Docker') { $W.Docker = $true } else { $W.Plex = $true }; return 0 }
    if ($W.PanelFalla -and $l -match 'Instalar-Panel') { return 1 }
    if ($l -match 'Install-(\w+)\.ps1') { $W.Tareas[$Matches[1]] = 1 }
    return 0
}
function Leer-Salida([string]$Programa, [string[]]$Argumentos) {
    $a = $Argumentos -join ' '; $W.Llamadas += "$(Split-Path $Programa -Leaf) $a"; $t = ''; $c = 0
    if ($a -eq 'info') { $c = $(if ($W.Motor) { 0 } else { 1 }) }
    elseif ($a -match '^ps ') { $t = $W.Contenedores -join "`n" }
    elseif ($a -match 'docker.(\w+).docker-compose.yml up') { $W.Contenedores += $Matches[1] }
    elseif ($a -match '^logs') { $t = "x setup_token=VIEJA`nx setup_token=$([char]27)[0mCLAVE123$([char]27)[0m fin" }
    elseif ($a -match 'STANDBYIDLE') { $t = "Minimo: 0x00000000`nCA: 0x00000708`nCC: 0x00000384" }
    [pscustomobject]@{ Codigo = $c; Texto = $t }
}
function Correr { $script:Salida = ''; $script:Pantalla = ''; $Avisos.Clear(); Instalar-Todo }
function Llamo($p) { [bool]($W.Llamadas -match $p) }

try {
    # 1. PC nueva: reinicia una vez y continúa sola
    Nuevo-Windows; $r = Correr
    Comprobar 'PC nueva: pide reiniciar' ($r -eq 'reiniciar' -and (Llamo '^reiniciar$') -and (Existe-Tarea $Tarea))
    Comprobar 'PC nueva: no instala Docker antes de reiniciar' (-not (Llamo '^winget'))
    $W.Wsl = $true; $W.Eq.Arranque = 'B'; $script:Continuar = $true; $r = Correr
    Comprobar 'Tras reiniciar: termina' ($r -eq 'listo' -and $Avisos.Count -eq 0)
    Comprobar 'Tras reiniciar: quita la tarea de continuar' (-not (Existe-Tarea $Tarea))
    Comprobar 'Deja Portainer y Watchtower' (($W.Contenedores -join ',') -eq 'watchtower,portainer')
    Comprobar 'Deja los dos vigilantes iniciados' ((Llamo 'iniciar PlexWatchdog') -and (Llamo 'iniciar DockerWatchdog'))
    $cfg = Import-PowerShellDataFile (Join-Path $Copia 'herramientas/docker-watchdog/watchdog.config.psd1')
    Comprobar 'Vigilante de Docker: contenedores, ruta y sin reinicio de Windows' (($cfg.ExpectedContainers -join ',') -eq 'watchtower,portainer' -and $cfg.DockerDesktopExe -eq (Ruta-Docker) -and -not $cfg.AllowReboot)
    $cfg = Import-PowerShellDataFile (Join-Path $Copia 'herramientas/plex-watchdog/plexwatchdog.config.psd1')
    Comprobar 'Vigilante de Plex: ruta y sin reinicio de Windows' ($cfg.PlexExe -eq (Ruta-Plex) -and -not $cfg.AllowReboot)
    Comprobar 'Muestra la última clave de Portainer, limpia' ($Pantalla -match 'copie este: CLAVE123\s')
    Comprobar 'No guarda la clave en el registro' ($Salida -notmatch 'CLAVE123')
    Comprobar 'Memoria: 5 GB de 16' ((Get-Content (Join-Path $env:USERPROFILE '.wslconfig') -Raw) -match 'memory=5GB')
    Comprobar 'Guarda la suspensión anterior (30 min)' ((Leer-Estado).Suspension -eq 1800)

    Comprobar 'Deja las instrucciones en el Escritorio' (Test-Path (Join-Path $tmp 'Mi servidor en casa.txt'))

    Comprobar 'Instala y abre el panel' ((Llamo 'Instalar-Panel.ps1') -and (Llamo 'abrir http://localhost:8790') -and (Leer-Estado).Panel)

    # 2. Repetir no duplica ni cambia
    $W.Llamadas = @(); $script:Continuar = $false; $r = Correr
    Comprobar 'Repetir: termina sin reinstalar' ($r -eq 'listo' -and -not (Llamo '^winget') -and -not (Llamo '^reiniciar$'))
    Comprobar 'Repetir: conserva la suspensión original' ((Leer-Estado).Suspension -eq 1800)
    Comprobar 'Repetir: Portainer no se reinicia' (-not (Llamo 'restart portainer'))

    # 3. PC con contenedores propios
    Nuevo-Windows; $W.Wsl = $W.Docker = $W.Motor = $true; $W.Contenedores = @('mi-base', 'portainer'); $W.Tareas['PlexWatchdog'] = 1
    Set-Content (Join-Path $env:USERPROFILE '.wslconfig') 'mio'; $r = Correr
    Comprobar 'Con contenedores propios: no pone Watchtower' ($r -eq 'listo' -and -not (Llamo 'watchtower.docker-compose') -and ($Avisos -match 'Watchtower'))
    Comprobar 'Con contenedores propios: no toca su Portainer, .wslconfig ni vigilante' (-not (Llamo 'portainer.docker-compose') -and (Get-Content (Join-Path $env:USERPROFILE '.wslconfig')) -eq 'mio' -and -not (Llamo 'Install-PlexWatchdog'))

    # 4. Casos en que debe detenerse sin instalar
    foreach ($caso in @(
        @('poca memoria', { $W.Eq.RamGB = 4 }), @('poco espacio', { $W.Eq.LibreGB = 5 }), @('sin virtualización', { $W.Eq.Virtual = $false }), @('ARM', { $W.Eq.Arq = 'ARM64' }),
        @('Windows viejo', { $W.Eq.Build = 19044 }), @('Windows 11 viejo', { $W.Eq.Build = 22000 }), @('otra cuenta', { $W.Eq.Usuario = 'PC\admin' }), @('sin winget', { $W.Winget = $false }), @('sin administrador', { $W.Admin = $false }), @('falla WSL', { $W.WslFalla = $true }))) {
        Nuevo-Windows; & $caso[1]; $r = Correr
        Comprobar "Se detiene: $($caso[0])" ($r -eq 'error' -and -not (Llamo '^winget') -and -not (Llamo '^reiniciar$') -and $Salida -notmatch 'Detalle:')
    }
    Nuevo-Windows; $W.Wsl = $true; $W.WingetFalla = $true; $r = Correr
    Comprobar 'Se detiene: Docker no se instaló' ($r -eq 'error' -and $Salida -match 'No se pudo instalar Docker' -and $Salida -notmatch 'Detalle:')
    Nuevo-Windows; $null = Correr; $W.Eq.Arranque = 'B'; $r = Correr
    Comprobar 'No entra en ciclo de reinicios' ($r -eq 'error' -and @($W.Llamadas -match '^reiniciar$').Count -eq 1)
    Nuevo-Windows; $W.WslTardio = $true; $null = Correr; $W.Eq.Arranque = 'B'; $r = Correr
    Comprobar 'WSL que termina tras reiniciar' ($r -eq 'listo')
    Nuevo-Windows; $W.Respuesta = 'n'; $r = Correr
    Comprobar 'Responder N no cambia nada' ($r -eq 'cancelado' -and -not (Test-Path $Raiz) -and $W.Llamadas.Count -eq 1)
    Nuevo-Windows; $W.Wsl = $true; $W.Eq.Edicion = 'Core'; $r = Correr
    Comprobar 'Windows Home: avisa y sigue' ($r -eq 'listo' -and ($Avisos -match 'Home'))

    Nuevo-Windows; $W.Wsl = $true; $W.PanelFalla = $true; $r = Correr
    Comprobar 'Si falla el panel, avisa y sigue' ($r -eq 'listo' -and ($Avisos -match 'panel') -and -not (Llamo 'localhost:8790'))

    # 5. Simulación
    Nuevo-Windows; $W.Admin = $false; $script:Simular = $true; $r = Correr
    Comprobar 'Simular no cambia nada' ($r -eq 'listo' -and -not (Test-Path $Raiz) -and -not (Test-Path $Opciones.Carpeta) -and -not (Test-Path (Join-Path $env:USERPROFILE '.wslconfig')) -and $W.Llamadas.Count -eq 0)
} finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    foreach ($v in $guardadas.Keys) { [Environment]::SetEnvironmentVariable($v, $guardadas[$v]) }
}
Write-Host "`nFallas: $fallas" -ForegroundColor White
exit $fallas
