-- ============================================================
-- MIGRATION: Fix detalle_ventas for combo support & new columns
-- Run this in the Supabase SQL Editor
-- ============================================================

-- 1. Make producto_id nullable (needed for combos)
ALTER TABLE detalle_ventas ALTER COLUMN producto_id DROP NOT NULL;

-- 2. Add combo_id column (FK to combos, nullable)
ALTER TABLE detalle_ventas ADD COLUMN IF NOT EXISTS combo_id UUID REFERENCES combos(id) ON DELETE SET NULL;

-- 3. Add presentacion column
ALTER TABLE detalle_ventas ADD COLUMN IF NOT EXISTS presentacion VARCHAR(100);

-- 4. Add unidades_descontadas column
ALTER TABLE detalle_ventas ADD COLUMN IF NOT EXISTS unidades_descontadas NUMERIC(12, 2);

-- 5. Ensure gastos has sesion_id (should already exist, but just in case)
ALTER TABLE gastos ADD COLUMN IF NOT EXISTS sesion_id UUID REFERENCES sesiones_caja(id) ON DELETE SET NULL;

-- 6. Add empresa_nombre column to configuraciones_empresa if missing
ALTER TABLE configuraciones_empresa ADD COLUMN IF NOT EXISTS empresa_nombre VARCHAR(255);

-- 7. Ensure anular_factura RPC function exists (updated to support controla_inventario)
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
    -- Get empresa_id
    SELECT empresa_id INTO v_empresa_id FROM ventas WHERE id = p_venta_id;

    -- Mark sale as ANULADA
    UPDATE ventas SET estado = 'ANULADA' WHERE id = p_venta_id;

    -- Restore inventory for each item
    FOR v_detalle IN
        SELECT dv.producto_id, dv.cantidad, dv.es_caja, dv.unidades_descontadas, COALESCE(p.controla_inventario, TRUE) AS controla_inventario
        FROM detalle_ventas dv
        LEFT JOIN productos p ON p.id = dv.producto_id
        WHERE dv.venta_id = p_venta_id AND dv.producto_id IS NOT NULL
    LOOP
        IF v_detalle.controla_inventario THEN
            IF v_detalle.es_caja AND v_detalle.unidades_descontadas IS NOT NULL THEN
                UPDATE productos SET stock = stock + v_detalle.unidades_descontadas WHERE id = v_detalle.producto_id;
            ELSE
                UPDATE productos SET stock = stock + v_detalle.cantidad WHERE id = v_detalle.producto_id;
            END IF;
        END IF;
    END LOOP;

    -- Log in auditoria
    INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
    VALUES (v_empresa_id, p_usuario_anulo, 'ANULAR_FACTURA', 'Caja', p_venta_id::TEXT, p_motivo);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 8. Table gastos uses responsable_id instead of usuario_id for user tracking
-- (Mapped in CajaPage.jsx, no database alteration required)

-- 9. Ensure business profile columns exist in configuraciones_empresa
ALTER TABLE configuraciones_empresa ADD COLUMN IF NOT EXISTS nombre_comercial VARCHAR(255);
ALTER TABLE configuraciones_empresa ADD COLUMN IF NOT EXISTS ruc VARCHAR(100);
ALTER TABLE configuraciones_empresa ADD COLUMN IF NOT EXISTS direccion TEXT;
ALTER TABLE configuraciones_empresa ADD COLUMN IF NOT EXISTS telefono VARCHAR(50);

-- 10. Ensure sesion_id column exists in movimientos_caja
ALTER TABLE movimientos_caja ADD COLUMN IF NOT EXISTS sesion_id UUID REFERENCES sesiones_caja(id) ON DELETE CASCADE;

-- 11. Allow caja_id in movimientos_caja to be nullable (as defined in schema.sql)
ALTER TABLE movimientos_caja ALTER COLUMN caja_id DROP NOT NULL;

-- 12. Add session and method columns to pagos_credito for shift accounting
ALTER TABLE pagos_credito ADD COLUMN IF NOT EXISTS metodo_pago VARCHAR(50) DEFAULT 'efectivo';
ALTER TABLE pagos_credito ADD COLUMN IF NOT EXISTS caja_id UUID REFERENCES cajas(id) ON DELETE SET NULL;
ALTER TABLE pagos_credito ADD COLUMN IF NOT EXISTS sesion_id UUID REFERENCES sesiones_caja(id) ON DELETE SET NULL;

-- 13. Add controla_inventario column to productos
ALTER TABLE productos ADD COLUMN IF NOT EXISTS controla_inventario BOOLEAN DEFAULT TRUE;

