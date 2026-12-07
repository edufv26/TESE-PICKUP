# Plan de Pruebas QA - TESE Pickup
**Responsable:** Dev G (Ingeniero QA & Pruebas Multiplataforma)

## 1. Alcance
* Autenticación institucional (`@tese.edu.mx`) y roles de acceso (`RF01`).
* Sincronización en tiempo real entre tablero de cocina (KDS) y aplicación móvil (`HU-F02`).
* Reserva de horarios Pickup con código QR (`RF03`) y estabilidad bajo carga (`RNF01`).

## 2. Criterios de Aceptación
* Cero defectos críticos bloqueantes en flujos principales.
* Propagación de cambios en tiempo real menor a 1,000 ms.
* Tiempo de respuesta menor a 2,000 ms en el 95 % de las solicitudes bajo concurrencia.
