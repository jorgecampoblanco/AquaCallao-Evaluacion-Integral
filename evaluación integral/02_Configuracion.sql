USE master;
SET NOCOUNT ON;

DECLARE @Base sysname = N'AquaCallao';
DECLARE @AutorizarCambio bit = 0;
DECLARE @Modelo nvarchar(60);
DECLARE @Estado nvarchar(60);

IF @Base NOT IN (N'AquaCallao', N'AquaCallao_Recuperada', N'AquaCallao_Laboratorio')
BEGIN
    RAISERROR(N'Base de datos no admitida.', 16, 1);
    RETURN;
END;

SELECT @Estado = state_desc, @Modelo = recovery_model_desc
FROM sys.databases WHERE name = @Base;

IF ISNULL(@Estado, N'') <> N'ONLINE'
BEGIN
    RAISERROR(N'La base de datos no existe o no esta ONLINE.', 16, 1);
    RETURN;
END;

SELECT name AS BaseDatos, state_desc AS Estado,
       recovery_model_desc AS ModeloRecuperacion,
       log_reuse_wait_desc AS ReutilizacionLog
FROM sys.databases WHERE name = @Base;

IF @Modelo <> N'FULL' AND @AutorizarCambio = 1
BEGIN
    IF @Base <> N'AquaCallao_Laboratorio' OR @@TRANCOUNT <> 0
    BEGIN
        RAISERROR(N'El cambio solo se permite en el laboratorio autorizado, sin transacciones.', 16, 1);
        RETURN;
    END;
    ALTER DATABASE [AquaCallao_Laboratorio] SET RECOVERY FULL;
END;

SELECT name AS BaseDatos, state_desc AS Estado,
       recovery_model_desc AS ModeloRecuperacion,
       CASE WHEN recovery_model_desc = N'FULL' THEN N'Configuracion FULL correcta'
            ELSE N'Revisar modelo de recuperacion' END AS Resultado
FROM sys.databases WHERE name = @Base;

SELECT TOP (10) backup_set_id AS IDBackup, [type] AS Tipo,
       backup_start_date AS Inicio, backup_finish_date AS Fin,
       first_lsn AS FirstLSN, last_lsn AS LastLSN
FROM msdb.dbo.backupset
WHERE database_name = @Base AND [type] IN ('D', 'I', 'L')
ORDER BY backup_finish_date DESC, backup_set_id DESC;
