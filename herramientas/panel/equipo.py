"""Lecturas de Windows para el panel. SOLO LEE: no cambia nada y no pide administrador."""
import collections
import ctypes
import os
import re
import shutil
import struct
import subprocess
import time
import winreg
from ctypes import wintypes

NO_WINDOW = 0x08000000
# Adaptadores que no son la tarjeta de red real: sumarlos contaria dos veces lo mismo.
VIRTUAL = re.compile(r'virtual|vethernet|hyper-v|wsl|docker|loopback|tap-|tunnel|wintun|wireguard|tailscale|vpn|isatap|teredo|6to4|bluetooth|miniport', re.I)


class Valor(ctypes.Structure):
    _fields_ = [('estado', wintypes.DWORD), ('doble', ctypes.c_double)]


class Item(ctypes.Structure):
    _fields_ = [('nombre', wintypes.LPWSTR), ('valor', Valor)]


pdh = ctypes.WinDLL('pdh')
pdh.PdhOpenQueryW.argtypes = [wintypes.LPCWSTR, ctypes.c_size_t, ctypes.POINTER(ctypes.c_void_p)]
pdh.PdhAddEnglishCounterW.argtypes = [ctypes.c_void_p, wintypes.LPCWSTR, ctypes.c_size_t, ctypes.POINTER(ctypes.c_void_p)]
pdh.PdhCollectQueryData.argtypes = [ctypes.c_void_p]
pdh.PdhGetFormattedCounterArrayW.argtypes = [ctypes.c_void_p, wintypes.DWORD, ctypes.POINTER(wintypes.DWORD),
                                             ctypes.POINTER(wintypes.DWORD), ctypes.c_void_p]


class Contadores:
    def __init__(self, **rutas):
        self.q = ctypes.c_void_p()
        pdh.PdhOpenQueryW(None, 0, ctypes.byref(self.q))
        self.c = {}
        for n, ruta in rutas.items():
            h = ctypes.c_void_p()
            if pdh.PdhAddEnglishCounterW(self.q, ruta, 0, ctypes.byref(h)) == 0:
                self.c[n] = h
        self.medir()

    def medir(self):
        pdh.PdhCollectQueryData(self.q)

    def leer(self, n):
        """Lista de (instancia, valor)."""
        if n not in self.c:
            return []
        tam, cant = wintypes.DWORD(0), wintypes.DWORD(0)
        formato = 0x200 | 0x8000  # doble, sin tope de 100
        pdh.PdhGetFormattedCounterArrayW(self.c[n], formato, ctypes.byref(tam), ctypes.byref(cant), None)
        if not tam.value:
            return []
        buf = ctypes.create_string_buffer(tam.value + 4096)
        tam.value += 4096
        if pdh.PdhGetFormattedCounterArrayW(self.c[n], formato, ctypes.byref(tam), ctypes.byref(cant), buf):
            return []
        items = ctypes.cast(buf, ctypes.POINTER(Item))
        return [(items[i].nombre, items[i].valor.doble) for i in range(cant.value) if items[i].valor.estado in (0, 1)]


class Memoria(ctypes.Structure):
    _fields_ = [('largo', wintypes.DWORD), ('carga', wintypes.DWORD)] + [
        (n, ctypes.c_ulonglong) for n in ('total', 'libre', 'pag_total', 'pag_libre', 'v_total', 'v_libre', 'ext')]


kernel = ctypes.WinDLL('kernel32')
kernel.GetTickCount64.restype = ctypes.c_ulonglong
PTR = ctypes.c_void_p
kernel.CreateFileW.restype = kernel.OpenFileMappingW.restype = kernel.MapViewOfFile.restype = PTR
kernel.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, PTR, wintypes.DWORD, wintypes.DWORD, PTR]
kernel.DeviceIoControl.argtypes = [PTR, wintypes.DWORD, PTR, wintypes.DWORD, PTR, wintypes.DWORD, ctypes.POINTER(wintypes.DWORD), PTR]
kernel.OpenFileMappingW.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.LPCWSTR]
kernel.MapViewOfFile.argtypes = [PTR, wintypes.DWORD, wintypes.DWORD, wintypes.DWORD, ctypes.c_size_t]
kernel.UnmapViewOfFile.argtypes = kernel.CloseHandle.argtypes = [PTR]

sistema = Contadores(cpu=r'\Processor Information(_Total)\% Processor Time', libre=r'\LogicalDisk(*)\% Idle Time',
                     lee=r'\LogicalDisk(*)\Disk Read Bytes/sec', escribe=r'\LogicalDisk(*)\Disk Write Bytes/sec',
                     baja=r'\Network Interface(*)\Bytes Received/sec', sube=r'\Network Interface(*)\Bytes Sent/sec')


