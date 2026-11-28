-- ============================================================================
-- BASE DE DATOS: AdmCafe (AdministrarCafeteria - TESE-PickUp)
-- Motor: PostgreSQL (Amazon RDS)
-- ============================================================================

-- Si vas a crear la base de datos por primera vez, ejecuta esta línea aparte:
CREATE DATABASE AdmCafe;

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
-- 6. ÍNDICES PARA ACELERAR CONSULTAS FRECUENTES
-- ============================================================================
CREATE INDEX idx_productos_categoria ON productos(id_categoria);
CREATE INDEX idx_pedidos_estado_sucursal ON pedidos(estado, sucursal);
CREATE INDEX idx_pedidos_usuario ON pedidos(id_usuario);
CREATE INDEX idx_detalle_pedido ON detalle_pedidos(id_pedido);

-- ============================================================================
-- 7. FUNCIÓN: crear_pedido_seguro
-- Valida stock, descuenta inventario, marca AGOTADO si llega a 0 y revierte
-- todo automáticamente si ocurre cualquier error o falta de existencias.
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

    -- Bloquea el registro del producto para evitar ventas simultáneas del último stock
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
-- 8. DATOS INICIALES DE PRUEBA (CATEGORÍAS)
-- ============================================================================
INSERT INTO categorias (nombre) VALUES
    ('Desayunos'),
    ('Tortas'),
    ('Antojitos'),
    ('Comida Corrida'),
    ('Bebidas')
ON CONFLICT (nombre) DO NOTHING;
-- ============================================================================
-- 9. Procedures
-- ============================================================================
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
END;
$$;
