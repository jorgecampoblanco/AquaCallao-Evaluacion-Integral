# Integración y validación de la recuperación

**Responsable:** Jorge Raúl Campoblanco Noriega

## Escenario

Cisterna ABC-123, capacidad 2000 L y saldo inicial 0 L. Carga de 1000 L; entregas legítimas de 300, 50 y 25 L. La contingencia modifica 300 a 350 L sin actualizar el saldo registrado.

## Ensayo histórico y restauración final

Las capturas P00 a P11 corresponden a los hitos de la prueba inicial del 17/12/2026, incluida una restauración FULL independiente. El 19/12/2026 se realizó con éxito la cadena sobre AquaCallao_Recuperada: FULL 1003 (D, Recovery=0), diferencial 1004 (I, Recovery=0), LOG 1005 (L, Recovery=1). Los tres medios tienen posición 1 en la instancia de prueba.

La captura compartida durante la prueba muestra las restauraciones a las 02:11:59.743, 02:11:59.970 y 02:12:00.157; ambas bases quedaron ONLINE y FULL. La evidencia [P13](../evidencias/jorge/P13_RestauracionEncadenada.webp) documenta la cadena completa. Los IDs son específicos de la instancia; no equivalen a identificadores universales de copias.

## Comparación comprobada

| Indicador | AquaCallao (etapa 4) | AquaCallao_Recuperada (etapa 3) |
|---|---:|---:|
| Cargas | 1 | 1 |
| Litros cargados | 1000 | 1000 |
| Entregas | 3 | 3 |
| Litros entregados | 425 | 375 |
| Saldo registrado | 625 | 625 |
| Saldo calculado | 575 | 625 |
| Diferencia | 50 | 0 |
| INSERT de auditoría | 3 | 3 |
| UPDATE de auditoría | 1 | 0 |
| DELETE de auditoría | 0 | 0 |
| Incidente 300 a 350 L | 1 | 0 |
| ValidaciónDatos | OK | OK |
| ValidaciónAuditoria | OK | OK |

OK en el origen indica que el incidente coincide con lo esperado para la etapa 4. En la recuperada indica que los movimientos legítimos y el saldo coinciden con la etapa 3.

El archivo 08_Validacion.sql compara ambas bases en una ejecución: @EtapaOrigen = 4 y @EtapaRecuperada = 3. No modifica los datos de las bases de evidencia.

## Inventario y seguridad inmediatamente después de RESTORE

Se observaron 12 de 13 objetos esperados en ambas bases: 6 tablas, 3 procedimientos, 2 funciones y el trigger de auditoría habilitado. El procedimiento dbo.usp_ReporteEntregasPorSector no apareció en ninguna de las dos bajo la conexión utilizada. Su definición está en pa3_base/06_reporte_sector.sql. Esto identificó una integración pendiente en la prueba histórica, no una pérdida demostrada de objetos durante RESTORE. Se conserva P14 como diagnóstico inicial.

Se ejecutó `09_ValidacionSeguridad.sql` sobre las dos bases, sin DML sobre las tablas de negocio. La consulta de membresías no devolvió filas para los roles esperados. Los seis resultados de diagnóstico (tres usuarios por base) indicaron USUARIO NO ENCONTRADO y los campos de permisos quedaron en NULL.

| Usuario esperado | AquaCallao | AquaCallao_Recuperada |
|---|---|---|
| usr_operador | No encontrado | No encontrado |
| usr_gestor | No encontrado | No encontrado |
| usr_auditor | No encontrado | No encontrado |

Los valores NULL indican que el permiso no se pudo evaluar bajo ese usuario, no que esté denegado o concedido. P16 documenta el estado inicial observado; no constituye evidencia de mínimo privilegio implementado ni un fallo de restauración.

## Integridad

El 19/12/2026 se ejecutó DBCC CHECKDB sobre AquaCallao_Recuperada. La ejecución finalizó a las 02:56:40 y el resumen indica **0 errores de asignación y 0 errores de consistencia**. La evidencia definitiva P15 sustituye la captura intermedia. Este resultado confirma la integridad comprobada por DBCC en ese momento.

## Integración posterior a la restauración

Se incorporó el procedimiento de reportes y se configuraron los permisos de base de datos en ambas bases mediante DDL autorizado. No se modificaron las filas del caso ni se ejecutaron nuevos BACKUP o RESTORE.

### Reporte por sector (script 10)

| Base | Sector | Total de entregas | Total de litros | Procedimiento | Validación |
|---|---|---:|---:|---|---|
| AquaCallao | Ventanilla | 3 | 425 | PRESENTE | OK |
| AquaCallao_Recuperada | Ventanilla | 3 | 375 | PRESENTE | OK |

