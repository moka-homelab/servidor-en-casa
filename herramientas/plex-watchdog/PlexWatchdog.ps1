#Requires -Version 5.1
<#
.SYNOPSIS
    Vigila Plex Media Server (nativo en Windows) y lo recupera de forma escalonada.
.DESCRIPTION
    Nivel 1  Reinicia Plex.
    Nivel 2  Si vuelve a fallar tras varios reinicios de Plex, reinicia Windows (con tope diario).
    No toca nada si Plex responde 503 "Maintenance" (migración o mantenimiento de la base de datos).
.PARAMETER Once
    Un solo chequeo y sale.
.PARAMETER DryRun
    Registra lo que haría, sin hacerlo.
.PARAMETER FixNow
    Si Plex está caído lo reinicia ya, sin esperar varios fallos. Nunca reinicia Windows.
#>
[CmdletBinding()]
param(
    [string]$ConfigPath,
    [switch]$Once,
    [switch]$DryRun,
    [switch]$FixNow,
    [switch]$LoadOnly   # solo para pruebas: carga las funciones y no hace nada
)
$ErrorActionPreference = 'Stop'
# En Windows PowerShell 5.1, $PSScriptRoot puede estar vacío dentro de param(); aquí ya tiene valor.
if (-not $ConfigPath) { $ConfigPath = Join-Path $PSScriptRoot 'plexwatchdog.config.psd1' }
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$Cfg = Import-PowerShellDataFile -LiteralPath $ConfigPath
if ($DryRun) { $Cfg.DryRun = $true }
$LogDir      = Join-Path $Cfg.DataRoot 'logs'
$IncidentDir = Join-Path $Cfg.DataRoot 'incidents'
$StatePath   = Join-Path $Cfg.DataRoot $(if ($Cfg.DryRun) { 'state.dryrun.json' } else { 'state.json' })
$PausePath   = Join-Path $Cfg.DataRoot 'PAUSE'

# Solo procesos del servidor. No incluye el cliente "Plex" ni "Plex Update Service".
$PlexProcessNames = @('Plex Media Server', 'Plex Media Scanner', 'Plex Transcoder', 'Plex Tuner Service',
                      'PlexScriptHost', 'Plex Script Host', 'Plex DLNA Server', 'Plex Relay')

