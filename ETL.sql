DROP TABLE IF EXISTS HECHO_INSCRIPCION;
DROP TABLE IF EXISTS DIM_ETAPA;
DROP TABLE IF EXISTS DIM_CURSO;
DROP TABLE IF EXISTS DIM_TIEMPO;
DROP TABLE IF EXISTS DIM_PARTICIPANTE;


CREATE TABLE DIM_PARTICIPANTE(
	keyPar SERIAL NOT NULL,
	codPar integer NOT NULL, 
    participante varchar(200) NOT NULL, 
	sexo char(1) NOT NULL CHECK(sexo in ('M', 'F')), 
    PRIMARY KEY (keyPar)

);
 
 
CREATE TABLE DIM_ETAPA (
	keyEtv SERIAL NOT NULL,
	edad integer NOT NULL,
	etapa varchar(20) NOT NULL,
	PRIMARY KEY (keyEtv)
);

CREATE TABLE DIM_CURSO (
	keyCur SERIAL NOT NULL,
	codCur integer NOT NULL,
	Curso varchar(50) NOT NULL,
	PRIMARY KEY (keyCur)
);

CREATE TABLE DIM_TIEMPO (
	keyTie SERIAL NOT NULL,
	turno Varchar(50) NOT NULL, --MAÑANA, TARDE, NOCHE, MADRUGADA
	hora smallint NOT NULL,  -- HORA EXACTA, Ejm. 8, 9 , 13, 15
	fecha date NOT NULL,
    temporada Varchar(30) NOT NULL,
	año integer NOT NULL,
	PRIMARY KEY (keyTie)
);

CREATE TABLE HECHO_INSCRIPCION (
	codIns integer NOT NULL,
	keyTie integer NOT NULL references DIM_TIEMPO(KeyTie),
	keyPar integer NOT NULL references DIM_PARTICIPANTE (KeyPar), 
	keyCur integer NOT NULL references DIM_CURSO (keyCur), 
	keyEtv integer NOT NULL references DIM_ETAPA (keyEtv),
	total numeric(9, 2) NOT NULL,
	PRIMARY KEY (codIns, keyTie, keyPar, keyCur, keyEtv) 
	
);


--Select sum(total) from Hecho_inscripcion





----------------------------------------------------------------------------
----------------------------------------------------------------------------
-------------ESTABLECER LA CONEXION DEL DM HACIA EL ORIGEN------------------

--Paso 1: Crear la extensión postgres_fdw (Foreign Data Wrapper)

CREATE EXTENSION IF NOT EXISTS postgres_fdw;

--Paso 2: Crear un servidor remoto

DROP SERVER IF EXISTS conexionOrigen CASCADE;

CREATE SERVER conexionOrigen FOREIGN DATA WRAPPER postgres_fdw
OPTIONS (host '127.0.0.1', dbname 'BI_ORIGEN_PRACTICA', port '5432'); --PUEDES MODIFICAR EL NOMBRE DE LA BD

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


--FUNCION PARA TRANSFORMAR SEXO
DROP FUNCTION IF EXISTS fn_TransformarSexo;

CREATE OR REPLACE FUNCTION fn_TransformarSexo(p_sexo TEXT, tipo TEXT)
RETURNS CHAR(1) AS
$$
DECLARE
    resultado CHAR(1);
    consulta TEXT;
    esquema TEXT;
    tabla TEXT;
BEGIN
    -- Validar si el valor es 'masculino' o 'femenino'
    IF lower(p_sexo) = 'masculino' THEN
        RETURN 'M';
    ELSIF lower(p_sexo) = 'femenino' THEN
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
                    'FROM (SELECT mode() WITHIN GROUP (ORDER BY sexoPar) AS moda ' ||
                    'FROM ';

        -- Agregar esquema si existe
        IF esquema IS NOT NULL THEN
            consulta := consulta || quote_ident(esquema) || '.' || quote_ident(tabla);
        ELSE
            consulta := consulta || quote_ident(tabla);
        END IF;

        consulta := consulta || ' WHERE lower(sexoPar) IN (''masculino'', ''femenino'')) t';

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


--SELECT fn_TransformarSexo('Masculino', 'garcia.participante'); 



