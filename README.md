# AquaCallao — Evaluación Integral 2026-2

## Datos del proyecto

- **Curso:** Programación Avanzada de Base de Datos
- **Base de origen:** `AquaCallao`
- **Base recuperada:** `AquaCallao_Recuperada`

## Integrantes y responsabilidades

| Integrante | Archivos y responsabilidad |
|---|---|
| Lucero Helen Corrales Granda | `01_DatosPrueba.sql`, `05_Contingencia.sql`, diagnóstico de riesgos. |
| Fernando Álvaro Quispe Trigos | `02_Configuracion.sql`, `04B_BackupLog.sql`, `04C_HistorialBackup.sql`. |
| Andy Alexandre Lescano Espino | `03_BackupCompleto.sql`, `04_BackupDiferencial.sql`. |
| Farid Alessandro Mori Barrientos | `06_InspeccionBackup.sql`, `07_Restauracion.sql`. |
| Jorge Raúl Campoblanco Noriega | `08_Validacion.sql`, README, resultados, mapa e integración. |

## 1. Descripción y objetivo

AquaCallao administra clientes, productos, cisternas, cargas y entregas de agua. El proyecto utiliza objetos desarrollados en PA3 y PA4 para registrar movimientos, actualizar saldos, auditar cambios y validar consistencia.

La evaluación aplica respaldos FULL, DIFFERENTIAL y LOG en SQL Server para recuperar una base independiente a un estado anterior a una modificación indebida.

## 2. Escenario de prueba

La cisterna de laboratorio tiene placa **ABC-123**, capacidad de 2000 L y saldo inicial de 0 L.

| Hito | Operación | Entregas acumuladas | Litros entregados | Saldo |
|---|---|---:|---:|---:|
| 1 | Carga 1000 L y entrega 300 L; luego FULL | 1 | 300 | 700 |
| 2 | Entrega adicional 50 L; luego DIFFERENTIAL | 2 | 350 | 650 |
| 3 | Entrega adicional 25 L; luego LOG | 3 | 375 | 625 |
| 4 | Contingencia: cambiar 300 L a 350 L sin modificar saldo | 3 | 425 | 625 |

Después de la contingencia, el saldo calculado es 575 L, mientras que el saldo almacenado permanece en 625 L. La diferencia es 50 L.

La recuperación objetivo es el estado previo al incidente: tres entregas, 375 L entregados, saldo 625 L y diferencia 0.

## 3. Estrategia de recuperación

La restauración encadenada debe realizarse en este orden:

1. FULL con `NORECOVERY`.
2. DIFFERENTIAL correspondiente con `NORECOVERY`.
3. LOG que continúe la cadena con `RECOVERY`.

Antes de restaurar, verificar posiciones con `RESTORE HEADERONLY`, nombres lógicos con `RESTORE FILELISTONLY`, legibilidad con `RESTORE VERIFYONLY`, base diferencial y continuidad de LSN. Las rutas y nombres lógicos dependen de la instancia y no deben suponerse. `VERIFYONLY` por sí solo no demuestra que la cadena sea restaurable.

## 4. Requisitos previos

- Microsoft SQL Server y SQL Server Management Studio.
- Base `AquaCallao` creada con los scripts de PA3.
- Objetos PA4 requeridos instalados, incluida la tabla de auditoría y el trigger.
- Permisos para cambiar el modelo de recuperación, generar respaldos y restaurar bases.
- Carpetas de backup y destino existentes y accesibles por la cuenta del servicio SQL Server.

## 5. Orden de trabajo