El resultado P17 comprueba que el procedimiento faltante ya está instalado y funciona en ambas bases. P14 conserva el inventario histórico de 12/13 objetos. P20 muestra las 13 filas del inventario completo en ambas bases y el trigger habilitado, además del resultado OK de la cadena FULL + DIFERENCIAL + LOG. P19 conserva la evidencia de datos y auditoría; P18 documenta las seis membresías de roles y los permisos efectivos.

### Seguridad (scripts 11 y 09)

Se crearon los tres usuarios de prueba y sus respectivos roles en cada base. P18 acredita seis membresías y seis consultas de permisos (todas con Existe=1 y Estado=CONSULTADO). Los permisos efectivos mostrados coinciden entre las bases:

| Permiso | usr_operador | usr_gestor | usr_auditor |
|---|---:|---:|---:|
| Ejecutar carga | 1 | 0 | 0 |
| Ejecutar entrega | 1 | 0 | 0 |
| INSERT directo en CargaAgua | 0 | 0 | 0 |
| INSERT directo en Entrega | 0 | 0 | 0 |
| UPDATE directo en Entrega | 0 | 0 | 0 |
| UPDATE directo del saldo | 0 | 0 | 0 |
| Insertar Cliente | 0 | 1 | 0 |
| Eliminar Cliente | 0 | 0 | 0 |
| Leer Entrega | 1 | 0 | 1 |
| Leer AuditoriaEntrega | 0 | 0 | 1 |

1 indica permiso efectivo consultado; 0 indica que ese permiso no está habilitado para el usuario evaluado. Los usuarios se crearon WITHOUT LOGIN; la prueba verifica autorización en la base mediante EXECUTE AS USER, no autenticación del servidor. Se aplicaron después de la recuperación, por lo que no se atribuyen a la cadena de los respaldos históricos.

### Revalidación de los datos (script 08)

P19 verifica nuevamente los estados ONLINE/FULL, una carga de 1000 L, tres entregas, los saldos 625/575 y 625/625 en origen y destino respectivamente, las auditorías de las etapas 4 y 3 y la cadena con resultado OK: FULL + DIFERENCIAL + LOG. La modificación de 300 a 350 L sigue en el origen y no en el destino. Las nuevas configuraciones no alteraron los movimientos comprobados.

Los scripts 10 y 11 se publican con autorización desactivada (0); se habilitó (1) únicamente durante la integración. No repetir la escritura sobre las bases de evidencia; usar el script 09 para comprobar los permisos y las consultas previas para revisar los resultados.

## Evidencias

| Evidencia | Contenido | Estado |
|---|---|---|
| [P11a](../evidencias/jorge/P11a_Origen.webp) y [P11b](../evidencias/jorge/P11b_Recuperada.webp) | Prueba original de origen y recuperación FULL | Históricas |
| [P12](../evidencias/jorge/P12_ValidacionComparativa.png) | Comparación final de datos y auditoría | Disponible |
| [P13](../evidencias/jorge/P13_RestauracionEncadenada.webp) | Historial D 1003, I 1004, L 1005 y Recovery 0/0/1 | Comprobado |
| [P14](../evidencias/jorge/P14_IntegracionObjetos.png) | Inventario histórico: 12 de 13 objetos | Disponible |
| [P15](../evidencias/jorge/P15_IntegridadRecuperada.png) | DBCC CHECKDB | Comprobado: 0 errores de asignación y consistencia |
| [P16](../evidencias/jorge/P16_DiagnosticoSeguridad.webp) | Diagnóstico histórico: usuarios esperados no encontrados | Disponible |
| [P17](../evidencias/jorge/P17_IntegracionReporte.webp) | Reporte por sector en ambas bases | OK |
| [P18](../evidencias/jorge/P18_SeguridadImplementada.webp) | Roles, usuarios y permisos efectivos | Comprobado |
| [P19](../evidencias/jorge/P19_ValidacionPosterior.webp) | Revalidación de datos, auditoría, restauración y primeras cinco filas del inventario | OK |
| [P20](../evidencias/jorge/P20_ValidacionFinalObjetos.webp) | Inventario completo, trigger habilitado y validación de la cadena | 13/13 objetos presentes en ambas bases; FULL + DIFERENCIAL + LOG OK |

## Conclusión

La recuperación conserva la carga y las tres entregas legítimas, elimina del estado recuperado la modificación posterior al LOG y restablece la igualdad entre saldo registrado y calculado. La base original se conserva como evidencia de la contingencia. DBCC CHECKDB registró cero errores de asignación y de consistencia. El reporte y los controles de acceso a nivel de base se incorporaron y validaron posteriormente, sin afectar los movimientos ni repetir la restauración. Las evidencias distinguen la restauración histórica de esta integración posterior.
