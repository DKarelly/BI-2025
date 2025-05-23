/*
Notas importantes 
1.- PL/PGSQL no puede leer un archivo en formato xlsx, pero si el formato csv, 
2.- El archivo debe estar en una ubicacion de la PC donde el PostgreSQL tenga acceso
3.- El archivo csv se recomienda que este en formato UTF-8, sino esta asi, especificar el encoding al momento de usar COPY
4.- Si dentro de los datos hay fechas, ve con que formato trabaja tu postgresql (SHOW datestyle;), si no coincide con el formato que tiene el csv para las fechas, puedes usar esto: SET datestyle = 'DMY';
*/


Drop table if exists Persona;
CREATE TABLE Persona (
    id integer,
    apellidos varchar(50),
	nombres varchar(50),
	sexo varchar(9),
	fechaNacimiento date
);

--========= FORMA 1: CON COPY SIN WITH==========================
--Antes de la versión 9.0, las opciones del comando COPY se especificaban sin paréntesis, como parámetros sueltos.

SHOW datestyle;
SET datestyle = 'DMY';

SHOW server_encoding;
--SET client_encoding TO 'UTF8';

--Probamos el copy: Para el ejemplo el archivo proporcionado esta en Latin1
COPY Persona(id, apellidos, nombres, sexo,fechaNacimiento)
FROM '/Users/Shared/ListaPersonas.csv'
DELIMITER ';'
CSV HEADER
ENCODING 'LATIN1' -- 'UTF-8' o'LATIN1' o 'WIN1252' o 'ISO_8859_15' o 'UTF16' o 'UTF32', etc., según tu archivo. Si no especificas el ENCODING en tu instrucción COPY, PostgreSQL asumirá que el archivo está en el encoding por defecto del servidor, puedes el encoding de tu servidor postgresql: SHOW server_encoding; 
;

Select * From Persona;
----------------------------------------------------------------------

--========= FORMA 2: CON COPY WITH==========================
-- Desde la version 9.0, La forma con WITH es la recomendada en documentación moderna porque es más clara y consistente.

COPY Persona(id, apellidos, nombres, sexo, fechaNacimiento)
FROM '/Users/Shared/ListaPersonas.csv'
WITH (
  FORMAT csv,
  DELIMITER ';',
  HEADER true,
  ENCODING 'LATIN1' -- o 'UTF-8'
);

Select * From Persona;

-----------------------------------------------------------------------


--Ahora creamos una funcion que haga esto

CREATE OR REPLACE FUNCTION importar_personas_csv(ruta_archivo text)
RETURNS TABLE(id int, apellidos text, nombres text, sexo text, fechaNacimiento date)
LANGUAGE plpgsql
AS $$
BEGIN

  -- Borrar tabla temporal si existe
  DROP TABLE IF EXISTS tmp_persona;

  -- Crear tabla temporal
  CREATE TEMP TABLE tmp_persona (
    id INT,
    apellidos TEXT,
    nombres TEXT,
    sexo TEXT,
    fechaNacimiento DATE
  ) ;

  -- Ejecutar COPY
  EXECUTE format(
    'COPY tmp_persona FROM %L WITH (
       FORMAT csv,
       DELIMITER '';'',
       HEADER true,
       ENCODING ''LATIN1''
     )',
    ruta_archivo
  );

  -- Retornar los datos
  RETURN QUERY
  --SELECT t.id, t.apellidos, t.nombres, t.sexo, t.fechaNacimiento FROM tmp_persona t;
	  SELECT * FROM tmp_persona;
END;
$$;
----
Select * from importar_personas_csv('/Users/Shared/ListaPersonas.csv');



