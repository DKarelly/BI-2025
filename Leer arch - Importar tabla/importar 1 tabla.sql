--TABLA REMOTA PARA CARGAR LOS DATOS DEL ORIGEN
CREATE EXTENSION IF NOT EXISTS postgres_fdw;
CREATE SERVER otro_server FOREIGN DATA WRAPPER postgres_fdw
OPTIONS (
    host '127.0.0.1',
    dbname 'BD_BI'

);

CREATE USER MAPPING FOR CURRENT_USER SERVER otro_server
OPTIONS (user 'postgres', password 'Us@t2025');

drop FOREIGN  table Remota_Persona
CREATE FOREIGN TABLE Remota_Persona (
	idPersona int,
	nombre varchar(100) not null,
	apellido varchar(100) not null,
	sexo varchar(50) not null,
	f_nacimiento date not null
)
SERVER otro_server
OPTIONS (schema_name 'public', table_name 'persona');

--COMPROBAR QUE EXISTE LA BD REMOTA
SELECT *
FROM Remota_Persona


--CREAR UNA TABLA APARTE PARA LA DIMENSION
-----Se tiene que hacer las transformaciones
CREATE TABLE DIM_PERSONA(
	keyPersona int PRIMARY KEY,
	nombrecompleto varchar(200),
	sexo char(1),
	edad int
);


