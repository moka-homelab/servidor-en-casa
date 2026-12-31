# Servidor en casa

Guía en español para convertir una PC con Windows en un servidor: ver sus videos en cualquier pantalla, correr programas en Docker y mantener todo vigilado, actualizado y respaldado.

Está hecha para aprender. Explica qué se hace, por qué y cómo comprobar que quedó bien. No hace falta saber programar.

## Qué va a tener al final

- **Plex** con sus propios videos, música y fotos.
- **Docker** para instalar programas sin ensuciar Windows.
- **Acceso desde afuera** sin abrir puertos en el router.
- **Vigilantes** que recuperan Plex y Docker si se cuelgan.
- **[Panel](herramientas/panel/README.md)** que muestra en vivo cómo está el equipo y quién está viendo Plex.
- **Respaldos** probados.

## Así se ve

**El panel**, con el estado del equipo en vivo:

![Panel animado con procesador, memoria, red y discos](imagenes/panel.gif)

**La instalación con un clic:**

![Animación de la instalación, paso a paso](imagenes/instalador.gif)

*Con datos inventados. La instalación es la salida real del programa, acelerada: en su PC tarda de 20 a 60 minutos.*

## Qué gana

- Sus videos, música y fotos en el televisor, el celular o la tableta, desde su propia PC.
- Sus archivos se quedan en su casa, no en un servicio de otra empresa.
- Se cuida bastante solo: se actualiza, se recupera de fallas comunes y le muestra cómo está.
- Aprovecha una PC que ya tiene y aprende cómo funciona un servidor.

## Elija cómo empezar

| | |
| --- | --- |
| **Solo quiero que funcione** | [Instalación con un clic](guia/instalador.md): descargue, extraiga y abra **INSTALAR.bat** |
| **Quiero aprender** | Siga la ruta de abajo, paso a paso |

Las dos llegan casi a lo mismo. Con el instalador le quedan pendientes el acceso desde afuera, los respaldos y la revisión de seguridad.

## Ruta

Siga el orden. Cada paso termina con una comprobación; no avance si falla.

| Paso | Qué hace |
| --- | --- |
| [0. Antes de empezar](guia/00-antes-de-empezar.md) | Equipo, costos y decisiones |
| [1. Preparar Windows](guia/01-preparar-windows.md) | Energía, red y cuentas |
| [2. Docker](guia/02-docker.md) | Instalarlo y correr su primer contenedor |
| [3. Plex](guia/03-plex.md) | Ordenar e importar su contenido |
| [4. Panel y actualizaciones](guia/04-panel-y-actualizaciones.md) | Portainer y Watchtower |
| [5. Acceso desde afuera](guia/05-acceso-desde-afuera.md) | Tailscale y acceso remoto de Plex |
| [6. Vigilancia](guia/06-vigilancia.md) | Detectar y corregir fallas |
| [7. Respaldos](guia/07-respaldos.md) | Copiar y probar la restauración |
| [8. Seguridad](guia/08-seguridad.md) | Lista de revisión |
| [9. Mantenimiento y problemas](guia/09-mantenimiento-y-problemas.md) | Qué revisar y qué hacer si falla |
| [Glosario](guia/glosario.md) | Palabras que se repiten |

¿Tiene poco tiempo? Con los pasos 0 a 3 ya puede ver sus videos en casa.

## Qué incluye el repositorio

- `docker/`: archivos listos para usar, uno por servicio.
- `herramientas/`: vigilantes de [Plex](herramientas/plex-watchdog/README.md) y [Docker](herramientas/docker-watchdog/README.md), [revisión de discos](herramientas/revisar-discos/README.md) y [panel del equipo](herramientas/panel/README.md).
- `instalador/`: lo que usa **INSTALAR.bat**.
- `pruebas/`: revisan el instalador sin instalar nada.

Para descargarlo todo: baje la [última versión](https://github.com/moka-homelab/servidor-en-casa/releases/latest/download/servidor-en-casa.zip), y descomprímalo en `C:\Servidor`.

## Sobre el contenido

Esta guía es para contenido **propio o que usted tenga derecho a usar**: videos familiares, su música, obras de dominio público o con licencia libre. No explica cómo descargar material protegido ni cómo saltarse protecciones o pagos. Las reglas cambian según el país; infórmese sobre las del suyo.

## Estado

Versión inicial, basada en un servidor doméstico real. Las plantillas se simplificaron para esta guía. Pruébelas primero en un equipo sin datos importantes.

¿Algo no funcionó o no se entendió? Abra un [issue](../../issues). Vea qué cambió en cada versión en [CHANGELOG.md](CHANGELOG.md).

Hecho con ayuda de Claude (Anthropic). Licencia [MIT](LICENSE).
