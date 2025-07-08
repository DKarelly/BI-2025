----------------------------------------------------------------------------
----------------------------------------------------------------------------
-------------ESTABLECER LA CONEXION DEL DM HACIA EL ORIGEN------------------

--Paso 1: Crear la extensión postgres_fdw (Foreign Data Wrapper)
CREATE EXTENSION IF NOT EXISTS postgres_fdw;

--Paso 2: Crear un servidor remoto

DROP SERVER IF EXISTS conexionOrigen CASCADE;
CREATE SERVER conexionOrigen FOREIGN DATA WRAPPER postgres_fdw
OPTIONS (host 'localhost', dbname 'BD_CITA_BI', port '5432'); --PUEDES MODIFICAR EL NOMBRE DE LA BD

--Paso 3: Crear un mapeo de usuario
DROP USER MAPPING IF EXISTS FOR postgres SERVER conexionOrigen;

CREATE USER  MAPPING FOR postgres SERVER conexionOrigen
OPTIONS (user 'postgres', password '1'); --PG
	
--Paso 4: Crear un ESQUEMA  -> ESTE PUEDE CAMBIAR

DROP SCHEMA IF EXISTS garcia CASCADE;

CREATE SCHEMA garcia;
	
--Paso 5: Importar el esquema externo(public) hacia el esquema creado   
--Se conecta a todas las tablas desde el esquema publico.  
IMPORT FOREIGN SCHEMA public 
FROM SERVER conexionOrigen 
INTO garcia;

select * from garcia.cita;



----------------------------------------------------------------------------
----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_TransformarSexo(p_sexo BOOLEAN)
RETURNS CHAR(1) AS
$$
DECLARE
    valor_moda BOOLEAN;
BEGIN
    -- Si el valor no es nulo, transformar directamente
    IF p_sexo IS NOT NULL THEN
        IF p_sexo THEN
            RETURN 'M';
        ELSE
            RETURN 'F';
        END IF;
    END IF;

    -- Si es nulo, obtener la moda de es_hombre_pac en la tabla cita
    SELECT mode() WITHIN GROUP (ORDER BY es_hombre_pac)
    INTO valor_moda
    FROM garcia.cita
    WHERE es_hombre_pac IS NOT NULL;

    -- Si no hay moda, retornar 'S'
    IF valor_moda IS NULL THEN
        RETURN 'S'; -- Sin información
    ELSIF valor_moda THEN
        RETURN 'M';
    ELSE
        RETURN 'F';
    END IF;
END;
$$ LANGUAGE plpgsql;

--SELECT fn_TransformarSexo(null);

-----------------------------------------------------------------------------------
-----------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION fn_calcular_edad(f_nacimiento DATE, fecha_actual DATE)
RETURNS INTEGER AS $$
DECLARE
    edad_resultado INTEGER;
BEGIN
    -- Si alguna de las fechas es NULL, se retorna la mediana de las edades
    IF f_nacimiento IS NULL OR fecha_actual IS NULL THEN
        SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (
                   ORDER BY DATE_PART('year', AGE(fecha_actual, c.fecha_nac_pac))::INT)
        INTO edad_resultado
        FROM garcia.cita c
        WHERE c.fecha_nac_pac IS NOT NULL;

        RETURN edad_resultado;
    END IF;

    -- Calcular la edad normalmente
    RETURN DATE_PART('year', AGE(fecha_actual, f_nacimiento))::INT;
END;
$$ LANGUAGE plpgsql;

--SELECT fn_calcular_edad('2005-03-05', CURRENT_DATE) AS EDAD;
--SELECT fn_calcular_edad(NULL, CURRENT_DATE) AS EDAD;

-----------------------------------------------------------------------------------
-----------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION fn_etapa_vida(edad_input INTEGER)
RETURNS TEXT AS $$
DECLARE
    edad INTEGER;
BEGIN
    -- Si el valor es NULL, usar la función fn_calcular_edad con fecha de nacimiento NULL
    IF edad_input IS NULL THEN
        edad := fn_calcular_edad(NULL, CURRENT_DATE);
    ELSE
        edad := edad_input;
    END IF;
    -- Clasificar según etapa de vida
    IF edad BETWEEN 0 AND 11 THEN
        RETURN 'NIÑO';
    ELSIF edad BETWEEN 12 AND 17 THEN
        RETURN 'ADOLESCENTE';
    ELSIF edad BETWEEN 18 AND 29 THEN
        RETURN 'JOVEN';
    ELSIF edad BETWEEN 30 AND 59 THEN
        RETURN 'ADULTO';
    ELSIF edad >= 60 THEN
        RETURN 'ADULTO MAYOR';
    ELSE
        RETURN 'Edad inválida';
    END IF;
END;
$$ LANGUAGE plpgsql;

--SELECT fn_etapa_vida(20) AS Etapa_vida;



CREATE OR REPLACE FUNCTION fn_obtener_trimestre(fecha DATE)
RETURNS INT AS $$
BEGIN
    RETURN EXTRACT(QUARTER FROM fecha)::INT;
END;
$$ LANGUAGE plpgsql;


CREATE OR REPLACE FUNCTION fn_obtener_mes(fecha DATE)
RETURNS INT AS $$
BEGIN
    RETURN EXTRACT(MONTH FROM fecha)::INT;
END;
$$ LANGUAGE plpgsql;


