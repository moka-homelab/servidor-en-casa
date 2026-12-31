# 2. Docker

## Qué es

Un **contenedor** es un programa empacado con todo lo que necesita. Si no le gusta, lo borra y Windows queda igual. Un archivo `docker-compose.yml` describe qué instalar y cómo.

## 2.1 Instalar

1. Abra PowerShell **como administrador** y escriba:

   ```powershell
   wsl --install --no-distribution
   ```

2. Reinicie.
3. Descargue Docker Desktop desde la [página oficial](https://docs.docker.com/desktop/setup/install/windows-install/) e instálelo con la opción **WSL 2**.
4. Ábralo y espere a que diga que el motor está corriendo.
5. En **Settings** → **General**, active que arranque al iniciar sesión.

Si dice que falta la virtualización, hay que activarla en el BIOS o UEFI. El nombre cambia según la marca: *Intel VT-x*, *AMD-V* o *SVM*.

## 2.2 Poner un límite de memoria

Sin límite, Docker puede quitarle memoria a Windows y a Plex.

1. Abra el Bloc de notas y pegue:

   ```ini
   [wsl2]
   memory=6GB
   swap=2GB
   ```

   Use cerca de un tercio de su memoria: 6 GB si tiene 16, o 12 GB si tiene 32.

2. Guárdelo como `.wslconfig` en `C:\Users\SU_USUARIO`, con el tipo **Todos los archivos** para que no termine en `.txt`.
3. Cierre Docker Desktop, escriba `wsl --shutdown` en PowerShell y vuelva a abrirlo.

## 2.3 Su primer contenedor

1. Descargue este repositorio en `C:\Servidor`.
2. En PowerShell:

   ```powershell
   cd C:\Servidor\docker\prueba
   docker compose up -d
   ```

3. Abra <http://localhost:8080>. Debe ver una página de bienvenida.
4. Bórrelo:

   ```powershell
   docker compose down
   ```

Acaba de instalar, usar y quitar un servidor web sin dejar rastro.

## Comandos que va a repetir

Ejecútelos dentro de la carpeta del servicio.

| Comando | Para qué |
| --- | --- |
| `docker compose up -d` | Crear o actualizar |
| `docker compose down` | Detener y quitar. Los datos en volúmenes se conservan |
| `docker compose logs --tail 50` | Ver qué está pasando |
| `docker ps` | Ver qué está corriendo |

**Cuidado:** `docker compose down -v` también borra los datos.

## Entender los puertos

- `"127.0.0.1:8080:80"`: solo se abre desde esa misma PC.
- `"8080:80"`: se abre desde toda su red.

Empiece siempre con `127.0.0.1` y ábralo solo si lo necesita.

## Comprobación

- [ ] Vi la página de prueba y luego la borré.
- [ ] Docker arranca solo al iniciar sesión.

Siguiente: [3. Plex](03-plex.md)
