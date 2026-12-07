# Protocolo de Validación de WebSockets - TESE Pickup
**Objetivo:** Verificar sincronización de eventos en tiempo real por debajo de 1,000 ms.

## Escenario de Prueba
1. Conectar sesión de administración web (KDS) y sesión móvil al canal activo.
2. Cambiar el estado de un producto a `agotado` desde cocina.
3. Verificar bloqueo inmediato del producto en el catálogo móvil sin recargar la pantalla.
