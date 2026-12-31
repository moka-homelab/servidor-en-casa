#Requires -Version 5.1
# Instala el panel para el usuario actual. No necesita administrador: corre sin permisos especiales.
# -Desinstalar lo quita. -NoAbrir no abre el navegador al terminar.
[CmdletBinding()] param([switch]$Desinstalar, [switch]$NoAbrir)
$ErrorActionPreference = 'Stop'
$Destino = Join-Path $env:LOCALAPPDATA 'PanelServidor'
$Inicio  = Join-Path ([Environment]::GetFolderPath('Startup')) 'Panel del servidor.lnk'
$Icono   = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Panel del servidor.url'

function Detener-Panel {
    # Solo el proceso de este panel, no otros programas de Python.
    Get-CimInstance Win32_Process -Filter "Name='pythonw.exe'" | Where-Object { $_.CommandLine -like "*$Destino*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}
function Buscar-Python {
    # No usa el "python" de la Tienda: a veces es solo un acceso que abre la Tienda.
    foreach ($r in "$env:LOCALAPPDATA\Programs\Python\Python3*\pythonw.exe", "$env:ProgramFiles\Python3*\pythonw.exe") {
        $x = Get-Item -Path $r -ErrorAction SilentlyContinue | Where-Object { $_.VersionInfo.FileMinorPart -ge 9 } |
            Sort-Object { $_.VersionInfo.FileMinorPart } -Descending | Select-Object -First 1
        if ($x) { return $x.FullName }
    }
}

if ($Desinstalar) {
    Detener-Panel; Start-Sleep -Seconds 1
    foreach ($r in $Inicio, $Icono) { if (Test-Path -LiteralPath $r) { Remove-Item -LiteralPath $r -Force } }
    if (Test-Path -LiteralPath $Destino) { Remove-Item -LiteralPath $Destino -Recurse -Force }
    Write-Host 'Panel quitado. Python sigue instalado.'
    exit 0
}

$py = Buscar-Python
if (-not $py) {
    Write-Host 'Instalando Python...'
    & winget.exe install --id Python.Python.3.13 --exact --source winget --scope user --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Host
    $py = Buscar-Python
    if (-not $py) { Write-Host 'No se pudo instalar Python. Descárguelo de https://www.python.org y vuelva a intentar.' -ForegroundColor Red; exit 1 }
}

Detener-Panel
$null = New-Item -ItemType Directory -Path $Destino -Force
foreach ($f in 'panel.py', 'equipo.py', 'demo.py', 'index.html') { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $Destino -Force }
$cfg = Join-Path $Destino 'config.json'
if (-not (Test-Path -LiteralPath $cfg)) { Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'config.json') -Destination $cfg }   # conserva sus cambios
$puerto = (Get-Content -LiteralPath $cfg -Raw -Encoding UTF8 | ConvertFrom-Json).puerto
$url = "http://localhost:$puerto"

$s = (New-Object -ComObject WScript.Shell).CreateShortcut($Inicio)
$s.TargetPath = $py; $s.Arguments = '"{0}"' -f (Join-Path $Destino 'panel.py'); $s.WorkingDirectory = $Destino
$s.Description = 'Panel del servidor en casa'; $s.Save()
Set-Content -LiteralPath $Icono -Value "[InternetShortcut]`r`nURL=$url" -Encoding ASCII

# explorer.exe lo abre como usuario normal, aunque este instalador corra como administrador.
$explorer = Join-Path $env:SystemRoot 'explorer.exe'
Start-Process -FilePath $explorer -ArgumentList ('"{0}"' -f $Inicio)
$bien = $false
for ($i = 0; $i -lt 15 -and -not $bien; $i++) { Start-Sleep -Seconds 2; try { $null = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 5; $bien = $true } catch { } }
if (-not $bien) { Write-Host "El panel se instaló, pero no responde en $url. Vea $Destino\panel.log" -ForegroundColor Red; exit 1 }
if (-not $NoAbrir) { Start-Process -FilePath $explorer -ArgumentList $url }
Write-Host "Listo: $url. También dejé un acceso en el Escritorio." -ForegroundColor Green
exit 0
