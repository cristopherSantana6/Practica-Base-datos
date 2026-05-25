/* ================================================
   Autor:  Cristopher Santana
   Fecha:  25/05/2026

-- =====================================================*/
-- EJERCICIO 01 - CREATE DATABASE
-- =====================================================



USE master;
GO



IF DB_ID(N'bd_universidad') IS NOT NULL
BEGIN
    ALTER DATABASE bd_universidad
    SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    
    DROP DATABASE bd_universidad;
END
GO



CREATE DATABASE bd_universidad;
GO

USE bd_universidad;
GO

-- Verificar creación
SELECT name
FROM sys.databases;
GO

-- Ver collation de la instancia
SELECT SERVERPROPERTY('Collation') AS CollationServidor;
GO



-- =====================================================
-- EJERCICIO 02 - TABLAS INDEPENDIENTES
-- =====================================================


CREATE TABLE CARRERA (
    id_carrera INT IDENTITY(1,1) PRIMARY KEY,
    nombre NVARCHAR(100) NOT NULL,
    duracion_anios TINYINT NOT NULL,
    modalidad NVARCHAR(20) NOT NULL,

    CONSTRAINT ck_modalidad_carrera
        CHECK (
            modalidad IN (
                N'Presencial',
                N'Virtual',
                N'Semipresencial'
            )
        )
);
GO



CREATE TABLE MATERIA (
    id_materia INT IDENTITY(1,1),
    codigo NVARCHAR(10) NOT NULL UNIQUE,
    nombre NVARCHAR(100) NOT NULL,
    creditos TINYINT NOT NULL,
    semestre TINYINT NOT NULL,

    CONSTRAINT ck_creditos_positivos
        CHECK (creditos > 0),

    CONSTRAINT ck_semestre
        CHECK (semestre BETWEEN 1 AND 10),

    CONSTRAINT pk_materia
        PRIMARY KEY (id_materia)
);
GO


-- =====================================================
-- EJERCICIO 03 - TABLA ESTUDIANTE + FK
-- =====================================================

CREATE TABLE ESTUDIANTE (
    id_estudiante INT IDENTITY(1,1) PRIMARY KEY,
    carnet NVARCHAR(10) NOT NULL UNIQUE,
    nombre_completo NVARCHAR(150) NOT NULL,
    fecha_nacimiento DATE NULL,
    email NVARCHAR(100) NOT NULL UNIQUE,
    id_carrera INT NOT NULL,

    CONSTRAINT fk_estudiante_carrera
        FOREIGN KEY (id_carrera)
        REFERENCES CARRERA(id_carrera)
        ON DELETE NO ACTION
        ON UPDATE CASCADE
);
GO



-- Verificar FK
SELECT *
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS;
GO

-- Insertar datos válidos
INSERT INTO CARRERA(nombre, duracion_anios, modalidad)
VALUES
(N'Ingeniería en Sistemas', 5, N'Presencial');
GO

-- Intentar insertar FK inexistente
INSERT INTO ESTUDIANTE(
    carnet,
    nombre_completo,
    fecha_nacimiento,
    email,
    id_carrera
)
VALUES(
    N'20260001',
    N'Juan Pérez',
    '2005-03-10',
    N'juan@uam.edu.ni',
    999
);
GO

/*
ERROR esperado:
The INSERT statement conflicted with the FOREIGN KEY constraint...
*/


-- =====================================================
-- EJERCICIO 04 - TABLA INSCRIPCION
-- =====================================================

CREATE TABLE INSCRIPCION (
    id_inscripcion INT IDENTITY(1,1) PRIMARY KEY,

    id_estudiante INT NOT NULL,
    id_materia INT NOT NULL,

    anio SMALLINT NOT NULL,
    periodo NVARCHAR(3) NOT NULL,

    /*
    nota_final permite NULL porque un estudiante puede
    inscribirse sin tener aún una calificación final.
    Si fuera NOT NULL no podríamos registrar la inscripción
    hasta tener la nota.
    */

    nota_final DECIMAL(4,2) NULL,

    CONSTRAINT fk_inscripcion_estudiante
        FOREIGN KEY (id_estudiante)
        REFERENCES ESTUDIANTE(id_estudiante),

    CONSTRAINT fk_inscripcion_materia
        FOREIGN KEY (id_materia)
        REFERENCES MATERIA(id_materia),

    CONSTRAINT ck_periodo_valido
        CHECK (periodo IN (N'I', N'II', N'III')),

    CONSTRAINT ck_anio_valido
        CHECK (anio BETWEEN 2000 AND 2099),

    CONSTRAINT uq_inscripcion
        UNIQUE(id_estudiante, id_materia, anio, periodo)
);
GO


-- =====================================================
-- EJERCICIO 05 - ALTER TABLE ADD
-- =====================================================

ALTER TABLE ESTUDIANTE
ADD telefono NVARCHAR(20) NULL;
GO

ALTER TABLE ESTUDIANTE
ADD
    estado NVARCHAR(10)
        NOT NULL
        DEFAULT N'Activo',

    CONSTRAINT ck_estado_valido
        CHECK (
            estado IN (
                N'Activo',
                N'Inactivo'
            )
        );
GO

/*
TEXT y NTEXT están deprecados desde SQL Server 2005.
Siempre usar NVARCHAR(MAX).
*/

ALTER TABLE MATERIA
ADD descripcion NVARCHAR(MAX) NULL;
GO


-- =====================================================
-- EJERCICIO 06 - ALTER COLUMN Y sp_rename
-- =====================================================

ALTER TABLE ESTUDIANTE
ALTER COLUMN telefono NVARCHAR(25) NULL;
GO

