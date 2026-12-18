/* 
   Consultar msdb.dbo.backupset para identificar las copias
   D (Completo), I (Diferencial) y L (Log), sus fechas,
   posiciones y cadena de LSN antes del incidente.
   Evidencia:   06_historial.png
*/

USE msdb;
GO
SET NOCOUNT ON;

-- Opcional: ajustar a la fecha de la corrida final para excluir pruebas antiguas
DECLARE @FechaDesde DATETIME = CAST(CAST(GETDATE() AS DATE) AS DATETIME);

SELECT
    bs.database_name AS BaseDatos,
    bs.type AS TipoCodigo,
    CASE bs.type
        WHEN 'D' THEN 'Completo (FULL)'
        WHEN 'I' THEN 'Diferencial (DIFF)'
        WHEN 'L' THEN 'Log de transacciones (LOG)'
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
    bmf.physical_device_name AS ArchivoFisico
FROM msdb.dbo.backupset AS bs
INNER JOIN msdb.dbo.backupmediafamily AS bmf
    ON bs.media_set_id = bmf.media_set_id
WHERE bs.database_name = N'AquaCallao'
  AND bs.backup_start_date >= @FechaDesde
ORDER BY bs.backup_start_date ASC;
GO