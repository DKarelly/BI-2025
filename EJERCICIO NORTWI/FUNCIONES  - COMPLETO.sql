--------------------FUNCION PARA TRANSFORMAR SEXO------------------------------
--drop FUNCTION  fn_TransformarSexo;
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
--SELECT fn_TransformarSexo(null, 'obdnor.employees'); 


CREATE OR REPLACE FUNCTION fn_calcular_edad(f_nacimiento DATE, fecha_actual DATE)
RETURNS INTEGER AS $$
DECLARE
    edad_resultado INTEGER;
BEGIN
    -- Si alguna de las fechas es NULL, se retorna la mediana de las edades
    IF f_nacimiento IS NULL OR fecha_actual IS NULL THEN
        SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (
                   ORDER BY DATE_PART('year', AGE(fecha_actual, em.birth_date))::INT)
        INTO edad_resultado
        FROM obdnor.employees em
        WHERE em.birth_date IS NOT NULL;

        RETURN edad_resultado;
    END IF;

    -- Calcular la edad normalmente
    RETURN DATE_PART('year', AGE(fecha_actual, f_nacimiento))::INT;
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
        SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DATE_PART('year', AGE(CURRENT_DATE, em.birth_date)))
        INTO edad
        FROM obdnor.employees em;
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


CREATE OR REPLACE FUNCTION fn_rango_edad(edad_input INTEGER)
RETURNS TEXT AS $$
DECLARE
    edad INTEGER;
BEGIN
    -- Si es NULL, calcular la mediana
    IF edad_input IS NULL THEN
        SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (
                   ORDER BY DATE_PART('year', AGE(CURRENT_DATE, em.birth_date))::INT)
        INTO edad
        FROM obdnor.employees em
        WHERE em.birth_date IS NOT NULL;
    ELSE
        edad := edad_input;
    END IF;

    -- Clasificar por rango según etapas de vida
    IF edad BETWEEN 0 AND 11 THEN
        RETURN '0-11';
    ELSIF edad BETWEEN 12 AND 17 THEN
        RETURN '12-17';
    ELSIF edad BETWEEN 18 AND 29 THEN
        RETURN '18-29';
    ELSIF edad BETWEEN 30 AND 59 THEN
        RETURN '30-59';
    ELSIF edad >= 60 THEN
        RETURN '60+';
    ELSE
        RETURN 'Edad inválida';
    END IF;
END;
$$ LANGUAGE plpgsql;

