# Revisar discos

Anota la salud de cada disco en un archivo, para notar cambios con el tiempo. Solo lee.

## Usarlo

En PowerShell **como administrador**:

```powershell
powershell -ExecutionPolicy Bypass -File C:\Servidor\herramientas\revisar-discos\Revisar-Discos.ps1
```

El historial queda en `C:\ProgramData\RevisarDiscos\SMART.csv` y se abre con Excel.

## Qué mirar

- **Estado:** debe decir `Healthy`.
- **LecturaSinCorregir y EscrituraSinCorregir:** deben ser 0. Si suben, respalde ya y cambie el disco.
- **TemperaturaC:** compárela con el límite del fabricante.

Muchos discos USB no reportan estos datos. Un disco también puede fallar sin aviso: esto no reemplaza un respaldo.
