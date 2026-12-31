# Panel del servidor

Una página que muestra en vivo cómo está su equipo: procesador, memoria, gráfica, temperaturas, red, discos, quién está viendo Plex y qué servicios fallan.

![Panel en movimiento](../../imagenes/panel.gif)

| Completo | En una pantalla pequeña |
| --- | --- |
| <img src="ejemplo.png" alt="Panel completo" width="480"> | <img src="../../imagenes/panel-celular.png" alt="Panel angosto" width="240"> |

*Con datos inventados.*

**Solo lee.** No reinicia ni cambia nada, y solo se abre en el propio equipo.

> **En prueba:** esta versión para compartir se probó con datos imitados, todavía no en una PC real.

## Instalar

1. Descargue el repositorio y extráigalo.
2. Abra `herramientas\panel` y haga doble clic en **INSTALAR PANEL.bat**. No necesita administrador.
3. Espere a que se abra http://localhost:8790.

Si falta Python, lo instala. El panel arranca solo al iniciar sesión y deja un acceso en el Escritorio.

Si ya usó el [instalador de un clic](../../guia/instalador.md), el panel viene incluido.

## Verlo sin instalar

Necesita Python 3.9 o más nuevo. Funciona también en Mac y Linux, con datos inventados:

```
python panel.py --demo
```

## Qué necesita cada parte

Lo que su equipo no tiene, no aparece.

| Parte | Necesita |
|---|---|
| Procesador, memoria, red y discos | Nada más |
| Plex | Plex instalado en ese equipo, con la sesión iniciada |
| Gráfica y su ventilador | Tarjeta NVIDIA |
| Temperatura del procesador | [MSI Afterburner](https://www.msi.com/Landing/afterburner) abierto |
| Temperatura de los discos | Que el disco la informe; muchos USB no lo hacen |
| Contenedores | Docker |

## Ajustes

Edite `%LOCALAPPDATA%\PanelServidor\config.json`, cierre sesión en Windows y vuelva a entrar.

```json
{
  "nombre": "Servidor de la casa",
  "puerto": 8790,
  "servicios": [{ "nombre": "Portainer", "url": "https://localhost:9443" }],
  "minimo_gb": { "D": 100 }
}
```

- `servicios`: otras páginas suyas que quiere vigilar.
- `minimo_gb`: avisa cuando a ese disco le quede menos espacio.

## Privacidad

- Muestra el nombre de quien ve Plex y qué ve. **No publique el panel en internet**: no pide contraseña.
- La clave de Plex se lee en el momento; no se guarda ni se envía a la página.
- Las direcciones IP no se muestran.

## Quitar

Doble clic en **QUITAR PANEL.bat**. Python queda instalado; se quita en **Configuración** → **Aplicaciones**.

## Si algo falla

- **La página no abre:** cierre sesión y vuelva a entrar. Si sigue igual, revise `%LOCALAPPDATA%\PanelServidor\panel.log`.
- **No aparece Plex:** abra Plex en ese equipo e inicie sesión.
- **Servicios en rojo:** abra esa dirección en el navegador para confirmar.

## Cómo está hecho

| Archivo | Qué hace |
|---|---|
| `equipo.py` | Lee los datos de Windows |
| `panel.py` | Los reúne, calcula los avisos y entrega la página |
| `index.html` | El dibujo |
| `demo.py` | Datos inventados |

Usa solo lo que trae Python. Prueba: `python pruebas/probar_panel.py`.
