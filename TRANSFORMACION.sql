create table cliente(
	idcliente serial primary key,
	nombre varchar(50),
	sexo varchar(9),
	fecha_nacimiento date
);

alter table cliente add column fecha date;


insert into cliente (nombre,sexo) 
	values ('Jasson','Masculino'), ('Karelly','Femenino'), ('Pablo','Masculino');

update cliente set fecha_nacimiento = '05-03-2005' where nombre = 'Karelly';
update cliente set fecha_nacimiento = '05-03-2000' where nombre = 'Jasson';
update cliente set fecha_nacimiento = '05-03-2000' where nombre = 'Pablo';

insert into cliente (nombre,sexo,fecha_nacimiento) 
	values ('Juan','Masculino','20-02-2004');

---PARA A PRUEBA DE LA FUNCION DEL SEXO
create table medico (
    idmedico serial primary key,
    nombre varchar(50),
    sexo varchar(9)
);

insert into medico (nombre,sexo) 
	values ('Ana','Femenino'), ('Luis','Masculino'), ('Sara','Femenino');


---Primera forma para saber la moda
SELECT sexo, COUNT(*) AS cant
FROM cliente
GROUP BY sexo
ORDER BY cant DESC
LIMIT 1;


---Segunda forma para saber la moda
select mode() within group (order by sexo) as moda 
from cliente;


--Funcion que transforme sexo y retorne M o F si hay sexo 
--como Masculino (M) y Femenino (F) de la tabla cliente. 
--Si se da el caso de que el sexo sea nulo debe recibir 
--dos parametros(sexo: en texto, tipo) y retorna la moda (tabla)
CREATE OR REPLACE FUNCTION  fn_TransformarSexo(p_sexo text, tipo text)
RETURNS char(1) AS
$$
DECLARE
    resultado char(1);
    consulta text;
BEGIN
    -- Validar si el valor está definido como masculino o femenino
    IF lower(p_sexo) = 'masculino' THEN
        RETURN 'M';
    ELSIF lower(p_sexo) = 'femenino' THEN
        RETURN 'F';
    ELSE
        -- Si el valor no está definido, obtener la moda de la tabla dada
        consulta := format(
            'SELECT LEFT(upper(moda), 1)
             FROM (
                 SELECT mode() within group (order by sexo) AS moda
                 FROM %I
                 WHERE lower(sexo) IN (''masculino'', ''femenino'')
             ) t;', tipo);

        EXECUTE consulta INTO resultado;
        RETURN resultado;
    END IF;
END;
$$
LANGUAGE plpgsql;

SELECT fn_TransformarSexo('%Masculino', 'cliente');
SELECT fn_TransformarSexo(null, 'cliente');
SELECT fn_TransformarSexo(null, 'medico'); 


--Funcion que transforme la temporada
--Recibe como parametro una fecha y retorna si es primavera, verano, otoño, invierno
--primavera: 23*09 - 20/12
--verano: 21/12 - 19/03
--otoño: 20/03 - 20/06
--invierno: 21/06 - 22/09
CREATE OR REPLACE FUNCTION fn_obtener_temporada(fecha_input DATE)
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


SELECT fn_obtener_temporada(NULL);          -- 'Fecha inválida'
SELECT fn_obtener_temporada('24-09-2024');  --Primavera
SELECT fn_obtener_temporada('21-01-2024');  --Verano
SELECT fn_obtener_temporada('24-04-2024');  --Otoño
SELECT fn_obtener_temporada('24-07-2024');  --Invierno


--Funcion que calcule la edad
--Parametros fecha_nacimiento date, fecha_actual date
--Retorna la edad exacta entera 
CREATE OR REPLACE FUNCTION fn_calcular_edad(f_nacimiento DATE, fecha_actual DATE)
RETURNS INTEGER AS $$
DECLARE
    edad_resultado INTEGER;
BEGIN
    -- Si alguna de las fechas es NULL, se retorna la mediana de las edades
    IF f_nacimiento IS NULL OR fecha_actual IS NULL THEN
        SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (
                   ORDER BY DATE_PART('year', AGE(fecha_actual, c.fecha_nacimiento))::INT)
        INTO edad_resultado
        FROM cliente c
        WHERE c.fecha_nacimiento IS NOT NULL;

        RETURN edad_resultado;
    END IF;

    -- Calcular la edad normalmente
    RETURN DATE_PART('year', AGE(fecha_actual, f_nacimiento))::INT;
END;
$$ LANGUAGE plpgsql;



SELECT fn_calcular_edad('2005-03-05', CURRENT_DATE) AS EDAD;
SELECT fn_calcular_edad(NULL, CURRENT_DATE) AS EDAD;


--Funcion que transforme la etapa de vida
--parametro, la edad
--retorna la etapa de vida
--Si el valor es nulo, que saque la mediana
--Niño: 0 - 11
--Adolescente: 12 - 17
--joven: 18 - 29
--adulto: 30 - 59
--adulto mayor: 60 a MAS

----------FORMA 1-----------------------
CREATE OR REPLACE FUNCTION fn_etapa_vida(edad_input INTEGER)
RETURNS TEXT AS $$
DECLARE
    edad INTEGER;
BEGIN
    -- Si el valor es NULL, calcular la mediana
    IF edad_input IS NULL THEN
        SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DATE_PART('year', AGE(CURRENT_DATE, fecha_nacimiento)))
        INTO edad
        FROM cliente;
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


----------------------------------
-----------FORMA 2--------------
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


SELECT fn_etapa_vida(20) AS Etapa_vida;
SELECT fn_etapa_vida(null) AS Etapa_vida;



--Determinar el turno,
--Parametro horas
--MADUGADA: 00:00:00 - 06:59:59
--MAÑANA: 07:00:00 - 12:59:59
--TARDE: 13:00:00 - 18:59:59
--NOCHE: 19:00:00 - 23:59:59
--RETORNE EN QUE TURNO ESTA
CREATE OR REPLACE FUNCTION fn_determinarTurno(hora_input TIME)
RETURNS TEXT AS $$
BEGIN
    IF hora_input IS NULL THEN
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


SELECT fn_determinarTurno('02:30:00') AS TURNO;  -- Devuelve 'MADRUGADA'
SELECT fn_determinarTurno('08:15:00') AS TURNO;  -- Devuelve 'MAÑANA'
SELECT fn_determinarTurno('15:00:00') AS TURNO;  -- Devuelve 'TARDE'
SELECT fn_determinarTurno('21:45:00') AS TURNO;  -- Devuelve 'NOCHE'
SELECT fn_determinarTurno(NULL) AS TURNO;        -- Devuelve 'Hora inválida'

