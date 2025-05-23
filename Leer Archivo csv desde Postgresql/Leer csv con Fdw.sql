/*
Notas importantes 
1.- PL/PGSQL no puede leer un archivo en formato xlsx, pero si el formato csv, 
2.- El archivo debe estar en una ubicacion de la PC donde el PostgreSQL tenga acceso
3.- El archivo csv se recomienda que este en formato UTF-8
4.- Si dentro de los datos hay fechas, ve con que formato trabaja tu postgresql (SHOW datestyle;), si no coincide con el formato que tiene el csv para las fechas, puedes usar esto: SET datestyle = 'DMY';
*/



--================FORMA 2: CON FDW

-- 1. Habilitar la extensión file_fdw (solo se hace una vez por base)
CREATE EXTENSION IF NOT EXISTS file_fdw;

-- 2. Crear el servidor file_fdw (se hace una vez por base)
DROP SERVER IF EXISTS csv_file_server CASCADE;

CREATE SERVER csv_file_server FOREIGN DATA WRAPPER file_fdw;

--3: Crear un archivo externo (foreign table)

DROP FOREIGN TABLE IF EXISTS datos_externos;

CREATE FOREIGN TABLE datos_externos (
    id integer,
    apellidos varchar(50),
	nombres varchar(50),
	sexo varchar(9),
	fechaNacimiento date
) SERVER csv_file_server
OPTIONS (
    filename '/Users/Shared/ListaPersonas.csv',
    format 'csv',
    header 'true',
    delimiter ';',
	encoding 'LATIN1'
);

--4: Consultar los datos

SELECT * FROM datos_externos;


