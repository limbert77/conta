DROP DATABASE IF EXISTS DW_Contabilidad;
CREATE DATABASE DW_Contabilidad;
USE DW_Contabilidad;

-- DIMENSION TIEMPO

CREATE TABLE dim_tiempo(
    id_tiempo INT PRIMARY KEY,
    fecha DATE NOT NULL,
    dia INT,
    mes INT,
    nombre_mes VARCHAR(20),
    trimestre INT,
    anio INT,
    dia_semana VARCHAR(20)
);


-- DIMENSION EMPRESA
CREATE TABLE dim_empresa(
    id_empresa INT PRIMARY KEY,
    nombre_empresa VARCHAR(200),
    nit VARCHAR(50),
    direccion VARCHAR(250),
    telefono VARCHAR(50),
    correo VARCHAR(150)
);

-- DIMENSION CLIENTE
CREATE TABLE dim_cliente(
    id_cliente INT PRIMARY KEY,
    nit_ci VARCHAR(30),
    nombre VARCHAR(200),
    direccion VARCHAR(250),
    telefono VARCHAR(50),
    correo VARCHAR(150),
    ciudad VARCHAR(100)
);

-- DIMENSION PROVEEDOR
CREATE TABLE dim_proveedor(
    id_proveedor INT PRIMARY KEY,
    nit VARCHAR(30),
    nombre VARCHAR(200),
    direccion VARCHAR(250),
    telefono VARCHAR(50),
    correo VARCHAR(150)
);

-- DIMENSION PRODUCTO
CREATE TABLE dim_producto(
    id_producto INT PRIMARY KEY,
    codigo VARCHAR(50),
    nombre VARCHAR(200),
    categoria VARCHAR(100),
    unidad VARCHAR(50),
    precio DECIMAL(18,2)
);

-- DIMENSION DOCUMENTO
CREATE TABLE dim_documento(
    id_documento INT PRIMARY KEY,
    tipo_documento VARCHAR(100),
    serie VARCHAR(50),
    numero VARCHAR(50)
);

-- DIMENSION BANCO
CREATE TABLE dim_banco(
    id_banco INT PRIMARY KEY,
    nombre VARCHAR(150),
    numero_cuenta VARCHAR(80),
    tipo_cuenta VARCHAR(80)
);

-- DIMENSION USUARIO
CREATE TABLE dim_usuario(
    id_usuario INT PRIMARY KEY,
    usuario VARCHAR(100),
    nombre VARCHAR(200),
    cargo VARCHAR(100)
);

-- DIMENSION CUENTA CONTABLE
CREATE TABLE dim_cuenta_contable(
    id_cuenta INT PRIMARY KEY,
    codigo VARCHAR(50),
    nombre VARCHAR(200),
    nivel INT,
    tipo VARCHAR(100)
);

-- DIMENSION ACTIVO
CREATE TABLE dim_activo(
    id_activo INT PRIMARY KEY,
    codigo VARCHAR(50),
    descripcion VARCHAR(250),
    categoria VARCHAR(100),
    AREA VARCHAR(100)
);

-- TABLA DE HECHOS COMPRAS
CREATE TABLE fact_compras(
    id_fact_compra BIGINT AUTO_INCREMENT PRIMARY KEY,

    id_tiempo INT NOT NULL,
    id_empresa INT NOT NULL,
    id_proveedor INT NOT NULL,
    id_producto INT NOT NULL,
    id_documento INT NOT NULL,

    cantidad DECIMAL(18,2),
    precio DECIMAL(18,2),
    subtotal DECIMAL(18,2),
    iva DECIMAL(18,2),
    total DECIMAL(18,2),

    CONSTRAINT fk_fc_tiempo
        FOREIGN KEY(id_tiempo)
        REFERENCES dim_tiempo(id_tiempo),

    CONSTRAINT fk_fc_empresa
        FOREIGN KEY(id_empresa)
        REFERENCES dim_empresa(id_empresa),

    CONSTRAINT fk_fc_proveedor
        FOREIGN KEY(id_proveedor)
        REFERENCES dim_proveedor(id_proveedor),

    CONSTRAINT fk_fc_producto
        FOREIGN KEY(id_producto)
        REFERENCES dim_producto(id_producto),

    CONSTRAINT fk_fc_documento
        FOREIGN KEY(id_documento)
        REFERENCES dim_documento(id_documento)
);