function Get-Now { [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

function Write-Log {
    param([string]$Message, [string]$Level = 'INFO')
    $line = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    Write-Host $line
    try { Add-Content -LiteralPath (Join-Path $LogDir ('plexwatchdog-{0}.log' -f (Get-Date -Format 'yyyyMMdd'))) -Value $line -Encoding UTF8 } catch { }
}

# ---------------------------------------------------------------- estado
function Get-State {
    $s = @{ Failures = 0; Restarts = @(); Reboots = @(); MaintenanceSince = 0; PublicFailures = 0; Alerts = @{} }
    if (Test-Path -LiteralPath $StatePath) {
        try {
            $j = Get-Content -LiteralPath $StatePath -Raw -Encoding UTF8 | ConvertFrom-Json
            $s.Failures         = [int]$j.Failures
            $s.Restarts         = @($j.Restarts | Where-Object { $_ } | ForEach-Object { [long]$_ })
            $s.Reboots          = @($j.Reboots  | Where-Object { $_ } | ForEach-Object { [long]$_ })
            $s.MaintenanceSince = [long]$j.MaintenanceSince
            $s.PublicFailures   = [int]$j.PublicFailures
            if ($j.Alerts) { foreach ($p in $j.Alerts.PSObject.Properties) { $s.Alerts[$p.Name] = [long]$p.Value } }
        } catch { Write-Log "Estado ilegible, empiezo de cero: $($_.Exception.Message)" 'WARN' }
    }
    return $s
}

function Save-State {
    param($State)
    $limit = (Get-Now) - 172800
    $State.Restarts = @($State.Restarts | Where-Object { $_ -gt $limit })
    $State.Reboots  = @($State.Reboots  | Where-Object { $_ -gt $limit })
    $tmp = "$StatePath.tmp"
    $State | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $tmp -Encoding UTF8
    Move-Item -LiteralPath $tmp -Destination $StatePath -Force
}

function Send-Alert {
    param($State, [string]$Key, [string]$Message)
    $now = Get-Now
    if ($State.Alerts.ContainsKey($Key) -and ($now - $State.Alerts[$Key]) -lt ($Cfg.AlertThrottleMin * 60)) { return }
    $State.Alerts[$Key] = $now
    Write-Log $Message 'ALERT'
    if ($Cfg.DryRun) { return }
    $bytes = [Text.Encoding]::UTF8.GetBytes("Plex en $($env:COMPUTERNAME): $Message")
    try { if ($Cfg.NtfyUrl) { $null = Invoke-RestMethod -Uri $Cfg.NtfyUrl -Method Post -Body $bytes -TimeoutSec 15 } }
    catch { Write-Log "No se pudo avisar por ntfy: $($_.Exception.Message)" 'WARN' }
    try {
        if ($Cfg.DiscordWebhookUrl) {
            $body = [Text.Encoding]::UTF8.GetBytes((@{ content = "Plex: $Message" } | ConvertTo-Json))
            $null = Invoke-RestMethod -Uri $Cfg.DiscordWebhookUrl -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 15
        }
    } catch { Write-Log "No se pudo avisar por Discord: $($_.Exception.Message)" 'WARN' }
}

# ---------------------------------------------------------------- chequeos
function Get-HttpResult {
    param([string]$Url)
    $code = 0; $body = ''; $err = ''; $resp = $null
    try {
        $req = [Net.WebRequest]::Create($Url)
        $req.Timeout = $Cfg.HttpTimeoutSec * 1000
        $req.ReadWriteTimeout = $Cfg.HttpTimeoutSec * 1000
        $req.AllowAutoRedirect = $false
        $req.KeepAlive = $false
        $req.UserAgent = 'PlexWatchdog/1.0'
        if (([Uri]$Url).IsLoopback) { $req.Proxy = $null }
        $resp = $req.GetResponse()
    } catch {
        $e = $_.Exception
        while ($e -and -not ($e -is [Net.WebException])) { $e = $e.InnerException }
        if ($e -and $e.Response) { $resp = $e.Response } else { $err = $_.Exception.Message }
    }
    if ($resp) {
        try {
            $code = [int]$resp.StatusCode
            $reader = New-Object IO.StreamReader($resp.GetResponseStream())
            $buf = New-Object char[] 4096
            $n = $reader.ReadBlock($buf, 0, $buf.Length)
            if ($n -gt 0) { $body = -join $buf[0..($n - 1)] }
        } catch { $err = $_.Exception.Message } finally { $resp.Close() }
    }
    return [pscustomobject]@{ Code = $code; Body = $body; Error = $err }
}

function Get-PlexHealth {
    $r = Get-HttpResult -Url $Cfg.LocalUrl
    if ($r.Code -eq 200 -and $r.Body -match 'MediaContainer') { $status = 'Up' }
    elseif ($r.Code -eq 503 -and $r.Body -match 'title="Maintenance"') { $status = 'Maintenance' }
    else { $status = 'Down' }
    $detail = if ($r.Code) { "HTTP $($r.Code)" } else { "sin respuesta ($($r.Error))" }
    return [pscustomobject]@{ Status = $status; Detail = $detail }
}

function Test-PlexInstallerRunning {
    return [bool](Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -like 'PlexMediaServer-*' })
}

# ---------------------------------------------------------------- datos de Plex
function Get-PlexDataPath {
    $base = $null
    try { $base = (Get-ItemProperty -Path 'HKCU:\Software\Plex, Inc.\Plex Media Server' -Name LocalAppDataPath -ErrorAction Stop).LocalAppDataPath } catch { }
    if (-not $base) { $base = $env:LOCALAPPDATA }
    if (-not $base) { return $null }
    $p = Join-Path $base 'Plex Media Server'
    if (Test-Path -LiteralPath $p) { return $p }
    return $null
}

# Problemas que un reinicio de Windows NO arregla.
function Get-RebootBlocker {
    $data = Get-PlexDataPath
    if (-not $data) { return $null }
    try {
        $free = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($data))).AvailableFreeSpace / 1GB
        if ($free -lt $Cfg.MinFreeGB) { return ('disco casi lleno en {0} ({1:N1} GB libres)' -f [IO.Path]::GetPathRoot($data), $free) }
    } catch { }
    $log = Join-Path (Join-Path $data 'Logs') 'Plex Media Server.log'
    if ((Test-Path -LiteralPath $log) -and (Get-Item -LiteralPath $log).LastWriteTime -gt (Get-Date).AddHours(-1)) {
        $hit = Get-Content -LiteralPath $log -Tail 2000 -Encoding UTF8 -ErrorAction SilentlyContinue |
               Where-Object { $_ -match 'disk image is malformed|Unable to set up server|database corruption' } | Select-Object -Last 1
        if ($hit) { return 'el log de Plex indica un problema con la base de datos' }
    }
    return $null
}

