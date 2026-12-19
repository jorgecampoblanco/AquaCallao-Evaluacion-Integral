# Selección del modelo de recuperación

**Responsable:** Fernando Álvaro Quispe Trigos.

| Modelo | FULL y diferencial | Respaldo LOG | Recuperación a un punto en el tiempo | Consideraciones |
|---|---|---|---|---|
| SIMPLE | Sí | No | No mediante respaldos del log | Recupera al final de una copia de datos disponible; pueden perderse operaciones posteriores. |
| FULL | Sí | Sí | Sí, con cadena de log válida y medios disponibles | Requiere respaldar el log regularmente y administrar su espacio. |
| BULK_LOGGED | Sí | Sí | Limitada si el respaldo del log contiene operaciones mínimamente registradas | Útil en operaciones masivas específicas; no es necesario para el escenario ordinario. |

**Decisión:** FULL. El negocio necesita proteger las entregas realizadas después del diferencial y recuperar el estado anterior al UPDATE indebido. FULL permite utilizar el LOG 1005 junto con la base FULL 1003 y su diferencial 1004. La decisión prioriza la continuidad de las operaciones, exige mantener la cadena y realizar verificaciones periódicas.

En la prueba, ambas bases quedaron ONLINE y FULL. La restauración llegó al final del LOG anterior al incidente; no se utilizó STOPAT. La evidencia P02 registra el modelo FULL y P12 muestra el estado de ambas bases tras la recuperación.

La versión corregida de 02_Configuracion.sql, probada en la instancia de evaluación y pendiente de publicación al cierre de esta documentación, verifica el modelo en su configuración predeterminada (autorización = 0) y restringe el cambio a un laboratorio existente y expresamente autorizado. La versión anterior publicada puede modificar el modelo de AquaCallao: no repetir su ejecución sobre la base histórica.

Referencia: [Modelos de recuperación de SQL Server — Microsoft Learn](https://learn.microsoft.com/es-es/sql/relational-databases/backup-restore/recovery-models-sql-server).
