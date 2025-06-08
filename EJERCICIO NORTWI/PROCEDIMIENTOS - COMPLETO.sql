----------------------------------------------------------------------------
----------------------------------------------------------------------------
--------------------------ETL DE UNA DIMENCION------------------------------
--1° EJEMPLO BASH: INSERT SELECT
--drop PROCEDURE proc_dim_producto();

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
--CALL proc_dim_producto();
--select * from dim_producto;


--2° para CUSTUMERS
--drop PROCEDURE proc_dim_cliente();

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
			cli.city,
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


--CALL proc_dim_cliente();
--select * from dim_cliente;


--2° para employees --- EMPLEADO
CREATE OR REPLACE PROCEDURE proc_dim_empelado()
LANGUAGE plpgsql
AS $$
BEGIN
    -- Intentar insertar registros nuevos desde products a DIM_EMPLEADO
    BEGIN

		--INICIAL EL INSERT---------------------------------------------------------
		--Saber aquellos que no se migran: -> Se inserta todo o nada
        INSERT INTO DIM_EMPLEADO (CodigoEmpleado,NombreEmpleado,Sexo)
        SELECT 
            emp.employee_id,
			CONCAT(emp.last_name , ', ', emp.first_name) AS NombreEmpleado,
			public.fn_transformarsexo(emp.sexo, 'obdnor.employees')
        FROM obdnor.employees emp
		--ES INCREMENTAL tiene que ir left 
        LEFT JOIN DIM_EMPLEADO dim ON emp.employee_id = dim.CodigoEmpleado

        WHERE dim.KeyEmpleado IS NULL;
		--FIN DEL INSERT---------------------------------------------------------
		
    EXCEPTION
        WHEN OTHERS THEN
            -- Mostrar mensaje del error
            RAISE NOTICE 'Error al ejecutar proc_dim_cliente: %', SQLERRM;

            -- Registrar el error en la tabla error_log
            INSERT INTO error_log (proceso_nombre,origen_tabla, destino_tabla, pk_origen,error_mensaje,error_codigo)
            VALUES (
                'proc_dim_empleado',
                'obdnor.employees',
                'dim_empleado',
                NULL,
                SQLERRM,
                SQLSTATE
            );
    END;
END;
$$;


--4° para shippers --- TRANSPORTE
CREATE OR REPLACE PROCEDURE proc_dim_transporte()
LANGUAGE plpgsql
AS $$
BEGIN
    BEGIN
		--INICIAL EL INSERT---------------------------------------------------------
		--Saber aquellos que no se migran: -> Se inserta todo o nada
        INSERT INTO DIM_TRANSPORTE (Codigotransporte,Nombretransporte)
        SELECT 
            trans.shipper_id,
			trans.company_name
        FROM obdnor.shippers trans
		--ES INCREMENTAL tiene que ir left 
        LEFT JOIN DIM_TRANSPORTE dim ON trans.shipper_id = dim.Codigotransporte

        WHERE dim.Keytransporte IS NULL;
		--FIN DEL INSERT---------------------------------------------------------
		
    EXCEPTION
        WHEN OTHERS THEN
            -- Mostrar mensaje del error
            RAISE NOTICE 'Error al ejecutar proc_dim_cliente: %', SQLERRM;

            -- Registrar el error en la tabla error_log
            INSERT INTO error_log (proceso_nombre,origen_tabla, destino_tabla, pk_origen,error_mensaje,error_codigo)
            VALUES (
                'proc_dim_transporte',
                'obdnor.shippers',
                'dim_transporte',
                NULL,
                SQLERRM,
                SQLSTATE
            );
    END;
END;
$$;



--5° para orders --- ORDEN  order_date
CREATE OR REPLACE PROCEDURE proc_dim_tiempo()
AS
$$
BEGIN
    INSERT INTO DIM_TIEMPO (fecha, mes, trimestre, año)
    SELECT DISTINCT
        DATE(ord.order_date) AS fecha,
        EXTRACT(MONTH FROM ord.order_date) AS mes,
        CEIL(EXTRACT(MONTH FROM ord.order_date) / 3.0) AS trimestre,
        EXTRACT(YEAR FROM ord.order_date) AS año
    FROM obdnor.orders ord
    LEFT JOIN DIM_TIEMPO dim ON DATE(ord.order_date) = dim.fecha 
    WHERE dim.keyTiempo IS NULL;
