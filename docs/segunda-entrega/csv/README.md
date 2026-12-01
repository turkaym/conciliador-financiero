# CSV y casos de prueba

Todos los archivos contienen datos ficticios.

## Demostración rápida

Los archivos públicos de demostración están en `templates/`. Para verificar los cuatro comportamientos del importador:

1. Seleccionar **Movimiento > Mercado Pago** e importar `mercado-pago-movimientos-prueba.csv`: estado `PROCESADO`, 3 filas válidas.
2. Seleccionar **Comprobante > Mercado Pago** e importar `mercado-pago-comprobantes-prueba.csv`: estado `PROCESADO`, 3 filas válidas; este par habilita propuestas automáticas.
3. Seleccionar **Movimiento > Mercado Pago** e importar `mercado-pago-movimientos-invalidos.csv`: estado `PROCESADO_CON_ERRORES`, 1 fila válida y 3 inválidas por fecha, monto y moneda.
4. Seleccionar **Movimiento > Mercado Pago** e importar `mercado-pago-movimientos-duplicados.csv`: estado `PROCESADO_CON_ERRORES`, 2 filas válidas y 1 duplicada por `SOURCE_ID`.
5. Seleccionar **Movimiento > Mercado Pago** e importar `mercado-pago-movimientos-cabecera-incompatible.csv`: estado `FALLIDO`, sin filas; la cabecera pertenece al comprobante de Mercado Pago y usa `TRANSACTION_AMOUNT` en lugar de `REAL_AMOUNT`.

Use una base limpia o identificadores nuevos para repetir los pasos 1–4. Si vuelve a enviar exactamente los mismos bytes, el lote completo puede quedar `DUPLICADO` antes de evaluar sus filas.

## Otros archivos por fuente

| Archivo | Tipo/fuente | Uso |
|---|---|---|
| `banco-nacion-movimientos-prueba.csv` | Movimiento / Banco Nación | Esquema bancario genérico. |
| `galicia-movimientos-prueba.csv` | Movimiento / Galicia | Esquema bancario genérico. |
| `mercado-pago-movimientos-prueba.csv` | Movimiento / Mercado Pago | Exportación técnica de Mercado Pago. |
| `mercado-pago-comprobantes-prueba.csv` | Comprobante / Mercado Pago | Genera coincidencias con el archivo de movimientos. |
| `tienda-nube-comprobantes-prueba.csv` | Comprobante / Tienda Nube | Ventas/cobros de prueba. |
| `arca-comprobantes-prueba.csv` | Comprobante / ARCA | Comprobantes de prueba. |

El matcher puede mostrar más de una alternativa cuando varios registros cumplen monto y ventana de fecha; confirmar una caduca las incompatibles.

## Esquemas activos

- Bancos tradicionales: `Referencia,Fecha,Crédito,Moneda,Descripción`.
- Mercado Pago movimientos: `SOURCE_ID,DATE,REAL_AMOUNT,CURRENCY_ID,EXTERNAL_REFERENCE,TRANSACTION_TYPE`.
- Mercado Pago comprobantes: `SOURCE_ID,DATE,TRANSACTION_AMOUNT,CURRENCY_ID,EXTERNAL_REFERENCE,TRANSACTION_TYPE`.
- Tienda Nube: número de orden, fecha, total, moneda, medio y estado de pago.
- Facturas físicas OCR-a-CSV: número, fecha, importe, moneda, CAE, CUIT, tipo y punto de venta.
- ARCA: número, fecha, importe total, moneda, autorización, tipo, punto de venta y CUIT.

La fuente Facturas físicas no procesa imágenes: espera el CSV producido por una herramienta OCR externa.

## Fixtures internos

Los CSV genéricos con columnas como `id_externo`, `fecha` y `monto` son entradas sintéticas exclusivas de pruebas backend. Están aislados en `backend/tests/fixtures/`; no son archivos compatibles con las fuentes activas ni deben usarse en la demostración.

## Duplicados

Existen dos niveles:

1. Archivo: mismos bytes de un lote que reserva la huella → lote `DUPLICADO`.
2. Fila: misma identidad dentro del archivo o contra lotes anteriores → fila `INVALIDO`, referencia al original y continuación del resto.

## Formatos

El parser soporta UTF-8 y CP1252, delimitadores coma/punto y coma/tabulación y formatos regionales configurados. Los originales se preservan; las conversiones tipadas no los reemplazan.
