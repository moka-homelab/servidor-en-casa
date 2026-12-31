# Instalación con un clic

Para probarlo o tenerlo funcionando sin seguir la guía. Si después quiere entender qué hizo, cada parte está explicada en los [pasos](../README.md#ruta).

## Instalar

1. Descargue la **[última versión](https://github.com/moka-homelab/servidor-en-casa/releases/latest/download/servidor-en-casa.zip)**.
2. Clic derecho en el archivo → **Extraer todo**. No lo abra desde dentro del ZIP.
3. Guarde su trabajo y cierre los programas.
4. Doble clic en **INSTALAR.bat** y responda **Sí** al permiso de administrador.
5. Lea el resumen y presione **ENTER**.
6. Si pide reiniciar, acepte. Al entrar otra vez a Windows, la instalación **sigue sola**.

Tarda de 20 a 60 minutos, según su internet.

¿Quiere ver antes qué haría? Abra **PROBAR SIN INSTALAR.bat**. No cambia nada.

## Qué hace

| Qué | Para qué |
| --- | --- |
| Revisa la PC | Se detiene si no cumple los requisitos |
| WSL 2 y Docker Desktop | Correr programas en contenedores |
| Plex y sus carpetas | Ver sus videos, en `C:\Servidor\Multimedia` |
| Portainer | Panel para ver los contenedores |
| Watchtower | Actualizar los contenedores cada madrugada |
| Vigilantes | Reiniciar Plex o Docker si se cuelgan. Nunca reinician Windows |
| [Panel](../herramientas/panel/README.md) | Ver el estado del equipo en http://localhost:8790. Instala Python si falta |
| Energía y memoria | Evitar la suspensión y limitar lo que usa Docker |

Docker y Plex se descargan con winget, el instalador de programas de Windows. **Si ya tiene algo instalado, no lo cambia.** Si ya tenía contenedores, no instala Watchtower, porque también los actualizaría.

Para quitar alguna parte, cambie `$true` por `$false` en `instalador\opciones.psd1` antes de instalar.

## Así se ve

![Animación de la instalación, paso a paso](../imagenes/instalador.gif)

*Salida real del programa con datos inventados, acelerada.*

## Lo que le toca a usted

- **Iniciar sesión en Plex** y agregar sus carpetas.
- **Crear el usuario de Portainer** en los 5 minutos siguientes. Si pide un *Setup token*, el instalador se lo muestra.
- **[Respaldar](07-respaldos.md)** lo que no puede perder.
- **[Revisar la seguridad](08-seguridad.md)**.

El instalador no abre nada a internet ni activa el acceso remoto de Plex. Si lo necesita, vea [Acceso desde afuera](05-acceso-desde-afuera.md).

## Si se detiene

Dice por qué. Corríjalo y ábralo otra vez: sigue donde quedó.

| Mensaje | Qué hacer |
| --- | --- |
| La virtualización está apagada | Actívela en el BIOS o UEFI |
| Docker no terminó de iniciar | Ábralo, acepte sus términos y repita |
| La sesión es de otra cuenta | Entre a Windows con una cuenta de administrador |
| Windows bloquea el archivo | Es un programa sin firma. Revise el código antes de permitirlo |

El registro está en `C:\ProgramData\ServidorEnCasa\instalacion.log`.

## Quitar

Doble clic en **DESINSTALAR.bat**. Quita los vigilantes, el panel, Portainer y Watchtower, y restaura la suspensión. **No borra sus videos** ni desinstala Docker, WSL, Plex o Python; eso se hace en **Configuración** → **Aplicaciones**.

## Estado

Su lógica se probó con un Windows **imitado**, incluidos reinicios y fallas (`pruebas/`). **Todavía falta probarlo en una PC real.** Úselo primero en un equipo sin datos importantes.
