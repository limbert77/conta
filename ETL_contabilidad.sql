SET lc_time_names = 'es_ES';

-- =====================================================
-- 1. LIMPIEZA DE DATOS (Orden inverso por Claves Foráneas)
-- =====================================================
DELETE FROM DW_Contabilidad.fact_finanzas;
DELETE FROM DW_Contabilidad.fact_ventas;
DELETE FROM DW_Contabilidad.fact_compras;

DELETE FROM DW_Contabilidad.dim_tiempo;
DELETE FROM DW_Contabilidad.dim_empresa;
DELETE FROM DW_Contabilidad.dim_cliente;
DELETE FROM DW_Contabilidad.dim_proveedor;
DELETE FROM DW_Contabilidad.dim_producto;
DELETE FROM DW_Contabilidad.dim_documento;
DELETE FROM DW_Contabilidad.dim_banco;
DELETE FROM DW_Contabilidad.dim_usuario;
DELETE FROM DW_Contabilidad.dim_cuenta_contable;
DELETE FROM DW_Contabilidad.dim_activo;

-- =====================================================
-- 2. CARGA DE DIMENSIONES
-- =====================================================

-- DIMENSION TIEMPO (Extrayendo fechas de ventas, compras y pagos)
INSERT INTO DW_Contabilidad.dim_tiempo
SELECT DISTINCT 
    DATE_FORMAT(fecha, '%Y%m%d') AS id_tiempo,
    DATE(fecha),
    DAY(fecha),
    MONTH(fecha),
    MONTHNAME(fecha),
    QUARTER(fecha),
    YEAR(fecha),
    DAYNAME(fecha)
FROM (
    SELECT fechaCliente AS fecha FROM dyjdb.ventaestandar
    UNION
    SELECT fechaProv AS fecha FROM dyjdb.compraestandar
    UNION
    SELECT fecha FROM dyjdb.pagos
) t
WHERE fecha IS NOT NULL;

-- DIMENSION EMPRESA
INSERT INTO DW_Contabilidad.dim_empresa (id_empresa, nombre_empresa, nit, direccion, telefono, correo)
SELECT 
    idempresa, 
    razonSocial, 
    nit, 
    direccionFiscal, 
    telefonoFiscal, 
    correoAsignado 
FROM dyjdb.empresa;

-- DIMENSION CLIENTE (Desde la tabla NIT que actúa como registro de personas/empresas)
INSERT INTO DW_Contabilidad.dim_cliente (id_cliente, nit_ci, nombre, direccion, telefono, correo, ciudad)
SELECT 
    id, 
    nit, 
    razonsocial, 
    'No Registrada', -- Datos faltantes en origen
    '0', 
    'No Registrado', 
    'No Registrada'
FROM dyjdb.nit;

-- DIMENSION PROVEEDOR 
INSERT INTO DW_Contabilidad.dim_proveedor (id_proveedor, nit, nombre, direccion, telefono, correo)
SELECT 
    ROW_NUMBER() OVER(ORDER BY nitProv) AS id_proveedor,
    nitProv, 
    MAX(razonSocialProv), 
    'No Registrada', 
    '0', 
    'No Registrado'
FROM dyjdb.compraestandar
GROUP BY nitProv;

-- DIMENSION PRODUCTO (Registro por defecto al ser sistema contable LCV)
INSERT INTO DW_Contabilidad.dim_producto (id_producto, codigo, nombre, categoria, unidad, precio)
VALUES 
(1, 'SERV-001', 'Servicios Contables / Varios', 'Servicios', 'Global', 0.00);

-- DIMENSION DOCUMENTO (Tipos de Factura)
INSERT INTO DW_Contabilidad.dim_documento (id_documento, tipo_documento, serie, numero)
SELECT 
    idtipo, 
    nombre, 
    abr, 
    valor 
FROM dyjdb.tipofactura;

-- DIMENSION BANCO (Entidades financieras de bancarización)
INSERT INTO DW_Contabilidad.dim_banco (id_banco, nombre, numero_cuenta, tipo_cuenta)
SELECT 
    identidad, 
    nombre, 
    'No Registrada', 
    'No Especificado' 
FROM dyjdb.bancarizacion_entidades_financieras;