CREATE OR REPLACE FUNCTION fn_calcular_edad(f_nacimiento DATE, fecha_actual TIMESTAMP)
RETURNS INTEGER AS $$
DECLARE
    edad_resultado INTEGER;
    fecha_solo DATE := fecha_actual::DATE;  -- extraer solo la parte de la fecha
BEGIN
    -- Si alguna de las fechas es NULL, se retorna la mediana de las edades
    IF f_nacimiento IS NULL OR fecha_actual IS NULL THEN
        SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (
                   ORDER BY DATE_PART('year', AGE(fecha_solo, PA.fechaNacPar))::INT)
        INTO edad_resultado
        FROM garcia.participante PA
        WHERE PA.fechaNacPar IS NOT NULL;

        RETURN edad_resultado;
    END IF;

    -- Calcular la edad normalmente con solo la fecha
    RETURN DATE_PART('year', AGE(fecha_solo, f_nacimiento))::INT;
END;
$$ LANGUAGE plpgsql;


--SELECT fn_calcular_edad('2005-03-05', CURRENT_DATE)



CREATE OR REPLACE FUNCTION fn_etapa_vida(edad_input INTEGER)
RETURNS TEXT AS $$
DECLARE
    edad INTEGER;
BEGIN
    -- Si el valor es NULL, calcular la mediana
    IF edad_input IS NULL THEN
        SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DATE_PART('year', AGE(ins.fechahora, pa.Fechanacpar)))
        INTO edad
        FROM garcia.participante pa
		INNER JOIN garcia.inscripcion ins on ins.codpar = pa.codpar;
    ELSE
        edad := edad_input;
    END IF;

    -- Clasificar según etapa de vida
    IF edad BETWEEN 0 AND 11 THEN
        RETURN 'Niño';
    ELSIF edad BETWEEN 12 AND 17 THEN
        RETURN 'Adolescente';
    ELSIF edad BETWEEN 18 AND 29 THEN
        RETURN 'Joven';
    ELSIF edad BETWEEN 30 AND 59 THEN
        RETURN 'Adulto';
    ELSIF edad >= 60 THEN
        RETURN 'Adulto Mayor';
    ELSE
        RETURN 'Edad inválida';
    END IF;
END;
$$ LANGUAGE plpgsql;


--SELECT fn_etapa_vida(42)



CREATE OR REPLACE FUNCTION fn_obtener_temporada(fecha_input TIMESTAMP)
RETURNS TEXT AS $$
DECLARE
    dia INTEGER := EXTRACT(DAY FROM fecha_input);
    mes INTEGER := EXTRACT(MONTH FROM fecha_input);
BEGIN
    IF fecha_input IS NULL THEN
        RETURN 'Fecha inválida';
    END IF;
    -- Verano: 21/12 a 19/03
    IF (mes = 12 AND dia >= 21) OR (mes = 1) OR (mes = 2) OR (mes = 3 AND dia <= 19) THEN
        RETURN 'Verano';
    -- Otoño: 20/03 a 20/06
    ELSIF (mes = 3 AND dia >= 20) OR (mes = 4) OR (mes = 5) OR (mes = 6 AND dia <= 20) THEN
        RETURN 'Otoño';
    -- Invierno: 21/06 a 22/09
    ELSIF (mes = 6 AND dia >= 21) OR (mes = 7) OR (mes = 8) OR (mes = 9 AND dia <= 22) THEN
        RETURN 'Invierno';
    -- Primavera: 23/09 a 20/12
    ELSE
        RETURN 'Primavera';
    END IF;
END;
$$ LANGUAGE plpgsql;


CREATE OR REPLACE FUNCTION fn_determinarTurno(fecha_hora_input TIMESTAMP)
RETURNS TEXT AS $$
DECLARE
    hora_input TIME := fecha_hora_input::TIME;
BEGIN
    IF fecha_hora_input IS NULL THEN
        RETURN 'Hora inválida';
    ELSIF hora_input BETWEEN TIME '00:00:00' AND TIME '06:59:59' THEN
        RETURN 'MADRUGADA';
    ELSIF hora_input BETWEEN TIME '07:00:00' AND TIME '12:59:59' THEN
        RETURN 'MAÑANA';
    ELSIF hora_input BETWEEN TIME '13:00:00' AND TIME '18:59:59' THEN
        RETURN 'TARDE';
    ELSIF hora_input BETWEEN TIME '19:00:00' AND TIME '23:59:59' THEN
        RETURN 'NOCHE';
    ELSE
        RETURN 'Hora inválida';
    END IF;
