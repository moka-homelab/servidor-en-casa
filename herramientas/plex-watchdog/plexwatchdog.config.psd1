@{
    # --- Qué se revisa ---------------------------------------------------
    LocalUrl   = 'http://127.0.0.1:32400/identity'          # decide si hay que reiniciar
    PublicUrl  = ''     # opcional: su dirección pública de Plex. Solo avisa

    # --- Ritmo -------------------------------------------------------------
    CheckIntervalSec     = 60    # cada cuánto se revisa
    FailuresBeforeAction = 3     # fallos seguidos antes de actuar (~3 min)
    HttpTimeoutSec       = 15
    StartupGraceSec      = 300   # espera tras encender Windows
    GracefulStopSec      = 30    # tiempo para que Plex cierre solo antes de forzarlo
    RecoveryWaitSec      = 180   # cuánto esperar a que Plex vuelva

    # --- Escalamiento a reinicio de Windows ----------------------------------
    AllowReboot              = $false     # póngalo en $true solo después de probar
    RestartsBeforeReboot     = 2      # reinicios de Plex fallidos antes de reiniciar Windows
    EscalationWindowMin      = 60     # ...contados dentro de esta ventana
    MaxRebootsPer24h         = 1
    MinUptimeBeforeRebootMin = 60
    RebootDelaySec           = 120    # 'shutdown /a' cancela durante este tiempo
    RequireAutoLogon         = $true  # no reiniciar Windows si nadie iniciaría sesión después
    RetryRestartMin          = 30     # si no se puede reiniciar Windows, reintentar Plex cada N min
    MinFreeGB                = 1
    MaintenanceAlertMin      = 60

    # --- Avisos (opcional; vacío = desactivado) --------------------------------
    NtfyUrl           = ''
    DiscordWebhookUrl = ''
    AlertThrottleMin  = 60

    # --- Rutas y nombres ---------------------------------------------------------
    PlexExe       = 'C:\Program Files\Plex\Plex Media Server\Plex Media Server.exe'
    ServiceNames  = @('PlexService', 'PlexMediaServer', 'Plex Media Server')
    StartTaskName = 'PlexWatchdog-IniciarPlex'
    DataRoot      = 'C:\ProgramData\PlexWatchdog'
    RetentionDays = 30
    DryRun        = $false
}
