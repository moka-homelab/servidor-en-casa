"""Datos inventados para ver el panel sin instalar nada: python panel.py --demo"""
import math
import random
import time

INICIO = time.time()


def onda(base, amplitud, periodo, ruido=0.0):
    return base + amplitud * math.sin(time.time() / periodo) + random.uniform(-ruido, ruido)


def token_plex():
    return ''


def leer_sistema(minimos):
    discos = [('C', 'Windows', 500, 210), ('D', 'Películas', 4000, 1350), ('E', 'Series', 4000, 640), ('F', 'Respaldos', 2000, 38)]
    return {'cpu': max(3, onda(34, 14, 20, 6)), 'cpu_nombre': 'Procesador de ejemplo', 'mem': int(onda(58, 3, 60)),
            'mem_total': 16 * 2**30, 'mem_usada': int(onda(9.3, .4, 60) * 2**30),
            'red_baja': max(0, onda(2.2e6, 1.6e6, 25, 4e5)), 'red_sube': max(0, onda(2.4e6, 6e5, 15, 2e5)),
            'discos': [{'letra': l, 'nombre': n, 'total': t * 1e9, 'libre': f * 1e9, 'minimo_gb': minimos.get(l, min(50, t / 10)),
                        'actividad': max(0, min(100, onda(22, 20, 9 + i * 5, 8))), 'lee': 2e6 * (i + 1), 'escribe': 8e5}
                       for i, (l, n, t, f) in enumerate(discos)],
            'encendido_seg': 432000 + int(time.time() - INICIO)}


def leer_procesos(observado):
    if not observado:
        return None
    p = [('Plex Media Server', 9.4, 6e8), ('Plex Transcoder', 18.2, 4e8), ('vmmemWSL', 4.1, 3.1e9), ('explorer', .6, 1.6e8)]
    f = [{'nombre': n, 'cpu': c, 'mem': int(m)} for n, c, m in p]
    return {'cpu': sorted(f, key=lambda x: -x['cpu']), 'mem': sorted(f, key=lambda x: -x['mem'])}


def leer_gpu():
    return {'nombre': 'Gráfica de ejemplo', 'uso': max(0, onda(27, 12, 18, 4)), 'mem_usada': 1900, 'mem_total': 8192,
            'temp': round(onda(56, 4, 40)), 'codifica': 20, 'decodifica': 12}


def leer_temperaturas():
    return {'cpu': round(onda(61, 5, 30)), 'discos': {'C': 47, 'D': 38, 'E': 41}}


def leer_ventiladores():
    return {'lista': [{'nombre': 'Tarjeta gráfica', 'pct': round(onda(42, 5, 30)), 'rpm': round(onda(1350, 90, 30))}]}


def leer_contenedores():
    return {'lista': [{'nombre': n, 'ok': True, 'texto': 'Up 5 days'} for n in ('portainer', 'watchtower')]}


def leer_servicios():
    return {'lista': [{'nombre': 'Plex', 'ok': True, 'seguidas': 0, 'ms': 6}, {'nombre': 'Fotos', 'ok': True, 'seguidas': 0, 'ms': 18}]}


def leer_plex():
    p = (time.time() - INICIO) / 60 % 60
    base = {'caratula': '', 'kbps': 8000}
    return {'mbps': 12.4, 'lista': [
        {**base, 'usuario': 'Ana', 'titulo': 'Nosferatu', 'detalle': '1922', 'equipo': 'Televisor de la sala', 'estado': 'playing',
         'progreso': 35 + p, 'convierte': False, 'calidad': '1080p', 'local': True},
        {**base, 'usuario': 'Luis', 'titulo': 'Vacaciones en la playa', 'detalle': '2025', 'equipo': 'Celular', 'estado': 'paused',
         'progreso': 62, 'convierte': True, 'calidad': '720p', 'local': False}]}


def historial():
    t = int(time.time())
    return [[t - 30 * i, round(30 + 12 * math.sin(i / 14) + random.uniform(0, 6), 1), round(57 + 3 * math.sin(i / 50), 1),
             int(max(0, 2.4e6 + 2.1e6 * math.sin(i / 22) + random.uniform(-3e5, 6e5)))] for i in range(340, 0, -1)]
