# 4. Panel y actualizaciones

## 4.1 Portainer

Es una página para ver y manejar los contenedores sin comandos.

1. En PowerShell:

   ```powershell
   cd C:\Servidor\docker\portainer
   docker compose up -d
   ```

2. Abra <https://localhost:9443>. El navegador avisa que el certificado no es conocido; es normal, porque lo creó su propia PC.
3. Si le pide un **Setup token**, búsquelo así y copie lo que sigue a `setup_token=`:

   ```powershell
   docker logs portainer 2>&1 | Select-String setup_token
   ```

4. Cree el usuario con una contraseña larga. Tiene **5 minutos** desde que arrancó. Si se vencen, ejecute `docker restart portainer` y empiece de nuevo.

**Quien entra a Portainer controla todo Docker.** Por eso la plantilla solo lo abre en esa PC. No lo publique en internet.

## 4.2 Actualizar los contenedores

Elija **una** de las dos formas:

| | Watchtower | Diun |
| --- | --- | --- |
| Qué hace | Actualiza solo | Solo revisa y lo anota |
| Ventaja | No se le olvida | Usted decide cuándo |
| Riesgo | Una versión nueva puede fallar de madrugada | Puede quedarse atrasado |

```powershell
cd C:\Servidor\docker\watchtower     # o ...\docker\diun
docker compose up -d
```

Antes, cambie la zona horaria en el archivo.

**No actualice solas las bases de datos.** Un cambio de versión puede dejarlas sin arrancar. Agréguelas a `WATCHTOWER_DISABLE_CONTAINERS`.

Las dos herramientas usan `docker.sock`, que da control total de Docker. Instale solo imágenes de proyectos en los que confíe.

## 4.3 Lo demás

- **Windows:** automático, con las horas activas del paso 1.
- **Plex:** avisa en su propia página. Actualice cuando nadie lo esté viendo.
- **Docker Desktop:** hágalo a mano, después de un respaldo.
- **Otros programas:** `winget upgrade` muestra lo pendiente.

## Comprobación

- [ ] Entro a Portainer desde el servidor, pero no desde otro equipo.
- [ ] `docker logs watchtower` o `docker logs diun` no muestra errores.

Siguiente: [5. Acceso desde afuera](05-acceso-desde-afuera.md)
