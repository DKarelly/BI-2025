----------DATA MART--------
--//ejecutar paso por paso
CREATE TABLE Dim_Cliente
(
keycliente smallserial primaRY KEY, 
cliente varchar(100) not null, 
sexo char(1) not null
);



--En la BD de Destino 
--Paso 1: Crear la extensión postgres_fdw (Foreign Data Wrapper)

CREATE EXTENSION IF NOT EXISTS postgres_fdw;

--Paso 2: Crear un servidor remoto

DROP SERVER IF EXISTS conexionOrigen CASCADE;

--A que base de datos de origen me quiero conectar
CREATE SERVER conexionOrigen FOREIGN DATA WRAPPER postgres_fdw
OPTIONS (host '127.0.0.1', dbname 'origen', port '5432');

--Paso 3: Crear un mapeo de usuario
DROP USER MAPPING IF EXISTS FOR postgres SERVER conexionOrigen;

CREATE USER  MAPPING FOR postgres SERVER conexionOrigen
OPTIONS (user 'postgres', password 'Us@t2025');
	
--Paso 4: Crear un esquema

DROP SCHEMA IF EXISTS BDOrigen CASCADE;

CREATE SCHEMA BDOrigen;  ---NOMBRE DEL ESQUEMA
	--Aqui se guardan las tablas foraneas
	
--Paso 5: Importar el esquema externo(public) hacia el esquema creado (BDOrigen)
--//Trae todas las tablas como foraneas
IMPORT FOREIGN SCHEMA public 
FROM SERVER conexionOrigen 
INTO BDOrigen;

--Paso 7:  Probamos
--//se le antepone el esquema creado
Select * from BDOrigen.cliente;


--Para hacer el ETL se conecta al ESQUEMA
		--Y este se conectara con el DATA MART ABORT

--Para hacer EXTRACCION -> SELECT   -> recorrer select con for(pocos datos) y cursor
select * 
FROM nombreDelEsquema.NombreTABLA 
