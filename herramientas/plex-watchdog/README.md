# Vigilante de Plex

Revisa Plex cada minuto y lo reinicia si deja de responder. Es para Plex instalado directo en Windows.

## Qué hace

1. Tras 3 fallas seguidas, guarda un diagnóstico y reinicia Plex.
2. Si Plex está en mantenimiento de su base de datos, **no lo toca**. Interrumpirlo puede dañarla.
3. Si no se recupera, puede reiniciar Windows. **Viene apagado.**

## Instalar

1. Descargue el repositorio completo y descomprímalo en `C:\Servidor`.
2. Abra `plexwatchdog.config.psd1` con el Bloc de notas y confirme que la ruta de `PlexExe` existe.
3. Con la sesión que usa Plex abierta, haga doble clic en `1-Instalar.cmd` y acepte el permiso de administrador.

Al instalarse revisa Plex; **si no responde, lo reinicia en ese momento**.

## Probar sin cambiar nada

En PowerShell como administrador:

```powershell
powershell -ExecutionPolicy Bypass -File C:\ProgramData\PlexWatchdog\bin\PlexWatchdog.ps1 -Once -DryRun
```

Los registros quedan en `C:\ProgramData\PlexWatchdog`.

## Opciones útiles

| Opción | Para qué |
| --- | --- |
| `PublicUrl` | Revisar también su dirección pública. Solo avisa |
| `NtfyUrl`, `DiscordWebhookUrl` | Recibir avisos. Trate esas direcciones como claves |
| `AllowReboot` | Permitir que reinicie Windows |

Si cambia la configuración, vuelva a ejecutar `1-Instalar.cmd`.

## Quitar

Doble clic en `Desinstalar.cmd`. Plex sigue funcionando.