-- TABLA DE HECHOS VENTAS
CREATE TABLE fact_ventas(
    id_fact_venta BIGINT AUTO_INCREMENT PRIMARY KEY,

    id_tiempo INT NOT NULL,
    id_empresa INT NOT NULL,
    id_cliente INT NOT NULL,
    id_producto INT NOT NULL,
    id_documento INT NOT NULL,

    cantidad DECIMAL(18,2),
    precio DECIMAL(18,2),
    subtotal DECIMAL(18,2),
    descuento DECIMAL(18,2),
    iva DECIMAL(18,2),
    total DECIMAL(18,2),

    CONSTRAINT fk_fv_tiempo
        FOREIGN KEY(id_tiempo)
        REFERENCES dim_tiempo(id_tiempo),

    CONSTRAINT fk_fv_empresa
        FOREIGN KEY(id_empresa)
        REFERENCES dim_empresa(id_empresa),

    CONSTRAINT fk_fv_cliente
        FOREIGN KEY(id_cliente)
        REFERENCES dim_cliente(id_cliente),

    CONSTRAINT fk_fv_producto
        FOREIGN KEY(id_producto)
        REFERENCES dim_producto(id_producto),

    CONSTRAINT fk_fv_documento
        FOREIGN KEY(id_documento)
        REFERENCES dim_documento(id_documento)
);

-- TABLA DE HECHOS FINANZAS
CREATE TABLE fact_finanzas(
    id_fact_finanza BIGINT AUTO_INCREMENT PRIMARY KEY,

    id_tiempo INT NOT NULL,
    id_empresa INT NOT NULL,
    id_banco INT NOT NULL,
    id_usuario INT NOT NULL,
    id_cuenta INT NOT NULL,
    id_activo INT,

    monto DECIMAL(18,2),
    saldo DECIMAL(18,2),
    tipo_movimiento VARCHAR(100),
    estado VARCHAR(100),

    CONSTRAINT fk_ff_tiempo
        FOREIGN KEY(id_tiempo)
        REFERENCES dim_tiempo(id_tiempo),

    CONSTRAINT fk_ff_empresa
        FOREIGN KEY(id_empresa)
        REFERENCES dim_empresa(id_empresa),

    CONSTRAINT fk_ff_banco
        FOREIGN KEY(id_banco)
        REFERENCES dim_banco(id_banco),

    CONSTRAINT fk_ff_usuario
        FOREIGN KEY(id_usuario)
        REFERENCES dim_usuario(id_usuario),

    CONSTRAINT fk_ff_cuenta
        FOREIGN KEY(id_cuenta)
        REFERENCES dim_cuenta_contable(id_cuenta),

    CONSTRAINT fk_ff_activo
        FOREIGN KEY(id_activo)
        REFERENCES dim_activo(id_activo)
);

-- 1. VISTA: ANÁLISIS DE VENTAS
-- Cubre: Total vendido, ventas mensuales, por cliente, por empresa y tipo de documento.
CREATE OR REPLACE VIEW DW_Contabilidad.vw_analisis_ventas AS
SELECT 
    dt.anio,
    dt.mes,
    dt.nombre_mes,
    de.nombre_empresa AS empresa,
    dc.nombre AS cliente,
    dd.tipo_documento,
    COUNT(fv.id_fact_venta) AS cantidad_ventas,
    SUM(fv.subtotal) AS total_subtotal,
    SUM(fv.descuento) AS total_descuentos,
    SUM(fv.iva) AS total_iva,
    SUM(fv.total) AS total_vendido
FROM DW_Contabilidad.fact_ventas fv
INNER JOIN DW_Contabilidad.dim_tiempo dt ON fv.id_tiempo = dt.id_tiempo
INNER JOIN DW_Contabilidad.dim_empresa de ON fv.id_empresa = de.id_empresa
INNER JOIN DW_Contabilidad.dim_cliente dc ON fv.id_cliente = dc.id_cliente
INNER JOIN DW_Contabilidad.dim_documento dd ON fv.id_documento = dd.id_documento
GROUP BY 
    dt.anio, dt.mes, dt.nombre_mes, de.nombre_empresa, dc.nombre, dd.tipo_documento;


-- 2. VISTA: ANÁLISIS DE COMPRAS
-- Cubre: Total de compras, por proveedor, por empresa, mensual y tipo de documento.
CREATE OR REPLACE VIEW DW_Contabilidad.vw_analisis_compras AS
SELECT 
    dt.anio,
    dt.mes,
    dt.nombre_mes,
    de.nombre_empresa AS empresa,
    dp.nombre AS proveedor,
    dd.tipo_documento,
    COUNT(fc.id_fact_compra) AS cantidad_compras,
    SUM(fc.subtotal) AS total_subtotal,
    SUM(fc.iva) AS total_iva,
    SUM(fc.total) AS total_comprado
