# 8. Seguridad

Revise esta lista al terminar la instalación y cada tres meses.

## Cuentas

- [ ] Cada servicio tiene una contraseña distinta, en un gestor de contraseñas.
- [ ] Hay verificación en dos pasos en Plex, Tailscale y GitHub.
- [ ] No quedó ningún usuario con la clave de fábrica.

## Red

- [ ] El router tiene la última versión y su propia contraseña cambiada.
- [ ] UPnP está apagado.
- [ ] No hay puertos abiertos que no reconozca.
- [ ] Los paneles solo se abren desde el servidor.

Para ver qué escucha en su PC:

```powershell
Get-NetTCPConnection -State Listen |
  Sort-Object LocalPort |
  Select-Object LocalAddress, LocalPort, @{n='Programa';e={(Get-Process -Id $_.OwningProcess).ProcessName}}
```

`127.0.0.1` es solo esa PC. `0.0.0.0` o `::` es toda la red, si el firewall lo permite.

## Windows

- [ ] El antivirus y el firewall están activos.
- [ ] No hay exclusiones amplias en el antivirus, como un disco completo.
- [ ] El disco del sistema está cifrado y la clave de recuperación, guardada en otro lugar.

## Docker

- [ ] Sé de dónde viene cada imagen que uso.
- [ ] Solo tienen acceso a `docker.sock` los que lo necesitan.
- [ ] Las claves están en un archivo `.env`, no dentro del `docker-compose.yml`.

Así se separan:

```yaml
# docker-compose.yml
environment:
  CLAVE: ${CLAVE}
```

```ini
# .env, en la misma carpeta. No se comparte ni se sube.
CLAVE=su-clave-larga
```

## Tareas y scripts

Un script que corre como administrador debe estar en una carpeta que **solo un administrador** pueda modificar. Si cualquiera puede editarlo, cualquiera puede tomar control de la PC. Los instaladores de esta guía ya protegen la suya.

## Si cree que alguien entró

1. Desconecte el cable de red. No apague la PC si quiere conservar evidencia.
2. Desde **otro** equipo, cambie las contraseñas y cierre las sesiones.
3. Restaure desde un respaldo anterior al problema.

Siguiente: [9. Mantenimiento y problemas](09-mantenimiento-y-problemas.md)
