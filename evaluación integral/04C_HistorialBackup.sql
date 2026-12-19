USE master;
SET NOCOUNT ON;

DECLARE @Base sysname = N'AquaCallao';

SELECT B.backup_set_id AS IdConjunto, B.database_name AS BaseDatos,
       B.[type] AS TipoCodigo,
       CASE B.[type] WHEN 'D' THEN 'FULL' WHEN 'I' THEN 'DIFERENCIAL' WHEN 'L' THEN 'LOG' END AS TipoRespaldo,
       B.backup_start_date AS Inicio, B.backup_finish_date AS Fin,
       B.[position] AS Posicion, B.first_lsn AS FirstLSN, B.last_lsn AS LastLSN,
       B.checkpoint_lsn AS CheckpointLSN, B.database_backup_lsn AS DatabaseBackupLSN,
       B.differential_base_lsn AS DifferentialBaseLSN,
       B.differential_base_guid AS DifferentialBaseGUID, B.backup_set_uuid AS BackupSetGUID,
       B.database_guid AS DatabaseGUID, B.family_guid AS FamilyGUID,
       B.first_recovery_fork_guid AS FirstRecoveryForkID,
       B.last_recovery_fork_guid AS RecoveryForkID, B.fork_point_lsn AS ForkPointLSN,
       B.[recovery_model] AS ModeloRecuperacion, B.is_copy_only AS EsCopyOnly,
       B.begins_log_chain AS InicioCadenaLog, B.has_backup_checksums AS TieneChecksum,
       B.is_damaged AS Danado, B.has_incomplete_metadata AS MetadatosIncompletos,
       B.is_snapshot AS EsSnapshot, B.media_set_id AS IdMedio,
       M.family_sequence_number AS FamiliaMedio, M.mirror AS Espejo,
       M.device_type AS TipoDispositivo, M.physical_device_name AS Archivo
FROM msdb.dbo.backupset AS B
LEFT JOIN msdb.dbo.backupmediafamily AS M ON M.media_set_id = B.media_set_id
WHERE B.database_name = @Base AND B.[type] IN ('D', 'I', 'L')
ORDER BY B.backup_start_date, B.backup_set_id, M.mirror, M.family_sequence_number;

SELECT D.backup_set_id AS IdDiferencial, D.backup_start_date AS FechaDiferencial,
       F.backup_set_id AS IdFULL, F.backup_start_date AS FechaFULL,
       D.differential_base_lsn AS DifferentialBaseLSN,
       F.first_lsn AS FullFirstLSN, F.checkpoint_lsn AS FullCheckpointLSN,
       D.database_backup_lsn AS DatabaseBackupLSN,
       CASE WHEN F.backup_set_id IS NULL THEN N'BASE NO IDENTIFICADA'
            WHEN D.differential_base_lsn IN (F.first_lsn, F.checkpoint_lsn)
                 AND D.database_backup_lsn = F.checkpoint_lsn THEN N'BASE COMPATIBLE'
            ELSE N'REVISAR LSN' END AS Estado
FROM msdb.dbo.backupset AS D
LEFT JOIN msdb.dbo.backupset AS F ON F.backup_set_uuid = D.differential_base_guid
    AND F.database_name = @Base AND F.[type] = 'D' AND F.is_copy_only = 0
WHERE D.database_name = @Base AND D.[type] = 'I'
ORDER BY D.backup_start_date, D.backup_set_id;

SELECT R.restore_history_id AS IdRestauracion, R.restore_date AS FechaRestauracion,
       R.destination_database_name AS BaseDestino, R.restore_type AS TipoRestauracion,
       R.[recovery] AS [Recovery], R.backup_set_id AS IDBackup,
       B.backup_set_uuid AS BackupSetGUID, B.first_lsn AS FirstLSN, B.last_lsn AS LastLSN
FROM msdb.dbo.restorehistory AS R
LEFT JOIN msdb.dbo.backupset AS B ON R.backup_set_id = B.backup_set_id
WHERE R.destination_database_name = N'AquaCallao_Recuperada'
ORDER BY R.restore_history_id;
