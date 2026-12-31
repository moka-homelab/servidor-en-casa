# 7. Respaldos

**Un respaldo que no ha probado no es un respaldo.**

## La regla 3-2-1

- **3** copias de lo importante.
- En **2** medios distintos.
- **1** fuera de la casa.

Dos discos en la misma caja no protegen de un robo, un incendio o un pico eléctrico. RAID tampoco es un respaldo: si borra un archivo, se borra en todos los discos.

## Qué respaldar

| Prioridad | Qué | Dónde está |
| --- | --- | --- |
| Alta | Fotos, videos y documentos propios | Donde los guarde |
| Alta | Archivos `docker-compose.yml` y `.env` | `C:\Servidor` |
| Media | Datos de los contenedores | Volúmenes de Docker |
| Media | Base de datos de Plex | `%LOCALAPPDATA%\Plex Media Server` |
| Baja | Lo que puede volver a conseguir | — |

Plex guarda además parte de su configuración en el registro de Windows. Siga su [guía de respaldo](https://support.plex.tv/articles/201539237-backing-up-plex-media-server-data/).

## Imagen completa de la PC

Un programa como [Veeam Agent](https://www.veeam.com/products/free/microsoft-windows.html), que tiene edición gratuita, copia todo el sistema a otro disco.

1. Programe la copia a una hora en que nadie use el servidor.
2. **Cree la memoria USB de recuperación.** Sin ella no puede restaurar una PC que no enciende.
3. Guarde la clave de cifrado fuera del servidor.

## Copiar un volumen de Docker

Primero detenga el servicio, para que los datos no cambien durante la copia. Ejemplo con Portainer:

```powershell
docker stop portainer
docker volume ls     # busque el nombre exacto del volumen
mkdir C:\Respaldos -Force
docker run --rm -v portainer_portainer-datos:/datos:ro -v C:\Respaldos:/copia alpine tar czf /copia/portainer.tar.gz -C /datos .
docker start portainer
```

## Sus archivos de configuración en GitHub

Un repositorio **privado** sirve para guardar los `docker-compose.yml` con historial. Nunca suba archivos `.env`, contraseñas ni bases de datos.

## Probarlo

Una vez cada tres meses:

1. Elija un archivo al azar y restáurelo en otra carpeta.
2. Ábralo y confirme que sirve.
3. Arranque la PC con la USB de recuperación y confirme que ve sus respaldos. No tiene que restaurar.

## Comprobación

- [ ] Restauré un archivo y lo pude abrir.
- [ ] Tengo una copia fuera de la casa.

Siguiente: [8. Seguridad](08-seguridad.md)