function Save-Incident {
    param([string]$Reason)
    try {
        $dir = Join-Path $IncidentDir (Get-Date -Format 'yyyyMMdd-HHmmss')
        $null = New-Item -ItemType Directory -Path $dir -Force
        $out = New-Object Collections.Generic.List[string]
        $out.Add("Motivo: $Reason"); $out.Add("Fecha: $(Get-Date)")
        $data = Get-PlexDataPath
        $out.Add("Datos de Plex: $(if ($data) { $data } else { 'NO ENCONTRADOS' })")
        try {
            $os = Get-CimInstance Win32_OperatingSystem -OperationTimeoutSec 20
            $out.Add('RAM libre: {0:N1} de {1:N1} GB; encendido desde {2}' -f ($os.FreePhysicalMemory / 1MB), ($os.TotalVisibleMemorySize / 1MB), $os.LastBootUpTime)
            $out.Add((Get-CimInstance Win32_LogicalDisk -OperationTimeoutSec 20 | Format-Table DeviceID, VolumeName,
                @{ n = 'LibreGB'; e = { [math]::Round($_.FreeSpace / 1GB, 1) } }, @{ n = 'TotalGB'; e = { [math]::Round($_.Size / 1GB, 1) } } -AutoSize | Out-String))
        } catch { $out.Add("CIM: $($_.Exception.Message)") }
        $out.Add((Get-Process -Name $PlexProcessNames -ErrorAction SilentlyContinue |
            Format-Table Id, ProcessName, StartTime, CPU, @{ n = 'MB'; e = { [int]($_.WorkingSet64 / 1MB) } }, HandleCount -AutoSize | Out-String))
        try {
            $out.Add((Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; Level = 1, 2; StartTime = (Get-Date).AddHours(-3) } -MaxEvents 40 -ErrorAction Stop |
                Format-List TimeCreated, ProviderName, Id, Message | Out-String))
        } catch { $out.Add("Eventos: $($_.Exception.Message)") }
        $out | Set-Content -LiteralPath (Join-Path $dir 'resumen.txt') -Encoding UTF8
        if ($data) {
            foreach ($n in 'Plex Media Server.log', 'Plex Media Server.1.log') {
                $src = Join-Path (Join-Path $data 'Logs') $n
                if (Test-Path -LiteralPath $src) {
                    # Se ocultan los tokens de acceso de Plex
                    Get-Content -LiteralPath $src -Tail 1500 -Encoding UTF8 |
                        ForEach-Object { $_ -replace '(?i)(X-Plex-Token["'']?\s*(?:=>|=|:|%3D)\s*["'']?)[^&\s"'']+', '$1OCULTO' } |
                        Set-Content -LiteralPath (Join-Path $dir $n) -Encoding UTF8
                }
            }
        }
        Write-Log "Diagnóstico guardado en $dir"
    } catch { Write-Log "No se pudo guardar el diagnóstico: $($_.Exception.Message)" 'WARN' }
}

# ---------------------------------------------------------------- acciones
function Get-PlexService {
    foreach ($n in $Cfg.ServiceNames) {
        $s = Get-Service -Name $n -ErrorAction SilentlyContinue
        if ($s -and $s.StartType -ne 'Disabled') { return $s }
    }
    return $null
}

function Stop-Plex {
    # Primero cierre ordenado (protege la base de datos); forzado solo si no cierra.
    if (Get-Process -Name 'Plex Media Server' -ErrorAction SilentlyContinue) {
        try { $null = & taskkill.exe /IM 'Plex Media Server.exe' 2>&1 } catch { }
    }
    for ($i = 0; $i -lt $Cfg.GracefulStopSec; $i += 2) {
        if (-not (Get-Process -Name 'Plex Media Server' -ErrorAction SilentlyContinue)) { break }
        Start-Sleep -Seconds 2
    }
    $left = @(Get-Process -Name $PlexProcessNames -ErrorAction SilentlyContinue)
    if ($left.Count) {
        Write-Log "Cierre forzado de: $(($left.ProcessName | Sort-Object -Unique) -join ', ')" 'ACTION'
        $left | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 3
    }
    return -not (Get-Process -Name 'Plex Media Server' -ErrorAction SilentlyContinue)
}