END;
$$
LANGUAGE plpgsql;


--6° para etapa vida -- order_details --- ORDEN 
CREATE OR REPLACE PROCEDURE proc_dim_etapa()
AS
$$
BEGIN
    INSERT INTO DIM_ETAPA_VIDA (edad, RangoEdad, EtapaVida)
    SELECT 
        fn_calcular_edad(emp.birth_date, CURRENT_DATE) AS edad,
		fn_rango_edad(fn_calcular_edad(emp.birth_date, CURRENT_DATE)) AS RangoEdad,
        fn_etapa_vida(fn_calcular_edad(emp.birth_date, CURRENT_DATE)) AS EtapaVida
    FROM obdnor.employees emp
    LEFT OUTER JOIN DIM_ETAPA_VIDA dim ON fn_calcular_edad(emp.birth_date, CURRENT_DATE) = dim.edad
    WHERE dim.KeyEtapaVida IS NULL;
END;
$$
LANGUAGE 'plpgsql';


--HECHO
CREATE OR REPLACE PROCEDURE proc_hecho_ventas()
AS
$$
BEGIN
    INSERT INTO HECHO_VENTA (
        Keytiempo, KeyCliente, KeyEmpleado, KeyTransporte, KeyProducto, KeyEtapaVida, 
        NumPedido, PrecioUnitario, CantVendida, MontoVenta)
    SELECT 
        TIE.KeyTiempo,
        CLI.KeyCliente,
        EM.KeyEmpleado,
        TRA.KeyTransporte,
        PRO.KeyProducto,
        ET.KeyEtapaVida,
        det.order_id,
        det.unit_price,
        det.quantity,
        det.unit_price * det.quantity * (1 - det.discount) AS MontoVenta
    FROM obdnor.order_details det
    INNER JOIN obdnor.orders ord ON ord.order_id = det.order_id
    INNER JOIN obdnor.employees emp ON ord.employee_id = emp.employee_id

    -- Dimensiones
    INNER JOIN DIM_PRODUCTO PRO ON PRO.CodigoProducto = det.product_id
    INNER JOIN DIM_TRANSPORTE TRA ON TRA.Codigotransporte = ord.ship_via
    INNER JOIN DIM_EMPLEADO EM ON EM.CodigoEmpleado = emp.employee_id
    INNER JOIN DIM_CLIENTE CLI ON CLI.CodigoCliente = ord.customer_id
    INNER JOIN DIM_TIEMPO TIE ON TIE.fecha = DATE(ord.order_date)
    INNER JOIN DIM_ETAPA_VIDA ET ON ET.edad = fn_calcular_edad(emp.birth_date, CURRENT_DATE)

    -- Verifica que no se haya insertado aún
    LEFT JOIN HECHO_VENTA VE 
        ON VE.NumPedido = det.order_id 
       AND VE.KeyProducto = PRO.KeyProducto 
       AND VE.KeyCliente = CLI.KeyCliente
       AND VE.KeyEmpleado = EM.KeyEmpleado
       AND VE.KeyTransporte = TRA.KeyTransporte
       AND VE.Keytiempo = TIE.Keytiempo

    WHERE VE.NumPedido IS NULL;
END;
$$
LANGUAGE plpgsql;


--procedimiento para llamar todo
create or replace procedure proc_etl_venta()
as 
$$
begin
call proc_dim_producto();
call proc_dim_cliente();
call proc_dim_empelado();
call proc_dim_transporte();
call proc_dim_tiempo();
call proc_dim_etapa();
call proc_hecho_ventas();
end;
$$
language 'plpgsql';

-- i)	Debe llamar al procedimiento creado en el paso anterior que ejecute todo el proceso ETL. Ej. Call ……
call proc_etl_venta();

--select * from DIM_ETAPA_VIDA;
--select * from HECHO_VENTA;