FROM DW_Contabilidad.fact_compras fc
INNER JOIN DW_Contabilidad.dim_tiempo dt ON fc.id_tiempo = dt.id_tiempo
INNER JOIN DW_Contabilidad.dim_empresa de ON fc.id_empresa = de.id_empresa
INNER JOIN DW_Contabilidad.dim_proveedor dp ON fc.id_proveedor = dp.id_proveedor
INNER JOIN DW_Contabilidad.dim_documento dd ON fc.id_documento = dd.id_documento
GROUP BY 
    dt.anio, dt.mes, dt.nombre_mes, de.nombre_empresa, dp.nombre, dd.tipo_documento;


-- 3. VISTA: ANÁLISIS FINANCIERO Y BANCARIZACIÓN
-- Cubre: Movimientos bancarios, bancos utilizados, ingresos/egresos por cuentas.
CREATE OR REPLACE VIEW DW_Contabilidad.vw_analisis_financiero AS
SELECT 
    dt.anio,
    dt.mes,
    dt.nombre_mes,
    de.nombre_empresa AS empresa,
    db.nombre AS banco,
    dcc.nombre AS cuenta_contable,
    ff.tipo_movimiento,
    ff.estado,
    COUNT(ff.id_fact_finanza) AS cantidad_transacciones,
    SUM(ff.monto) AS total_monto
FROM DW_Contabilidad.fact_finanzas ff
INNER JOIN DW_Contabilidad.dim_tiempo dt ON ff.id_tiempo = dt.id_tiempo
INNER JOIN DW_Contabilidad.dim_empresa de ON ff.id_empresa = de.id_empresa
INNER JOIN DW_Contabilidad.dim_banco db ON ff.id_banco = db.id_banco
INNER JOIN DW_Contabilidad.dim_cuenta_contable dcc ON ff.id_cuenta = dcc.id_cuenta
GROUP BY 
    dt.anio, dt.mes, dt.nombre_mes, de.nombre_empresa, db.nombre, dcc.nombre, ff.tipo_movimiento, ff.estado;


-- 4. VISTA: INDICADORES GERENCIALES (BALANCE Y UTILIDAD)
-- Cubre: Empresa con mayor ingreso/gasto/utilidad, balance anual.
CREATE OR REPLACE VIEW DW_Contabilidad.vw_indicadores_gerenciales AS
SELECT 
    COALESCE(v.anio, c.anio) AS anio,
    COALESCE(v.mes, c.mes) AS mes,
    COALESCE(v.nombre_mes, c.nombre_mes) AS nombre_mes,
    COALESCE(v.empresa, c.empresa) AS empresa,
    COALESCE(v.total_ingresos, 0) AS total_ingresos,
    COALESCE(c.total_egresos, 0) AS total_egresos,
    (COALESCE(v.total_ingresos, 0) - COALESCE(c.total_egresos, 0)) AS utilidad_bruta
FROM (
    SELECT 
        dt.anio, dt.mes, dt.nombre_mes, de.nombre_empresa AS empresa, 
        SUM(fv.total) AS total_ingresos
    FROM DW_Contabilidad.fact_ventas fv
    INNER JOIN DW_Contabilidad.dim_tiempo dt ON fv.id_tiempo = dt.id_tiempo
    INNER JOIN DW_Contabilidad.dim_empresa de ON fv.id_empresa = de.id_empresa
    GROUP BY dt.anio, dt.mes, dt.nombre_mes, de.nombre_empresa
) v
LEFT JOIN (
    SELECT 
        dt.anio, dt.mes, dt.nombre_mes, de.nombre_empresa AS empresa, 
        SUM(fc.total) AS total_egresos
    FROM DW_Contabilidad.fact_compras fc
    INNER JOIN DW_Contabilidad.dim_tiempo dt ON fc.id_tiempo = dt.id_tiempo
    INNER JOIN DW_Contabilidad.dim_empresa de ON fc.id_empresa = de.id_empresa
    GROUP BY dt.anio, dt.mes, dt.nombre_mes, de.nombre_empresa
) c ON v.anio = c.anio AND v.mes = c.mes AND v.empresa = c.empresa;