END;
$$ LANGUAGE plpgsql;



CREATE OR REPLACE FUNCTION fn_obtener_hora(fecha_entrada TIMESTAMP)
RETURNS SMALLINT AS $$
BEGIN
    RETURN DATE_PART('hour', fecha_entrada)::SMALLINT;
END;
$$ LANGUAGE plpgsql;



CREATE OR REPLACE FUNCTION fn_obtener_añito(fecha_entrada TIMESTAMP)
RETURNS INTEGER AS $$
BEGIN
    RETURN DATE_PART('year', fecha_entrada)::INTEGER;
END;
$$ LANGUAGE plpgsql;



CREATE OR REPLACE PROCEDURE proc_dim_participante()
AS $$
BEGIN
    -- Intentar insertar registros nuevos desde products a DIM_EMPLEADO
    BEGIN
		--INICIAL EL INSERT---------------------------------------------------------
		--Saber aquellos que no se migran: -> Se inserta todo o nada
        INSERT INTO DIM_PARTICIPANTE (codPar,participante,sexo)
        SELECT 
            PA.codPar,
			CONCAT(PA.apellidosPatPar, ' ', PA.apellidosMatPar, ', ', PA.nombresPar) AS participante,
			public.fn_transformarsexo(PA.sexoPar, 'garcia.participante')
        FROM garcia.PARTICIPANTE PA
		--ES INCREMENTAL tiene que ir left 
		LEFT JOIN DIM_PARTICIPANTE dim ON PA.codPar = dim.codPar
        WHERE dim.keyPar IS NULL;
		
    EXCEPTION
        WHEN OTHERS THEN
            -- Mostrar mensaje del error
            RAISE NOTICE 'Error al ejecutar proc_dim_Participante: %', SQLERRM;

            -- Registrar el error en la tabla error_log
            INSERT INTO error_log (proceso_nombre,origen_tabla, destino_tabla, pk_origen,error_mensaje,error_codigo)
            VALUES (
                'proc_dim_Participante',
                'garcia.PARTICIPANTE',
                'dim_Participante',
                NULL,
                SQLERRM,
                SQLSTATE);
    END;
END;
$$
LANGUAGE plpgsql;

--call proc_dim_participante();
--SELECT * FROM DIM_PARTICIPANTE;

CREATE OR REPLACE PROCEDURE proc_dim_etapa()
AS
$$
BEGIN
    INSERT INTO DIM_ETAPA (edad, Etapa)
    SELECT DISTINCT
        sub.edad,
        fn_etapa_vida(sub.edad) AS Etapa
    FROM (
        SELECT DISTINCT
            fn_calcular_edad(pa.Fechanacpar, ins.fechahora) AS edad
        FROM garcia.participante pa
        INNER JOIN garcia.inscripcion ins ON ins.codpar = pa.codpar
    ) sub
    LEFT JOIN DIM_ETAPA dim ON sub.edad = dim.edad
    WHERE dim.keyEtv IS NULL;

EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Error al ejecutar proc_dim_etapa: %', SQLERRM;
        INSERT INTO error_log (proceso_nombre,origen_tabla, destino_tabla, pk_origen,error_mensaje,error_codigo)
        VALUES (
            'proc_dim_etapa',
            'garcia.PARTICIPANTE',
            'dim_etapa',
            NULL,
            SQLERRM,
            SQLSTATE);
END;
$$
LANGUAGE plpgsql;

--call proc_dim_etapa();
--SELECT * FROM DIM_ETAPA;


