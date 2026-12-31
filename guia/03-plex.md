# 3. Plex

Plex ordena sus archivos y los muestra en el televisor, el celular o el navegador.

En esta guía se instala **directo en Windows**, no en Docker. Así usa la tarjeta gráfica y lee los discos sin configuración extra.

## 3.1 Ordenar los archivos

Plex reconoce el contenido por el nombre. En su disco de datos:

```
D:\Multimedia
├── Videos familiares
│   └── 2026-12 Navidad.mp4
├── Peliculas
│   └── Nosferatu (1922)
│       └── Nosferatu (1922).mkv
├── Series
│   └── Nombre de la serie
│       └── Season 01
│           └── Nombre de la serie - s01e01.mkv
└── Musica
```

¿No tiene nada para probar? Use videos suyos o películas con licencia libre, como las de [Blender Studio](https://studio.blender.org/films/).

## 3.2 Instalar

1. Descargue **Plex Media Server** para Windows desde <https://www.plex.tv/media-server-downloads/>.
2. Instálelo y ábralo. Se abre <http://localhost:32400/web>.
3. Inicie sesión o cree una cuenta. Active la verificación en dos pasos.
4. Póngale un nombre al servidor.
5. **Desmarque el acceso desde fuera de su casa** por ahora. Lo verá en el paso 5.

## 3.3 Agregar bibliotecas

1. **Agregar biblioteca** → elija el tipo.
2. Seleccione la carpeta que corresponde.
3. Para videos familiares use **Otros videos**, para que Plex no los confunda con películas.

## 3.4 Verlo en otro equipo

1. Instale la app de Plex en el televisor o el celular.
2. Entre con la misma cuenta, conectado a la misma red.

## Si se ve entrecortado

En **Configuración** → **Panel**, mire la reproducción:

- **Direct Play:** el equipo recibe el archivo original. Es lo ideal.
- **Transcode:** Plex convierte el video en el momento y usa mucho procesador.

Si convierte, suba la calidad a **Original** en la app, use cable de red o revise si su televisor soporta ese formato.

## Comprobación

- [ ] Veo un video en otro equipo de la casa.
- [ ] Después de reiniciar e iniciar sesión, Plex vuelve solo.

Siguiente: [4. Panel y actualizaciones](04-panel-y-actualizaciones.md)
