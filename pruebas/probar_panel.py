"""Prueba el panel con un Plex y un Windows imitados. Uso: python pruebas/probar_panel.py"""
import json
import os
import sys
import threading
import time
import types
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PANEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'herramientas', 'panel')
sys.path.insert(0, PANEL)
sys.dont_write_bytecode = True
import demo

SECRETO, IP = 'CLAVE-SECRETA', '203.0.113.77'
SESIONES = [
    {'type': 'episode', 'grandparentTitle': 'Serie <b>', 'title': 'Piloto', 'parentIndex': 1, 'index': 2, 'duration': 1000, 'viewOffset': 250,
     'grandparentThumb': '/library/metadata/1/thumb/2', 'User': {'title': 'Ana'}, 'Player': {'title': 'TV', 'state': 'playing', 'address': IP, 'remotePublicAddress': IP},
     'Session': {'bandwidth': 8000, 'location': 'lan'}, 'Media': [{'videoResolution': '1080'}]},
    {'type': 'movie', 'title': 'Película', 'year': 1922, 'User': {'title': 'Luis'}, 'Player': {'product': 'Plex Web', 'state': 'paused'},
     'Session': {'bandwidth': 4000, 'location': 'wan'}, 'TranscodeSession': {'videoDecision': 'transcode'}, 'Media': [{'videoResolution': '4k'}]},
    {'type': 'track', 'title': 'Canción'}]
pedidos = []


class Plex(BaseHTTPRequestHandler):
    def do_GET(self):
        pedidos.append(self.path)
        bien = self.headers.get('X-Plex-Token') == SECRETO or self.path == '/identity'
        foto = self.path.startswith('/photo/')
        cuerpo = b'\xff\xd8foto' if foto else json.dumps({'MediaContainer': {'Metadata': SESIONES}}).encode()
        self.send_response(200 if bien else 401)
        self.send_header('Content-Type', 'image/jpeg' if foto else 'application/json')
        self.end_headers()
        self.wfile.write(cuerpo if bien else b'')

    def log_message(self, *a):
        pass


falso = types.ModuleType('equipo')
for n in ('leer_sistema', 'leer_procesos'):
    setattr(falso, n, getattr(demo, n))
falso.token_plex = lambda: SECRETO
falso.leer_gpu = falso.leer_temperaturas = falso.leer_ventiladores = falso.leer_contenedores = lambda: None
sys.modules['equipo'] = falso
import panel

fallas = 0


def comprobar(que, bien):
    global fallas
    fallas += not bien
    print('ok    ' if bien else 'FALLA ', que)


srv = ThreadingHTTPServer(('127.0.0.1', 0), Plex)
threading.Thread(target=srv.serve_forever, daemon=True).start()
panel.PLEX = f'http://127.0.0.1:{srv.server_port}'
panel.registrar = lambda t: None
panel.SERVICIOS = [('Plex', panel.PLEX + '/identity'), ('Caido', 'http://127.0.0.1:9/')]

p = panel.leer_plex()
a, b, c = p['lista']
comprobar('episodio', (a['titulo'], a['detalle'], a['progreso'], a['calidad'], a['local']) == ('Serie <b>', 'T1 E2 · Piloto', 25, '1080p', True))
comprobar('película en pausa que se convierte desde fuera', (b['detalle'], b['estado'], b['convierte'], b['local'], b['calidad']) == ('1922', 'paused', True, False, '4K'))
comprobar('sesión con datos mínimos no falla', c['titulo'] == 'Canción' and c['progreso'] == 0)
comprobar('solo suma lo que se está reproduciendo', p['mbps'] == 8.0)
comprobar('carátula anunciada', panel.leer_caratula(a['caratula']) == ('image/jpeg', b'\xff\xd8foto'))
comprobar('carátula inventada no llega a Plex', panel.leer_caratula('0' * 16) is None and sum('/photo/' in x for x in pedidos) == 1)

web = panel.Servidor(('127.0.0.1', 0), panel.Pagina)
panel.PUERTO = web.server_port
threading.Thread(target=web.serve_forever, daemon=True).start()
panel.leer_servicios()
for n, f in (('sistema', panel.leer_sistema), ('plex', panel.leer_plex), ('servicios', panel.leer_servicios)):
    panel.datos[n] = {**f(), 't': time.time(), 'fallas': 0}
panel.datos['gpu'] = None


def pedir(ruta, host=None):
    r = urllib.request.Request(f'http://127.0.0.1:{panel.PUERTO}{ruta}', headers={'Host': host or f'localhost:{panel.PUERTO}'})
    try:
        with urllib.request.urlopen(r) as x:
            return x.status, x.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, ''


codigo, texto = pedir('/api/estado')
comprobar('entrega el estado', codigo == 200 and 'gpu' not in json.loads(texto))
comprobar('no entrega la clave ni las IP', SECRETO not in texto and IP not in texto)
comprobar('avisa del servicio caído', 'Caido no responde' in texto)
comprobar('rechaza otros nombres de host', pedir('/api/estado', 'malo.com')[0] == 403)
comprobar('no entrega otros archivos', all(pedir(x)[0] == 404 for x in ('/config.json', '/../panel.py', '/caratula/../panel.py')))
comprobar('solo escucha en este equipo', web.server_address[0] == '127.0.0.1')
panel.datos['sistema']['discos'][0] = {'letra': 'C', 'nombre': 'x', 'falta': True}
comprobar('avisa si desaparece un disco', 'El disco C: no aparece' in pedir('/api/estado')[1])
falso.token_plex = lambda: ''
comprobar('sin Plex no falla', panel.leer_plex() is None)
print('\nFallas:', fallas)
sys.exit(fallas)
