# 9. Mantenimiento y problemas

## Rutina

| Cada cuánto | Qué revisar |
| --- | --- |
| Semana | Que el último respaldo terminó bien |
| Mes | Espacio libre, salud de los discos y actualizaciones |
| Tres meses | Restaurar un archivo y repasar [seguridad](08-seguridad.md) |

## Antes de cambiar algo

1. Haga una copia del archivo.
2. Cambie **una sola cosa**.
3. Compruebe que todo sigue funcionando.
4. Anote qué hizo y la fecha.

Cuando algo falle, esa nota le dice qué cambió.

## Problemas comunes

| Síntoma | Primero revise |
| --- | --- |
| Nada responde | ¿Está encendida? ¿Alguien inició sesión después del reinicio? |
| Plex no abre en otro equipo | ¿Misma red? ¿Cambió la IP? ¿Abre en `http://localhost:32400/web`? |
| Plex se entrecorta | ¿Está convirtiendo? ¿Va por wifi? |
| Docker no arranca | Ejecute `wsl --update`, luego `wsl --shutdown` y ábralo otra vez |
| Un contenedor se reinicia siempre | `docker compose logs --tail 50` |
| La PC está lenta | Administrador de tareas: ¿memoria, disco o procesador? |
| «El puerto ya está en uso» | Otro programa lo usa. Cambie el **primer** número del puerto |

## Cómo pedir ayuda

Incluya qué esperaba, qué pasó, qué cambió antes y el mensaje exacto. **Quite claves, direcciones y nombres** antes de compartir registros.
