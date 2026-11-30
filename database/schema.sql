-- ============================================================================
-- BASE DE DATOS: AdmCafe (AdministrarCafeteria - TESE Pick-Up)
-- Motor: PostgreSQL (Amazon RDS)
-- Rol: Dev E (Database Specialist AWS)
-- ============================================================================

-- Si vas a crear la base de datos por primera vez, ejecuta esta línea aparte:
-- CREATE DATABASE "AdmCafe";

-- ============================================================================
-- 1. TABLA: usuarios (Alumnos registrados con correo institucional del TESE)
-- ============================================================================
CREATE TABLE usuarios (
    id_usuario SERIAL PRIMARY KEY,
    nombre_completo VARCHAR(120) NOT NULL,
    correo_institucional VARCHAR(100) UNIQUE NOT NULL, -- Ej: matricula@tese.edu.mx
    matricula VARCHAR(20) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    fecha_registro TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- 2. TABLA: categorias (Desayunos, Tortas, Antojitos, Comida Corrida, Bebidas)
-- ============================================================================
CREATE TABLE categorias (
    id_categoria SERIAL PRIMARY KEY,
    nombre VARCHAR(50) UNIQUE NOT NULL
);

-- ============================================================================
-- 3. TABLA: productos (Menú, precios, disponibilidad y control de stock)
-- ============================================================================
CREATE TABLE productos (
    id_producto SERIAL PRIMARY KEY,
    id_categoria INT REFERENCES categorias(id_categoria) ON DELETE CASCADE,
    nombre VARCHAR(100) NOT NULL,
    descripcion TEXT,
    precio DECIMAL(8, 2) NOT NULL CHECK (precio >= 0),
    disponible BOOLEAN DEFAULT TRUE, -- Switch de Disponible / Agotado
    stock INT NOT NULL DEFAULT 0 CHECK (stock >= 0),
    imagen_url VARCHAR(255)
);

-- ============================================================================
-- 4. TABLA: pedidos (Tickets de recogida y tablero Kanban por sucursal)
-- ============================================================================
CREATE TABLE pedidos (
    id_pedido SERIAL PRIMARY KEY,
    id_usuario INT REFERENCES usuarios(id_usuario) ON DELETE CASCADE,
    folio VARCHAR(30) UNIQUE NOT NULL, -- Ej: #TESE-8492
    estado VARCHAR(30) NOT NULL DEFAULT 'PENDIENTE'
        CHECK (estado IN ('PENDIENTE', 'EN_PREPARACION', 'LISTO_PARA_RECOGER', 'ENTREGADO', 'CANCELADO')),
    sucursal VARCHAR(50) NOT NULL DEFAULT 'Cafetería Grande (Principal)',
    total DECIMAL(8, 2) NOT NULL CHECK (total >= 0),
    fecha_pedido TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- 5. TABLA: detalle_pedidos (Platillos y cantidades por cada pedido)
-- ============================================================================
CREATE TABLE detalle_pedidos (
    id_detalle SERIAL PRIMARY KEY,
    id_pedido INT REFERENCES pedidos(id_pedido) ON DELETE CASCADE,
    id_producto INT REFERENCES productos(id_producto),
    cantidad INT NOT NULL DEFAULT 1 CHECK (cantidad > 0),
    precio_unitario DECIMAL(8, 2) NOT NULL CHECK (precio_unitario >= 0)
);

-- ============================================================================
-- 6. ÍNDICES PARA OPTIMIZAR CONSULTAS
-- ============================================================================
CREATE INDEX idx_productos_categoria ON productos(id_categoria);
CREATE INDEX idx_pedidos_estado_sucursal ON pedidos(estado, sucursal);
CREATE INDEX idx_pedidos_usuario ON pedidos(id_usuario);
CREATE INDEX idx_detalle_pedido ON detalle_pedidos(id_pedido);

-- ============================================================================
-- 7. FUNCIÓN TRANSACCIONAL: crear_pedido_seguro
-- Valida stock, bloquea fila (FOR UPDATE), descuenta inventario, marca
-- AGOTADO si llega a 0 y revierte todo automáticamente ante cualquier error.
-- ============================================================================
CREATE OR REPLACE FUNCTION crear_pedido_seguro(
    p_id_usuario INT,
    p_folio VARCHAR(30),
    p_sucursal VARCHAR(50),
    p_id_producto INT,
    p_cantidad INT,
    p_precio_unitario DECIMAL(8, 2)
)
RETURNS INT
LANGUAGE plpgsql
AS $$
DECLARE
    v_stock_actual INT;
    v_nuevo_stock INT;
    v_nuevo_pedido_id INT;
    v_total DECIMAL(8, 2);
BEGIN
    IF p_cantidad <= 0 THEN
        RAISE EXCEPTION 'La cantidad debe ser mayor a cero';
    END IF;

    SELECT stock INTO v_stock_actual
    FROM productos
    WHERE id_producto = p_id_producto
    FOR UPDATE;

    IF v_stock_actual IS NULL THEN
        RAISE EXCEPTION 'El producto % no existe', p_id_producto;
    END IF;

    IF v_stock_actual < p_cantidad THEN
        RAISE EXCEPTION 'Stock insuficiente para el producto % (Disponible: %, Solicitado: %)',
            p_id_producto, v_stock_actual, p_cantidad;
    END IF;

    v_nuevo_stock := v_stock_actual - p_cantidad;

    UPDATE productos
    SET stock = v_nuevo_stock,
        disponible = CASE WHEN v_nuevo_stock <= 0 THEN FALSE ELSE disponible END
    WHERE id_producto = p_id_producto;

    v_total := p_cantidad * p_precio_unitario;

    INSERT INTO pedidos (id_usuario, folio, estado, sucursal, total)
    VALUES (p_id_usuario, p_folio, 'PENDIENTE', p_sucursal, v_total)
    RETURNING id_pedido INTO v_nuevo_pedido_id;

    INSERT INTO detalle_pedidos (id_pedido, id_producto, cantidad, precio_unitario)
    VALUES (v_nuevo_pedido_id, p_id_producto, p_cantidad, p_precio_unitario);

    RETURN v_nuevo_pedido_id;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

-- ============================================================================
-- 8. STORED PROCEDURES (OPERACIONES DE NEGOCIO Y ADMINISTRACIÓN)
-- ============================================================================

-- Procedure 1: Registrar alumno validando dominio institucional @tese.edu.mx
CREATE OR REPLACE PROCEDURE registrar_usuario_tese(
    p_nombre_completo VARCHAR(120),
    p_correo_institucional VARCHAR(100),
    p_matricula VARCHAR(20),
    p_password_hash VARCHAR(255)
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_correo_institucional NOT LIKE '%@tese.edu.mx' THEN
        RAISE EXCEPTION 'El correo % debe pertenecer al dominio @tese.edu.mx', p_correo_institucional;
    END IF;

    INSERT INTO usuarios (nombre_completo, correo_institucional, matricula, password_hash)
    VALUES (p_nombre_completo, p_correo_institucional, p_matricula, p_password_hash);
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

-- Procedure 2: Cambiar estado de un pedido en el tablero Kanban
CREATE OR REPLACE PROCEDURE actualizar_estado_pedido(
    p_folio VARCHAR(30),
    p_nuevo_estado VARCHAR(30)
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE pedidos
    SET estado = p_nuevo_estado
    WHERE folio = p_folio;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe un pedido con el folio %', p_folio;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

-- Procedure 3: Marcar pedido como ENTREGADO al recoger en ventanilla
CREATE OR REPLACE PROCEDURE marcar_pedido_entregado(
    p_folio VARCHAR(30)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado_actual VARCHAR(30);
BEGIN
    SELECT estado INTO v_estado_actual
    FROM pedidos
    WHERE folio = p_folio;

    IF v_estado_actual IS NULL THEN
        RAISE EXCEPTION 'No existe un pedido con el folio %', p_folio;
    END IF;

    IF v_estado_actual = 'CANCELADO' THEN
        RAISE EXCEPTION 'No se puede marcar como ENTREGADO un pedido CANCELADO (%)', p_folio;
    END IF;

    UPDATE pedidos
    SET estado = 'ENTREGADO'
    WHERE folio = p_folio;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

-- Procedure 4: Cancelar pedido y devolver inventario automáticamente
CREATE OR REPLACE PROCEDURE cancelar_pedido(
    p_folio VARCHAR(30)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_pedido INT;
    v_estado_actual VARCHAR(30);
BEGIN
    SELECT id_pedido, estado
    INTO v_id_pedido, v_estado_actual
    FROM pedidos
    WHERE folio = p_folio
    FOR UPDATE;

    IF v_id_pedido IS NULL THEN
        RAISE EXCEPTION 'No se encontró el pedido con folio %', p_folio;
    END IF;

    IF v_estado_actual = 'ENTREGADO' THEN
        RAISE EXCEPTION 'No se puede cancelar un pedido ya ENTREGADO';
    END IF;

    IF v_estado_actual = 'CANCELADO' THEN
        RAISE EXCEPTION 'El pedido % ya está CANCELADO', p_folio;
    END IF;

    UPDATE productos p
    SET stock = p.stock + dp.cantidad,
        disponible = TRUE
    FROM detalle_pedidos dp
    WHERE dp.id_pedido = v_id_pedido
      AND p.id_producto = dp.id_producto;

    UPDATE pedidos
    SET estado = 'CANCELADO'
    WHERE id_pedido = v_id_pedido;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

-- Procedure 5: Reabastecer inventario y reactivar producto
CREATE OR REPLACE PROCEDURE reabastecer_producto(
    p_id_producto INT,
    p_cantidad_agregar INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_cantidad_agregar <= 0 THEN
        RAISE EXCEPTION 'La cantidad a agregar debe ser mayor a cero';
    END IF;

    UPDATE productos
    SET stock = stock + p_cantidad_agregar,
        disponible = TRUE
    WHERE id_producto = p_id_producto;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe el producto con ID %', p_id_producto;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

-- Procedure 6: Alternar disponibilidad (Disponible / Agotado) desde el panel admin
CREATE OR REPLACE PROCEDURE alternar_disponibilidad_producto(
    p_id_producto INT,
    p_disponible BOOLEAN
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE productos
    SET disponible = p_disponible
    WHERE id_producto = p_id_producto;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe el producto con ID %', p_id_producto;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

-- Procedure 7: Cerrar pedidos pendientes/listos no recogidos al cierre de turno por sucursal
CREATE OR REPLACE PROCEDURE cierre_turno_sucursal(
    p_sucursal VARCHAR(50)
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE pedidos
    SET estado = 'CANCELADO'
    WHERE sucursal = p_sucursal
      AND estado IN ('PENDIENTE', 'EN_PREPARACION', 'LISTO_PARA_RECOGER');
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

-- ============================================================================
-- 9. DATOS INICIALES DE PRUEBA (CATEGORÍAS)
-- ============================================================================
INSERT INTO categorias (nombre) VALUES
    ('Desayunos'),
    ('Tortas'),
    ('Antojitos'),
    ('Comida Corrida'),
    ('Bebidas')
ON CONFLICT (nombre) DO NOTHING;
