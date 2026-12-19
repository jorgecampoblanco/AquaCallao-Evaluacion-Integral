# Estrategia de copias de seguridad

**Responsables:** Andy Alexandre Lescano Espino y Fernando Álvaro Quispe Trigos.

## Alcance

Proteger toda la base AquaCallao: usuarios y objetos de base, clientes, productos, cisternas, cargas, entregas y auditoría. Las copias de base no incluyen automáticamente los logins de servidor; su configuración debe conservarse por separado sin publicar credenciales.

## Política propuesta

| Tipo | Frecuencia | Justificación |
|---|---|---|
| FULL | Semanal, al cierre del domingo | Base completa para recuperar el servicio y para los diferenciales posteriores. |
| Diferencial | Diario al cierre, excepto el día del FULL | Acumula los cambios desde el FULL correspondiente y reduce el trabajo de restauración. |
| LOG | Cada 15 minutos durante la operación y en horario no operativo si hay transacciones | Conserva la continuidad de cambios y limita la pérdida de operaciones si la cadena y los medios se mantienen disponibles. |
| Verificación | Después de cada respaldo | Comprobar legibilidad con CHECKSUM y RESTORE VERIFYONLY. |
| Ensayo de restauración | Mensual | Confirmar la recuperación en una copia aislada y revisar datos, auditoría y consistencia. |

Se propone una retención de cuatro semanas, conservando cada FULL y todos los diferenciales y LOG necesarios para los puntos de recuperación que cubre. Guardar al menos una copia en un medio o ubicación diferente del disco de datos, restringir acceso y no eliminar copias hasta verificar que otra cadena válida está disponible.

La pérdida máxima objetivo de 15 minutos depende de completar y conservar los respaldos LOG. El tiempo de recuperación debe medirse en ensayos, no suponerse. La frecuencia y retención anteriores son una política propuesta para AquaCallao, no una programación automática implementada durante el ensayo académico.

## Implementación de la evaluación

| Hito | Respaldo | ID de la prueba |
|---|---|---:|
| Carga 1000 L, entrega 300 L | FULL | 1003 |
| Segunda entrega 50 L | Diferencial | 1004 |
| Tercera entrega 25 L | LOG | 1005 |

Los medios históricos se escribieron en la ubicación de respaldo de la instancia con nombres únicos. Los scripts ajustados 03 y 04 tienen modo de verificación predeterminado y una alternativa de escritura expresamente autorizada en laboratorio. La ruta predeterminada se obtiene de SERVERPROPERTY('InstanceDefaultBackupPath'); puede configurarse. Se utiliza nombre único, NOINIT y CHECKSUM para evitar reutilizar archivos accidentalmente. No se han generado copias nuevas para actualizar los scripts.

El diferencial debe pertenecer al FULL seleccionado (GUID, LSN y rama de recuperación); el LOG debe cubrir el LSN posterior al diferencial. El historial de la prueba y la inspección identifican los medios reales y las posiciones. En la revisión de la evidencia se verificaron FULL 1003 y diferencial 1004 con los scripts ajustados de Andy. Las versiones probadas de 06 y 07 están publicadas. Las revisiones corregidas y probadas de 02, 04B y 04C verifican el modelo, el LOG histórico y el historial de respaldos. Para revisar las evidencias, comprobar que 02 y 04B tengan sus autorizaciones desactivadas; no ejecutar versiones que no coincidan con las corregidas. VERIFYONLY no valida por sí solo toda la cadena; se demostró con RESTORE FULL + diferencial + LOG.

## Responsabilidad y contingencia

Andy realiza el FULL y el diferencial; Fernando verifica el modelo y el LOG y mantiene el historial. Farid revisa los medios y ejecuta una restauración en un destino separado. Lucero documenta el incidente y Jorge valida los resultados. Ante un cambio incorrecto, conservar la base afectada, identificar el punto previo al incidente, seleccionar los medios válidos y restaurar una copia. Comparar saldos y auditoría antes de cualquier decisión sobre el servicio original.

La integración posterior de reportes y seguridad (scripts 10 y 11) no generó nuevos respaldos ni requirió repetir la cadena. Los medios 1003 a 1005 preservan el estado histórico anterior al incidente; no incluyen el DDL posterior. P19 registra la validación de los datos y la secuencia de recuperación después de la integración.
