-- ============================================================
-- MIGRATION: Sistema de Control de Envases Retornables
-- Ejecutar en Supabase SQL Editor
-- ============================================================

-- 1. Agregar columnas de envase a productos
ALTER TABLE productos ADD COLUMN IF NOT EXISTS requiere_envase BOOLEAN DEFAULT FALSE;
ALTER TABLE productos ADD COLUMN IF NOT EXISTS precio_envase_unidad NUMERIC(12, 2) DEFAULT 0.10;
ALTER TABLE productos ADD COLUMN IF NOT EXISTS precio_envase_caja NUMERIC(12, 2) DEFAULT 3.00;

-- 2. Tabla de envases prestados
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

-- 3. Tabla de movimientos de envases (auditoría completa)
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

-- 4. RLS
ALTER TABLE envases_prestados ENABLE ROW LEVEL SECURITY;
ALTER TABLE movimientos_envases ENABLE ROW LEVEL SECURITY;

CREATE POLICY envases_prestados_all ON envases_prestados FOR ALL USING (TRUE);
CREATE POLICY movimientos_envases_all ON movimientos_envases FOR ALL USING (TRUE);
