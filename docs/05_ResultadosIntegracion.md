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

## Inventario y seguridad

Se observaron 12 de 13 objetos esperados en ambas bases: 6 tablas, 3 procedimientos, 2 funciones y el trigger de auditoría habilitado. El procedimiento dbo.usp_ReporteEntregasPorSector no apareció en ninguna de las dos bajo la conexión utilizada. Su definición está en pa3_base/06_reporte_sector.sql. Esto indica una integración pendiente; no prueba una pérdida de objetos durante RESTORE. Conservar el resultado original y no instalar objetos en las bases históricas únicamente para cambiar la evidencia.

Se ejecutó `09_ValidacionSeguridad.sql` sobre las dos bases, sin DML sobre las tablas de negocio. La consulta de membresías no devolvió filas para los roles esperados. Los seis resultados de diagnóstico (tres usuarios por base) indicaron USUARIO NO ENCONTRADO y los campos de permisos quedaron en NULL.

| Usuario esperado | AquaCallao | AquaCallao_Recuperada |
|---|---|---|
| usr_operador | No encontrado | No encontrado |
| usr_gestor | No encontrado | No encontrado |
| usr_auditor | No encontrado | No encontrado |

Los valores NULL indican que el permiso no se pudo evaluar bajo ese usuario, no que esté denegado o concedido. P16 documenta el estado observado. La configuración de seguridad sigue pendiente de integración; no constituye un fallo de restauración ni evidencia de mínimo privilegio implementado.

## Integridad

El 19/12/2026 se ejecutó DBCC CHECKDB sobre AquaCallao_Recuperada. La ejecución finalizó a las 02:56:40 y el resumen indica **0 errores de asignación y 0 errores de consistencia**. La evidencia definitiva P15 sustituye la captura intermedia. Este resultado confirma la integridad comprobada por DBCC en ese momento.

## Evidencias

| Evidencia | Contenido | Estado |
|---|---|---|
| [P11a](../evidencias/jorge/P11a_Origen.webp) y [P11b](../evidencias/jorge/P11b_Recuperada.webp) | Prueba original de origen y recuperación FULL | Históricas |
| [P12](../evidencias/jorge/P12_ValidacionComparativa.png) | Comparación final de datos y auditoría | Disponible |
| [P13](../evidencias/jorge/P13_RestauracionEncadenada.webp) | Historial D 1003, I 1004, L 1005 y Recovery 0/0/1 | Comprobado |
| [P14](../evidencias/jorge/P14_IntegracionObjetos.png) | Inventario final | Disponible |
| [P15](../evidencias/jorge/P15_IntegridadRecuperada.png) | DBCC CHECKDB | Comprobado: 0 errores de asignación y consistencia |
| [P16](../evidencias/jorge/P16_DiagnosticoSeguridad.webp) | Diagnóstico: usuarios esperados no encontrados | Comprobado; configuración pendiente |
| Video público de YouTube | Sustentación de los cinco integrantes | Pendiente |

## Conclusión

La recuperación conserva la carga y las tres entregas legítimas, elimina del estado recuperado la modificación posterior al LOG y restablece la igualdad entre saldo registrado y calculado. La base original se conserva como evidencia de la contingencia. DBCC CHECKDB registró cero errores de asignación y de consistencia. La instalación pendiente del procedimiento de reportes y la configuración de seguridad se distinguen de la restauración histórica exitosa.