/*
SQL Server NO usa RENAME COLUMN.
Se utiliza el procedimiento almacenado del sistema:
sp_rename
*/

EXEC sp_rename
    N'CARRERA.duracion_anios',
    N'duracion',
    N'COLUMN';
GO

/*
Advertencia de sp_rename:
SQL Server avisa que objetos dependientes
(vistas, procedimientos, funciones)
pueden romperse porque siguen usando
el nombre anterior de la columna.
*/

ALTER TABLE INSCRIPCION
ALTER COLUMN nota_final DECIMAL(5,2) NULL;
GO


-- =====================================================
-- EJERCICIO 07 - CONSTRAINTS E ÍNDICES
-- =====================================================

ALTER TABLE CARRERA
ADD CONSTRAINT ck_duracion_carrera
    CHECK (duracion BETWEEN 3 AND 6);
GO

/*
PRIMARY KEY:
La PK crea automáticamente un índice CLUSTERED.

CLUSTERED:
Ordena físicamente los datos de la tabla.

NONCLUSTERED:
Crea una estructura separada con punteros
a las filas de datos.
*/

CREATE NONCLUSTERED INDEX IX_estudiante_email
ON ESTUDIANTE(email);
GO

-- Ver CHECK constraints
SELECT name, definition
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID(N'MATERIA');
GO

-- Eliminar constraint viejo
ALTER TABLE MATERIA
DROP CONSTRAINT ck_semestre;
GO

-- Recrear con nombre explícito
ALTER TABLE MATERIA
ADD CONSTRAINT ck_semestre_valido
    CHECK (semestre BETWEEN 1 AND 10);
GO


-- =====================================================
-- EJERCICIO 08 - DROP COLUMN
-- =====================================================

-- Verificar DEFAULT constraints ligados
SELECT d.name AS default_name
FROM sys.default_constraints d
JOIN sys.columns c
    ON d.parent_column_id = c.column_id
    AND d.parent_object_id = c.object_id
WHERE c.object_id = OBJECT_ID(N'MATERIA')
    AND c.name = N'descripcion';
GO

/*
SQL Server exige eliminar primero
constraints dependientes antes de eliminar
la columna porque los objetos dependen
internamente de ella.
*/

ALTER TABLE MATERIA
DROP COLUMN descripcion;
GO

-- Verificar resultado
SELECT COLUMN_NAME
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'MATERIA';
GO


-- =====================================================
-- EJERCICIO 09 - DROP TABLE Y DEPENDENCIAS
-- =====================================================

/*
Intentar esto producirá Error 3726:

DROP TABLE CARRERA;

Error:
Could not drop object because it is referenced
by a FOREIGN KEY constraint.
*/

/*
SQL Server NO tiene DROP TABLE CASCADE.
En producción se eliminan primero:
1. FK dependientes
2. Tablas hijas
*/

DROP TABLE IF EXISTS INSCRIPCION;
DROP TABLE IF EXISTS ESTUDIANTE;
DROP TABLE IF EXISTS MATERIA;
DROP TABLE IF EXISTS CARRERA;
GO

/*
Orden obligatorio:
Las tablas hijas dependen de las tablas padres
mediante claves foráneas.
El motor SQL Server impide romper integridad referencial.
*/


-- =====================================================
-- EJERCICIO 10 - DROP vs TRUNCATE vs DELETE
-- =====================================================

-- Recrear tablas mínimas

CREATE TABLE CARRERA (
    id_carrera INT IDENTITY(1,1) PRIMARY KEY,
    nombre NVARCHAR(100)
);
GO

CREATE TABLE MATERIA (
    id_materia INT IDENTITY(1,1) PRIMARY KEY,
    nombre NVARCHAR(100)
);
GO

-- Insertar datos
INSERT INTO CARRERA(nombre)
VALUES
(N'Sistemas'),
(N'Derecho'),
(N'Medicina');
GO

SELECT *
FROM CARRERA;
GO

/*
DELETE:
Elimina fila por fila.
NO reinicia IDENTITY.
*/

DELETE FROM CARRERA;
GO

INSERT INTO CARRERA(nombre)
VALUES (N'Arquitectura');
GO

SELECT *
FROM CARRERA;
GO

/*
El ID continuará desde el último valor.
Ejemplo:
4
*/

-- Limpiar
TRUNCATE TABLE CARRERA;
GO

INSERT INTO CARRERA(nombre)
VALUES (N'Contabilidad');
GO

SELECT *
FROM CARRERA;
GO

/*
TRUNCATE:
Sí reinicia IDENTITY al valor semilla.
El ID volverá a 1.
*/

-- =====================================================
-- TRANSACCIÓN CON TRUNCATE
-- =====================================================

INSERT INTO CARRERA(nombre)
VALUES
(N'Ingeniería'),
(N'Psicología');
GO

BEGIN TRANSACTION;

    TRUNCATE TABLE CARRERA;

    SELECT *
    FROM CARRERA;

ROLLBACK;
GO

-- Verificar recuperación
SELECT *
FROM CARRERA;
GO

/*
En SQL Server TRUNCATE es transaccional
y puede revertirse con ROLLBACK.
MySQL NO permite esto.
*/

/*
TRUNCATE falla con FK activas porque:
- SQL Server necesita garantizar integridad referencial.
- TRUNCATE desasigna páginas completas rápidamente.
- No valida fila por fila como DELETE.

Solución:
- Eliminar FK temporalmente
- O usar DELETE
*/


-- =====================================================
-- CONSULTAS FINALES DE VERIFICACIÓN
-- =====================================================

SELECT *
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'CARRERA';
GO

SELECT *
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'ESTUDIANTE';
GO

SELECT *
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'MATERIA';
GO

SELECT *
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'INSCRIPCION';
GO