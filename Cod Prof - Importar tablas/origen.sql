--Crear Base de Datos BDOrigen

CREATE TABLE cliente
(
idCliente smallint primary key,
apellidos varchar(50) not null, 
nombres varchar(50) not null,
sexo varchar(9) not null,
fechaNac date not null	
);


INSERT INTO cliente (idCliente,apellidos,nombres,sexo,fechaNac  )
VALUES (1, 'ZELADA VALDIVIESO', 'HECTOR', 'MASCULINO', '25/10/1981');

INSERT INTO cliente (idCliente,apellidos,nombres,sexo,fechaNac  )
VALUES (2, 'MERA MONTENEGRO', 'HUILDER', 'MASCULINO', '09/08/1986');


INSERT INTO cliente (idCliente,apellidos,nombres,sexo,fechaNac  )
VALUES (3, 'CAMPOS CASTRO', 'MARIA', 'FEMENINO', '08/01/1995');