def nombre_cpu():
    try:
        with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r'HARDWARE\DESCRIPTION\System\CentralProcessor\0') as k:
            n = winreg.QueryValueEx(k, 'ProcessorNameString')[0]
        n = re.sub(r'\((?:R|TM)\)|\bCPU\b|\d+(?:th|rd|nd|st) Gen|\d+-Core Processor|Processor|with .*|@.*', '', n, flags=re.I)
        return ' '.join(n.split())
    except OSError:
        return 'Procesador'


def token_plex():
    """La clave local que Plex guarda para este usuario. Solo se usa para hablarle al Plex de esta PC."""
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r'Software\Plex, Inc.\Plex Media Server') as k:
            return winreg.QueryValueEx(k, 'PlexOnlineToken')[0]
    except OSError:
        return ''


def unidades():
    """[(letra, nombre)] de los discos fijos."""
    mapa, r = kernel.GetLogicalDrives(), []
    for i in range(26):
        letra = chr(65 + i)
        if mapa >> i & 1 and kernel.GetDriveTypeW(f'{letra}:\\') == 3:
            b = ctypes.create_unicode_buffer(261)
            kernel.GetVolumeInformationW(f'{letra}:\\', b, 261, None, None, None, None, 0)
            r.append((letra, b.value or ('Windows' if letra == 'C' else 'Disco')))
    return r


vistas = {}  # discos vistos desde que arranco: si uno desaparece, se avisa


