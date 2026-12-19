USE master;
SET NOCOUNT ON;
SET IMPLICIT_TRANSACTIONS OFF;

DECLARE @Base sysname = N'AquaCallao';
DECLARE @AutorizarBackup bit = 0;
DECLARE @IdBackup int = 1004;
DECLARE @IdFull int = 1003;
DECLARE @Carpeta nvarchar(4000) = NULL;
DECLARE @Ruta nvarchar(4000), @Nombre nvarchar(128), @Posicion int;
DECLARE @Cantidad int, @CisternaID int, @IdNuevo int;

BEGIN TRY
    IF @Base IS NULL OR @Base NOT IN (N'AquaCallao', N'AquaCallao_Laboratorio')
        RAISERROR(N'Base no admitida.', 16, 1);

    IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = @Base
                   AND state_desc = N'ONLINE' AND recovery_model_desc = N'FULL')
        RAISERROR(N'La base debe estar ONLINE y en FULL.', 16, 1);

    IF ISNULL(@AutorizarBackup, 0) = 0
    BEGIN
        SELECT @Cantidad = COUNT(*)
        FROM msdb.dbo.backupset B
        JOIN msdb.dbo.backupmediafamily M ON M.media_set_id = B.media_set_id
        WHERE B.backup_set_id = @IdBackup AND B.database_name = @Base AND B.[type] = 'I';

        IF @Cantidad <> 1
            RAISERROR(N'No se encontro un conjunto de respaldo de un solo medio.', 16, 1);

        SELECT @Ruta = M.physical_device_name, @Posicion = B.[position]
        FROM msdb.dbo.backupset B
        JOIN msdb.dbo.backupmediafamily M ON M.media_set_id = B.media_set_id
        WHERE B.backup_set_id = @IdBackup AND B.database_name = @Base
          AND B.[type] = 'I' AND M.device_type = 2
          AND B.is_damaged = 0 AND B.has_backup_checksums = 1
          AND B.is_copy_only = 0 AND B.[recovery_model] = N'FULL'
          AND B.[position] >= 1 AND B.backup_finish_date IS NOT NULL;

        IF @Ruta IS NULL OR @Posicion IS NULL
            RAISERROR(N'Respaldo historico no valido.', 16, 1);

        IF NOT EXISTS (
            SELECT 1
            FROM msdb.dbo.backupset D
            JOIN msdb.dbo.backupset F ON F.backup_set_uuid = D.differential_base_guid
            WHERE D.backup_set_id = @IdBackup AND F.backup_set_id = @IdFull
              AND F.database_name = @Base AND D.database_name = @Base
              AND F.[type] = 'D' AND D.[type] = 'I'
              AND F.is_copy_only = 0 AND F.is_damaged = 0
              AND F.has_backup_checksums = 1
              AND D.differential_base_lsn IN (F.first_lsn, F.checkpoint_lsn)
              AND D.database_backup_lsn = F.checkpoint_lsn
              AND D.database_guid = F.database_guid
              AND D.first_recovery_fork_guid = F.last_recovery_fork_guid
              AND F.backup_finish_date <= D.backup_start_date
        )
            RAISERROR(N'El diferencial no corresponde al FULL seleccionado.', 16, 1);

        RESTORE VERIFYONLY FROM DISK = @Ruta
            WITH FILE = @Posicion, CHECKSUM, STOP_ON_ERROR;

        SELECT B.backup_set_id AS IDBackup, B.database_name AS BaseDatos,
               B.[type] AS Tipo, B.backup_start_date AS Inicio, B.backup_finish_date AS Fin,
               B.first_lsn AS FirstLSN, B.last_lsn AS LastLSN, B.checkpoint_lsn AS CheckpointLSN,
               B.backup_set_uuid AS BackupSetGUID, B.differential_base_guid AS DifferentialBaseGUID,
               B.differential_base_lsn AS DifferentialBaseLSN, B.database_backup_lsn AS DatabaseBackupLSN,
               B.[position] AS Posicion, B.has_backup_checksums AS TieneChecksum,
               M.physical_device_name AS Archivo
        FROM msdb.dbo.backupset B
        JOIN msdb.dbo.backupmediafamily M ON M.media_set_id = B.media_set_id
        WHERE B.backup_set_id = @IdBackup;

        SELECT N'Respaldo historico verificado; no se genero una nueva copia.' AS Resultado;
        RETURN;
    END;

    IF @Base <> N'AquaCallao_Laboratorio' OR @@TRANCOUNT <> 0
        RAISERROR(N'La generacion requiere un laboratorio autorizado y sin transacciones.', 16, 1);

    IF EXISTS (SELECT 1 FROM sys.databases WHERE name = @Base AND is_read_only = 1)
        RAISERROR(N'El laboratorio debe permitir escritura.', 16, 1);

    EXEC sys.sp_executesql N'
        SELECT @Id = CisternaID FROM AquaCallao_Laboratorio.dbo.Cisterna
        WHERE Placa = ''ABC-123'' AND CapacidadLitros = 2000 AND SaldoLitros = 650
          AND Estado = ''Operativa'';
        IF @Id IS NOT NULL AND (
            (SELECT COUNT(*) FROM AquaCallao_Laboratorio.dbo.CargaAgua WHERE CisternaID = @Id) <> 1
            OR (SELECT ISNULL(SUM(Litros), 0) FROM AquaCallao_Laboratorio.dbo.CargaAgua WHERE CisternaID = @Id) <> 1000
            OR (SELECT COUNT(*) FROM AquaCallao_Laboratorio.dbo.Entrega WHERE CisternaID = @Id) <> 2
            OR (SELECT COUNT(*) FROM AquaCallao_Laboratorio.dbo.Entrega WHERE CisternaID = @Id AND Litros = 300) <> 1
            OR (SELECT COUNT(*) FROM AquaCallao_Laboratorio.dbo.Entrega WHERE CisternaID = @Id AND Litros = 50) <> 1

            OR EXISTS (SELECT 1 FROM AquaCallao_Laboratorio.dbo.AuditoriaEntrega
                       WHERE CisternaID = @Id AND Operacion IN (''UPDATE'', ''DELETE''))
        )
            SET @Id = NULL;',
        N'@Id int OUTPUT', @Id = @CisternaID OUTPUT;

    IF @CisternaID IS NULL
        RAISERROR(N'El laboratorio no corresponde al hito esperado.', 16, 1);

    IF NOT EXISTS (
        SELECT 1 FROM msdb.dbo.backupset F
        JOIN sys.database_recovery_status R ON R.database_id = DB_ID(@Base)
        WHERE F.backup_set_id = @IdFull AND F.database_name = @Base
          AND F.[type] = 'D' AND F.is_copy_only = 0 AND F.is_damaged = 0
          AND F.has_backup_checksums = 1 AND F.database_guid = R.database_guid
          AND F.last_recovery_fork_guid = R.recovery_fork_guid
          AND F.backup_finish_date IS NOT NULL
    )
        RAISERROR(N'Indicar el FULL valido del laboratorio.', 16, 1);

    IF EXISTS (
        SELECT 1 FROM sys.master_files MF
        LEFT JOIN msdb.dbo.backupset F ON F.backup_set_id = @IdFull
        WHERE MF.database_id = DB_ID(@Base) AND MF.[type] = 0
          AND (MF.differential_base_guid IS NULL
               OR MF.differential_base_guid <> F.backup_set_uuid
               OR MF.differential_base_lsn IS NULL
               OR MF.differential_base_lsn <> F.checkpoint_lsn)
    )
        RAISERROR(N'El FULL indicado no es la base diferencial de los archivos actuales.', 16, 1);

    IF NULLIF(LTRIM(RTRIM(@Carpeta)), N'') IS NULL
        SET @Carpeta = CONVERT(nvarchar(4000), SERVERPROPERTY('InstanceDefaultBackupPath'));

    IF NULLIF(@Carpeta, N'') IS NULL
        RAISERROR(N'No se encontro la carpeta de respaldos.', 16, 1);

    IF RIGHT(@Carpeta, 1) NOT IN (N'\', N'/') SET @Carpeta += N'\';
    SET @Nombre = N'AquaCallao_Diferencial_' + CONVERT(nvarchar(36), NEWID());
    SET @Ruta = @Carpeta + @Nombre + N'.bak';

    IF LEN(@Ruta) > 259
        RAISERROR(N'La ruta supera la longitud admitida para esta practica.', 16, 1);

    IF NOT EXISTS (SELECT 1 FROM sys.dm_os_file_exists(@Ruta)
                   WHERE file_exists = 0 AND file_is_a_directory = 0 AND parent_directory_exists = 1)
        RAISERROR(N'La carpeta no existe o el archivo ya existe.', 16, 1);

    BACKUP DATABASE [AquaCallao_Laboratorio] TO DISK = @Ruta
        WITH DIFFERENTIAL, NOINIT, CHECKSUM, STOP_ON_ERROR, STATS = 10, NAME = @Nombre;

    SELECT @IdNuevo = B.backup_set_id, @Posicion = B.[position]
    FROM msdb.dbo.backupset B
    JOIN msdb.dbo.backupmediafamily M ON M.media_set_id = B.media_set_id
    WHERE B.database_name = @Base AND B.[type] = 'I' AND B.name = @Nombre
      AND M.physical_device_name = @Ruta AND B.is_damaged = 0 AND B.has_backup_checksums = 1;

    IF @IdNuevo IS NULL
        RAISERROR(N'No se encontro el respaldo recien generado.', 16, 1);

    IF NOT EXISTS (
        SELECT 1 FROM msdb.dbo.backupset D
        JOIN msdb.dbo.backupset F ON F.backup_set_uuid = D.differential_base_guid
        WHERE D.backup_set_id = @IdNuevo AND F.backup_set_id = @IdFull
          AND D.differential_base_lsn IN (F.first_lsn, F.checkpoint_lsn)
          AND D.database_backup_lsn = F.checkpoint_lsn
          AND D.database_guid = F.database_guid
          AND D.first_recovery_fork_guid = F.last_recovery_fork_guid
    )
        RAISERROR(N'El diferencial generado no corresponde al FULL indicado. No utilizarlo para la cadena.', 16, 1);

    RESTORE VERIFYONLY FROM DISK = @Ruta
        WITH FILE = @Posicion, CHECKSUM, STOP_ON_ERROR;

    SELECT B.backup_set_id AS IDBackup, B.database_name AS BaseDatos,
           B.[type] AS Tipo, B.backup_start_date AS Inicio, B.backup_finish_date AS Fin,
           B.first_lsn AS FirstLSN, B.last_lsn AS LastLSN, B.backup_set_uuid AS BackupSetGUID,
           B.differential_base_guid AS DifferentialBaseGUID, B.differential_base_lsn AS DifferentialBaseLSN,
           B.[position] AS Posicion, M.physical_device_name AS Archivo
    FROM msdb.dbo.backupset B
    JOIN msdb.dbo.backupmediafamily M ON M.media_set_id = B.media_set_id
    WHERE B.backup_set_id = @IdNuevo;
END TRY
BEGIN CATCH
    THROW;
END CATCH;
