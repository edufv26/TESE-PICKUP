# Bitácora de Defectos e Incidencias (Bug Tracker)
**Proyecto:** Aplicación Comida para las Cafeterías del TESE (Modelo Pickup)  
**Responsable de Registro:** Dev G (Ingeniero QA & Pruebas Multiplataforma)  

---

## 1. Convenciones de Severidad y Prioridad
* **Crítica:** Bloquea el flujo principal (ej. imposibilidad de iniciar sesión o crear pedidos con QR).
* **Alta:** Afecta un requisito funcional clave o la sincronización en tiempo real en horas pico.
* **Media:** Afecta la experiencia visual o usabilidad sin detener la operación principal.
* **Baja:** Ajustes estéticos, ortográficos o mejoras menores.

---

## 2. Registro de Defectos

| ID Defecto | Módulo / Componente | Resumen del Problema | Severidad | Estado | Fecha de Registro |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **BUG-01** | Auth / Backend (`RF01`) | Verificar que el rechazo de correos externos (`@gmail.com`) devuelva código HTTP 401/403 uniforme en todos los endpoints protegidos. | Alta | `En revisión` | 2026-11-30 |
| **BUG-02** | KDS Web $\leftrightarrow$ App Móvil (`HU-F02`) | Validar que al marcar un platillo como agotado en 1 tap, el estado se propague en menos de 1,000 ms sin que el cliente deba refrescar manualmente. | Crítica | `Abierto` | 2026-11-30 |
| **BUG-03** | Algoritmo Pickup (`RF03`) | Comprobar comportamiento cuando dos usuarios solicitan el último cupo disponible en la misma franja horaria (slot) de forma simultánea. | Alta | `Abierto` | 2026-11-30 |

---

## 3. Plantilla para Nuevos Reportes de Fallas
Cuando se detecte un fallo durante las pruebas de integración o carga, documentarlo con este formato:

* **ID:** `BUG-XX`
* **Título:** [Descripción breve del fallo]
* **Módulo / Archivo relacionado:** [Ej. `móvil`, `administración web`, `backend`, `websockets`]
* **Pasos para reproducir:**
  1. [Paso 1]
  2. [Paso 2]
* **Resultado actual:** [Qué ocurrió realmente]
* **Resultado esperado:** [Qué debería ocurrir según RF/RNF]
* **Evidencia:** [Captura, log o respuesta JSON]
