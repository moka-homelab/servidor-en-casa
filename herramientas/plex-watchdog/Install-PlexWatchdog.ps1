#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding()]
param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'
$TaskName = 'PlexWatchdog'
$cfgSrc   = Join-Path $PSScriptRoot 'plexwatchdog.config.psd1'
$cfg      = Import-PowerShellDataFile -LiteralPath $cfgSrc
$root     = $cfg.DataRoot
$bin      = Join-Path $root 'bin'

if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) { Stop-ScheduledTask -TaskName $TaskName }
if ($Uninstall) {
    # La tarea que arranca Plex se borra sin detenerla, para no cerrar Plex.
    foreach ($t in $TaskName, $cfg.StartTaskName) {
        if (Get-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue) { Unregister-ScheduledTask -TaskName $t -Confirm:$false }
    }
    Write-Host "PlexWatchdog desinstalado. Los logs quedan en $root" -ForegroundColor Yellow
    return
}

if (-not (Test-Path -LiteralPath $cfg.PlexExe)) { throw "No encuentro Plex en: $($cfg.PlexExe). Corrige PlexExe en $cfgSrc" }

$null = New-Item -ItemType Directory -Path $bin -Force

# Permisos: solo SYSTEM y Administradores pueden modificar el script, porque corre elevado.
# Se definen SOLO en la carpeta raíz y todo lo de adentro los hereda. (Aplicarlos con /T a los
# archivos los dejaba sin permisos.) Esto también repara una instalación anterior dañada.
$sys = Join-Path $env:SystemRoot 'System32'
& "$sys\takeown.exe" /F $root /A /R | Out-Null
& "$sys\icacls.exe" $root /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /Q | Out-Null
if ($LASTEXITCODE -ne 0) { throw "No se pudieron proteger los permisos de $root (icacls $LASTEXITCODE)" }
& "$sys\icacls.exe" "$root\*" /reset /T /C /Q | Out-Null
if ($LASTEXITCODE -ne 0) { throw "No se pudieron reparar los permisos dentro de $root (icacls $LASTEXITCODE)" }

foreach ($f in 'PlexWatchdog.ps1', 'plexwatchdog.config.psd1') {
    $dst = Join-Path $bin $f
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $dst -Force
    # Comprueba que lo instalado se puede leer y es idéntico al original
    if ((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $f)).Hash) { throw "La copia de $f no coincide" }
}

$user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$console = (Get-CimInstance Win32_ComputerSystem).UserName
if ($console -and $console -ne $user) { throw "Estás instalando como $user pero la sesión abierta es de $console. Instálalo desde la cuenta que usa Plex." }

# Tarea 1: arranca Plex como usuario normal, sin privilegios de administrador.
$a = New-ScheduledTaskAction -Execute $cfg.PlexExe -WorkingDirectory (Split-Path $cfg.PlexExe)
$p = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
$s = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances Parallel -Priority 4
$null = Register-ScheduledTask -TaskName $cfg.StartTaskName -Action $a -Principal $p -Settings $s -Description 'La usa PlexWatchdog para arrancar Plex sin privilegios elevados.' -Force

# Tarea 2: el vigilante, al iniciar sesión.
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$a = New-ScheduledTaskAction -Execute $ps -WorkingDirectory $bin -Argument ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f (Join-Path $bin 'PlexWatchdog.ps1'))
$t = New-ScheduledTaskTrigger -AtLogOn -User $user
$p = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
$s = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero) `
        -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
$null = Register-ScheduledTask -TaskName $TaskName -Action $a -Trigger $t -Principal $p -Settings $s -Description 'Vigila Plex y lo reinicia si deja de responder.' -Force

Write-Host "`n[1/3] Instalado en $bin" -ForegroundColor Green
Write-Host "[2/3] Revisando Plex ahora (puede tardar unos 4 minutos)..." -ForegroundColor Green
& $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $bin 'PlexWatchdog.ps1') -FixNow
$ok = ($LASTEXITCODE -eq 0)
Start-ScheduledTask -TaskName $TaskName
Start-Sleep -Seconds 8
if ((Get-ScheduledTask -TaskName $TaskName).State -eq 'Running') { Write-Host "[3/3] Vigilancia activa.`n" -ForegroundColor Green }
else { Write-Host "[3/3] ERROR: el vigilante no se quedó corriendo (código $((Get-ScheduledTaskInfo -TaskName $TaskName).LastTaskResult)).`n" -ForegroundColor Red }
if ($ok) { Write-Host 'RESULTADO: Plex responde (o está terminando su mantenimiento).' -ForegroundColor Green }
else { Write-Host "RESULTADO: Plex SIGUE CAÍDO. El vigilante continuará. Diagnóstico en $root\incidents" -ForegroundColor Red }

$auto = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon').PSObject.Properties['AutoAdminLogon']
if (-not $auto -or $auto.Value -ne '1') {
    Write-Host 'AVISO: Windows no tiene inicio de sesión automático, así que el vigilante reiniciará Plex pero NO Windows.' -ForegroundColor Yellow
}
