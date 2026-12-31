# 1. Preparar Windows

## 1.1 Actualizar

1. **Configuración** → **Windows Update** → **Buscar actualizaciones**.
2. Instale todo y reinicie hasta que no quede nada pendiente.
3. En **Horas activas**, ponga las horas en que usa el servidor. Así no reinicia mientras alguien ve algo.

## 1.2 Evitar que se duerma

1. **Configuración** → **Sistema** → **Energía**.
2. Ponga la suspensión en **Nunca** cuando está conectada. La pantalla sí puede apagarse.

Un servidor dormido no responde.

## 1.3 Fijar la dirección en su red

Si la dirección de la PC cambia, los demás equipos dejan de encontrarla.

1. Abra PowerShell y escriba `ipconfig /all`.
2. Anote la **dirección IPv4** (por ejemplo `192.168.1.50`) y la **dirección física** (MAC).
3. Entre a su router y busque **Reserva de DHCP** o **Reserva de direcciones**.
4. Asocie esa MAC con esa IP.

## 1.4 Cuentas

1. Use una contraseña larga y única en la cuenta de Windows.
2. Para el uso diario, prefiera una cuenta **sin** permisos de administrador.
3. No desactive el antivirus ni el firewall. Si algo no funciona, busque la regla exacta que falta.

## Sobre el inicio de sesión automático

Docker Desktop y Plex arrancan cuando alguien **inicia sesión**. Después de un corte de luz, no vuelven hasta entonces.

Puede configurar el inicio automático, pero cualquiera que encienda la PC entra a su cuenta. Hágalo solo si el equipo está en un lugar seguro y con el disco cifrado.

## Comprobación

- [ ] `ipconfig` muestra la misma dirección después de reiniciar.
- [ ] La PC sigue respondiendo después de una hora sin uso.

Siguiente: [2. Docker](02-docker.md)