def leer_sistema(minimos):
    sistema.medir()
    m = Memoria(largo=ctypes.sizeof(Memoria))
    kernel.GlobalMemoryStatusEx(ctypes.byref(m))
    cpu = next((v for _, v in sistema.leer('cpu')), None)
    if cpu is None:
        raise RuntimeError('sin contador de CPU')
    por = {n: {i[0].upper(): v for i, v in sistema.leer(n) if len(i) == 2 and i[1] == ':'}
           for n in ('libre', 'lee', 'escribe')}
    vistas.update(unidades())
    discos = []
    for letra, nombre in sorted(vistas.items()):
        t, l = ctypes.c_ulonglong(), ctypes.c_ulonglong()
        d = {'letra': letra, 'nombre': nombre}
        if kernel.GetDiskFreeSpaceExW(f'{letra}:\\', None, ctypes.byref(t), ctypes.byref(l)) and t.value:
            d.update(total=t.value, libre=l.value, minimo_gb=minimos.get(letra, min(50, t.value / 1e10)),
                     actividad=max(0, min(100, 100 - por['libre'].get(letra, 100))),
                     lee=por['lee'].get(letra, 0), escribe=por['escribe'].get(letra, 0))
        else:
            d['falta'] = True
        discos.append(d)
    red = lambda c: sum(v for i, v in sistema.leer(c) if not VIRTUAL.search(i))
    return {'cpu': max(0, min(100, cpu)), 'cpu_nombre': CPU, 'mem': m.carga, 'mem_total': m.total, 'mem_usada': m.total - m.libre,
            'red_baja': red('baja'), 'red_sube': red('sube'), 'discos': discos, 'encendido_seg': kernel.GetTickCount64() // 1000}


procesos = None


def leer_procesos(observado):
    global procesos
    if not observado:
        procesos = None
        return None
    if procesos is None:
        procesos = Contadores(cpu=r'\Process(*)\% Processor Time', mem=r'\Process(*)\Working Set - Private')
        time.sleep(3)
    procesos.medir()
    suma = collections.defaultdict(lambda: [0, 0])
    for k, n in enumerate(('cpu', 'mem')):
        for i, v in procesos.leer(n):
            if i not in ('_Total', 'Idle'):
                suma[i.split('#')[0]][k] += v / (os.cpu_count() if k == 0 else 1)
    lista = [{'nombre': n, 'cpu': round(c, 1), 'mem': int(m)} for n, (c, m) in suma.items()]
    return {'cpu': sorted(lista, key=lambda p: -p['cpu'])[:6], 'mem': sorted(lista, key=lambda p: -p['mem'])[:6]}


def ejecutar(*orden, espera=25):
    p = subprocess.run(orden, capture_output=True, text=True, encoding='utf-8', errors='replace',
                       timeout=espera, creationflags=NO_WINDOW, stdin=subprocess.DEVNULL)
    if p.returncode:
        raise RuntimeError('codigo ' + str(p.returncode))
    return p.stdout


def leer_gpu():
    """Solo NVIDIA. Sin ella devuelve None y la pagina no muestra esa parte."""
    if not shutil.which('nvidia-smi'):
        return None
    campos = 'name,utilization.gpu,memory.used,memory.total,temperature.gpu,utilization.encoder,utilization.decoder'
    v = ejecutar('nvidia-smi', '--query-gpu=' + campos, '--format=csv,noheader,nounits', '-i', '0').split(',')
    num = lambda x: float(x) if re.fullmatch(r'\s*[\d.]+\s*', x) else None
    return dict({'nombre': re.sub('NVIDIA|GeForce', '', v.pop(0)).strip()}, **dict(zip(('uso', 'mem_usada', 'mem_total', 'temp', 'codifica', 'decodifica'), map(num, v))))


# ---------------- Temperaturas ----------------
# Procesador: solo si MSI Afterburner esta abierto. Discos: se le pregunta a Windows; muchos USB no la entregan.
def temp_afterburner():
    h = kernel.OpenFileMappingW(4, False, 'MAHMSharedMemory')
    if not h:
        return None
    p = kernel.MapViewOfFile(h, 4, 0, 0, 0)
    try:
        if not p:
            return None
        firma, _, cab, cant, tam, hora = struct.unpack('<6I', ctypes.string_at(p, 24))
        if firma != 0x4D41484D or time.time() - hora > 60:
            return None
        for i in range(cant):
            b = ctypes.string_at(p + cab + i * tam, tam)
            if b[:260].split(b'\0')[0] == b'CPU temperature':
                v = struct.unpack_from('<f', b, 1300)[0]
                return round(v) if 0 < v < 130 else None
    finally:
        if p:
            kernel.UnmapViewOfFile(p)
        kernel.CloseHandle(h)


def temp_disco(letra):
    h = kernel.CreateFileW(rf'\\.\{letra}:', 0, 3, None, 3, 0, None)
    if h in (None, PTR(-1).value):
        return None
    try:
        n = wintypes.DWORD()
        # StorageDeviceTemperatureProperty (SATA)
        b = ctypes.create_string_buffer(struct.pack('<III', 52, 0, 0), 1024)
        if kernel.DeviceIoControl(h, 0x2D1400, b, 12, b, 1024, ctypes.byref(n), None) and struct.unpack_from('<H', b.raw, 12)[0]:
            v = struct.unpack_from('<h', b.raw, 26)[0]
        else:  # registro SMART de NVMe, en kelvin
            b = ctypes.create_string_buffer(struct.pack('<12I', 50, 0, 3, 2, 2, 0, 40, 512, 0, 0, 0, 0), 1024)
            if not kernel.DeviceIoControl(h, 0x2D1400, b, 1024, b, 1024, ctypes.byref(n), None):
                return None
            v = struct.unpack_from('<H', b.raw, 49)[0] - 273
        return v if 0 < v < 130 else None
    finally:
        kernel.CloseHandle(h)


def leer_temperaturas():
    d = {l: temp_disco(l) for l, _ in unidades()}
    r = {'cpu': temp_afterburner(), 'discos': {l: v for l, v in d.items() if v is not None}}
    return r if r['cpu'] or r['discos'] else None


class FanRpm(ctypes.Structure):
    _fields_ = [(n, ctypes.c_uint) for n in ('version', 'fan', 'rpm')]


def ventiladores_gpu():
    try:
        n = ctypes.WinDLL(os.path.join(os.environ['SystemRoot'], 'System32', 'nvml.dll'))
        if n.nvmlInit_v2():
            return None
    except (OSError, AttributeError):
        return None
    try:
        d, cant, pct, rpm = PTR(), ctypes.c_uint(), [], []
        if n.nvmlDeviceGetHandleByIndex_v2(0, ctypes.byref(d)) or n.nvmlDeviceGetNumFans(d, ctypes.byref(cant)):
            return None
        for i in range(cant.value):
            p, r = ctypes.c_uint(), FanRpm(ctypes.sizeof(FanRpm) | 1 << 24, i, 0)
            if n.nvmlDeviceGetFanSpeed_v2(d, i, ctypes.byref(p)) == 0:
                pct.append(p.value)
            if hasattr(n, 'nvmlDeviceGetFanSpeedRPM') and n.nvmlDeviceGetFanSpeedRPM(d, ctypes.byref(r)) == 0:
                rpm.append(r.rpm)
        if not pct and not rpm:
            return None
        return {'nombre': 'Tarjeta gráfica', 'pct': max(pct) if pct else None, 'rpm': max(rpm) if rpm else None}
    finally:
        n.nvmlShutdown()


def leer_ventiladores():
    g = ventiladores_gpu()
    return {'lista': [g]} if g else None


def leer_contenedores():
    rutas = [shutil.which('docker'), os.path.expandvars(r'%ProgramFiles%\Docker\Docker\resources\bin\docker.exe'),
             os.path.expandvars(r'%LOCALAPPDATA%\Programs\DockerDesktop\resources\bin\docker.exe')]
    exe = next((r for r in rutas if r and os.path.exists(r)), None)
    if not exe:
        return None
    lista = []
    for l in ejecutar(exe, 'ps', '-a', '--format', '{{.Names}}|{{.State}}|{{.Status}}').splitlines():
        n, estado, texto = l.split('|', 2)
        lista.append({'nombre': n, 'ok': estado == 'running' and 'unhealthy' not in texto, 'texto': texto})
    return {'lista': sorted(lista, key=lambda c: (c['ok'], c['nombre']))}


CPU = nombre_cpu()
