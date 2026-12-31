#Requires -Version 5.1
<#
.SYNOPSIS
    Prepara e instala un servidor en casa: WSL 2, Docker Desktop, Plex, Portainer, Watchtower y los vigilantes.
.DESCRIPTION
    Se puede repetir: lo que ya está instalado no se toca. Si hace falta reiniciar, continúa solo al volver a entrar.
    Uso normal: doble clic en INSTALAR.bat
.PARAMETER Simular
    Muestra lo que haría, sin cambiar nada. No necesita administrador.
.PARAMETER Continuar
    Lo usa la tarea que retoma la instalación después de reiniciar.
.PARAMETER SoloCargar
    Solo para pruebas: carga las funciones y no hace nada.
#>
[CmdletBinding()]
param([switch]$Simular, [switch]$Continuar, [switch]$SoloCargar)

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'
$env:WSL_UTF8 = '1'

$Origen     = Split-Path $PSScriptRoot -Parent          # carpeta del repositorio
$Raiz       = Join-Path $env:ProgramData 'ServidorEnCasa'
$Copia      = Join-Path $Raiz 'archivos'                # copia que solo un administrador puede cambiar
$EstadoRuta = Join-Path $Raiz 'estado.json'
$LogRuta    = Join-Path $Raiz 'instalacion.log'
$Tarea      = 'ServidorEnCasa-Continuar'
$Opciones   = Import-PowerShellDataFile -LiteralPath (Join-Path $PSScriptRoot 'opciones.psd1')
$Avisos     = New-Object System.Collections.Generic.List[string]

class Detener : System.Exception { Detener([string]$m) : base($m) {} }

