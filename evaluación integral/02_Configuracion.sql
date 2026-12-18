/* 
    Verificar la instancia de laboratorio, comprobar el modo
    de recuperación actual en sys.databases y configurar FULL
    antes del primer respaldo completo.
    Evidencia:   02_modo_recuperacion.png
 */

USE master;
GO
SET NOCOUNT ON;

-- 1. Validar que la base de datos exista en la instancia
IF DB_ID(N'AquaCallao') IS NULL
    THROW 50021, 'No existe la base de datos AquaCallao en esta instancia.', 1;

-- 2. Consultar instancia y modo de recuperación ANTES del cambio
SELECT
    'ANTES' AS Momento,
    @@SERVERNAME AS Instancia,
    name AS BaseDatos,
    state_desc AS Estado,
    recovery_model_desc AS ModoRecuperacion
FROM sys.databases
WHERE name = N'AquaCallao';

-- 3. Configurar modo de recuperación FULL
ALTER DATABASE AquaCallao
SET RECOVERY FULL;
GO

-- 4. Confirmar configuración (Captura: 02_modo_recuperacion.png)
SELECT
    'DESPUES' AS Momento,
    @@SERVERNAME AS Instancia,
    name AS BaseDatos,
    state_desc AS Estado,
    recovery_model_desc AS ModoRecuperacion,
    SYSDATETIME() AS FechaVerificacion
FROM sys.databases
WHERE name = N'AquaCallao';
GO