function Restart-Plex {
    if ($Cfg.DryRun) { Write-Log '[DRYRUN] reiniciaría Plex' 'ACTION'; return $true }
    Write-Log 'Reiniciando Plex Media Server' 'ACTION'
    try {
        $svc = Get-PlexService
        if ($svc) {
            Write-Log "Plex corre como servicio '$($svc.Name)'"
            try { Stop-Service -Name $svc.Name -Force -ErrorAction Stop } catch { Write-Log "Stop-Service: $($_.Exception.Message)" 'WARN' }
        }
        if (-not (Stop-Plex)) { Write-Log 'El proceso de Plex no se deja cerrar' 'ERROR'; return $false }
        # Sin servicio, se arranca con una tarea SIN privilegios de administrador:
        # Plex está expuesto a internet y no debe heredar los permisos de este script.
        if ($svc) { Start-Service -Name $svc.Name } else { Start-ScheduledTask -TaskName $Cfg.StartTaskName }
    } catch { Write-Log "Fallo al reiniciar Plex: $($_.Exception.Message)" 'ERROR'; return $false }

    for ($t = 0; $t -lt $Cfg.RecoveryWaitSec; $t += 10) {
        Start-Sleep -Seconds 10
        $h = Get-PlexHealth
        if ($h.Status -eq 'Up') { Write-Log 'Plex volvió a responder' 'OK'; return $true }
        if ($h.Status -eq 'Maintenance') { Write-Log 'Plex arrancó y está en mantenimiento; lo dejo terminar'; return $true }
    }
    Write-Log "Plex no respondió en $($Cfg.RecoveryWaitSec) s" 'ERROR'
    return $false
}

function Get-UptimeMin { ((Get-Date) - (Get-CimInstance Win32_OperatingSystem -OperationTimeoutSec 20).LastBootUpTime).TotalMinutes }

function Test-AutoLogon {
    try { return ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -Name AutoAdminLogon -ErrorAction Stop).AutoAdminLogon -eq '1') }
    catch { return $false }
}

# Devuelve el motivo por el que NO se puede reiniciar Windows, o $null si se puede.
function Get-RebootDenial {
    param($State)
    if (-not $Cfg.AllowReboot) { return 'AllowReboot está en $false' }
    $n = @($State.Reboots | Where-Object { $_ -gt ((Get-Now) - 86400) }).Count
    if ($n -ge $Cfg.MaxRebootsPer24h) { return "ya hubo $n reinicio(s) en 24 h" }
    $up = Get-UptimeMin
    if ($up -lt $Cfg.MinUptimeBeforeRebootMin) { return "Windows lleva solo $([int]$up) min encendido" }
    if ($Cfg.RequireAutoLogon -and -not (Test-AutoLogon)) { return 'no hay inicio de sesión automático: tras reiniciar, Plex y Docker quedarían apagados' }
    return Get-RebootBlocker
}

function Invoke-Reboot {
    if ($Cfg.DryRun) { Write-Log '[DRYRUN] reiniciaría Windows' 'ACTION'; return $true }
    Write-Log "REINICIO de Windows en $($Cfg.RebootDelaySec) s (cancelar: shutdown /a)" 'ACTION'
    & shutdown.exe /r /t $Cfg.RebootDelaySec /d p:4:1 /c "PlexWatchdog: Plex no se recupera. Para cancelar: shutdown /a"
    if ($LASTEXITCODE -ne 0) { Write-Log "shutdown.exe devolvió $LASTEXITCODE" 'ERROR'; return $false }
    # Windows se apaga durante esta espera; si alguien cancela, la vigilancia sigue.
    Start-Sleep -Seconds ($Cfg.RebootDelaySec + 60)
    return $true
}

# ---------------------------------------------------------------- lógica
function Invoke-Recovery {
    param($State, [string]$Detail)
    $now = Get-Now
    $lastReboot = [long](@($State.Reboots) + 0 | Measure-Object -Maximum).Maximum
    $since = [math]::Max($now - $Cfg.EscalationWindowMin * 60, $lastReboot)
    $recent = @($State.Restarts | Where-Object { $_ -gt $since })

    if ($recent.Count -ge $Cfg.RestartsBeforeReboot) {
        $why = Get-RebootDenial -State $State
        if (-not $why) {
            Save-Incident -Reason "Plex caído ($Detail) tras $($recent.Count) reinicios de Plex; se reinicia Windows"
            Send-Alert $State 'reboot' "$($recent.Count) reinicios de Plex no bastaron ($Detail). Reinicio Windows."
            # Se registra ANTES de reiniciar para que el tope diario se respete siempre.
            $State.Reboots = @($State.Reboots) + $now
            Save-State $State
            if (-not (Invoke-Reboot)) { $State.Reboots = @($State.Reboots | Where-Object { $_ -ne $now }) }
            $State.Failures = 0
            return
        }
        Send-Alert $State 'stuck' "Plex sigue caído ($Detail) y no reinicio Windows: $why. Requiere revisión manual."
        $lastRestart = ($recent | Measure-Object -Maximum).Maximum
        if (($now - $lastRestart) -lt ($Cfg.RetryRestartMin * 60)) { return }
    }

    Save-Incident -Reason "Plex caído ($Detail)"
    $State.Restarts = @($State.Restarts) + $now
    Save-State $State
    if (Restart-Plex) {
        $State.Failures = 0
        Send-Alert $State 'restarted' "estaba caído ($Detail) y lo reinicié."
    } else {
        Send-Alert $State 'restartfail' "está caído ($Detail) y el reinicio de Plex no funcionó."
    }
}

