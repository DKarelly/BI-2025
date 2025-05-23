-------------------------------------------------------------------------
----------------------------OPCION 1-------------------------------------

CREATE TABLE PERSONA(
	idPersona int PRIMARY KEY,
	nombre varchar(100) not null,
	apellido varchar(100) not null,
	sexo varchar(50) not null,
	f_nacimiento date not null
);

--COPY para importar el CSV
COPY PERSONA(idPersona, nombre, apellido, sexo, f_nacimiento)
FROM 'C:/Karelly/ListaPersonas.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ';', ENCODING 'LATIN1');

select * from persona


-------------------------------------------------------------------------
----------------------------OPCION 2-------------------------------------
--El almacenamiento permanece en el grupo de origen

CREATE EXTENSION IF NOT EXISTS file_fdw;

CREATE SERVER IF NOT EXISTS csv_server
FOREIGN DATA WRAPPER file_fdw;

--CREA UN TABLA FORANEA
CREATE FOREIGN TABLE PERSONAS_Foranea(
	idPersona int,
	nombre varchar(100) not null,
	apellido varchar(100) not null,
	sexo varchar(50) not null,
	f_nacimiento date not null
) SERVER csv_server
	OPTIONS (
	    filename 'C:/Karelly/ListaPersonas.csv',
	    format 'csv',
	    delimiter ';',
	    header 'true',
	    encoding 'LATIN1'
	);

select * into persona
from PERSONAS_Foranea;



