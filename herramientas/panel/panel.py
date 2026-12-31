"""Panel del servidor en casa: http://localhost:8790

SOLO LEE: no reinicia ni cambia nada.
Solo escucha en 127.0.0.1, asi que se ve unicamente en este equipo.
La clave de Plex se lee en el momento, no se guarda aqui ni se envia a la pagina.
Las direcciones IP de quienes ven Plex tampoco salen.

  python panel.py            normal (Windows)
  python panel.py --demo     datos inventados, para ver como es; funciona en cualquier sistema

Solo usa la biblioteca de Python. Sin nadie mirando, consulta mucho menos.
"""
import collections
import hashlib
import json
import os
import ssl
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DEMO = '--demo' in sys.argv
DIR = os.path.dirname(os.path.abspath(__file__))
LOG = os.path.join(DIR, 'panel.log')
PLEX = 'http://127.0.0.1:32400'


def leer_config():
    c = {'puerto': 8790, 'nombre': '', 'servicios': [], 'minimo_gb': {}}
    try:
        with open(os.path.join(DIR, 'config.json'), encoding='utf-8-sig') as f:
            c.update({k: v for k, v in json.load(f).items() if k in c})
    except FileNotFoundError:
        pass
    c['nombre'] = str(c['nombre'] or os.environ.get('COMPUTERNAME') or 'Mi servidor')[:40]
    c['servicios'] = [(str(s['nombre'])[:40], s['url']) for s in c['servicios'] if str(s.get('url', '')).startswith(('http://', 'https://'))]
    return c


CONFIG = leer_config()
PUERTO = int(CONFIG['puerto'])
SERVICIOS = [('Plex', PLEX + '/identity'), *CONFIG['servicios']]

if DEMO:
    import demo as equipo
else:
    import equipo

candado = threading.Lock()
datos = {}
ultima_visita = 0.0
historial = collections.deque(maxlen=360)  # 3 horas, un punto cada 30 s
recientes = collections.deque(maxlen=60)   # 5 minutos, una muestra cada 5 s
acumulado = []
abridor = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def registrar(texto):
    try:
        if os.path.exists(LOG) and os.path.getsize(LOG) > 500_000:
            os.replace(LOG, LOG + '.1')
        with open(LOG, 'a', encoding='utf-8') as f:
            f.write(f'{datetime.now():%Y-%m-%d %H:%M:%S} {texto}\n')
    except OSError:
        pass


def observado():
    return time.time() - ultima_visita < 45


# ---------------- Equipo ----------------
def leer_sistema():
    global acumulado
    r = equipo.leer_sistema({str(k).upper(): v for k, v in CONFIG['minimo_gb'].items()})
    recientes.append({'cpu': r['cpu'], 'discos': {d['letra']: d.get('actividad', 0) for d in r['discos']}})
    acumulado.append((r['cpu'], r['mem'], r['red_baja']))
    if len(acumulado) >= 6:
        cpu, mem, baja = (sum(x) / len(x) for x in zip(*acumulado))
        historial.append([int(time.time()), round(cpu, 1), round(mem, 1), int(baja)])
        acumulado = []
    return r


def leer_procesos():
    return equipo.leer_procesos(observado())


# ---------------- Plex ----------------
rutas_caratula = {}  # id que ve la pagina -> ruta dentro de Plex; solo de lo visto hace poco
caratulas = collections.OrderedDict()  # id -> (tipo, imagen), en memoria


def pedir_plex(ruta, espera=10):
    p = urllib.request.Request(PLEX + ruta, headers={'X-Plex-Token': equipo.token_plex(), 'Accept': 'application/json'})
    return abridor.open(p, timeout=espera)


def id_caratula(ruta):
    if not str(ruta or '').startswith('/library/'):
        return ''
    i = hashlib.sha256(ruta.encode()).hexdigest()[:16]
    if i not in rutas_caratula and len(rutas_caratula) >= 100:
        rutas_caratula.pop(next(iter(rutas_caratula)))
    rutas_caratula[i] = ruta
    return i


def leer_caratula(i):
    """Imagen de una caratula ya anunciada en el estado, o None."""
    if i in caratulas:
        return caratulas[i]
    ruta = rutas_caratula.get(i)
    if not ruta:
        return None
    try:
        with pedir_plex('/photo/:/transcode?width=300&height=450&minSize=1&url=' + urllib.parse.quote(ruta, safe=''), 15) as r:
            tipo, cuerpo = r.headers.get_content_type(), r.read(3_000_000)
    except Exception:
        return None
    if tipo not in ('image/jpeg', 'image/png', 'image/webp'):
        return None
    caratulas[i] = tipo, cuerpo
    while len(caratulas) > 40:
        caratulas.popitem(last=False)
    return tipo, cuerpo


