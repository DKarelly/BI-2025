------------------PARA EL PROCESO ETL------------------------
CREATE TABLE DIM_PRODUCTO
(
KeyProducto serial primary key,
CodigoProducto integer not null,
NombreProducto varchar(100) not null,
CategoriaProducto varchar (100) not null	
);

CREATE TABLE DIM_TRANSPORTE
(
KeyTransporte serial primary key,
CodigoTransporte integer not null,
NombreTransporte varchar(100) not null	
);

CREATE TABLE DIM_TIEMPO
(
KeyTiempo serial primary key,	
Fecha date not null,
Mes smallint not null,
Trimestre smallint not null,
Año smallint not null	
);

CREATE TABLE DIM_EMPLEADO
(
KeyEmpleado serial primary key,
CodigoEmpleado integer not null,
NombreEmpleado varchar (100) not null,
Sexo char(1) not null check (sexo in ('M', 'F'))	
);


CREATE TABLE DIM_CLIENTE
(
KeyCliente serial primary key,
CodigoCliente char(5) not null,
NombreCliente varchar(100) not null,
Ciudad varchar(50) not null,
Pais varchar(20) not null	
);

CREATE TABLE DIM_ETAPA_VIDA
(
KeyEtapaVida serial primary key,
Edad smallint,
RangoEdad varchar(50),
EtapaVida varchar(50)	
);	

CREATE TABLE HECHO_VENTA
(
Keytiempo integer not null References DIM_TIEMPO (Keytiempo),
KeyCliente integer not null References DIM_CLIENTE (KeyCliente),
KeyEmpleado integer  not null References DIM_EMPLEADO(KeyEmpleado),
KeyTransporte integer not null References DIM_TRANSPORTE(KeyTransporte),
KeyProducto integer not null References DIM_PRODUCTO(KeyProducto),
KeyEtapaVida integer not null References DIM_ETAPA_VIDA(KeyEtapaVida),	
NumPedido integer not null,
PrecioUnitario numeric(9,2),
CantVendida integer not null,	
MontoVenta numeric(9,2) not null,
Primary Key (Keytiempo,KeyCliente,KeyEmpleado,KeyTransporte,KeyProducto,KeyEtapaVida,NumPedido)	
);


-----------------------------------------------------------------
-----------------------------------------------------------------

--TABLA PARA EL ERROR DEL ETL
CREATE TABLE error_log (
    error_id SERIAL PRIMARY KEY,               -- Identificador único del error
    proceso_nombre VARCHAR(255),               -- Nombre del proceso que se está ejecutando ETL (extraído de logs o contexto)
    fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP, -- Fecha y hora del error
    origen_tabla VARCHAR(255),                 -- Nombre de la tabla de origen (de donde provienen los datos)
    destino_tabla VARCHAR(255),                -- Nombre de la tabla de destino
    pk_origen TEXT,                            -- Clave primaria del registro en la tabla de origen (puede ser una o varias o nula si es en batch)
    --Solo funciona cuando se hace un for o un cursor  (bash -> insert / select)
	
	error_mensaje TEXT,                        -- Descripción detallada del error
	error_codigo char(5),
	estado char(1) default 'P' --P:Pendiente, A: Atendido
);


----------------------------------------------------------------------------
----------------------------------------------------------------------------
-------------ESTABLECER LA CONEXION DEL DM HACIA EL ORIGEN------------------

--En la BD de Destino 

--Paso 1: Crear la extensión postgres_fdw (Foreign Data Wrapper)

CREATE EXTENSION IF NOT EXISTS postgres_fdw;

--Paso 2: Crear un servidor remoto

DROP SERVER IF EXISTS conexionOrigen CASCADE;

CREATE SERVER conexionOrigen FOREIGN DATA WRAPPER postgres_fdw
OPTIONS (host '127.0.0.1', dbname 'BI_ORIGEN', port '5432');

--Paso 3: Crear un mapeo de usuario
DROP USER MAPPING IF EXISTS FOR postgres SERVER conexionOrigen;

CREATE USER  MAPPING FOR postgres SERVER conexionOrigen
OPTIONS (user 'postgres', password 'Us@t2025');
	
--Paso 4: Crear un ESQUEMA  -> ESTE PUEDE CAMBIAR

DROP SCHEMA IF EXISTS obdnor CASCADE;

CREATE SCHEMA obdnor;
	
--Paso 5: Importar el esquema externo(public) hacia el esquema creado (obdnor)    
--Se conecta a todas las tablas desde el esquema publico.  
IMPORT FOREIGN SCHEMA public 
FROM SERVER conexionOrigen 
INTO obdnor;

--Paso 7:  Probamos
--TABLAS FORANEAS, mantienen la conexion en linea. 
Select * from obdnor.products;
Select * from obdnor.customers;
Select * from obdnor.employees;


----------------------------------------------------------------------------
----------------------------------------------------------------------------
--------------------------ETL DE UNA DIMENCION------------------------------
--1° EJEMPLO BASH: INSERT SELECT
drop PROCEDURE proc_dim_producto()