-- 14. Update trigger function to check controla_inventario before stock deduction
CREATE OR REPLACE FUNCTION procesar_detalle_venta()
RETURNS TRIGGER AS $$
DECLARE
    v_empresa_id UUID;
    v_se_vende_por_caja BOOLEAN;
    v_unidades_por_caja INT;
    v_controla_inventario BOOLEAN;
    v_cantidad_unidades NUMERIC(12, 2);
    v_usuario_id UUID;
    v_comision_porcentaje NUMERIC(5, 2);
    v_comision_tipo VARCHAR(50);
    v_comision_valor NUMERIC(12, 2);
    v_comision_monto NUMERIC(12, 2) := 0.00;
BEGIN
    -- Obtener configuración del producto
    SELECT empresa_id, se_vende_por_caja, unidades_por_caja, COALESCE(controla_inventario, TRUE)
    INTO v_empresa_id, v_se_vende_por_caja, v_unidades_por_caja, v_controla_inventario
    FROM productos WHERE id = NEW.producto_id;

    -- Obtener usuario de la venta
    SELECT usuario_id INTO v_usuario_id FROM ventas WHERE id = NEW.venta_id;

    -- Calcular unidades físicas a descontar
    IF NEW.es_caja THEN
        v_cantidad_unidades := NEW.cantidad * COALESCE(v_unidades_por_caja, 1);
    ELSE
        v_cantidad_unidades := NEW.cantidad;
    END IF;

    -- Descontar stock solo si controla_inventario es verdadero
    IF v_controla_inventario THEN
        UPDATE productos
        SET stock = stock - v_cantidad_unidades
        WHERE id = NEW.producto_id;
    END IF;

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

-- 15. Add presentation columns to detalle_compras
ALTER TABLE detalle_compras ADD COLUMN IF NOT EXISTS presentacion VARCHAR(100);
ALTER TABLE detalle_compras ADD COLUMN IF NOT EXISTS cantidad_presentacion NUMERIC(12, 2);
ALTER TABLE detalle_compras ADD COLUMN IF NOT EXISTS costo_presentacion NUMERIC(12, 2);

-- 16. Update procesar_detalle_venta to support multiple presentations via unidades_descontadas
CREATE OR REPLACE FUNCTION procesar_detalle_venta()
RETURNS TRIGGER AS $$
DECLARE
    v_empresa_id UUID;
    v_se_vende_por_caja BOOLEAN;
    v_unidades_por_caja INT;
    v_controla_inventario BOOLEAN;
    v_cantidad_unidades NUMERIC(12, 2);
    v_usuario_id UUID;
    v_comision_porcentaje NUMERIC(5, 2);
    v_comision_tipo VARCHAR(50);
    v_comision_valor NUMERIC(12, 2);
    v_comision_monto NUMERIC(12, 2) := 0.00;
BEGIN
    -- Obtener configuración del producto
    SELECT empresa_id, se_vende_por_caja, unidades_por_caja, COALESCE(controla_inventario, TRUE)
    INTO v_empresa_id, v_se_vende_por_caja, v_unidades_por_caja, v_controla_inventario
    FROM productos WHERE id = NEW.producto_id;

    -- Obtener usuario de la venta
    SELECT usuario_id INTO v_usuario_id FROM ventas WHERE id = NEW.venta_id;

    -- Calcular unidades físicas a descontar
    IF NEW.unidades_descontadas IS NOT NULL THEN
        v_cantidad_unidades := NEW.unidades_descontadas;
    ELSE
        IF NEW.es_caja THEN
            v_cantidad_unidades := NEW.cantidad * COALESCE(v_unidades_por_caja, 1);
        ELSE
            v_cantidad_unidades := NEW.cantidad;
        END IF;
    END IF;

    -- Descontar stock solo si controla_inventario es verdadero
    IF v_controla_inventario THEN
        UPDATE productos
        SET stock = stock - v_cantidad_unidades
        WHERE id = NEW.producto_id;
    END IF;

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

