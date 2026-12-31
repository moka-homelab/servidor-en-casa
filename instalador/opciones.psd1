@{
    # Cambie esto ANTES de instalar, si lo necesita.
    Carpeta          = 'C:\Servidor'   # aquí van los servicios y la carpeta Multimedia
    Portainer        = $true           # panel para ver los contenedores
    Watchtower       = $true           # actualiza los contenedores solo
    Vigilantes       = $true           # reinician Plex y Docker si se cuelgan
    Panel            = $true           # página que muestra cómo está el equipo
    EvitarSuspension = $true           # la PC no se duerme mientras está conectada
}