CREATE OR REPLACE FUNCTION fn_obtener_año(fecha DATE)
RETURNS INT AS $$
BEGIN
    RETURN EXTRACT(YEAR FROM fecha)::INT;
END;
$$ LANGUAGE plpgsql;



-----------------------------------------------------------------------------
-----------------------------------------------------------------------------
-----------------------------------------------------------------------------
-----------------------------------------------------------------------------
-----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE proc_dim_paciente()
AS $$
BEGIN
    BEGIN
        INSERT INTO DIM_PACIENTE (paciente, sexo)
        SELECT DISTINCT ON (paciente_normalizado)
            paciente_normalizado,
            public.fn_transformarsexo(VA.es_hombre_pac::BOOLEAN) --DATO BOOLEANDO
        FROM (
            SELECT
                VA.*,
                INITCAP(TRIM(LOWER(CONCAT(VA.apellidos_pac, ' ', VA.nombres_pac)))) AS paciente_normalizado
            FROM garcia.cita VA
        ) VA
        LEFT JOIN DIM_PACIENTE dim 
            ON INITCAP(TRIM(LOWER(CONCAT(VA.apellidos_pac, ' ', VA.nombres_pac)))) = INITCAP(TRIM(LOWER(dim.paciente)))
        
		WHERE dim.paciente IS NULL;
    END;
END;
$$ LANGUAGE plpgsql;

--call proc_dim_paciente();
--select * from DIM_PACIENTE;

-------------------------------------------------------------------------------------------------------------------------
-------------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE proc_dim_especialidad()
AS
$$
BEGIN
    INSERT INTO DIM_ESPECIALIDAD (especialidad)
    SELECT DISTINCT
        VA.especialidad
    FROM garcia.cita VA
    LEFT JOIN DIM_ESPECIALIDAD dim ON VA.especialidad = dim.especialidad
    WHERE dim.keyEspecialidad IS NULL;
END;
$$ LANGUAGE plpgsql;

--call proc_dim_especialidad();
--select * from DIM_ESPECIALIDAD;

-------------------------------------------------------------------------------------------------------------------------
-------------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE proc_dim_etapa_vida()
AS
$$
BEGIN
    INSERT INTO DIM_ETAPA_VIDA (edad, etapa)
    SELECT DISTINCT
        public.fn_calcular_edad(VA.fecha_nac_pac, current_date),
		public.fn_etapa_vida(public.fn_calcular_edad(VA.fecha_nac_pac, current_date))
    FROM garcia.cita VA
    LEFT JOIN DIM_ETAPA_VIDA dim ON fn_calcular_edad(VA.fecha_nac_pac, current_date) = dim.edad
    WHERE dim.keyEtapa IS NULL;
END;
$$ LANGUAGE plpgsql;

--call proc_dim_etapa_vida();
--select * from DIM_ETAPA_VIDA;

-------------------------------------------------------------------------------------------------------------------------
-------------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE proc_dim_tiempo()
AS
$$
BEGIN
    INSERT INTO DIM_TIEMPO (Fecha, Mes, trimestre, Año)
    SELECT DISTINCT
        VA.fecha_cita,
        fn_obtener_mes(VA.fecha_cita) AS Mes,
		public.fn_obtener_trimestre(VA.fecha_cita) AS trimestre,
        fn_obtener_año(VA.fecha_cita) AS Año
    FROM garcia.cita VA
    LEFT JOIN dim_tiempo dim ON DATE(VA.fecha_cita) = dim.fecha
    WHERE dim.KeyTiempo IS NULL;
END;
$$ LANGUAGE plpgsql;

--call proc_dim_tiempo();
--select * from DIM_TIEMPO;

------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------

CREATE OR REPLACE PROCEDURE proc_HECHO_CITA()
AS
$$
BEGIN
    INSERT INTO HECHO_CITA (idCita, keyPaciente, keyEtapa, keyTiempo, keyEspecialidad, monto, cantidad)
    SELECT 
        VA.id_cita,
        PAC.keyPaciente,
        ETA.keyEtapa,
		TIE.KeyTiempo,
        ES.keyEspecialidad,
		VA.total,
		Va.cant
    FROM garcia.cita VA

    -- Dimensiones
    INNER JOIN DIM_TIEMPO TIE 		ON DATE(VA.fecha_cita) = TIE.fecha 
    INNER JOIN DIM_PACIENTE PAC  	ON INITCAP(TRIM(LOWER(CONCAT(VA.apellidos_pac, ' ', VA.nombres_pac)))) = PAC.paciente
	INNER JOIN DIM_ETAPA_VIDA ETA  	ON fn_calcular_edad(VA.fecha_nac_pac, current_date) = ETA.edad
    INNER JOIN DIM_ESPECIALIDAD ES 	ON VA.especialidad = ES.especialidad

    -- Verifica que no se haya insertado aún
    LEFT JOIN HECHO_CITA HINS 
        ON VA.id_cita = HINS.idCita
    WHERE HINS.idCita IS NULL;
END;
$$
LANGUAGE plpgsql;

--call proc_HECHO_CITA();
--select * from HECHO_CITA;

create or replace procedure proc_etl()
as 
$$
begin
call proc_dim_paciente();
call proc_dim_especialidad();
call proc_dim_etapa_vida();
call proc_dim_tiempo();
call proc_HECHO_CITA();
end;
$$
language 'plpgsql';


call proc_etl();