function Invoke-Cycle {
    param($State, [switch]$Immediate)
    if (Test-Path -LiteralPath $PausePath) { return }
    if (Test-PlexInstallerRunning) { Write-Log 'Hay una actualización de Plex en curso; no intervengo'; $State.Failures = 0; return }

    $h = Get-PlexHealth
    if ($h.Status -eq 'Maintenance') {
        $State.Failures = 0
        if (-not $State.MaintenanceSince) { $State.MaintenanceSince = Get-Now; Write-Log 'Plex está en mantenimiento de base de datos; no lo toco' }
        elseif (((Get-Now) - $State.MaintenanceSince) -gt ($Cfg.MaintenanceAlertMin * 60)) {
            Send-Alert $State 'maintenance' "lleva más de $($Cfg.MaintenanceAlertMin) min en mantenimiento de base de datos. No lo reinicio; revisa los logs."
        }
        return
    }
    $State.MaintenanceSince = 0

    if ($h.Status -eq 'Down') {
        $State.Failures++
        Write-Log "Plex no responde bien: $($h.Detail) (fallo $($State.Failures) de $($Cfg.FailuresBeforeAction))" 'WARN'
        if ($Immediate -or $State.Failures -ge $Cfg.FailuresBeforeAction) { Invoke-Recovery -State $State -Detail $h.Detail }
        return
    }

    if ($State.Failures) { Write-Log 'Plex responde de nuevo' 'OK' }
    $State.Failures = 0
    if ($Cfg.PublicUrl) {
        # Plex local está bien: si falla la URL pública es el túnel, el DNS o internet, y reiniciar Plex no ayuda.
        $p = Get-HttpResult -Url $Cfg.PublicUrl
        if ($p.Code -ge 200 -and $p.Code -lt 500) {
            if ($State.PublicFailures -ge $Cfg.FailuresBeforeAction) { Write-Log 'La URL pública responde de nuevo' 'OK' }
            $State.PublicFailures = 0
        } else {
            $State.PublicFailures++
            if ($State.PublicFailures -ge $Cfg.FailuresBeforeAction) {
                $d = if ($p.Code) { "HTTP $($p.Code)" } else { $p.Error }
                Send-Alert $State 'public' "funciona en local pero la URL pública falla ($d). Revisa el túnel/proxy, el DNS o internet."
            }
        }
    }
}

function Invoke-Housekeeping {
    Get-ChildItem -LiteralPath $LogDir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-$Cfg.RetentionDays) } | Remove-Item -Force -ErrorAction SilentlyContinue
    Get-ChildItem -LiteralPath $IncidentDir -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-$Cfg.RetentionDays) } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

# ---------------------------------------------------------------- principal
if ($LoadOnly) { return }
foreach ($d in $LogDir, $IncidentDir) { $null = New-Item -ItemType Directory -Path $d -Force }

if ($FixNow) {
    $st = Get-State
    $h = Get-PlexHealth
    Write-Log "Estado actual de Plex: $($h.Status) ($($h.Detail))"
    if ($h.Status -eq 'Down') {
        Save-Incident -Reason "FixNow: Plex caído ($($h.Detail))"
        $st.Restarts = @($st.Restarts) + (Get-Now)
        if (Restart-Plex) { $st.Failures = 0 }
        Save-State $st
    }
    exit $(if ((Get-PlexHealth).Status -eq 'Down') { 1 } else { 0 })
}

Write-Log "PlexWatchdog iniciado (DryRun=$([bool]$Cfg.DryRun))"
if (-not $Once) {
    try { if ((Get-UptimeMin) -lt 10) { Start-Sleep -Seconds $Cfg.StartupGraceSec } } catch { }
}
$lastClean = [datetime]::MinValue
while ($true) {
    try {
        $st = Get-State
        Invoke-Cycle -State $st
        Save-State $st
        if ($lastClean -lt (Get-Date).AddDays(-1)) { Invoke-Housekeeping; $lastClean = Get-Date }
    } catch { Write-Log "Error en el ciclo: $($_.Exception.Message)" 'ERROR' }
    if ($Once) { break }
    Start-Sleep -Seconds $Cfg.CheckIntervalSec
}
