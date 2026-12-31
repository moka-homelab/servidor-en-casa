# 5. Acceso desde afuera

Todo lo que abre a internet recibe intentos de acceso. Abra lo mínimo.

## Qué usar

| Necesita | Use |
| --- | --- |
| Administrar el servidor o entrar a sus servicios | **Tailscale** |
| Ver Plex fuera de la casa | El **acceso remoto de Plex** |
| Que cualquiera vea una página suya | Un proxy o túnel. Es más avanzado y no está en esta guía |

## 5.1 Tailscale

Crea una red privada entre sus equipos. No hay que abrir puertos en el router.

1. Cree una cuenta en <https://tailscale.com>. Proteja con verificación en dos pasos la cuenta con la que entra.
2. Instálelo en el servidor y en su celular, con la misma cuenta.
3. En el celular apague el wifi, active Tailscale y pruebe el acceso con el nombre o la dirección `100.x.x.x` del servidor.

Los servicios abiertos solo en `127.0.0.1` no se ven por Tailscale. Para administrarlos, entre al servidor por Escritorio remoto, **solo a través de Tailscale**. El Escritorio remoto requiere Windows Pro.

En el celular normalmente solo funciona una VPN a la vez. Si usa otra, tendrá que alternar.

## 5.2 Acceso remoto de Plex

1. En Plex: **Configuración** → **Acceso remoto** → **Activar**.
2. En **Configuración** → **Red**, ponga las conexiones seguras en **Requeridas**.
3. Siga la [guía oficial](https://support.plex.tv/articles/200289506-remote-access/) si no conecta.

Para ver video fuera de su red, Plex exige Plex Pass o Remote Watch Pass. Revise los [requisitos vigentes](https://support.plex.tv/articles/requirements-for-remote-playback-of-personal-media/).

## Lo que no conviene

- **Abrir el puerto 3389** (Escritorio remoto) en el router. Es uno de los más atacados.
- **Publicar Portainer** o cualquier panel de administración.
- **Pasar el video de Plex por el proxy de Cloudflare.** Sus [términos](https://www.cloudflare.com/service-specific-terms-application-services/) no permiten servir video así sin un servicio de pago para eso, y pueden limitarle el acceso.
- **Activar UPnP** en el router: permite que cualquier programa abra puertos.

## Comprobación

- [ ] Desde el celular, sin wifi, llego al servidor por Tailscale.
- [ ] En el router solo está abierto lo que decidí abrir.

Siguiente: [6. Vigilancia](06-vigilancia.md)