def resolucion(v):
    v = str(v or '')
    return v + 'p' if v.isdigit() else v.upper()


def entender_sesion(s):
    episodio = s.get('type') == 'episode'
    pista = s.get('type') == 'track'
    titulo = s.get('grandparentTitle') if episodio else s.get('title')
    detalle = ''
    if episodio:
        detalle = f"T{s.get('parentIndex', '?')} E{s.get('index', '?')} · {s.get('title', '')}"
    elif pista:
        detalle = str(s.get('grandparentTitle') or '')
    elif s.get('year'):
        detalle = str(s['year'])
    dura, visto = int(s.get('duration') or 0), int(s.get('viewOffset') or 0)
    equipo_, sesion = s.get('Player') or {}, s.get('Session') or {}
    medio = (s.get('Media') or [{}])[0]
    conv = s.get('TranscodeSession') or {}
    return {'usuario': str((s.get('User') or {}).get('title') or ''), 'titulo': str(titulo or ''), 'detalle': detalle,
            'equipo': str(equipo_.get('title') or equipo_.get('product') or ''), 'estado': equipo_.get('state', ''),
            'progreso': min(100, 100 * visto / dura) if dura else 0,
            'convierte': 'transcode' in (conv.get('videoDecision'), conv.get('audioDecision')),
            'calidad': resolucion(medio.get('videoResolution')), 'kbps': int(sesion.get('bandwidth') or 0),
            'local': sesion.get('location') == 'lan' or bool(equipo_.get('local')),
            'caratula': id_caratula(s.get('grandparentThumb') if episodio else s.get('thumb') or s.get('parentThumb'))}


def leer_plex():
    if DEMO:
        return equipo.leer_plex()
    if not equipo.token_plex():
        return None  # Plex no esta instalado o falta iniciar sesion en el
    with pedir_plex('/status/sessions') as r:
        c = json.loads(r.read())['MediaContainer']
    lista = [entender_sesion(s) for s in c.get('Metadata') or []]
    # Lo reservado por las que estan reproduciendo: es un tope, no lo que sale en cada instante.
    return {'lista': lista, 'mbps': round(sum(s['kbps'] for s in lista if s['estado'] == 'playing') / 1000, 1)}


# ---------------- Servicios ----------------
fallos = collections.Counter()


def leer_servicios():
    if DEMO:
        return equipo.leer_servicios()
    salida = []

    def probar(nombre, url):
        t0 = time.perf_counter()
        try:
            abridor.open(url, timeout=12).close()
            bien = True
        except urllib.error.HTTPError as e:
            bien = e.code < 500
        except urllib.error.URLError as e:
            # Certificado propio, como el de Portainer: el servicio si contesta. No se le envia nada.
            bien = isinstance(e.reason, ssl.SSLCertVerificationError)
        except Exception:
            bien = False
        fallos[nombre] = 0 if bien else fallos[nombre] + 1
        salida.append({'nombre': nombre, 'ok': bien, 'seguidas': fallos[nombre],
                       'ms': round((time.perf_counter() - t0) * 1000)})
    hilos = [threading.Thread(target=probar, args=s) for s in SERVICIOS]
    for h in hilos:
        h.start()
    for h in hilos:
        h.join()
    orden = [s[0] for s in SERVICIOS]
    return {'lista': sorted(salida, key=lambda s: orden.index(s['nombre']))}


# ---------------- Avisos ----------------
def calcular_avisos(d):
    a = []

    def mal(t):
        a.append({'nivel': 'mal', 'texto': t})

    def ojo(t):
        a.append({'nivel': 'ojo', 'texto': t})

    for s in d.get('servicios', {}).get('lista', []):
        if not s['ok']:
            (mal if s['seguidas'] >= 2 else ojo)(s['nombre'] + (' no responde' if s['seguidas'] >= 2 else ' tarda en responder'))
    for c in d.get('contenedores', {}).get('lista', []):
        if not c['ok']:
            mal(f"Contenedor {c['nombre']}: {c['texto']}")
    s = d.get('sistema', {})
    for x in s.get('discos', []):
        if x.get('falta'):
            mal(f"El disco {x['letra']}: no aparece")
        elif x['libre'] < x['minimo_gb'] * 1e9:
            mal(f"Queda poco espacio en {x['letra']}: ({x['libre'] / 1e9:.0f} GB)")
    m = list(recientes)
    if len(m) >= 60:
        c = sum(x['cpu'] for x in m) / len(m)
        if c >= 90:
            ojo(f'El procesador lleva 5 minutos al {c:.0f} %')
        for letra in m[-1]['discos']:
            u = sum(x['discos'].get(letra, 0) for x in m) / len(m)
            if u >= 95:
                ojo(f'El disco {letra}: lleva 5 minutos ocupado al {u:.0f} %')
    if s.get('mem', 0) >= 93:
        ojo(f"La memoria está al {s['mem']} %")
    t = d.get('temperaturas', {})
    if (t.get('cpu') or 0) >= 90:
        ojo(f"El procesador está a {t['cpu']} °C")
    if (d.get('gpu', {}).get('temp') or 0) >= 85:
        ojo(f"La tarjeta gráfica está a {d['gpu']['temp']:.0f} °C")
    for letra, v in t.get('discos', {}).items():
        if v >= 70:  # los SSD trabajan mas calientes que los discos de platos
            ojo(f'El disco {letra}: está a {v} °C')
    nombres = {'sistema': 'el equipo', 'plex': 'Plex', 'gpu': 'la tarjeta gráfica', 'contenedores': 'Docker'}
    for k, n in nombres.items():
        if d.get(k, {}).get('fallas', 0) >= 3:
            ojo(f'Sin datos recientes de {n}')
    return sorted(a, key=lambda x: x['nivel'] != 'mal')