# ---------------------------------------------------------------- mensajes
function Escribir([string]$Texto, [string]$Color = 'Gray') {
    Write-Host $Texto -ForegroundColor $Color
    if (-not $Simular -and (Test-Path -LiteralPath $Raiz)) {
        try { Add-Content -LiteralPath $LogRuta -Value ('{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $Texto) -Encoding UTF8 } catch { }
    }
}
function Paso([string]$t)  { Escribir "`n=== $t ===" 'Cyan' }
function Ok([string]$t)    { Escribir "  [OK] $t" 'Green' }
function Aviso([string]$t) { Escribir "  [AVISO] $t" 'Yellow'; $Avisos.Add($t) }
function Haria([string]$t) { Escribir "  [SIMULACIÓN] $t" 'Magenta' }

# ---------------------------------------------------------------- acceso al sistema (las pruebas reemplazan estas funciones)
function Ejecutar([string]$Programa, [string[]]$Argumentos) {
    & $Programa @Argumentos | Out-Host
    return $LASTEXITCODE
}
function Leer-Salida([string]$Programa, [string[]]$Argumentos) {
    $anterior = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $t = (& $Programa @Argumentos 2>&1 | Out-String); return [pscustomobject]@{ Codigo = $LASTEXITCODE; Texto = $t } }
    catch { return [pscustomobject]@{ Codigo = -1; Texto = $_.Exception.Message } }
    finally { $ErrorActionPreference = $anterior }
}
function Es-Administrador {
    $p = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Leer-Equipo {
    $cv  = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $cs  = Get-CimInstance Win32_ComputerSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    return [pscustomobject]@{
        Build    = [int]$cv.CurrentBuildNumber
        Edicion  = [string]$cv.EditionID
        Arq      = [string]$env:PROCESSOR_ARCHITECTURE
        RamGB    = [math]::Round($cs.TotalPhysicalMemory / 1GB)
        LibreGB  = [math]::Floor((Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free / 1GB)
        Virtual  = [bool]($cs.HypervisorPresent -or $cpu.VirtualizationFirmwareEnabled)
        Sesion   = [string]$cs.UserName
        Usuario  = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        Arranque = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToString('s')
    }
}
function Hay-Winget { return [bool](Get-Command winget.exe -ErrorAction SilentlyContinue) }
function Hay-Wsl {
    # No se ejecuta wsl.exe para averiguarlo: si no está instalado, puede quedarse esperando una tecla.
    if (-not (Test-Path -LiteralPath (Join-Path $env:ProgramFiles 'WSL\wsl.exe'))) { return $false }
    if (-not (Es-Administrador)) { return $true }      # sin administrador no se puede leer lo siguiente
    return (Get-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform).State -eq 'Enabled'
}
function Buscar-Programa([string[]]$Rutas) { return ($Rutas | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1) }
function Ruta-Docker {
    return Buscar-Programa @((Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'), (Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\Docker Desktop.exe'))
}
function Ruta-Plex {
    $r = @((Join-Path $env:ProgramFiles 'Plex\Plex Media Server\Plex Media Server.exe'))
    if (${env:ProgramFiles(x86)}) { $r += (Join-Path ${env:ProgramFiles(x86)} 'Plex\Plex Media Server\Plex Media Server.exe') }
    return Buscar-Programa $r
}
# explorer.exe abre el programa como usuario normal, sin permisos de administrador.
function Abrir([string]$Que) { Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList ('"{0}"' -f $Que) }
function Responde-Web([string]$Url) {
    try { $null = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 5; return $true } catch { return $false }
}
function Esperar([scriptblock]$Prueba, [int]$Segundos) {
    $fin = (Get-Date).AddSeconds($Segundos)
    while ($true) { if (& $Prueba) { return $true }; if ((Get-Date) -ge $fin) { return $false }; Start-Sleep -Seconds 5 }
}
function Ruta-Escritorio { return [Environment]::GetFolderPath('Desktop') }
function Preguntar([string]$Texto) { return Read-Host $Texto }
function Crear-Tarea {
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $u  = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $a  = New-ScheduledTaskAction -Execute $ps -Argument ('-NoProfile -ExecutionPolicy Bypass -File "{0}" -Continuar' -f (Join-Path $Copia 'instalador\Instalar.ps1'))
    $t  = New-ScheduledTaskTrigger -AtLogOn -User $u
    $p  = New-ScheduledTaskPrincipal -UserId $u -LogonType Interactive -RunLevel Highest
    $s  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::FromHours(3))
    $null = Register-ScheduledTask -TaskName $Tarea -Action $a -Trigger $t -Principal $p -Settings $s -Description 'Continúa la instalación del servidor en casa después de reiniciar.' -Force
}
function Quitar-Tarea { Unregister-ScheduledTask -TaskName $Tarea -Confirm:$false -ErrorAction SilentlyContinue }
function Reiniciar { Restart-Computer }
function Proteger-Carpeta {
    # Los archivos de esta carpeta corren como administrador: ningún otro usuario debe poder cambiarlos.
    $sys = Join-Path $env:SystemRoot 'System32'
    $null = New-Item -ItemType Directory -Path $Raiz -Force
    & "$sys\takeown.exe" /F $Raiz /A | Out-Null
    & "$sys\icacls.exe" $Raiz /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /Q | Out-Null
    if ($LASTEXITCODE -ne 0) { throw [Detener]::new("No se pudo proteger la carpeta $Raiz.") }
}

# ---------------------------------------------------------------- estado
function Leer-Estado {
    $e = [ordered]@{ Reinicio = ''; Suspension = $null; Contenedores = @(); Vigilantes = @(); Panel = $false }
    if (Test-Path -LiteralPath $EstadoRuta) {
        $j = Get-Content -LiteralPath $EstadoRuta -Raw | ConvertFrom-Json
        foreach ($k in @($e.Keys)) { if ($null -ne $j.$k) { $e[$k] = $j.$k } }
    }
    return $e
}
function Guardar-Estado($e) { if (-not $Simular) { $e | ConvertTo-Json | Set-Content -LiteralPath $EstadoRuta -Encoding UTF8 } }

# ---------------------------------------------------------------- pasos
function Paso-Revisar($eq) {
    Paso '1/9 Revisando la computadora'
    if ($eq.Arq -ne 'AMD64') { throw [Detener]::new("Este instalador es para equipos de 64 bits Intel o AMD. El suyo es $($eq.Arq).") }
    if ($eq.Build -lt 19045 -or ($eq.Build -ge 22000 -and $eq.Build -lt 22631)) { throw [Detener]::new('Su versión de Windows es muy vieja para Docker. Instale todo en Configuración > Windows Update y vuelva a intentar.') }
    if ($eq.Edicion -match 'Server') { throw [Detener]::new('Docker Desktop no funciona en Windows Server.') }
    if ($eq.RamGB -lt 8) { throw [Detener]::new("Docker necesita 8 GB de memoria y este equipo tiene $($eq.RamGB).") }
    if ($eq.LibreGB -lt 25) { throw [Detener]::new("Se necesitan 25 GB libres en el disco de Windows y hay $($eq.LibreGB).") }
    if (-not $eq.Virtual) { throw [Detener]::new('La virtualización está apagada. Actívela en el BIOS o UEFI (Intel VT-x, AMD-V o SVM) y vuelva a intentar.') }
    if ($eq.Sesion -and $eq.Sesion -ne $eq.Usuario) { throw [Detener]::new("La sesión abierta es de $($eq.Sesion), pero el permiso se dio con $($eq.Usuario). Entre a Windows con una cuenta de administrador y vuelva a intentar.") }
    if (-not (Hay-Winget)) { throw [Detener]::new('Falta winget. Instale "Instalador de aplicación" desde Microsoft Store y vuelva a intentar.') }
    if ($eq.Edicion -match '^Core') { Aviso 'Tiene Windows Home. Docker no lo incluye en su lista de ediciones con soporte; puede funcionar, pero no está garantizado.' }
    Ok "Windows compilación $($eq.Build), $($eq.RamGB) GB de memoria y $($eq.LibreGB) GB libres."
}

function Paso-Copiar {
    if ($Simular) { Haria "Copiaría los archivos a $Copia, con permiso de cambio solo para administradores"; return }
    if ($Origen -eq $Copia) { return }
    if (Test-Path -LiteralPath $Copia) { Remove-Item -LiteralPath $Copia -Recurse -Force }
    $null = New-Item -ItemType Directory -Path $Copia -Force
    foreach ($d in 'instalador', 'docker', 'herramientas') { Copy-Item -LiteralPath (Join-Path $Origen $d) -Destination $Copia -Recurse -Force }
}

# Devuelve $true si hay que reiniciar antes de seguir.
function Paso-Wsl($eq, $estado) {
    Paso '2/9 WSL 2 (lo que Docker necesita de Windows)'
    if (Hay-Wsl) {
        if (-not $Simular) { $null = Leer-Salida 'wsl.exe' @('--update') }     # Docker pide una versión reciente
        Ok 'Ya está instalado.'; return $false
    }
    if ($estado.Reinicio) {
        if ($estado.Reinicio -ne $eq.Arranque) {
            $null = Ejecutar 'wsl.exe' @('--install', '--no-distribution')     # a veces la segunda parte se instala tras reiniciar
            if (Hay-Wsl) { Ok 'WSL quedó instalado.'; return $false }
            throw [Detener]::new('WSL no quedó listo después de reiniciar. Instale todo en Windows Update, revise la virtualización en el BIOS o UEFI y vuelva a intentar.')
        }
        Aviso 'Falta reiniciar para terminar de instalar WSL.'; return $true
    }
    if ($Simular) { Haria 'Instalaría WSL 2, pediría reiniciar y continuaría solo'; return $false }
    $c = Ejecutar 'wsl.exe' @('--install', '--no-distribution')
    if ($c -notin 0, 3010) { throw [Detener]::new("No se pudo instalar WSL (código $c). Revise su internet y Windows Update.") }
    $estado.Reinicio = $eq.Arranque
    Guardar-Estado $estado
    return $true
}

function Paso-Memoria($eq) {
    Paso '3/9 Memoria y energía'
    $ruta = Join-Path $env:USERPROFILE '.wslconfig'
    $gb = [int][math]::Max(3, [math]::Min(16, [math]::Floor($eq.RamGB * 0.35)))
    if (Test-Path -LiteralPath $ruta) { Ok 'Ya tiene un límite de memoria propio; no se cambia.' }
    elseif ($Simular) { Haria "Limitaría Docker a $gb GB de memoria" }
    else { Set-Content -LiteralPath $ruta -Value @('[wsl2]', "memory=${gb}GB", 'swap=2GB') -Encoding ASCII; Ok "Docker usará como máximo $gb GB de memoria." }
}

function Paso-Energia($estado) {
    if (-not $Opciones.EvitarSuspension) { return }
    if ($Simular) { Haria 'Evitaría que la PC se suspenda mientras está conectada'; return }
    if ($null -eq $estado.Suspension) {
        $valores = [regex]::Matches((Leer-Salida 'powercfg.exe' @('/query', 'SCHEME_CURRENT', 'SUB_SLEEP', 'STANDBYIDLE')).Texto, '0x[0-9a-fA-F]{8}')
        if ($valores.Count -ge 2) { $estado.Suspension = [Convert]::ToInt32($valores[$valores.Count - 2].Value, 16); Guardar-Estado $estado }
    }
    if ((Ejecutar 'powercfg.exe' @('/change', 'standby-timeout-ac', '0')) -eq 0) { Ok 'La PC no se suspenderá mientras esté conectada.' }
    else { Aviso 'No se pudo cambiar la suspensión. Hágalo en Configuración > Sistema > Energía.' }
}

function Instalar-Programa([string]$Nombre, [string]$Id, [scriptblock]$Ruta) {
    if (& $Ruta) { Ok "$Nombre ya está instalado."; return }
    if ($Simular) { Haria "Instalaría $Nombre desde winget ($Id)"; return }
    Escribir "  Descargando e instalando $Nombre. Puede tardar varios minutos..."
    $c = Ejecutar 'winget.exe' @('install', '--id', $Id, '--exact', '--source', 'winget', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
    if (-not (& $Ruta)) { throw [Detener]::new("No se pudo instalar $Nombre (código de winget $c). Revise su internet y vuelva a intentar.") }
    Ok "$Nombre instalado."
}

function Docker([string[]]$Argumentos) { return Leer-Salida (Join-Path $script:DockerBin 'docker.exe') $Argumentos }

function Paso-Docker {
    Paso '4/9 Docker Desktop'
    Instalar-Programa 'Docker Desktop' 'Docker.DockerDesktop' { Ruta-Docker }
    if ($Simular) { return }
    $exe = Ruta-Docker
    $script:DockerBin = Join-Path (Split-Path $exe -Parent) 'resources\bin'
    $env:Path = "$script:DockerBin;$env:Path"            # Docker busca ahí su programa de credenciales
    if ((Docker @('info')).Codigo -ne 0) {
        Escribir '  Iniciando Docker. Si aparece su ventana, acepte los términos y omita el inicio de sesión.'
        Abrir $exe
        if (-not (Esperar { (Docker @('info')).Codigo -eq 0 } 900)) { throw [Detener]::new('Docker no terminó de iniciar. Ábralo, lea lo que dice su ventana y ejecute este instalador otra vez.') }
    }
    Ok 'Docker está funcionando.'
}

function Paso-Plex {
    Paso '5/9 Plex'
    Instalar-Programa 'Plex Media Server' 'Plex.PlexMediaServer' { Ruta-Plex }
    $base = Join-Path $Opciones.Carpeta 'Multimedia'
    if ($Simular) { Haria "Crearía las carpetas de $base"; return }
    foreach ($d in 'Videos familiares', 'Peliculas', 'Series', 'Musica', 'Fotos') { $null = New-Item -ItemType Directory -Path (Join-Path $base $d) -Force }
    if (-not (Responde-Web 'http://127.0.0.1:32400/identity')) { Abrir (Ruta-Plex) }
    if (Esperar { Responde-Web 'http://127.0.0.1:32400/identity' } 180) { Ok 'Plex está funcionando.' }
    else { Aviso 'Plex quedó instalado, pero todavía no responde. Ábralo desde el menú Inicio.' }
}

function Zona-Horaria([string]$Id) {
    $mapa = @{
        'Central America Standard Time' = 'America/Costa_Rica'; 'SA Pacific Standard Time' = 'America/Bogota'
        'Central Standard Time (Mexico)' = 'America/Mexico_City'; 'Eastern Standard Time (Mexico)' = 'America/Cancun'
        'Venezuela Standard Time' = 'America/Caracas'; 'SA Western Standard Time' = 'America/La_Paz'
        'Pacific SA Standard Time' = 'America/Santiago'; 'Argentina Standard Time' = 'America/Argentina/Buenos_Aires'
        'Montevideo Standard Time' = 'America/Montevideo'; 'Paraguay Standard Time' = 'America/Asuncion'
        'Cuba Standard Time' = 'America/Havana'; 'Romance Standard Time' = 'Europe/Madrid'
        'Eastern Standard Time' = 'America/New_York'; 'Central Standard Time' = 'America/Chicago'
        'Mountain Standard Time' = 'America/Denver'; 'Pacific Standard Time' = 'America/Los_Angeles'
    }
    if ($mapa.ContainsKey($Id)) { return $mapa[$Id] } else { return 'UTC' }
}

function Subir-Servicio([string]$Nombre, $estado) {
    $carpeta = Join-Path $Opciones.Carpeta "docker\$Nombre"
    $null = New-Item -ItemType Directory -Path $carpeta -Force
    $yml = Join-Path $carpeta 'docker-compose.yml'
    if (-not (Test-Path -LiteralPath $yml)) { Copy-Item -LiteralPath (Join-Path $Copia "docker\$Nombre\docker-compose.yml") -Destination $yml }
    $dotenv = Join-Path $carpeta '.env'
    if (-not (Test-Path -LiteralPath $dotenv)) { Set-Content -LiteralPath $dotenv -Value "ZONA=$(Zona-Horaria ([TimeZoneInfo]::Local.Id))" -Encoding ASCII }
    $r = Docker @('compose', '-f', $yml, 'up', '-d')
    if ($r.Codigo -ne 0) { Aviso "No se pudo iniciar $Nombre. $(($r.Texto.Trim() -split "`n")[-1])"; return $false }
    $estado.Contenedores = @(@($estado.Contenedores) + $Nombre | Select-Object -Unique)
    Guardar-Estado $estado
    Ok "$Nombre está funcionando."
    return $true
}

function Paso-Servicios($estado) {
    Paso '6/9 Panel y actualizaciones de Docker'
    if ($Simular) { Haria 'Iniciaría Portainer (panel) y Watchtower (actualizaciones)'; return }
    $r = Docker @('ps', '-a', '--format', '{{.Names}}')
    if ($r.Codigo -ne 0) { Aviso 'No se pudo leer la lista de contenedores.'; return }
    $hay = @($r.Texto -split '\r?\n' | Where-Object { $_.Trim() } | ForEach-Object { $_.Trim() })
    $ajenos = @($hay | Where-Object { $_ -notin @($estado.Contenedores) })
    if ($Opciones.Watchtower) {
        # Watchtower actualiza TODOS los contenedores: no se instala si ya había otros.
        if ($ajenos.Count) { Aviso "Ya tenía contenedores ($($ajenos -join ', ')). No se instaló Watchtower, porque también los actualizaría." }
        else { $null = Subir-Servicio 'watchtower' $estado }
    }
    if ($Opciones.Portainer) {
        if ('portainer' -in $ajenos) { Ok 'Ya tenía Portainer; no se cambia.' }
        else { $script:PortainerNuevo = ('portainer' -notin $hay) -and (Subir-Servicio 'portainer' $estado) }
    }
}

function Paso-Vigilantes($estado) {
    Paso '7/9 Vigilantes'
    if (-not $Opciones.Vigilantes) { Escribir '  Desactivados en opciones.psd1.'; return }
    if ($Simular) { Haria 'Instalaría los vigilantes de Plex y de Docker, sin permiso para reiniciar Windows'; return }
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

    $dw  = Join-Path $Copia 'herramientas\docker-watchdog'
    $cfg = Join-Path $dw 'watchdog.config.psd1'
    $t = [IO.File]::ReadAllText($cfg)
    $lista = @($estado.Contenedores | ForEach-Object { "'$_'" }) -join ', '
    $t = $t.Replace("# 'nginx', 'postgres'", $lista).Replace('C:\Program Files\Docker\Docker\Docker Desktop.exe', (Ruta-Docker))
    [IO.File]::WriteAllText($cfg, $t, (New-Object Text.UTF8Encoding $true))

    $px  = Join-Path $Copia 'herramientas\plex-watchdog'
    $cfg = Join-Path $px 'plexwatchdog.config.psd1'
    $t = [IO.File]::ReadAllText($cfg).Replace('C:\Program Files\Plex\Plex Media Server\Plex Media Server.exe', (Ruta-Plex))
    [IO.File]::WriteAllText($cfg, $t, (New-Object Text.UTF8Encoding $true))

    foreach ($v in @(@('Plex', $px, 'Install-PlexWatchdog.ps1', 'PlexWatchdog'), @('Docker', $dw, 'Install-DockerWatchdog.ps1', 'DockerWatchdog'))) {
        if ((Existe-Tarea $v[3]) -and $v[3] -notin @($estado.Vigilantes)) { Ok "Ya tenía el vigilante de $($v[0]); no se cambia."; continue }
        $c = Ejecutar $ps @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $v[1] $v[2]))
        if ($c -eq 0 -and (Existe-Tarea $v[3])) {
            Iniciar-Tarea $v[3]
            $estado.Vigilantes = @(@($estado.Vigilantes) + $v[3] | Select-Object -Unique); Guardar-Estado $estado
            Ok "Vigilante de $($v[0]) activo."
        } else { Aviso "No se pudo instalar el vigilante de $($v[0]). El servidor funciona sin él." }
    }
}
function Existe-Tarea([string]$n) { return [bool](Get-ScheduledTask -TaskName $n -ErrorAction SilentlyContinue) }
function Iniciar-Tarea([string]$n) { Start-ScheduledTask -TaskName $n }

function Paso-Panel($estado) {
    Paso '8/9 Panel del equipo'
    if (-not $Opciones.Panel) { Escribir '  Desactivado en opciones.psd1.'; return }
    if ($Simular) { Haria 'Instalaría el panel que muestra cómo está el equipo, y Python si falta'; return }
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $c = Ejecutar $ps @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Copia 'herramientas\panel\Instalar-Panel.ps1'), '-NoAbrir')
    if ($c -eq 0) { $estado.Panel = $true; Guardar-Estado $estado; Ok 'Panel activo en http://localhost:8790' }
    else { Aviso 'No se pudo instalar el panel. El servidor funciona sin él.' }
}

function Paso-Final($estado) {
    Paso '9/9 Últimos pasos'
    $base = Join-Path $Opciones.Carpeta 'Multimedia'
    $texto = @(
        'SU SERVIDOR EN CASA', '',
        '1. Plex: http://localhost:32400/web', '   Inicie sesión o cree una cuenta. Deje apagado el acceso desde fuera de su casa.',
        "   Agregue como bibliotecas las carpetas de $base", '',
        '2. Portainer (panel de Docker): https://localhost:9443', '   El navegador avisa que el certificado no es conocido. Es normal: lo creó esta PC.', '',
        '3. Panel del equipo: http://localhost:8790', '   Muestra memoria, discos, temperaturas y quién está viendo Plex.', '',
        '4. Docker, Plex y el panel vuelven solos cuando usted inicia sesión en Windows.', '',
        '5. Falta lo que ningún instalador puede hacer por usted:', '   - Respaldar lo que no puede perder (guía, paso 7).', '   - Revisar la lista de seguridad (guía, paso 8).', '',
        'Para quitarlo: DESINSTALAR.bat, en la carpeta que descargó.', "Registro: $LogRuta"
    )
    if ($Simular) { Haria 'Abriría Plex y Portainer, y dejaría instrucciones en el Escritorio'; return }
    Set-Content -LiteralPath (Join-Path (Ruta-Escritorio) 'Mi servidor en casa.txt') -Value $texto -Encoding UTF8
    Abrir 'http://localhost:32400/web'
    if ($estado.Panel) { Abrir 'http://localhost:8790' }
    if ($script:PortainerNuevo) {
        # Portainer da 5 minutos para crear el usuario. Reiniciarlo aquí vuelve a contar desde cero.
        $null = Docker @('restart', 'portainer')
        $null = Esperar { (Docker @('logs', '--tail', '200', 'portainer')).Texto -match 'setup_token=' } 30
        $registro = (Docker @('logs', 'portainer')).Texto -replace '\x1b\[[0-9;]*m', ''
        $claves = [regex]::Matches($registro, 'setup_token=([^\s"]+)')
        Abrir 'https://localhost:9443'
        Write-Host "`n  PORTAINER: cree su usuario en los próximos 5 minutos." -ForegroundColor Yellow
        # Se muestra solo en pantalla; no se guarda en el registro.
        if ($claves.Count) { Write-Host "  Si pide un Setup token, copie este: $($claves[$claves.Count - 1].Groups[1].Value)" -ForegroundColor Yellow }
        Write-Host '  Si se pasa el tiempo: reinicie el contenedor desde Docker Desktop.' -ForegroundColor Yellow
    }
    Ok 'Dejé las instrucciones en el Escritorio: "Mi servidor en casa.txt".'
}

# ---------------------------------------------------------------- principal. Devuelve: listo, reiniciar, cancelado o error
function Instalar-Todo {
    $script:PortainerNuevo = $false
    try {
        if (-not $Simular -and -not (Es-Administrador)) { throw [Detener]::new('Faltan permisos de administrador. Use INSTALAR.bat.') }
        if (-not $Continuar) {
            Write-Host "`n  SERVIDOR EN CASA" -ForegroundColor White
            Write-Host @"

  Este programa va a:
    - Instalar WSL 2, Docker Desktop y Plex, si no los tiene.
    - Instalar Portainer (panel) y Watchtower (actualiza los contenedores solo).
    - Evitar que la PC se suspenda mientras está conectada.
    - Dejar dos vigilantes que reinician Plex y Docker si se cuelgan.
    - Instalar un panel que muestra cómo está el equipo (usa Python).

  Puede tardar de 20 a 60 minutos y es probable que haya que reiniciar una vez.
  Guarde su trabajo antes de empezar.

  Al continuar acepta los términos de Docker (gratis para uso personal) y de Plex:
    https://www.docker.com/legal/docker-subscription-service-agreement
    https://www.plex.tv/about/privacy-legal/plex-terms-of-service/
"@
            if (-not $Simular) {
                if ((Preguntar "`n  Presione ENTER para instalar, o escriba N para salir") -match '^\s*[nN]') { Write-Host '  No se cambió nada.'; return 'cancelado' }
                Proteger-Carpeta
            }
        }
        $eq = Leer-Equipo
        $estado = Leer-Estado
        Paso-Revisar $eq
        Paso-Copiar
        if (Paso-Wsl $eq $estado) {
            Crear-Tarea
            Escribir "`n  Hay que reiniciar. Al entrar otra vez a Windows, la instalación sigue sola." 'Yellow'
            $null = Preguntar '  Guarde su trabajo y presione ENTER para reiniciar'
            Reiniciar
            return 'reiniciar'
        }
        if (-not $Simular) { Quitar-Tarea; $estado.Reinicio = ''; Guardar-Estado $estado }
        Paso-Memoria $eq
        Paso-Energia $estado
        Paso-Docker
        Paso-Plex
        Paso-Servicios $estado
        Paso-Vigilantes $estado
        Paso-Panel $estado
        Paso-Final $estado
        if ($Simular) { Escribir "`n  Fin de la simulación. No se cambió nada." 'Magenta' }
        else { Escribir "`n  LISTO. Su servidor está funcionando." 'Green' }
        if ($Avisos.Count) { Escribir "  Para revisar:" 'Yellow'; foreach ($a in $Avisos) { Escribir "   - $a" 'Yellow' } }
        return 'listo'
    } catch {
        if (-not $Simular) { Quitar-Tarea }
        Escribir "`n  SE DETUVO: $($_.Exception.Message)" 'Red'
        if ($_.Exception -isnot [Detener]) { Escribir "  Detalle: $($_.InvocationInfo.PositionMessage)" 'DarkGray' }
        Escribir '  Puede corregirlo y ejecutar el instalador otra vez: sigue donde quedó.' 'Yellow'
        return 'error'
    }
}

if ($SoloCargar) { return }
$resultado = Instalar-Todo
if ($resultado -ne 'reiniciar') { $null = Read-Host "`n  Presione ENTER para cerrar" }
exit $(if ($resultado -eq 'error') { 1 } else { 0 })