INSERT INTO DW_Contabilidad.dim_banco (id_banco, nombre, numero_cuenta, tipo_cuenta)
VALUES (9999, 'Sin Especificar / Efectivo', '0', 'N/A');

-- DIMENSION USUARIO (Combinando Persona y Cruge_User)
INSERT INTO DW_Contabilidad.dim_usuario (id_usuario, usuario, nombre, cargo)
SELECT 
    p.idpersona, 
    COALESCE(u.username, 'Sin Usuario'), 
    p.fullname, 
    'Personal' 
FROM dyjdb.persona p
LEFT JOIN dyjdb.cruge_user u ON p.user = u.iduser;

INSERT INTO DW_Contabilidad.dim_usuario (id_usuario, usuario, nombre, cargo) VALUES (9999, 'sistema', 'Sistema Default', 'Sistema');

-- DIMENSION CUENTA CONTABLE
INSERT INTO DW_Contabilidad.dim_cuenta_contable (id_cuenta, codigo, nombre, nivel, tipo)
SELECT 
    idcuenta, 
    cod, 
    nombre, 
    nivel, 
    tipo 
FROM dyjdb.cuenta;

-- DIMENSION ACTIVO
INSERT INTO DW_Contabilidad.dim_activo (id_activo, codigo, descripcion, categoria, AREA)
SELECT 
    idactivos, 
    codigo, 
    descripcion, 
    clase, 
    'Área General' 
FROM dyjdb.activos;

INSERT INTO DW_Contabilidad.dim_activo (id_activo, codigo, descripcion, categoria, AREA)
VALUES (9999, 'N/A', 'Movimiento sin activo', 'N/A', 'N/A');


-- =====================================================
-- 3. CARGA DE TABLAS DE HECHOS
-- =====================================================

-- TABLA DE HECHOS: COMPRAS
INSERT INTO DW_Contabilidad.fact_compras 
(id_tiempo, id_empresa, id_proveedor, id_producto, id_documento, cantidad, precio, subtotal, iva, total)
SELECT 
    DATE_FORMAT(c.fechaProv, '%Y%m%d'),
    pv.idEmpresa,
    dp.id_proveedor,
    1, 
    COALESCE(c.tipo, 1), 
    1 AS cantidad,
    c.importetotal AS precio,
    c.subtotal,
    c.creditoFiscal AS iva,
    c.importetotal AS total
FROM dyjdb.compraestandar c
INNER JOIN dyjdb.puntoventa pv ON c.idPuntoVenta = pv.idPuntoVenta
INNER JOIN DW_Contabilidad.dim_proveedor dp ON c.nitProv = dp.nit;

-- TABLA DE HECHOS: VENTAS
INSERT INTO DW_Contabilidad.fact_ventas 
(id_tiempo, id_empresa, id_cliente, id_producto, id_documento, cantidad, precio, subtotal, descuento, iva, total)
SELECT 
    DATE_FORMAT(v.fechaCliente, '%Y%m%d'),
    pv.idEmpresa,
    COALESCE(v.idrazonsocial, (SELECT MIN(id_cliente) FROM DW_Contabilidad.dim_cliente)), 
    1, 
    COALESCE(v.tipoestado, 1),
    1 AS cantidad,
    v.importeTotal AS precio,
    v.subtotal,
    v.descuento,
    v.debitofiscal AS iva,
    v.importeTotal AS total
FROM dyjdb.ventaestandar v
INNER JOIN dyjdb.puntoventa pv ON v.idpuntoVenta = pv.idPuntoVenta;

-- TABLA DE HECHOS: FINANZAS 
INSERT INTO DW_Contabilidad.fact_finanzas 
(id_tiempo, id_empresa, id_banco, id_usuario, id_cuenta, id_activo, monto, saldo, tipo_movimiento, estado)
SELECT 
    DATE_FORMAT(p.fecha, '%Y%m%d'),
    p.idempresa,
    9999, 
    COALESCE(p.idresponsable, 9999),
    (SELECT MIN(idcuenta) FROM dyjdb.cuenta),
    9999, 
    p.monto,
    p.saldo,
    'Egreso/Pago',
    CASE WHEN p.estado = 1 THEN 'Completado' ELSE 'Anulado' END
FROM dyjdb.pagos p;