-- 17. Update anular_factura to restore stock using units_descontadas if present (without es_caja check)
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
    -- Get empresa_id
    SELECT empresa_id INTO v_empresa_id FROM ventas WHERE id = p_venta_id;

    -- Mark sale as ANULADA
    UPDATE ventas SET estado = 'ANULADA' WHERE id = p_venta_id;

    -- Restore inventory for each item
    FOR v_detalle IN
        SELECT dv.producto_id, dv.cantidad, dv.unidades_descontadas, COALESCE(p.controla_inventario, TRUE) AS controla_inventario
        FROM detalle_ventas dv
        LEFT JOIN productos p ON p.id = dv.producto_id
        WHERE dv.venta_id = p_venta_id AND dv.producto_id IS NOT NULL
    LOOP
        IF v_detalle.controla_inventario THEN
            IF v_detalle.unidades_descontadas IS NOT NULL THEN
                UPDATE productos SET stock = stock + v_detalle.unidades_descontadas WHERE id = v_detalle.producto_id;
            ELSE
                UPDATE productos SET stock = stock + v_detalle.cantidad WHERE id = v_detalle.producto_id;
            END IF;
        END IF;
    END LOOP;

    -- Log in auditoria
    INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
    VALUES (v_empresa_id, p_usuario_anulo, 'ANULAR_FACTURA', 'Caja', p_venta_id::TEXT, p_motivo);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 18. Add columns for restructured purchases to detalle_compras
ALTER TABLE detalle_compras ADD COLUMN IF NOT EXISTS tipo_compra VARCHAR(20) DEFAULT 'unidad';
ALTER TABLE detalle_compras ADD COLUMN IF NOT EXISTS cantidad_cajas NUMERIC(12, 2);
ALTER TABLE detalle_compras ADD COLUMN IF NOT EXISTS cantidad_unidades NUMERIC(12, 2);
ALTER TABLE detalle_compras ADD COLUMN IF NOT EXISTS unidades_por_caja NUMERIC(12, 2);
ALTER TABLE detalle_compras ADD COLUMN IF NOT EXISTS precio_compra NUMERIC(12, 2);
ALTER TABLE detalle_compras ADD COLUMN IF NOT EXISTS unidades_ingresadas NUMERIC(12, 2);

-- 19. Update procesar_detalle_compra to ONLY update product stock and NOT pricing
CREATE OR REPLACE FUNCTION procesar_detalle_compra()
RETURNS TRIGGER AS $$
DECLARE
    v_empresa_id UUID;
    v_stock_anterior NUMERIC(12, 2);
    v_controla_inventario BOOLEAN;
BEGIN
    -- Obtener empresa y datos del producto
    SELECT empresa_id, stock, COALESCE(controla_inventario, TRUE) INTO v_empresa_id, v_stock_anterior, v_controla_inventario
    FROM productos WHERE id = NEW.producto_id;

    -- Actualizar stock (si controla_inventario es verdadero)
    IF v_controla_inventario THEN
        UPDATE productos
        SET stock = stock + NEW.cantidad
        WHERE id = NEW.producto_id;
    END IF;

    -- Registrar auditoría de movimiento
    INSERT INTO auditoria (empresa_id, usuario_id, accion, modulo, registro_afectado, detalle_completo)
    VALUES (
        v_empresa_id,
        (SELECT usuario_id FROM compras WHERE id = NEW.compra_id),
        'COMPRA REGISTRADA',
        'INVENTARIO',
        NEW.producto_id::VARCHAR,
        'Compra registrada. Cantidad ingresada: ' || NEW.cantidad || ' unidades. Stock anterior: ' || v_stock_anterior || ', nuevo stock: ' || (v_stock_anterior + NEW.cantidad)
    );

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 20. Update actualizar_datos_ultima_compra trigger function to NOT overwrite base cost (precio_costo) or sale price (precio_venta)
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

-- 21. Enable storage bucket and security policies for product images
INSERT INTO storage.buckets (id, name, public)
VALUES ('productos-imagenes', 'productos-imagenes', true)
ON CONFLICT (id) DO NOTHING;

-- Drop existing policies if any to avoid duplicates
DROP POLICY IF EXISTS "Public Select" ON storage.objects;
DROP POLICY IF EXISTS "Public Insert" ON storage.objects;
DROP POLICY IF EXISTS "Public Update" ON storage.objects;
DROP POLICY IF EXISTS "Public Delete" ON storage.objects;

-- Create policies for the productos-imagenes bucket
CREATE POLICY "Public Select" ON storage.objects FOR SELECT USING (bucket_id = 'productos-imagenes');
CREATE POLICY "Public Insert" ON storage.objects FOR INSERT WITH CHECK (bucket_id = 'productos-imagenes');
CREATE POLICY "Public Update" ON storage.objects FOR UPDATE USING (bucket_id = 'productos-imagenes');
CREATE POLICY "Public Delete" ON storage.objects FOR DELETE USING (bucket_id = 'productos-imagenes');

-- 22. Disable RLS for configuraciones_empresa so logo and Yappy QR codes save correctly
ALTER TABLE configuraciones_empresa DISABLE ROW LEVEL SECURITY;