CREATE OR REPLACE PROCEDURE proc_dim_producto()
LANGUAGE plpgsql
AS $$
BEGIN
    -- Intentar insertar registros nuevos desde products a DIM_PRODUCTO
    BEGIN

		--INICIAL EL INSERT---------------------------------------------------------
		--Saber aquellos que no se migran: -> Se inserta todo o nada
        INSERT INTO DIM_PRODUCTO (CodigoProducto,NombreProducto,CategoriaProducto)
        SELECT 
            p.product_id, 
            p.product_name, 
            c.category_name
        FROM obdnor.categories c

		--SI ES TOTAL; BORRAR ESTAS 2 LINEA, se deberia hacer un procedimiento para eliminar todas las dimensiones. 
        INNER JOIN obdnor.products p ON c.category_id = p.category_id
        LEFT JOIN DIM_PRODUCTO dim ON p.product_id = dim.CodigoProducto
		
        WHERE dim.KeyProducto IS NULL;
		--FIN DEL INSERT---------------------------------------------------------
		
    EXCEPTION
        WHEN OTHERS THEN
            -- Mostrar mensaje del error
            RAISE NOTICE 'Error al ejecutar proc_dim_producto: %', SQLERRM;

            -- Registrar el error en la tabla error_log
            INSERT INTO error_log (proceso_nombre,origen_tabla, destino_tabla, pk_origen,error_mensaje,error_codigo)
            VALUES (
                'proc_dim_producto',
                'obdnor.products',
                'dim_producto',
                NULL,
                SQLERRM,
                SQLSTATE
            );
    END;
END;
$$;

--Para ejecutar el procedimiento 
CALL proc_dim_producto();
select * from dim_producto;


--2° para CUSTUMERS
drop PROCEDURE proc_dim_cliente()

CREATE OR REPLACE PROCEDURE proc_dim_cliente()
LANGUAGE plpgsql
AS $$
BEGIN
    -- Intentar insertar registros nuevos desde products a DIM_CLIENTE
    BEGIN

		--INICIAL EL INSERT---------------------------------------------------------
		--Saber aquellos que no se migran: -> Se inserta todo o nada
        INSERT INTO DIM_CLIENTE (CodigoCliente,NombreCliente,Ciudad, Pais)
        SELECT 
            cli.customer_id,
			cli.company_name,
			cli. city,
			cli.country
        FROM obdnor.customers cli
		--ES INCREMENTAL tiene que ir left 
        LEFT JOIN DIM_CLIENTE dim ON cli.customer_id = dim.CodigoCliente

        WHERE dim.KeyCliente IS NULL;
		--FIN DEL INSERT---------------------------------------------------------
		
    EXCEPTION
        WHEN OTHERS THEN
            -- Mostrar mensaje del error
            RAISE NOTICE 'Error al ejecutar proc_dim_cliente: %', SQLERRM;

            -- Registrar el error en la tabla error_log
            INSERT INTO error_log (proceso_nombre,origen_tabla, destino_tabla, pk_origen,error_mensaje,error_codigo)
            VALUES (
                'proc_dim_cliente',
                'obdnor.customers',
                'dim_cliente',
                NULL,
                SQLERRM,
                SQLSTATE
            );
    END;
END;
$$;


CALL proc_dim_cliente();
select * from dim_cliente;


--------------------FUNCION PARA TRANSFORMAR SEXO------------------------------
drop FUNCTION  fn_TransformarSexo

CREATE OR REPLACE FUNCTION fn_TransformarSexo(p_sexo TEXT, tipo TEXT)
RETURNS CHAR(1) AS
$$
DECLARE
    resultado CHAR(1);
    consulta TEXT;
    esquema TEXT;
    tabla TEXT;
BEGIN
    -- Validar si el valor es 'male' o 'female'
    IF lower(p_sexo) = 'male' THEN
        RETURN 'M';
    ELSIF lower(p_sexo) = 'female' THEN
        RETURN 'F';
    ELSE
        -- Separar esquema y tabla si tiene un punto (.)
        IF strpos(tipo, '.') > 0 THEN
            esquema := split_part(tipo, '.', 1);
            tabla := split_part(tipo, '.', 2);
        ELSE
            esquema := NULL;
            tabla := tipo;
        END IF;

        -- Armar la consulta dinámica
        consulta := 'SELECT LEFT(UPPER(moda), 1) ' ||
                    'FROM (SELECT mode() WITHIN GROUP (ORDER BY sexo) AS moda ' ||
                    'FROM ';

        -- Agregar esquema si existe
        IF esquema IS NOT NULL THEN
            consulta := consulta || quote_ident(esquema) || '.' || quote_ident(tabla);
        ELSE
            consulta := consulta || quote_ident(tabla);
        END IF;

        consulta := consulta || ' WHERE lower(sexo) IN (''male'', ''female'')) t';

        -- Ejecutar la consulta y guardar el resultado
        EXECUTE consulta INTO resultado;

        -- Si no hay resultado, devolver valor por defecto
        IF resultado IS NULL THEN
            RETURN 'S'; -- Sin información
        END IF;

        RETURN resultado;
    END IF;
END;
$$ LANGUAGE plpgsql;


SELECT fn_TransformarSexo(null, 'obdnor.employees'); 





