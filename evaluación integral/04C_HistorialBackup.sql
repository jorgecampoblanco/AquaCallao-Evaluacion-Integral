/*
   Historial de respaldos de AquaCallao.
   Identifica los conjuntos completo (D), diferencial (I) y log (L),
   junto con sus posiciones, rutas y LSN.
*/

USE msdb;
GO
SET NOCOUNT ON;

-- Dejar NULL para revisar todo el historial de AquaCallao.
-- Si se conoce la fecha de la corrida, indicar desde cuándo filtrar.
DECLARE @FechaDesde datetime = NULL;

SELECT
    bs.database_name AS BaseDatos,
    bs.backup_set_id AS IdConjunto,
    bs.type AS TipoCodigo,
    CASE bs.type
        WHEN 'D' THEN N'Completo (FULL)'
        WHEN 'I' THEN N'Diferencial (DIFF)'
        WHEN 'L' THEN N'Log de transacciones (LOG)'
        ELSE bs.type
    END AS TipoRespaldo,
    bs.position AS Posicion,
    bs.backup_start_date AS Inicio,
    bs.backup_finish_date AS Fin,
    bs.first_lsn AS FirstLSN,
    bs.last_lsn AS LastLSN,
    bs.checkpoint_lsn AS CheckpointLSN,
    bs.database_backup_lsn AS DatabaseBackupLSN,
    bs.differential_base_lsn AS DifferentialBaseLSN,
    bs.differential_base_guid AS DifferentialBaseGUID,
    bs.is_copy_only AS EsCopyOnly,
    bs.has_backup_checksums AS TieneChecksum,
    bmf.physical_device_name AS ArchivoFisico
FROM msdb.dbo.backupset AS bs
INNER JOIN msdb.dbo.backupmediafamily AS bmf
    ON bmf.media_set_id = bs.media_set_id
WHERE bs.database_name = N'AquaCallao'
  AND bs.type IN ('D', 'I', 'L')
  AND (@FechaDesde IS NULL OR bs.backup_start_date >= @FechaDesde)
ORDER BY
    bs.backup_start_date ASC,
    bs.backup_set_id ASC,
    bmf.family_sequence_number ASC;
GO
