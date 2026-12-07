const assert = require('assert');

/**
 * Valida la estructura de un pedido generado para recogida Pickup con QR.
 */
function validarPedidoPickup(pedido) {
  assert.ok(pedido && typeof pedido === 'object', 'El pedido debe ser un objeto');
  assert.ok(Number.isInteger(pedido.id_usuario) && pedido.id_usuario > 0, 'id_usuario invalido');
  assert.ok(typeof pedido.horario_slot === 'string' && /^\d{2}:\d{2}$/.test(pedido.horario_slot), 'horario_slot debe tener formato HH:MM');
  assert.ok(Array.isArray(pedido.items) && pedido.items.length > 0, 'El pedido debe incluir al menos un producto');
  assert.ok(typeof pedido.codigo_qr === 'string' && pedido.codigo_qr.startsWith('TESE-QR-'), 'codigo_qr con prefijo invalido');

  const totalCalculado = pedido.items.reduce((acc, item) => {
    assert.ok(Number.isInteger(item.cantidad) && item.cantidad > 0, 'cantidad invalida');
    assert.ok(typeof item.precio_unitario === 'number' && item.precio_unitario > 0, 'precio_unitario invalido');
    return acc + item.cantidad * item.precio_unitario;
  }, 0);

  assert.strictEqual(
    Number(pedido.total.toFixed(2)),
    Number(totalCalculado.toFixed(2)),
    'El total del pedido no coincide con la suma de sus items'
  );

  return true;
}

/**
 * Valida que un evento WebSocket de actualizacion de menu cumpla el contrato esperado.
 */
function validarEventoWebSocket(evento) {
  const eventosValidos = ['ITEM_AGOTADO', 'ITEM_DISPONIBLE', 'PEDIDO_LISTO', 'PEDIDO_ENTREGADO'];
  assert.ok(eventosValidos.includes(evento.tipo), `Tipo de evento no soportado: ${evento.tipo}`);
  assert.ok(typeof evento.timestamp_ms === 'number' && evento.timestamp_ms > 0, 'timestamp_ms requerido');
  return true;
}

// Casos de prueba ejecutables
const pedidoValido = {
  id_usuario: 202310123,
  horario_slot: '11:15',
  codigo_qr: 'TESE-QR-984321',
  items: [
    { id_producto: 1, cantidad: 2, precio_unitario: 25.0 },
    { id_producto: 4, cantidad: 1, precio_unitario: 15.0 },
  ],
  total: 65.0,
};

const eventoValido = {
  tipo: 'ITEM_AGOTADO',
  id_producto: 1,
  timestamp_ms: Date.now(),
};

assert.strictEqual(validarPedidoPickup(pedidoValido), true);
assert.strictEqual(validarEventoWebSocket(eventoValido), true);
console.log('Todas las validaciones de contrato Pickup y WebSocket pasaron correctamente.');