CREATE OR REPLACE PROCEDURE proc_dim_curso()
LANGUAGE plpgsql
AS $$
BEGIN
    BEGIN
		--INICIAL EL INSERT---------------------------------------------------------
		--Saber aquellos que no se migran: -> Se inserta todo o nada
        INSERT INTO DIM_CURSO (codCur,Curso)
        SELECT 
            cu.codcur,
			cu.nombreCur
        FROM garcia.curso cu
		--ES INCREMENTAL tiene que ir left 
        LEFT JOIN DIM_CURSO dim ON cu.codcur = dim.codcur

        WHERE dim.keyCur IS NULL;
		--FIN DEL INSERT---------------------------------------------------------
		
    EXCEPTION
        WHEN OTHERS THEN
            -- Mostrar mensaje del error
            RAISE NOTICE 'Error al ejecutar proc_dim_curso: %', SQLERRM;

            -- Registrar el error en la tabla error_log
            INSERT INTO error_log (proceso_nombre,origen_tabla, destino_tabla, pk_origen,error_mensaje,error_codigo)
            VALUES (
                'proc_dim_curso',
                'garcia.curso',
                'dim_curso',
                NULL,
                SQLERRM,
                SQLSTATE
            );
    END;
END;
$$;

--call proc_dim_curso();
--select * from DIM_CURSO;


CREATE OR REPLACE PROCEDURE proc_dim_tiempo()
AS
$$
BEGIN
    INSERT INTO DIM_TIEMPO (turno, hora, fecha, temporada, año)
    SELECT DISTINCT
        fn_determinarTurno(i.fechaHora) AS turno,
        fn_obtener_hora(i.fechaHora) AS hora,
        DATE(i.fechaHora) AS fecha,
        fn_obtener_temporada(i.fechaHora) AS temporada,
        fn_obtener_añito(i.fechaHora) AS año
    FROM garcia.inscripcion i
    LEFT JOIN dim_tiempo dim ON DATE(i.fechaHora) = dim.fecha
                             AND fn_obtener_hora(i.fechaHora) = dim.hora
    WHERE dim.keyTie IS NULL;

EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Error al ejecutar proc_dim_tiempo: %', SQLERRM;
        BEGIN
            INSERT INTO error_log (proceso_nombre,origen_tabla, destino_tabla, pk_origen,error_mensaje,error_codigo)
            VALUES (
                'proc_dim_tiempo',
                'inscripcion',
                'dim_tiempo',
                NULL,
                SQLERRM,
                SQLSTATE
            );
        EXCEPTION
            WHEN OTHERS THEN
                RAISE NOTICE 'No se pudo registrar el error en error_log: %', SQLERRM;
        END;
END;
$$ LANGUAGE plpgsql;


--call proc_dim_tiempo();
--select * from DIM_TIEMPO;


CREATE OR REPLACE PROCEDURE proc_HECHO_INSCRIPCION()
AS
$$
BEGIN
    INSERT INTO HECHO_INSCRIPCION (
        codIns, keyTie, keyPar, keyCur, keyEtv, total)
    SELECT 
        ins.codIns,
        TIE.keyTie,
        PA.keyPar,
        CUR.keyCur,
        ET.keyEtv,
        ins.precio
    FROM garcia.inscripcion ins

    -- Dimensiones
    INNER JOIN DIM_TIEMPO TIE 
        ON DATE(ins.fechahora) = TIE.fecha 
       AND fn_obtener_hora(ins.fechahora) = TIE.hora

    INNER JOIN DIM_PARTICIPANTE PA  ON ins.codPar = PA.codPar
    INNER JOIN DIM_CURSO CUR   ON ins.codCur = CUR.codCur
    INNER JOIN garcia.participante GPA  ON GPA.codPar = ins.codPar
    INNER JOIN DIM_ETAPA ET  ON ET.edad = fn_calcular_edad(GPA.fechaNacPar, ins.fechaHora)

    -- Verifica que no se haya insertado aún
    LEFT JOIN HECHO_INSCRIPCION HINS 
        ON HINS.codIns  = ins.codIns 
       AND HINS.keyTie  = TIE.keyTie
       AND HINS.keyPar  = PA.keyPar 
       AND HINS.keyCur  = CUR.keyCur
       AND HINS.keyEtv  = ET.keyEtv 

    WHERE HINS.codIns IS NULL;
END;
$$
LANGUAGE plpgsql;





create or replace procedure proc_etl()
as 
$$
begin
call proc_dim_participante();
call proc_dim_etapa();
call proc_dim_curso();
call proc_dim_tiempo();
call proc_HECHO_INSCRIPCION();
end;
$$
language 'plpgsql';


call proc_etl();


SELECT * FROM HECHO_INSCRIPCION;

SELECT SUM(total) FROM HECHO_INSCRIPCION;