1. Revisar tablas y objetos de PA3/PA4.
2. Ejecutar `01_DatosPrueba.sql` una sola vez sobre una cisterna limpia.
3. Ejecutar `02_Configuracion.sql` para establecer el modelo FULL.
4. Ejecutar `03_BackupCompleto.sql`.
5. Registrar otra entrega de 50 L con el bloque de T-SQL indicado abajo y ejecutar `04_BackupDiferencial.sql`.
6. Registrar otra entrega de 25 L con el mismo procedimiento, cambiando los litros, y ejecutar `04B_BackupLog.sql`.
7. Consultar `04C_HistorialBackup.sql`.
8. Ejecutar `05_Contingencia.sql` una sola vez, después del LOG.
9. Ejecutar `06_InspeccionBackup.sql` y revisar posiciones, nombres lógicos, base diferencial y LSN.
10. Completar los valores reales de `07_Restauracion.sql` y aplicar FULL, DIFFERENTIAL y LOG en orden.
11. Ejecutar `08_Validacion.sql` en el origen con etapa 4 y en el destino recuperado con etapa 3.

### Registro de las entregas adicionales

Ejecutar cada bloque por separado, sobre `AquaCallao`, después del FULL para los 50 L y después del diferencial para los 25 L. Se utiliza el procedimiento PA3 `dbo.Sp_RegistrarEntrega`, que descuenta el saldo y devuelve el identificador creado:

```sql
USE AquaCallao;
GO
DECLARE @EntregaID int;
EXEC dbo.Sp_RegistrarEntrega
    @ClienteID = 1,
    @CisternaID = 1,
    @ProductoID = 1,
    @Litros = 50,
    @EntregaID = @EntregaID OUTPUT;
SELECT @EntregaID AS EntregaIDRegistrada;
GO
```

Para la tercera entrega, repetir el bloque cambiando `@Litros = 50` por `@Litros = 25`. No ejecutar ambos bloques juntos ni repetirlos accidentalmente: cada ejecución registra una entrega real y modifica el saldo. Antes de cada una, confirmar que la base y la cisterna corresponden al hito esperado.

**Importante:** no repetir los scripts iniciales sobre una cisterna que ya tenga movimientos o la contingencia aplicada. Para repetir la práctica, preparar una base o cisterna limpia.

## 6. Organización

```text
AquaCallao-Evaluacion-Integral/
├── docs/
│   ├── 01_Diagnostico.md
│   └── 05_ResultadosIntegracion.md
├── diagramas/
├── evidencias/jorge/
├── evaluación integral/
│   ├── 01_DatosPrueba.sql
│   ├── 02_Configuracion.sql
│   ├── 03_BackupCompleto.sql
│   ├── 04_BackupDiferencial.sql
│   ├── 04B_BackupLog.sql
│   ├── 04C_HistorialBackup.sql
│   ├── 05_Contingencia.sql
│   ├── 06_InspeccionBackup.sql
│   ├── 07_Restauracion.sql
│   ├── 08_Validacion.sql
│   └── mapa_componentes.mmd
├── pa3_base/
├── pa4/
└── README.md
```

## 7. Evidencias

Las capturas existentes se conservan en [evidencias/jorge](evidencias/jorge/). Incluyen configuración, respaldos, historial, contingencia, inspección, restauración FULL y comparación del origen con la copia recuperada.

Los resultados locales anteriores y la integración pendiente se distinguen en [docs/05_ResultadosIntegracion.md](docs/05_ResultadosIntegracion.md). Las evidencias FULL no prueban una restauración encadenada con diferencial y log.

## 8. Video de sustentación

Enlace público de YouTube: 

## 9. Conclusiones

- FULL, DIFFERENTIAL y LOG cumplen funciones distintas y deben restaurarse en el orden correcto.
- La auditoría registra cambios sobre las entregas, pero no recalcula automáticamente el saldo de la cisterna.
- La comparación entre saldo registrado y calculado permite detectar el desfase producido por una modificación directa.
- La integración documental no sustituye la ejecución y validación de la restauración encadenada en SQL Server.

## 10. Material del proyecto

Los scripts de PA3, PA4 y Evaluación Integral se conservan en sus carpetas. El diagnóstico está en `docs/01_Diagnostico.md` y el registro de integración en `docs/05_ResultadosIntegracion.md`.
