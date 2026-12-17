# Integración y validación de la recuperación

**Responsable:** Jorge Raúl Campoblanco Noriega

La prueba utiliza la cisterna 1 (ABC-123) de AquaCallao, con capacidad de 2000 L y saldo inicial de 0 L. Se comprueba la consistencia entre las cargas, las entregas, el saldo registrado y la auditoría antes del incidente y después de restaurar la base.

## Estados esperados

| Etapa | Momento | Cargas | Litros cargados | Entregas | Litros entregados | Saldo registrado | Saldo calculado | Diferencia | Resultado obtenido |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| 0 | Base inicial | 0 | 0 | 0 | 0 | 0 | 0 | 0 | OK, prueba local |
| 1 | Primera entrega y respaldo completo | 1 | 1000 | 1 | 300 | 700 | 700 | 0 | OK, prueba local |
| 2 | Segunda entrega y diferencial | 1 | 1000 | 2 | 350 | 650 | 650 | 0 | OK, prueba local |
| 3 | Tercera entrega y respaldo del log | 1 | 1000 | 3 | 375 | 625 | 625 | 0 | Pendiente |
| 4 | Incidente confirmado | 1 | 1000 | 3 | 425 | 625 | 575 | 50 | Pendiente |
| 1 | Restauración del completo | 1 | 1000 | 1 | 300 | 700 | 700 | 0 | Pendiente |
| 2 | Restauración con diferencial, si se ejecuta | 1 | 1000 | 2 | 350 | 650 | 650 | 0 | Pendiente |
| 3 | Restauración con log previo, si se ejecuta | 1 | 1000 | 3 | 375 | 625 | 625 | 0 | Pendiente |

## Ejecución de la validación

El script `08_Validacion.sql` utiliza `@Etapa` para seleccionar el estado de la tabla anterior. Se ejecuta con `USE AquaCallao` sobre el origen y con `USE AquaCallao_Recuperada` una vez restaurada la copia completa. Si la restauración incluye el diferencial o el log, se selecciona su etapa correspondiente.

La consulta de resumen compara los conteos, totales, cantidades de cada entrega y saldos. La diferencia se calcula restando el saldo de los movimientos al saldo almacenado en Cisterna. En la etapa 4, un resultado OK indica que se detectó el desfase de 50 L previsto en el incidente. El resultado también se contrasta en las consultas de detalle.

La auditoría debe mostrar los INSERT de las entregas confirmadas y, solo en el origen afectado, el UPDATE de 300 a 350 L asociado al mismo EntregaID. Se revisa el estado del trigger y la existencia de los objetos de PA3 y PA4 instalados antes del respaldo. Los usuarios y los roles se comprueban junto con Farid cuando existan en la base. La consulta de miembros de roles puede devolver cero filas si la seguridad no se ha instalado.

## Evidencias de integración

| Captura prevista | Contenido | Estado |
|---|---|---|
| P11a_Origen.png | Resumen y detalle del origen afectado (etapa 4) | Pendiente |
| P11b_Recuperada.png | Resumen y detalle del destino (etapa 1, completo) | Pendiente |
| P12a_Objetos.png | Objetos y auditoría del destino | Pendiente |
| P12b_Permisos.png | Usuarios y roles del destino, cuando corresponda | Pendiente |

En la prueba local del 17/12/2026 se verificaron las etapas 0, 1 y 2 con ValidacionDatos y ValidacionAuditoria en OK. Se observaron 0, 1 y 2 registros INSERT, respectivamente, sin UPDATE. Los respaldos completo y diferencial devolvieron sus rutas, y el modo FULL fue confirmado. Las capturas locales se conservarán y se contrastarán con la ejecución conjunta; aún no se ha validado la restauración.

## Interpretación

Si la restauración se realiza solo con el respaldo completo, se espera recuperar la entrega original de 300 L, un saldo de 700 L y su auditoría INSERT. Las dos entregas posteriores no pertenecen a ese respaldo. La restauración con diferencial y log, si se ejecuta, tendrá sus propias evidencias y será evaluada por separado. Los resultados reales se completarán después de la ejecución conjunta.
