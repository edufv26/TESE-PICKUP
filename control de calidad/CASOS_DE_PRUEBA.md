# Matriz de Casos de Prueba - TESE Pickup
**Responsable:** Dev G

| ID | Módulo | Escenario | Resultado Esperado | Estado |
| :--- | :--- | :--- | :--- | :--- |
| `TC-01` | Auth (`RF01`) | Intentar acceso con correo externo (`@gmail.com`) | Acceso rechazado; exige dominio `@tese.edu.mx` | `Pendiente` |
| `TC-02` | Auth (`RF01`) | Iniciar sesión con correo institucional válido | Acceso permitido con rol correspondiente | `Pendiente` |
| `TC-03` | Tiempo Real (`HU-F02`) | Marcar platillo agotado en 1 tap desde cocina | Actualización reflejada en móvil en menos de 1,000 ms | `Pendiente` |
| `TC-04` | Pickup (`RF03`) | Crear pedido en franja disponible y generar QR | Pedido confirmado con código QR único | `Pendiente` |
| `TC-NF01` | Rendimiento (`RNF01`) | Simular 300 a 500 usuarios concurrentes en receso | p(95) menor a 2,000 ms y tasa de error menor a 1 % | `Pendiente` |
