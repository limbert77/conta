from pyspark.sql import SparkSession
from pyspark.sql.functions import col, coalesce, lit, sum, count, round

# ==============================================================================
# 0. CONFIGURACIÓN E INICIALIZACIÓN DE SPARK
# ==============================================================================
packages = ",".join([
    "io.delta:delta-spark_2.13:4.3.0",
    "com.mysql:mysql-connector-j:9.3.0"
])

# Se aumenta la memoria y se cargan las librerías Delta
spark = SparkSession.builder \
    .appName("DYJDB_Lakehouse_Contabilidad") \
    .config("spark.driver.memory", "4g") \
    .config("spark.executor.memory", "4g") \
    .config("spark.jars.packages", packages) \
    .config("spark.sql.extensions", "io.delta.sql.DeltaSparkSessionExtension") \
    .config("spark.sql.catalog.spark_catalog", "org.apache.spark.sql.delta.catalog.DeltaCatalog") \
    .getOrCreate()

# URL de conexión JDBC optimizada (Evita Connection Refused y SSL errors)
jdbc_url = "jdbc:mysql://127.0.0.1:3305/dyjdb?useSSL=false&allowPublicKeyRetrieval=true"

# Propiedades JDBC con 'fetchsize' para streaming eficiente de tablas grandes
properties = {
    "user": "root",
    "password": "root",  # <--- PON TU CONTRASEÑA DE MYSQL AQUÍ SI TIENES UNA
    "driver": "com.mysql.cj.jdbc.Driver",
    "fetchsize": "10000",
    "useCursorFetch": "true"
}

# ==============================================================================
# 🟤 CAPA BRONZE: INGESTA RAW (Extracción Directa)
# ==============================================================================
print("--> Cargando Capa Bronze (Raw)...")

empresa_raw = spark.read.jdbc(url=jdbc_url, table="empresa", properties=properties)
ventas_raw = spark.read.jdbc(url=jdbc_url, table="ventaestandar", properties=properties)
compras_raw = spark.read.jdbc(url=jdbc_url, table="compraestandar", properties=properties)

empresa_raw.write.format("delta").mode("overwrite").save("lakehouse/bronze/empresa")
ventas_raw.write.format("delta").mode("overwrite").save("lakehouse/bronze/ventas")
compras_raw.write.format("delta").mode("overwrite").save("lakehouse/bronze/compras")

print("✓ Capa Bronze generada correctamente.")

# ==============================================================================
# ⚪ CAPA SILVER: LIMPIEZA, DEDUPLICACIÓN Y MANEJO DE NULOS
# ==============================================================================
print("--> Procesando Capa Silver (Limpieza y Tipado)...")

b_empresa = spark.read.format("delta").load("lakehouse/bronze/empresa").dropDuplicates(["idempresa"])
b_ventas = spark.read.format("delta").load("lakehouse/bronze/ventas").dropDuplicates(["idventa"])
b_compras = spark.read.format("delta").load("lakehouse/bronze/compras").dropDuplicates(["idcompra"])

# Limpieza Ventas: Cast a double, manejo de nulos y renombrado de 'ano' a 'anio'
s_ventas = b_ventas.withColumn("importeTotal", coalesce(col("importeTotal").cast("double"), lit(0.0))) \
                   .withColumn("descuento", coalesce(col("descuento").cast("double"), lit(0.0))) \
                   .withColumn("debitofiscal", coalesce(col("debitofiscal").cast("double"), lit(0.0))) \
                   .withColumnRenamed("ano", "anio")

# Limpieza Compras: Cast a double, manejo de nulos y renombrado de 'ano' a 'anio'
s_compras = b_compras.withColumn("importetotal", coalesce(col("importetotal").cast("double"), lit(0.0))) \
                     .withColumn("subtotal", coalesce(col("subtotal").cast("double"), lit(0.0))) \
                     .withColumn("creditoFiscal", coalesce(col("creditoFiscal").cast("double"), lit(0.0))) \
                     .withColumnRenamed("ano", "anio")

b_empresa.write.format("delta").mode("overwrite").save("lakehouse/silver/empresa")
s_ventas.write.format("delta").mode("overwrite").save("lakehouse/silver/ventas")
s_compras.write.format("delta").mode("overwrite").save("lakehouse/silver/compras")

print("✓ Capa Silver generada correctamente.")

# ==============================================================================
# 🟡 CAPA GOLD: AGREGACIONES MULTIDIMENSIONALES PARA SUPERSET / BI
# ==============================================================================
print("--> Generando Tablas Gold (Analítica Consolidada)...")

s_ventas = spark.read.format("delta").load("lakehouse/silver/ventas")
s_compras = spark.read.format("delta").load("lakehouse/silver/compras")

# 1. Ventas por Cliente (Top Clientes)
gold_ventas_cliente = s_ventas.groupBy("nitCliente", "razonSocial") \
    .agg(
        round(sum("importeTotal"), 2).alias("total_comprado"),
        count("idventa").alias("cantidad_facturas")
    )

# 2. Compras por Proveedor (Top Proveedores)
gold_compras_proveedor = s_compras.groupBy("nitProv", "razonSocialProv") \
    .agg(
        round(sum("importetotal"), 2).alias("total_comprado_prov"),
        count("idcompra").alias("cantidad_compras")
    )

# 3. Ventas Mensuales (Evolución temporal)
gold_ventas_mensuales = s_ventas.groupBy("anio", "mes") \
    .agg(
        round(sum("importeTotal"), 2).alias("total_mensual"),
        count("idventa").alias("facturas_mes")
    )

gold_ventas_cliente.write.format("delta").mode("overwrite").save("lakehouse/gold/ventas_cliente")
gold_compras_proveedor.write.format("delta").mode("overwrite").save("lakehouse/gold/compras_proveedor")
gold_ventas_mensuales.write.format("delta").mode("overwrite").save("lakehouse/gold/ventas_mensuales")

print("✓ Proceso Lakehouse Delta finalizado correctamente. Datos listos para BI.")

# ==============================================================================
# FINALIZACIÓN DE SESIÓN
# ==============================================================================
spark.stop()