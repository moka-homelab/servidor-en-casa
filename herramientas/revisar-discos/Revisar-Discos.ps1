# ==========================================================
# Revisar-Discos - registro de la salud de los discos
# Solo lee. Requiere administrador para ver los contadores.
# Guarda una fila por disco en C:\ProgramData\RevisarDiscos\SMART.csv
# ==========================================================
param([string]$Csv = 'C:\ProgramData\RevisarDiscos\SMART.csv')

New-Item -ItemType Directory -Force -Path (Split-Path $Csv) | Out-Null
$fecha = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
$problema = $false

$discos = @(Get-PhysicalDisk)
if (-not $discos) { exit 1 }

$filas = foreach ($d in $discos) {
    $r = $null
    try { $r = $d | Get-StorageReliabilityCounter -ErrorAction Stop } catch { $problema = $true }
    if ("$($d.HealthStatus)" -ne 'Healthy' -or $r.ReadErrorsUncorrected -gt 0 -or $r.WriteErrorsUncorrected -gt 0) { $problema = $true }
    [pscustomobject]@{
        Fecha                = $fecha
        Disco                = $d.FriendlyName
        Id                   = $d.DeviceId
        Estado               = "$($d.HealthStatus)"
        ContadoresLeidos     = [bool]$r
        TemperaturaC         = $r.Temperature
        DesgastePct          = $r.Wear
        Horas                = $r.PowerOnHours
        ErroresLectura       = $r.ReadErrorsTotal
        LecturaSinCorregir   = $r.ReadErrorsUncorrected
        EscrituraSinCorregir = $r.WriteErrorsUncorrected
    }
}
$filas | Export-Csv -LiteralPath $Csv -Append -NoTypeInformation -Encoding UTF8
$filas | Format-Table -AutoSize

# 2 = algun disco no esta sano, tiene errores sin corregir o no se pudo leer
if ($problema) { exit 2 }
exit 0
