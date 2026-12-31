# 6. Vigilancia

Un servidor falla cuando nadie lo está mirando. Un vigilante hace tres cosas: **detecta**, **guarda evidencia** y **corrige con límites**.

## Por qué tantos límites

Reiniciar a ciegas esconde el problema y puede crear un ciclo sin fin. Por eso estas herramientas:

- Esperan varias fallas seguidas antes de actuar.
- Empiezan por lo más leve.
- Tienen un máximo de intentos.
- Permiten simular antes de activarlas.

## Qué instalar

1. **Plex:** [plex-watchdog](../herramientas/plex-watchdog/README.md).
2. **Docker:** [docker-watchdog](https://github.com/ricardovargasa2788/docker-watchdog).
3. **Discos:** [revisar-discos](../herramientas/revisar-discos/README.md).
4. **Panel para verlo todo:** [panel](../herramientas/panel/README.md). Muestra el estado, pero no repara nada.

Instale uno, déjelo una semana y luego siga con el otro.

## Avisos si se apaga todo

Un vigilante dentro del servidor no puede avisar si el servidor está apagado. Para eso sirve un servicio externo como [Healthchecks.io](https://healthchecks.io): su PC le manda una señal cada cierto tiempo y, si deja de llegar, él le escribe.

1. Cree una cuenta y un *check* con período de 10 minutos.
2. Copie su dirección. **Trátela como una clave.**
3. En el Programador de tareas, cree una tarea que se repita cada 5 minutos:
   - Programa: `curl.exe`
   - Argumentos: `-fsS -m 10 --retry 3 -o NUL SU_DIRECCION`

## Comprobación

- [ ] Cerré Plex a propósito y volvió solo.
- [ ] Desactivé la tarea de Healthchecks y me llegó el aviso.

Siguiente: [7. Respaldos](07-respaldos.md)
