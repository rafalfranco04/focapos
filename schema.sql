-- SQL SCHEMA FOR SISTEMA POS MULTIEMPRESA

-- 1. Habilitar la extensión UUID si no está activa
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 2. Tabla de Empresas
CREATE TABLE IF NOT EXISTS empresas (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    nombre VARCHAR(255) NOT NULL,
    estado VARCHAR(50) DEFAULT 'activo' CHECK (estado IN ('activo', 'suspendido')),
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 3. Tabla de Roles
CREATE TABLE IF NOT EXISTS roles (
    id SERIAL PRIMARY KEY,
    nombre VARCHAR(50) UNIQUE NOT NULL
);

INSERT INTO roles (id, nombre) VALUES 
(1, 'Super Administrador'),
(2, 'Administrador'),
(3, 'Cajero')
ON CONFLICT (id) DO UPDATE SET nombre = EXCLUDED.nombre;

-- 4. Tabla de Usuarios vinculada con Supabase Auth
CREATE TABLE IF NOT EXISTS usuarios (
    id UUID PRIMARY KEY, -- Debe coincidir con auth.users.id de Supabase
    empresa_id UUID REFERENCES empresas(id) ON DELETE CASCADE,
    rol_id INT REFERENCES roles(id),
    nombre VARCHAR(255) NOT NULL,
    activo BOOLEAN DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 5. Categorías
CREATE TABLE IF NOT EXISTS categorias (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    nombre VARCHAR(100) NOT NULL,
    activo BOOLEAN DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (empresa_id, nombre)
);

-- 6. Productos
CREATE TABLE IF NOT EXISTS productos (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    codigo VARCHAR(50),
    codigo_barras VARCHAR(100),
    nombre VARCHAR(255) NOT NULL,
    descripcion TEXT,
    categoria_id UUID REFERENCES categorias(id) ON DELETE SET NULL,
    precio_costo NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    precio_venta NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    impuesto NUMERIC(5, 2) DEFAULT 0.00,
    stock NUMERIC(12, 2) DEFAULT 0.00,
    stock_minimo NUMERIC(12, 2) DEFAULT 0.00,
    imagen_url TEXT,
    estado VARCHAR(50) DEFAULT 'activo' CHECK (estado IN ('activo', 'inactivo')),
    se_vende_por_caja BOOLEAN DEFAULT FALSE,
    unidades_por_caja INT DEFAULT 1,
    precio_caja NUMERIC(12, 2) DEFAULT 0.00,
    proveedor_id UUID REFERENCES proveedores(id) ON DELETE SET NULL,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 7. Historial de Precios
CREATE TABLE IF NOT EXISTS historial_precios (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    producto_id UUID NOT NULL REFERENCES productos(id) ON DELETE CASCADE,
    precio_costo_anterior NUMERIC(12, 2),
    precio_costo_nuevo NUMERIC(12, 2),
    precio_venta_anterior NUMERIC(12, 2),
    precio_venta_nuevo NUMERIC(12, 2),
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    fecha DATE DEFAULT CURRENT_DATE,
    hora TIME DEFAULT CURRENT_TIME,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 8. Proveedores
CREATE TABLE IF NOT EXISTS proveedores (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    nombre VARCHAR(255) NOT NULL,
    telefono VARCHAR(50),
    correo VARCHAR(100),
    direccion TEXT,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 9. Compras
CREATE TABLE IF NOT EXISTS compras (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    proveedor_id UUID REFERENCES proveedores(id) ON DELETE SET NULL,
    numero_factura VARCHAR(100),
    fecha DATE DEFAULT CURRENT_DATE,
    observaciones TEXT,
    usuario_id UUID REFERENCES usuarios(id),
    total NUMERIC(12, 2) DEFAULT 0.00,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 10. Detalle de Compras
CREATE TABLE IF NOT EXISTS detalle_compras (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    compra_id UUID NOT NULL REFERENCES compras(id) ON DELETE CASCADE,
    producto_id UUID NOT NULL REFERENCES productos(id) ON DELETE CASCADE,
    cantidad NUMERIC(12, 2) NOT NULL,
    costo_unitario NUMERIC(12, 2) NOT NULL
);

-- 11. Clientes
CREATE TABLE IF NOT EXISTS clientes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    nombre VARCHAR(255) NOT NULL,
    cedula VARCHAR(50),
    telefono VARCHAR(50),
    correo VARCHAR(100),
    direccion TEXT,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 12. Ventas
CREATE TABLE IF NOT EXISTS ventas (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    cliente_id UUID REFERENCES clientes(id) ON DELETE SET NULL,
    factura_numero VARCHAR(100) NOT NULL,
    fecha DATE DEFAULT CURRENT_DATE,
    subtotal NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    descuento NUMERIC(12, 2) DEFAULT 0.00,
    impuesto NUMERIC(12, 2) DEFAULT 0.00,
    total NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    metodo_pago_detalles JSONB NOT NULL, -- Ej: [{"metodo": "efectivo", "monto": 10}, {"metodo": "yappy", "monto": 15}]
    estado VARCHAR(50) DEFAULT 'ACTIVA' CHECK (estado IN ('ACTIVA', 'ANULADA')),
    motivo_anulacion TEXT,
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    usuario_anulo UUID REFERENCES usuarios(id),
    fecha_anulacion TIMESTAMP WITH TIME ZONE,
    descuento_motivo TEXT,
    descuento_autorizado_por UUID REFERENCES usuarios(id),
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 13. Detalle de Ventas
CREATE TABLE IF NOT EXISTS detalle_ventas (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    venta_id UUID NOT NULL REFERENCES ventas(id) ON DELETE CASCADE,
    producto_id UUID NOT NULL REFERENCES productos(id) ON DELETE CASCADE,
    cantidad NUMERIC(12, 2) NOT NULL,
    precio_unitario NUMERIC(12, 2) NOT NULL,
    costo_unitario NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    es_caja BOOLEAN DEFAULT FALSE,
    subtotal NUMERIC(12, 2) NOT NULL
);

-- 14. Cuentas por Cobrar (Créditos)
CREATE TABLE IF NOT EXISTS cuentas_por_cobrar (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    cliente_id UUID NOT NULL REFERENCES clientes(id) ON DELETE CASCADE,
    venta_id UUID NOT NULL REFERENCES ventas(id) ON DELETE CASCADE,
    monto_total NUMERIC(12, 2) NOT NULL,
    saldo_pendiente NUMERIC(12, 2) NOT NULL,
    fecha_vencimiento DATE NOT NULL,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 15. Pagos a Crédito (Abonos)
CREATE TABLE IF NOT EXISTS pagos_credito (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    cuenta_cobrar_id UUID NOT NULL REFERENCES cuentas_por_cobrar(id) ON DELETE CASCADE,
    monto NUMERIC(12, 2) NOT NULL,
    fecha DATE DEFAULT CURRENT_DATE,
    observacion TEXT,
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 16. Cajas (Registradoras Físicas)
CREATE TABLE IF NOT EXISTS cajas (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    nombre VARCHAR(100) NOT NULL,
    activo BOOLEAN DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 16b. Sesiones de Caja (Aperturas y Cierres)
CREATE TABLE IF NOT EXISTS sesiones_caja (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    caja_id UUID REFERENCES cajas(id) ON DELETE SET NULL,
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    monto_apertura NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    monto_cierre NUMERIC(12, 2),
    monto_efectivo_esperado NUMERIC(12, 2) DEFAULT 0.00,
    monto_efectivo_contado NUMERIC(12, 2),
    diferencia NUMERIC(12, 2),
    estado VARCHAR(20) DEFAULT 'ABIERTA' CHECK (estado IN ('ABIERTA', 'CERRADA')),
    observaciones_apertura TEXT,
    observaciones_cierre TEXT,
    fecha_apertura TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    fecha_cierre TIMESTAMP WITH TIME ZONE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 17. Movimientos de Caja (Detalle de transacciones dentro de una sesión)
CREATE TABLE IF NOT EXISTS movimientos_caja (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    sesion_id UUID REFERENCES sesiones_caja(id) ON DELETE CASCADE,
    caja_id UUID REFERENCES cajas(id) ON DELETE CASCADE,
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    tipo VARCHAR(50) NOT NULL CHECK (tipo IN ('APERTURA', 'CIERRE', 'VENTA', 'GASTO', 'ABONO', 'AJUSTE', 'INGRESO', 'EGRESO')),
    monto NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    fecha DATE DEFAULT CURRENT_DATE,
    hora TIME DEFAULT CURRENT_TIME,
    observaciones TEXT,
    conteo_detalles JSONB,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 18. FUNCIÓN PARA ANULAR FACTURA (Procedimiento Almacenado)
DROP FUNCTION IF EXISTS anular_factura(UUID, UUID, TEXT);

CREATE OR REPLACE FUNCTION anular_factura(
    p_venta_id UUID,
    p_usuario_anulo UUID,
    p_motivo TEXT
) RETURNS VOID AS $$
DECLARE
    v_empresa_id UUID;
BEGIN
    -- 1. Obtener empresa_id de la venta
    SELECT empresa_id INTO v_empresa_id FROM ventas WHERE id = p_venta_id;

    -- 2. Cambiar estado de la venta
    UPDATE ventas 
    SET estado = 'ANULADA',
        motivo_anulacion = p_motivo
    WHERE id = p_venta_id;

    -- 3. Devolver stock de productos
    UPDATE productos p
    SET stock = p.stock + dv.cantidad
    FROM detalle_ventas dv
    WHERE dv.venta_id = p_venta_id AND p.id = dv.producto_id;

    -- 4. Registrar en Auditoría
    INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
    VALUES (v_empresa_id, p_usuario_anulo, 'ANULACIÓN', 'VENTAS', p_venta_id::VARCHAR, p_motivo);

END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 19. Comisiones
CREATE TABLE IF NOT EXISTS comisiones (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    venta_id UUID NOT NULL REFERENCES ventas(id) ON DELETE CASCADE,
    tipo VARCHAR(50) NOT NULL CHECK (tipo IN ('porcentaje', 'fijo')),
    valor NUMERIC(12, 2) NOT NULL,
    comision_generada NUMERIC(12, 2) NOT NULL,
    pagada BOOLEAN DEFAULT FALSE,
    fecha_pago TIMESTAMP WITH TIME ZONE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 19b. Gastos
CREATE TABLE IF NOT EXISTS gastos (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    sesion_id UUID REFERENCES sesiones_caja(id) ON DELETE SET NULL,
    monto NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    motivo TEXT NOT NULL,
    fecha DATE DEFAULT CURRENT_DATE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 20. Configuraciones de la Empresa
CREATE TABLE IF NOT EXISTS configuraciones_empresa (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE UNIQUE,
    -- Datos del negocio
    direccion TEXT,
    telefono VARCHAR(50),
    correo VARCHAR(100),
    logo_url TEXT,
    -- Métodos de Pago
    metodo_efectivo_activo BOOLEAN DEFAULT TRUE,
    metodo_tarjeta_activo BOOLEAN DEFAULT TRUE,
    metodo_credito_activo BOOLEAN DEFAULT TRUE,
    metodo_yappy_activo BOOLEAN DEFAULT FALSE,
    yappy_qr_url TEXT,
    metodo_transferencia_activo BOOLEAN DEFAULT FALSE,
    transferencia_banco VARCHAR(100),
    transferencia_titular VARCHAR(255),
    transferencia_cuenta VARCHAR(100),
    transferencia_tipo VARCHAR(50),
    -- Comisiones y Descuentos
    comision_porcentaje NUMERIC(5, 2) DEFAULT 0.00,
    comision_tipo VARCHAR(50) DEFAULT 'porcentaje' CHECK (comision_tipo IN ('porcentaje', 'fijo')),
    comision_valor NUMERIC(12, 2) DEFAULT 0.00,
    descuento_limite_cajero NUMERIC(12, 2) DEFAULT 1.00
);

-- 21. FUNCIÓN PARA AJUSTAR STOCK DE PRODUCTO
CREATE OR REPLACE FUNCTION ajustar_stock_producto(
    p_producto_id UUID,
    p_cantidad NUMERIC
) RETURNS VOID AS $$
BEGIN
    UPDATE productos
    SET stock = stock + p_cantidad
    WHERE id = p_producto_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 22. Auditoría (Bitácora de Cambios Críticos)
CREATE TABLE IF NOT EXISTS auditoria (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    usuario_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    accion VARCHAR(100) NOT NULL,
    modulo VARCHAR(100) NOT NULL,
    registro_afectado VARCHAR(255),
    detalle_completo TEXT,
    fecha DATE DEFAULT CURRENT_DATE,
    hora TIME DEFAULT CURRENT_TIME,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Habilitar RLS para todas las tablas nuevas
ALTER TABLE configuraciones_empresa ENABLE ROW LEVEL SECURITY;
ALTER TABLE auditoria ENABLE ROW LEVEL SECURITY;

-- Políticas de Seguridad (Asegurar que cada empresa vea solo lo suyo)
CREATE POLICY all_config ON configuraciones_empresa FOR ALL USING (empresa_id = (SELECT empresa_id FROM usuarios WHERE id = auth.uid()));
CREATE POLICY all_audit ON auditoria FOR ALL USING (empresa_id = (SELECT empresa_id FROM usuarios WHERE id = auth.uid()));
CREATE POLICY insert_audit ON auditoria FOR INSERT WITH CHECK (empresa_id = (SELECT empresa_id FROM usuarios WHERE id = auth.uid()));

-- 22. Promociones
CREATE TABLE IF NOT EXISTS promociones (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    nombre VARCHAR(255) NOT NULL,
    tipo VARCHAR(50) NOT NULL CHECK (tipo IN ('porcentaje', 'monto', 'lleva_x_paga_y', 'precio_especial', 'combo')),
    detalles JSONB NOT NULL,
    fecha_inicio DATE NOT NULL,
    fecha_fin DATE NOT NULL,
    activo BOOLEAN DEFAULT TRUE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 23. Tabla de Auditoría de Inventario Rápido
CREATE TABLE IF NOT EXISTS inventario_rapido (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    producto_id UUID NOT NULL REFERENCES productos(id) ON DELETE CASCADE,
    cantidad NUMERIC(12, 2) NOT NULL, -- Positivo o Negativo
    motivo VARCHAR(100) NOT NULL CHECK (motivo IN ('pérdida', 'daño', 'vencimiento', 'corrección física', 'ajuste')),
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    fecha DATE DEFAULT CURRENT_DATE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);


-- TRIGGERS Y FUNCIONES DE BASE DE DATOS PARA INVENTARIO, HISTORIAL Y PRECIOS

-- A) Trigger para Registrar Cambios de Precios en Historial
CREATE OR REPLACE FUNCTION log_precio_cambio()
RETURNS TRIGGER AS $$
BEGIN
    IF (OLD.precio_costo IS DISTINCT FROM NEW.precio_costo) OR (OLD.precio_venta IS DISTINCT FROM NEW.precio_venta) THEN
        INSERT INTO historial_precios (
            empresa_id,
            producto_id,
            precio_costo_anterior,
            precio_costo_nuevo,
            precio_venta_anterior,
            precio_venta_nuevo,
            usuario_id
        ) VALUES (
            NEW.empresa_id,
            NEW.id,
            OLD.precio_costo,
            NEW.precio_costo,
            OLD.precio_venta,
            NEW.precio_venta,
            COALESCE((SELECT id FROM usuarios WHERE empresa_id = NEW.empresa_id LIMIT 1), NEW.id) -- fallback si no se especifica
        );
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_log_precio_cambio ON productos;
CREATE TRIGGER trg_log_precio_cambio
    AFTER UPDATE ON productos
    FOR EACH ROW
    EXECUTE FUNCTION log_precio_cambio();


-- B) Trigger para Recalcular Costo Promedio y Actualizar Inventario en Compras
CREATE OR REPLACE FUNCTION procesar_detalle_compra()
RETURNS TRIGGER AS $$
DECLARE
    v_empresa_id UUID;
    v_costo_anterior NUMERIC(12, 2);
    v_stock_anterior NUMERIC(12, 2);
    v_nuevo_costo NUMERIC(12, 2);
BEGIN
    -- Obtener empresa y datos del producto
    SELECT empresa_id, precio_costo, stock INTO v_empresa_id, v_costo_anterior, v_stock_anterior
    FROM productos WHERE id = NEW.producto_id;

    -- Recalcular Costo Promedio Ponderado
    IF (v_stock_anterior + NEW.cantidad) > 0 THEN
        v_nuevo_costo := ((v_costo_anterior * v_stock_anterior) + (NEW.costo_unitario * NEW.cantidad)) / (v_stock_anterior + NEW.cantidad);
    ELSE
        v_nuevo_costo := NEW.costo_unitario;
    END IF;

    -- Actualizar stock y costo promedio
    UPDATE productos
    SET stock = stock + NEW.cantidad,
        precio_costo = v_nuevo_costo
    WHERE id = NEW.producto_id;

    -- Registrar auditoría de movimiento
    INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
    VALUES (
        v_empresa_id,
        (SELECT usuario_id FROM compras WHERE id = NEW.compra_id),
        'COMPRA REGISTRADA',
        'INVENTARIO',
        NEW.producto_id::VARCHAR,
        'Compra registrada. Cantidad: ' || NEW.cantidad || ', Costo Unitario: ' || NEW.costo_unitario || '. Nuevo stock: ' || (v_stock_anterior + NEW.cantidad) || '. Costo Promedio: ' || v_nuevo_costo
    );

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_procesar_detalle_compra ON detalle_compras;
CREATE TRIGGER trg_procesar_detalle_compra
    AFTER INSERT ON detalle_compras
    FOR EACH ROW
    EXECUTE FUNCTION procesar_detalle_compra();


-- C) Trigger para Ajuste de Inventario Rápido
CREATE OR REPLACE FUNCTION procesar_inventario_rapido()
RETURNS TRIGGER AS $$
BEGIN
    -- Actualizar el stock del producto
    UPDATE productos
    SET stock = stock + NEW.cantidad
    WHERE id = NEW.producto_id;

    -- Registrar auditoría
    INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
    VALUES (
        NEW.empresa_id,
        NEW.usuario_id,
        'AJUSTE RAPIDO INVENTARIO',
        'INVENTARIO',
        NEW.producto_id::VARCHAR,
        'Ajuste rápido de inventario. Cantidad: ' || NEW.cantidad || ', Motivo: ' || NEW.motivo
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_procesar_inventario_rapido ON inventario_rapido;
CREATE TRIGGER trg_procesar_inventario_rapido
    AFTER INSERT ON inventario_rapido
    FOR EACH ROW
    EXECUTE FUNCTION procesar_inventario_rapido();


-- D) Trigger para Descontar Stock en Ventas y Generar Comisiones
CREATE OR REPLACE FUNCTION procesar_detalle_venta()
RETURNS TRIGGER AS $$
DECLARE
    v_empresa_id UUID;
    v_se_vende_por_caja BOOLEAN;
    v_unidades_por_caja INT;
    v_cantidad_unidades NUMERIC(12, 2);
    v_usuario_id UUID;
    v_comision_porcentaje NUMERIC(5, 2);
    v_comision_tipo VARCHAR(50);
    v_comision_valor NUMERIC(12, 2);
    v_comision_monto NUMERIC(12, 2) := 0.00;
BEGIN
    -- Obtener configuración del producto
    SELECT empresa_id, se_vende_por_caja, unidades_por_caja
    INTO v_empresa_id, v_se_vende_por_caja, v_unidades_por_caja
    FROM productos WHERE id = NEW.producto_id;

    -- Obtener usuario de la venta
    SELECT usuario_id INTO v_usuario_id FROM ventas WHERE id = NEW.venta_id;

    -- Calcular unidades físicas a descontar
    IF NEW.es_caja THEN
        v_cantidad_unidades := NEW.cantidad * COALESCE(v_unidades_por_caja, 1);
    ELSE
        v_cantidad_unidades := NEW.cantidad;
    END IF;

    -- Descontar stock
    UPDATE productos
    SET stock = stock - v_cantidad_unidades
    WHERE id = NEW.producto_id;

    -- Calcular comisión si aplica
    SELECT comision_tipo, comision_valor, comision_porcentaje
    INTO v_comision_tipo, v_comision_valor, v_comision_porcentaje
    FROM configuraciones_empresa WHERE empresa_id = v_empresa_id;

    IF v_comision_tipo = 'porcentaje' AND v_comision_porcentaje > 0 THEN
        v_comision_monto := (NEW.subtotal * v_comision_porcentaje) / 100.00;
    ELSIF v_comision_tipo = 'fijo' AND v_comision_valor > 0 THEN
        v_comision_monto := v_comision_valor * NEW.cantidad;
    END IF;

    IF v_comision_monto > 0 THEN
        INSERT INTO comisiones (empresa_id, usuario_id, venta_id, tipo, valor, comision_generada)
        VALUES (
            v_empresa_id,
            v_usuario_id,
            NEW.venta_id,
            COALESCE(v_comision_tipo, 'porcentaje'),
            COALESCE(CASE WHEN v_comision_tipo = 'porcentaje' THEN v_comision_porcentaje ELSE v_comision_valor END, 0.00),
            v_comision_monto
        );
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_procesar_detalle_venta ON detalle_ventas;
CREATE TRIGGER trg_procesar_detalle_venta
    AFTER INSERT ON detalle_ventas
    FOR EACH ROW
    EXECUTE FUNCTION procesar_detalle_venta();


-- E) Procedimiento para Anulación de Facturas (Lógica Reversible)
CREATE OR REPLACE FUNCTION anular_factura(p_venta_id UUID, p_usuario_anulo UUID, p_motivo TEXT)
RETURNS BOOLEAN AS $$
DECLARE
    v_venta_estado VARCHAR(50);
    v_item RECORD;
    v_empresa_id UUID;
    v_unidades_por_caja INT;
    v_cantidad_unidades NUMERIC(12, 2);
    v_credito_id UUID;
BEGIN
    -- Obtener estado actual de la venta
    SELECT estado, empresa_id INTO v_venta_estado, v_empresa_id FROM ventas WHERE id = p_venta_id;
    
    IF v_venta_estado = 'ANULADA' THEN
        RETURN FALSE;
    END IF;

    -- Marcar factura como ANULADA
    UPDATE ventas
    SET estado = 'ANULADA',
        motivo_anulacion = p_motivo,
        usuario_anulo = p_usuario_anulo,
        fecha_anulacion = CURRENT_TIMESTAMP
    WHERE id = p_venta_id;

    -- Restaurar inventarios de los productos vendidos
    FOR v_item IN SELECT producto_id, cantidad, es_caja FROM detalle_ventas WHERE venta_id = p_venta_id LOOP
        SELECT COALESCE(unidades_por_caja, 1) INTO v_unidades_por_caja FROM productos WHERE id = v_item.producto_id;
        
        IF v_item.es_caja THEN
            v_cantidad_unidades := v_item.cantidad * v_unidades_por_caja;
        ELSE
            v_cantidad_unidades := v_item.cantidad;
        END IF;

        UPDATE productos
        SET stock = stock + v_cantidad_unidades
        WHERE id = v_item.producto_id;
    END LOOP;

    -- Revertir movimientos de caja
    DELETE FROM movimientos_caja 
    WHERE empresa_id = v_empresa_id 
      AND tipo = 'VENTA' 
      AND observaciones LIKE '%' || p_venta_id::VARCHAR || '%';

    -- Revertir comisiones generadas
    DELETE FROM comisiones WHERE venta_id = p_venta_id;

    -- Revertir cuentas por cobrar si era crédito
    SELECT id INTO v_credito_id FROM cuentas_por_cobrar WHERE venta_id = p_venta_id;
    IF v_credito_id IS NOT NULL THEN
        -- Eliminar abonos correspondientes
        DELETE FROM pagos_credito WHERE cuenta_cobrar_id = v_credito_id;
        -- Eliminar cuenta
        DELETE FROM cuentas_por_cobrar WHERE id = v_credito_id;
    END IF;

    -- Registrar auditoría
    INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
    VALUES (
        v_empresa_id,
        p_usuario_anulo,
        'ANULACION FACTURA',
        'VENTAS',
        p_venta_id::VARCHAR,
        'Factura anulada por el usuario. Motivo: ' || p_motivo
    );

    RETURN TRUE;
END;
$$ LANGUAGE plpgsql;


-- 24. HABILITAR SEGURIDAD RLS EN TODAS LAS TABLAS

ALTER TABLE empresas ENABLE ROW LEVEL SECURITY;
ALTER TABLE usuarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE categorias ENABLE ROW LEVEL SECURITY;
ALTER TABLE productos ENABLE ROW LEVEL SECURITY;
ALTER TABLE historial_precios ENABLE ROW LEVEL SECURITY;
ALTER TABLE proveedores ENABLE ROW LEVEL SECURITY;
ALTER TABLE compras ENABLE ROW LEVEL SECURITY;
ALTER TABLE detalle_compras ENABLE ROW LEVEL SECURITY;
ALTER TABLE clientes ENABLE ROW LEVEL SECURITY;
ALTER TABLE ventas ENABLE ROW LEVEL SECURITY;
ALTER TABLE detalle_ventas ENABLE ROW LEVEL SECURITY;
ALTER TABLE cuentas_por_cobrar ENABLE ROW LEVEL SECURITY;
ALTER TABLE pagos_credito ENABLE ROW LEVEL SECURITY;
ALTER TABLE cajas ENABLE ROW LEVEL SECURITY;
ALTER TABLE sesiones_caja ENABLE ROW LEVEL SECURITY;
ALTER TABLE movimientos_caja ENABLE ROW LEVEL SECURITY;
ALTER TABLE gastos ENABLE ROW LEVEL SECURITY;
ALTER TABLE comisiones ENABLE ROW LEVEL SECURITY;
ALTER TABLE configuraciones_empresa ENABLE ROW LEVEL SECURITY;
ALTER TABLE auditoria ENABLE ROW LEVEL SECURITY;
ALTER TABLE promociones ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventario_rapido ENABLE ROW LEVEL SECURITY;

-- 25. DEFINICIÓN DE POLÍTICAS RLS (EJEMPLO PARA EL CONTROL MULTIEMPRESA)

-- Nota: Estas políticas asumen que cada usuario tiene un `empresa_id` registrado en su perfil de la tabla `usuarios`.
-- Las políticas de Supabase utilizarán jwt auth claims o lecturas directas para asegurar la separación.

-- Helper para obtener el empresa_id del usuario autenticado de forma segura
CREATE OR REPLACE FUNCTION obtener_usuario_empresa()
RETURNS UUID AS $$
DECLARE
    v_empresa_id UUID;
BEGIN
    SELECT empresa_id INTO v_empresa_id FROM usuarios WHERE id = auth.uid();
    IF v_empresa_id IS NULL THEN
        RETURN 'd974df7e-8c31-4198-84bb-73132e4d0d0f'; -- Empresa demo por defecto
    END IF;
    RETURN v_empresa_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Políticas genéricas para todas las tablas basadas en empresa_id

CREATE POLICY select_empresas ON empresas 
    FOR SELECT USING (
        id = obtener_usuario_empresa() 
        OR (auth.uid() IS NOT NULL AND NOT EXISTS (SELECT 1 FROM usuarios WHERE id = auth.uid()))
    );

CREATE POLICY insert_empresas ON empresas 
    FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

CREATE POLICY update_empresas ON empresas 
    FOR UPDATE USING (id = obtener_usuario_empresa());

CREATE POLICY select_usuarios ON usuarios 
    FOR SELECT USING (id = auth.uid() OR empresa_id = obtener_usuario_empresa());

CREATE POLICY insert_usuarios ON usuarios 
    FOR INSERT WITH CHECK (id = auth.uid());

CREATE POLICY update_usuarios ON usuarios 
    FOR UPDATE USING (empresa_id = obtener_usuario_empresa() OR id = auth.uid());

CREATE POLICY all_categorias ON categorias 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_productos ON productos 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_historial_precios ON historial_precios 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_proveedores ON proveedores 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_compras ON compras 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_detalle_compras ON detalle_compras 
    FOR ALL USING (compra_id IN (SELECT id FROM compras WHERE empresa_id = obtener_usuario_empresa()));

CREATE POLICY all_clientes ON clientes 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_ventas ON ventas 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_detalle_ventas ON detalle_ventas 
    FOR ALL USING (venta_id IN (SELECT id FROM ventas WHERE empresa_id = obtener_usuario_empresa()));

CREATE POLICY all_cuentas_por_cobrar ON cuentas_por_cobrar 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_pagos_credito ON pagos_credito 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_cajas ON cajas 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_sesiones_caja ON sesiones_caja 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_movimientos_caja ON movimientos_caja 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_gastos ON gastos 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_comisiones ON comisiones 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_configuraciones_empresa ON configuraciones_empresa 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_auditoria ON auditoria 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_promociones ON promociones 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

CREATE POLICY all_inventario_rapido ON inventario_rapido 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

-- 26. MÓDULO DE INVENTARIO (TABLAS, POLÍTICAS Y DISPARADORES)

-- Crear tabla de Movimientos de Inventario
CREATE TABLE IF NOT EXISTS movimientos_inventario (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    producto_id UUID NOT NULL REFERENCES productos(id) ON DELETE CASCADE,
    tipo VARCHAR(50) NOT NULL CHECK (tipo IN ('entrada', 'salida', 'ajuste')),
    cantidad NUMERIC(12, 2) NOT NULL, -- Siempre un valor numérico (positivo para entradas, puede ser negativo para ajustes)
    motivo VARCHAR(255) NOT NULL,
    usuario_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Habilitar RLS
ALTER TABLE movimientos_inventario ENABLE ROW LEVEL SECURITY;

-- Políticas de seguridad RLS
CREATE POLICY all_movimientos_inventario ON movimientos_inventario 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

-- Función y Trigger para actualizar stock automáticamente al registrar movimientos
CREATE OR REPLACE FUNCTION procesar_movimiento_inventario()
RETURNS TRIGGER AS $$
DECLARE
    v_cambio NUMERIC(12, 2);
    v_accion VARCHAR(100);
BEGIN
    -- Determinar el cambio y la acción según el tipo de movimiento
    IF NEW.tipo = 'entrada' THEN
        v_cambio := NEW.cantidad;
        v_accion := 'ENTRADA INVENTARIO';
    ELSIF NEW.tipo = 'salida' THEN
        v_cambio := -NEW.cantidad;
        v_accion := 'SALIDA INVENTARIO';
    ELSIF NEW.tipo = 'ajuste' THEN
        v_cambio := NEW.cantidad;
        v_accion := 'AJUSTE INVENTARIO';
    END IF;

    -- Actualizar el stock en la tabla de productos
    UPDATE productos
    SET stock = stock + v_cambio
    WHERE id = NEW.producto_id;

    -- Registrar en la tabla general de auditoría
    INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
    VALUES (
        NEW.empresa_id,
        NEW.usuario_id,
        v_accion,
        'INVENTARIO',
        NEW.producto_id::VARCHAR,
        'Tipo: ' || NEW.tipo || ', Cantidad: ' || NEW.cantidad || ', Motivo: ' || NEW.motivo
    );

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_movimiento_inventario ON movimientos_inventario;
CREATE TRIGGER trg_movimiento_inventario
    AFTER INSERT ON movimientos_inventario
    FOR EACH ROW
    EXECUTE FUNCTION procesar_movimiento_inventario();


-- 27. DISPARADOR DE AUDITORÍA DETALLADO PARA PRODUCTOS

CREATE OR REPLACE FUNCTION auditar_producto()
RETURNS TRIGGER AS $$
DECLARE
    v_usuario_id UUID;
    v_detalles TEXT;
BEGIN
    v_usuario_id := auth.uid();
    
    -- Si es inserción (Creación de producto)
    IF TG_OP = 'INSERT' THEN
        INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
        VALUES (
            NEW.empresa_id,
            v_usuario_id,
            'PRODUCTO CREADO',
            'PRODUCTOS',
            NEW.id::VARCHAR,
            'Se creó el producto: ' || NEW.nombre || ' (Código: ' || COALESCE(NEW.codigo, '-') || ', Costo: $' || NEW.precio_costo || ', Venta: $' || NEW.precio_venta || ')'
        );
    -- Si es actualización (Ediciones y cambios específicos)
    ELSIF TG_OP = 'UPDATE' THEN
        -- Cambio de Costo
        IF OLD.precio_costo IS DISTINCT FROM NEW.precio_costo THEN
            INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
            VALUES (
                NEW.empresa_id,
                v_usuario_id,
                'CAMBIO DE COSTO',
                'PRODUCTOS',
                NEW.id::VARCHAR,
                'Costo modificado para "' || NEW.nombre || '": $' || OLD.precio_costo || ' -> $' || NEW.precio_costo
            );
        END IF;

        -- Cambio de Precio de Venta
        IF OLD.precio_venta IS DISTINCT FROM NEW.precio_venta THEN
            INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
            VALUES (
                NEW.empresa_id,
                v_usuario_id,
                'CAMBIO DE PRECIO',
                'PRODUCTOS',
                NEW.id::VARCHAR,
                'Precio de venta modificado para "' || NEW.nombre || '": $' || OLD.precio_venta || ' -> $' || NEW.precio_venta
            );
        END IF;

        -- Cambio de Proveedor Principal
        IF OLD.proveedor_id IS DISTINCT FROM NEW.proveedor_id THEN
            INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
            VALUES (
                NEW.empresa_id,
                v_usuario_id,
                'CAMBIO DE PROVEEDOR',
                'PRODUCTOS',
                NEW.id::VARCHAR,
                'Proveedor principal de "' || NEW.nombre || '" actualizado.'
            );
        END IF;

        -- Cambio de Categoría
        IF OLD.categoria_id IS DISTINCT FROM NEW.categoria_id THEN
            INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
            VALUES (
                NEW.empresa_id,
                v_usuario_id,
                'CAMBIO DE CATEGORÍA',
                'PRODUCTOS',
                NEW.id::VARCHAR,
                'Categoría de "' || NEW.nombre || '" actualizada.'
            );
        END IF;
        -- Ediciones Generales
        v_detalles := '';
        IF OLD.nombre IS DISTINCT FROM NEW.nombre THEN
            v_detalles := v_detalles || 'Nombre: "' || OLD.nombre || '" -> "' || NEW.nombre || '"; ';
        END IF;
        IF OLD.codigo IS DISTINCT FROM NEW.codigo THEN
            v_detalles := v_detalles || 'Código: ' || COALESCE(OLD.codigo, '-') || ' -> ' || COALESCE(NEW.codigo, '-') || '; ';
        END IF;
        IF OLD.estado IS DISTINCT FROM NEW.estado THEN
            v_detalles := v_detalles || 'Estado: ' || OLD.estado || ' -> ' || NEW.estado || '; ';
        END IF;

        IF v_detalles <> '' THEN
            INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
            VALUES (
                NEW.empresa_id,
                v_usuario_id,
                'PRODUCTO EDITADO',
                'PRODUCTOS',
                NEW.id::VARCHAR,
                'Se editó el producto "' || NEW.nombre || '": ' || v_detalles
            );
        END IF;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_auditar_producto ON productos;
CREATE TRIGGER trg_auditar_producto
    AFTER INSERT OR UPDATE ON productos
    FOR EACH ROW
    EXECUTE FUNCTION auditar_producto();


-- 28. EXTENSIONES DE ESQUEMA (PROVEEDORES, CATEGORIAS, MARCAS, PRODUCTOS, COSTOS)

-- A. Proveedores
ALTER TABLE proveedores ADD COLUMN IF NOT EXISTS contacto VARCHAR(255);
ALTER TABLE proveedores ADD COLUMN IF NOT EXISTS estado VARCHAR(50) DEFAULT 'activo' CHECK (estado IN ('activo', 'inactivo'));

-- B. Categorías y Marcas
ALTER TABLE categorias ADD COLUMN IF NOT EXISTS descripcion TEXT;
ALTER TABLE categorias ADD COLUMN IF NOT EXISTS estado VARCHAR(50) DEFAULT 'activo' CHECK (estado IN ('activo', 'inactivo'));

ALTER TABLE marcas ADD COLUMN IF NOT EXISTS descripcion TEXT;
ALTER TABLE marcas ADD COLUMN IF NOT EXISTS estado VARCHAR(50) DEFAULT 'activo' CHECK (estado IN ('activo', 'inactivo'));

-- C. Productos (Última compra y proveedor principal)
ALTER TABLE productos ADD COLUMN IF NOT EXISTS impuesto NUMERIC(5, 2) DEFAULT 0.00;
ALTER TABLE productos ADD COLUMN IF NOT EXISTS ultimo_costo NUMERIC(12, 2) DEFAULT 0.00;
ALTER TABLE productos ADD COLUMN IF NOT EXISTS fecha_ultima_compra DATE;
ALTER TABLE productos ADD COLUMN IF NOT EXISTS proveedor_ultima_compra UUID REFERENCES proveedores(id) ON DELETE SET NULL;

-- D. Tabla historial_costos
CREATE TABLE IF NOT EXISTS historial_costos (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    producto_id UUID NOT NULL REFERENCES productos(id) ON DELETE CASCADE,
    costo_anterior NUMERIC(12, 2),
    costo_nuevo NUMERIC(12, 2),
    usuario_id UUID REFERENCES usuarios(id) ON DELETE SET NULL,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE historial_costos ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS all_historial_costos ON historial_costos;
CREATE POLICY all_historial_costos ON historial_costos 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

-- E. Ajuste de constraint para tipo de movimientos_inventario
ALTER TABLE movimientos_inventario DROP CONSTRAINT IF EXISTS movimientos_inventario_tipo_check;
ALTER TABLE movimientos_inventario ADD CONSTRAINT movimientos_inventario_tipo_check 
    CHECK (tipo IN ('compra', 'venta', 'ajuste', 'devolución'));

-- F. Trigger de actualización automática de historial_costos
CREATE OR REPLACE FUNCTION log_costo_cambio()
RETURNS TRIGGER AS $$
BEGIN
    IF (OLD.precio_costo IS DISTINCT FROM NEW.precio_costo) THEN
        INSERT INTO historial_costos (
            empresa_id,
            producto_id,
            costo_anterior,
            costo_nuevo,
            usuario_id
        ) VALUES (
            NEW.empresa_id,
            NEW.id,
            OLD.precio_costo,
            NEW.precio_costo,
            auth.uid()
        );
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_log_costo_cambio ON productos;
CREATE TRIGGER trg_log_costo_cambio
    AFTER UPDATE ON productos
    FOR EACH ROW
    EXECUTE FUNCTION log_costo_cambio();

-- G. Trigger de actualización automática de última compra en productos
CREATE OR REPLACE FUNCTION actualizar_datos_ultima_compra()
RETURNS TRIGGER AS $$
DECLARE
    v_fecha DATE;
    v_proveedor_id UUID;
BEGIN
    SELECT fecha, proveedor_id INTO v_fecha, v_proveedor_id 
    FROM compras 
    WHERE id = NEW.compra_id;

    UPDATE productos
    SET 
        ultimo_costo = NEW.costo_unitario,
        fecha_ultima_compra = v_fecha,
        proveedor_ultima_compra = v_proveedor_id
    WHERE id = NEW.producto_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_actualizar_datos_ultima_compra ON detalle_compras;
CREATE TRIGGER trg_actualizar_datos_ultima_compra
    AFTER INSERT ON detalle_compras
    FOR EACH ROW
    EXECUTE FUNCTION actualizar_datos_ultima_compra();

-- 29. EXTENSIONES PARA MÚLTIPLES PRESENTACIONES Y COMBOS

-- A. Marca y Presentaciones en Productos
ALTER TABLE productos ADD COLUMN IF NOT EXISTS marca_id UUID REFERENCES marcas(id) ON DELETE SET NULL;
ALTER TABLE productos ADD COLUMN IF NOT EXISTS vende_presentaciones BOOLEAN DEFAULT FALSE;
ALTER TABLE productos ADD COLUMN IF NOT EXISTS presentaciones JSONB DEFAULT '[]'::jsonb;

-- B. Tablas de Combos
CREATE TABLE IF NOT EXISTS combos (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    nombre VARCHAR(255) NOT NULL,
    descripcion TEXT,
    precio_venta NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    imagen_url TEXT,
    estado VARCHAR(50) DEFAULT 'activo' CHECK (estado IN ('activo', 'inactivo')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS combo_detalles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    combo_id UUID NOT NULL REFERENCES combos(id) ON DELETE CASCADE,
    producto_id UUID NOT NULL REFERENCES productos(id) ON DELETE CASCADE,
    cantidad NUMERIC(12, 2) NOT NULL DEFAULT 1.00
);

-- C. Modificación de Detalle de Ventas para soportar Combos y Presentaciones
ALTER TABLE detalle_ventas ALTER COLUMN producto_id DROP NOT NULL;
ALTER TABLE detalle_ventas ADD COLUMN IF NOT EXISTS combo_id UUID REFERENCES combos(id) ON DELETE SET NULL;
ALTER TABLE detalle_ventas ADD COLUMN IF NOT EXISTS presentacion VARCHAR(100);
ALTER TABLE detalle_ventas ADD COLUMN IF NOT EXISTS unidades_descontadas NUMERIC(12, 2);

-- D. RLS para Combos
ALTER TABLE combos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS all_combos ON combos;
CREATE POLICY all_combos ON combos 
    FOR ALL USING (empresa_id = obtener_usuario_empresa());

ALTER TABLE combo_detalles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS all_combo_detalles ON combo_detalles;
CREATE POLICY all_combo_detalles ON combo_detalles 
    FOR ALL USING (combo_id IN (SELECT id FROM combos WHERE empresa_id = obtener_usuario_empresa()));

-- E. Actualización del Trigger de Venta para Combos y Presentaciones
CREATE OR REPLACE FUNCTION procesar_detalle_venta()
RETURNS TRIGGER AS $$
DECLARE
    v_empresa_id UUID;
    v_se_vende_por_caja BOOLEAN;
    v_unidades_por_caja INT;
    v_cantidad_unidades NUMERIC(12, 2);
    v_usuario_id UUID;
    v_comision_porcentaje NUMERIC(5, 2);
    v_comision_tipo VARCHAR(50);
    v_comision_valor NUMERIC(12, 2);
    v_comision_monto NUMERIC(12, 2) := 0.00;
    v_combo_item RECORD;
BEGIN
    -- Obtener usuario de la venta
    SELECT usuario_id INTO v_usuario_id FROM ventas WHERE id = NEW.venta_id;

    -- Si es un combo, descontar stock de cada producto que lo compone
    IF NEW.combo_id IS NOT NULL THEN
        FOR v_combo_item IN (SELECT producto_id, cantidad FROM combo_detalles WHERE combo_id = NEW.combo_id) LOOP
            UPDATE productos
            SET stock = stock - (v_combo_item.cantidad * NEW.cantidad)
            WHERE id = v_combo_item.producto_id;
        END LOOP;
    ELSIF NEW.producto_id IS NOT NULL THEN
        -- Obtener configuración del producto
        SELECT empresa_id, se_vende_por_caja, unidades_por_caja
        INTO v_empresa_id, v_se_vende_por_caja, v_unidades_por_caja
        FROM productos WHERE id = NEW.producto_id;

        -- Calcular unidades físicas a descontar
        IF NEW.unidades_descontadas IS NOT NULL THEN
            v_cantidad_unidades := NEW.unidades_descontadas;
        ELSIF NEW.es_caja THEN
            v_cantidad_unidades := NEW.cantidad * COALESCE(v_unidades_por_caja, 1);
        ELSE
            v_cantidad_unidades := NEW.cantidad;
        END IF;

        -- Descontar stock
        UPDATE productos
        SET stock = stock - v_cantidad_unidades
        WHERE id = NEW.producto_id;
    END IF;

    -- Calcular comisión si aplica
    SELECT empresa_id INTO v_empresa_id FROM ventas WHERE id = NEW.venta_id;
    
    SELECT comision_tipo, comision_valor, comision_porcentaje
    INTO v_comision_tipo, v_comision_valor, v_comision_porcentaje
    FROM configuraciones_empresa WHERE empresa_id = v_empresa_id;

    IF v_comision_tipo = 'porcentaje' AND v_comision_porcentaje > 0 THEN
        v_comision_monto := (NEW.subtotal * v_comision_porcentaje) / 100.00;
    ELSIF v_comision_tipo = 'fijo' AND v_comision_valor > 0 THEN
        v_comision_monto := v_comision_valor * NEW.cantidad;
    END IF;

    IF v_comision_monto > 0 THEN
        INSERT INTO comisiones (empresa_id, usuario_id, venta_id, tipo, valor, comision_generada)
        VALUES (
            v_empresa_id,
            v_usuario_id,
            NEW.venta_id,
            COALESCE(v_comision_tipo, 'porcentaje'),
            COALESCE(CASE WHEN v_comision_tipo = 'porcentaje' THEN v_comision_porcentaje ELSE v_comision_valor END, 0.00),
            v_comision_monto
        );
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 30. Pantalla de Cliente (Customer Display) y Configuración

ALTER TABLE configuraciones_empresa ADD COLUMN IF NOT EXISTS cliente_display_activo BOOLEAN DEFAULT TRUE;
ALTER TABLE configuraciones_empresa ADD COLUMN IF NOT EXISTS cliente_display_mostrar_promos BOOLEAN DEFAULT TRUE;
ALTER TABLE configuraciones_empresa ADD COLUMN IF NOT EXISTS cliente_display_tiempo_agradecimiento INTEGER DEFAULT 10;
ALTER TABLE configuraciones_empresa ADD COLUMN IF NOT EXISTS cliente_display_tiempo_rotacion_promos INTEGER DEFAULT 10;

CREATE TABLE IF NOT EXISTS customer_display_sessions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    caja_id UUID NOT NULL UNIQUE,
    venta_actual JSONB DEFAULT '{}'::jsonb,
    estado VARCHAR(50) DEFAULT 'PROMOCIONES', -- 'ACTIVA', 'AGRADECIMIENTO', 'PROMOCIONES'
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS promociones_display (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    titulo VARCHAR(255) NOT NULL,
    descripcion TEXT,
    imagen_url TEXT,
    estado VARCHAR(50) DEFAULT 'activo',
    etiqueta VARCHAR(100) DEFAULT 'OFERTA EXCLUSIVA',
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE promociones_display ADD COLUMN IF NOT EXISTS etiqueta VARCHAR(100) DEFAULT 'OFERTA EXCLUSIVA';

ALTER TABLE customer_display_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE promociones_display ENABLE ROW LEVEL SECURITY;

CREATE POLICY display_sessions_all ON customer_display_sessions FOR ALL USING (TRUE);
CREATE POLICY promociones_display_all ON promociones_display FOR ALL USING (TRUE);

-- Habilitar replicación de Supabase Realtime para las tablas
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE customer_display_sessions;
        ALTER PUBLICATION supabase_realtime ADD TABLE promociones_display;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        NULL;
END $$;

-- 31. Migrations: detalle_ventas for combo support
ALTER TABLE detalle_ventas ALTER COLUMN producto_id DROP NOT NULL;
ALTER TABLE detalle_ventas ADD COLUMN IF NOT EXISTS combo_id UUID REFERENCES combos(id) ON DELETE SET NULL;
ALTER TABLE detalle_ventas ADD COLUMN IF NOT EXISTS presentacion VARCHAR(100);
ALTER TABLE detalle_ventas ADD COLUMN IF NOT EXISTS unidades_descontadas NUMERIC(12, 2);

-- 32. RPC: Anular factura (devolución con restauración de inventario)
CREATE OR REPLACE FUNCTION anular_factura(
    p_venta_id UUID,
    p_usuario_anulo UUID,
    p_motivo TEXT
)
RETURNS VOID AS $$
DECLARE
    v_detalle RECORD;
    v_empresa_id UUID;
BEGIN
    SELECT empresa_id INTO v_empresa_id FROM ventas WHERE id = p_venta_id;
    UPDATE ventas SET estado = 'ANULADA' WHERE id = p_venta_id;

    FOR v_detalle IN
        SELECT producto_id, cantidad, es_caja, unidades_descontadas
        FROM detalle_ventas
        WHERE venta_id = p_venta_id AND producto_id IS NOT NULL
    LOOP
        IF v_detalle.es_caja AND v_detalle.unidades_descontadas IS NOT NULL THEN
            UPDATE productos SET stock = stock + v_detalle.unidades_descontadas WHERE id = v_detalle.producto_id;
        ELSE
            UPDATE productos SET stock = stock + v_detalle.cantidad WHERE id = v_detalle.producto_id;
        END IF;
    END LOOP;

    INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
    VALUES (v_empresa_id, p_usuario_anulo, 'ANULAR_FACTURA', 'Caja', p_venta_id::TEXT, p_motivo);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 33. Sistema de Envases Retornables
ALTER TABLE productos ADD COLUMN IF NOT EXISTS requiere_envase BOOLEAN DEFAULT FALSE;
ALTER TABLE productos ADD COLUMN IF NOT EXISTS precio_envase_unidad NUMERIC(12, 2) DEFAULT 0.10;
ALTER TABLE productos ADD COLUMN IF NOT EXISTS precio_envase_caja NUMERIC(12, 2) DEFAULT 3.00;

CREATE TABLE IF NOT EXISTS envases_prestados (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    cliente_id UUID NOT NULL REFERENCES clientes(id) ON DELETE CASCADE,
    venta_id UUID REFERENCES ventas(id) ON DELETE SET NULL,
    producto_id UUID REFERENCES productos(id) ON DELETE SET NULL,
    cantidad_envases NUMERIC(12, 2) NOT NULL,
    cantidad_devuelta NUMERIC(12, 2) DEFAULT 0,
    fecha_prestamo DATE DEFAULT CURRENT_DATE,
    fecha_devolucion DATE,
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    estado VARCHAR(50) DEFAULT 'pendiente' CHECK (estado IN ('pendiente', 'devuelto', 'parcialmente_devuelto')),
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS movimientos_envases (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    empresa_id UUID NOT NULL REFERENCES empresas(id) ON DELETE CASCADE,
    cliente_id UUID REFERENCES clientes(id) ON DELETE SET NULL,
    venta_id UUID REFERENCES ventas(id) ON DELETE SET NULL,
    producto_id UUID REFERENCES productos(id) ON DELETE SET NULL,
    tipo_movimiento VARCHAR(50) NOT NULL CHECK (tipo_movimiento IN (
        'DEVOLVIO_VACIOS', 'ENVASE_VENDIDO', 'ENVASE_PRESTADO', 'DEVOLUCION_ENVASE'
    )),
    cantidad NUMERIC(12, 2) NOT NULL,
    usuario_id UUID NOT NULL REFERENCES usuarios(id),
    notas TEXT,
    fecha DATE DEFAULT CURRENT_DATE,
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE envases_prestados ENABLE ROW LEVEL SECURITY;
ALTER TABLE movimientos_envases ENABLE ROW LEVEL SECURITY;
CREATE POLICY envases_prestados_all ON envases_prestados FOR ALL USING (TRUE);
CREATE POLICY movimientos_envases_all ON movimientos_envases FOR ALL USING (TRUE);