def tarea(nombre, funcion, cada_visto, cada_solo):
    """Repite una lectura; mas espaciada cuando nadie mira el panel."""
    fallas = 0
    while True:
        t0 = time.time()
        try:
            r = funcion()
            if fallas >= 3:
                registrar(f'{nombre}: responde otra vez')
            fallas = 0
            with candado:
                datos[nombre] = None if r is None else {**r, 't': time.time(), 'fallas': 0}
        except Exception as e:
            fallas += 1
            if fallas == 3:
                registrar(f'{nombre}: sin datos ({type(e).__name__})')  # sin mensaje: podria traer una clave
            with candado:
                datos[nombre] = {**(datos.get(nombre) or {}), 'fallas': fallas}
        while time.time() - t0 < max(cada_visto if observado() else cada_solo, 30 if fallas else 0):
            time.sleep(1)


TAREAS = [('sistema', leer_sistema, 5, 5), ('procesos', leer_procesos, 10, 10), ('plex', leer_plex, 10, 120),
          ('gpu', equipo.leer_gpu, 15, 300), ('temperaturas', equipo.leer_temperaturas, 15, 300),
          ('ventiladores', equipo.leer_ventiladores, 10, 300), ('servicios', leer_servicios, 30, 120),
          ('contenedores', equipo.leer_contenedores, 60, 300)]
CSP = ("default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; "
       "img-src 'self' data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'")


class Pagina(BaseHTTPRequestHandler):
    server_version, sys_version = 'Panel', ''
    timeout = 20

    def do_GET(self):
        global ultima_visita
        # Rechaza otros nombres: evita que una pagina web lea el panel a traves del navegador.
        if self.headers.get('Host') not in (f'localhost:{PUERTO}', f'127.0.0.1:{PUERTO}'):
            return self.enviar(403, 'text/plain', b'No permitido')
        if self.path == '/':
            with open(os.path.join(DIR, 'index.html'), 'rb') as f:
                return self.enviar(200, 'text/html; charset=utf-8', f.read())
        if self.path == '/api/estado':
            ultima_visita = time.time()
            with candado:
                d = {k: v for k, v in datos.items() if v}
            c = {**d, 'nombre': CONFIG['nombre'], 'demo': DEMO, 'ahora': time.time(),
                 'avisos': calcular_avisos(d), 'historial': list(historial)}
            return self.enviar(200, 'application/json; charset=utf-8',
                               json.dumps(c, ensure_ascii=False, separators=(',', ':')).encode())
        if self.path.startswith('/caratula/'):
            c = leer_caratula(self.path[10:])
            if c:
                return self.enviar(200, *c, cache='private, max-age=86400')
        self.enviar(404, 'text/plain', b'No existe')

    def enviar(self, codigo, tipo, cuerpo, cache='no-store'):
        self.send_response(codigo)
        for k, v in (('Content-Type', tipo), ('Content-Length', str(len(cuerpo))), ('Cache-Control', cache),
                     ('Content-Security-Policy', CSP), ('X-Content-Type-Options', 'nosniff'),
                     ('Referrer-Policy', 'no-referrer')):
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(cuerpo)

    def log_message(self, *a):
        pass


class Servidor(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = False  # en Windows, permitiria dos copias en el mismo puerto

    def handle_error(self, request, client_address):
        pass  # el navegador cerro la conexion


def principal():
    try:
        servidor = Servidor(('127.0.0.1', PUERTO), Pagina)
    except OSError:
        sys.exit(0)  # ya hay una copia en marcha
    if DEMO:
        historial.extend(equipo.historial())
        print(f'Demostración en http://localhost:{PUERTO}  (Ctrl+C para cerrar)')
    else:
        registrar('Panel iniciado')
    for t in TAREAS:
        threading.Thread(target=tarea, args=t, daemon=True).start()
    try:
        servidor.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == '__main__':
    principal()
