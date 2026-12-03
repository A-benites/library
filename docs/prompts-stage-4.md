# Apéndice D — Registro de prompts de Stage 4

Las citas reproducen los mensajes del usuario. Los bloques de trabajo describen por separado las instrucciones
técnicas reconstruidas a partir del PDF, el código, el informe y el historial Git. La tabla distingue el identificador verificable de la etiqueta solicitada para la entrega.

## Índice literal por turno

| # | Modelo | Mensaje exacto del usuario | Archivos modificados |
|---:|---|---|---|
| 1 | GPT-6 Luna (etiqueta solicitada; ID de ejecución no verificable) | Ahora vamos con el stage 4, de la misma forma que hicimos el anterior | [Implementación, evidencia e informe](#1-continuar-el-stage-4) |
| 2 | gpt-6.2-sol | Revisa el pdf que se adjunto para verificar si se cumple con todo lo que se pide | Ninguno. Auditoría en el chat. |
| 3 | gpt-6.2-sol | hagamos la c100 y ademas crea un registro de prompts para todo lo ya implementado, de la misma manera que esta en los stages anteriores, puedes basarte en la carpeta donde estan los prompts de las carpetas anteriores | [Registro y primer reintento](#3-repetir-c100-y-completar-el-registro) |
| 4 | gpt-6.2-sol | Agregale mas memoria entonces, si quieres hasta 4g pero quiero que este todo listo | Cambio provisional en run-benchmark.ps1, revertido antes de cualquier commit. |
| 5 | gpt-6.2-sol | espera, si pide 512, hagamoslo solo con eso pero dice que tiene que pasar todas las pruebas o que tenemos que hacer que pase? | Se revirtió el cambio provisional. |
| 6 | gpt-6.2-sol | intenta hacer lo que pide el pdf, en caso de que no se cumpla, intenta hacer que al menos intenten pasar | [Reintento IPv4, verificación y dashboards](#4-mantener-el-heap-de-la-pauta-y-reintentar-la-aceptación) |
| 7 | gpt-6.2-sol | intenta solucionar lo de que no pasan, buscando como solucionarlo, en caso de que no pueda solucionarse, entrega un informe de porque para que el profesor lo revise | [Diagnóstico, parches e informe](#5-diagnosticar-el-fallo-de-c100) |
| 8 | gpt-6.2-sol | ya cumple con todo lo que se pide en el pdf | Ninguno. Revisión de pendientes en el chat. |
| 9 | gpt-6.2-sol | intenta realizarlo | [Serie completa con ajustes comunes](#6-repetir-la-serie-con-ajustes-compartidos) |
| 10 | gpt-6.2-sol | ahora ya esta todo listo, los commits, prompts y cosas que se piden | Ninguno. Resumen en el chat. |
| 11 | gpt-6.2-sol | entonces haz lo que pide la pauta | [Reconstrucción en JMeter y verificación del baseline](#7-reconstruir-el-plan-en-la-interfaz) |
| 12 | gpt-6.2-sol | dejalo así, solo deja todo bien tal cual lo pide la rubrica pero en el repositorio | [Consolidar el informe y el estado de la rúbrica](#8-consolidar-la-entrega-en-el-repositorio) |

## 1. Continuar el Stage 4

**Modelo registrado** — GPT-6 Luna

**Mensaje literal del usuario**

> Ahora vamos con el stage 4, de la misma forma que hicimos el anterior

### 1.1. Preparar el entorno y los datos

**Prompt de trabajo reconstruido**

~~~text
Continúa desde el cierre de Stage 3. Lee refactor.stage-4.pdf como especificación del proyecto.
Usa Temurin JDK 21 y el Gradle Wrapper. Conserva Java release 21 y fija -Xms512m -Xmx512m.
Agrega seedBench y una base SQLite de benchmark que contenga 10.000 libros, 1.000 miembros,
5.000 préstamos con 1.000 vencidos y 1.000 reservas. Genera book-ids.csv para JMeter.
Lee DB_URL en App y conserva database.db para el uso normal. Excluye ambas bases de Git.
Verifica los conteos y crea un commit independiente.
~~~

**Archivos** — build.gradle, .gitignore, App.java, BenchmarkSeed.java y docs/bench/book-ids.csv.
**Commit** — bf2d013.

### 1.2. Diseñar el plan y medir el baseline

**Prompt de trabajo reconstruido**

~~~text
Antes de cambiar GET /books, mide la aplicación de Stage 3. Prepara un plan JMeter con
GET /books, GET /books/{id}, GET /members y GET /loans/overdue en el puerto 7070. Lee
los identificadores del CSV. Configura 60 segundos, arranque simultáneo de los hilos,
keep-alive y Accept-Encoding: gzip. Para ApacheBench usa 2.000 solicitudes medidas.
Ejecuta c1, c10, c50 y c100 con servidor fresco por nivel, calentamiento descartado y
tres repeticiones seriales por herramienta. Guarda JTL, estadísticas, salidas AB y logs.
Comprueba si el baseline ya devuelve gzip. Si un intento falla, conserva el diagnóstico.
~~~

**Archivos** — docs/bench/library.jmx, docs/bench/run-benchmark.ps1 y docs/bench/baseline/.
**Commits** — 409c43f y 6507983.

### 1.3. Implementar y verificar la paginación

**Prompt de trabajo reconstruido**

~~~text
Elige una sola técnica tras revisar el baseline. Aplica paginación con orden por ID,
LIMIT y OFFSET en SQLite. Cuenta el catálogo por separado. Devuelve items, page, size y
total. Usa page=1 y size=20 por defecto. Acepta size entre 1 y 100 y devuelve HTTP 400
ante parámetros inválidos. Adapta la interfaz a los primeros 100 libros y al total real.
Cubre valores por defecto, orden, segunda página, resultado vacío y entradas inválidas
con una prueba HTTP y SQLite en memoria. Ejecuta la suite completa con JDK 21.
~~~

**Archivos** — BookController.java, BookDao.java, BookService.java, Page.java, app.js y
BookPaginationTest.java. **Commit** — 43f27dd.

### 1.4. Medir el cambio y publicar el informe

**Prompt de trabajo reconstruido**

~~~text
Repite las mediciones con la paginación, la misma base y el heap de 512 MB.
Usa la fila GET /books del dashboard para p50, p95, p99, throughput y error rate.
Obtén bytes de las muestras exitosas. Evalúa el p95 mediano de c50 contra el umbral
del 20% y el rango del baseline. Registra los rechazos de conexión de c100 y el
agotamiento de memoria previo. Documenta el entorno, la comparación, las amenazas y
las dos gráficas. Actualiza la fila REST y la sección Performance del README.
Guarda el informe, la evidencia y la memoria del proyecto en commits pequeños y publica main.
~~~

**Archivos** — docs/bench/run-benchmark.ps1, docs/bench/after/, .gitignore, README.md,
docs/benchmark-stage-4.md, docs/bench/throughput.png, docs/bench/p95-latency.png,
docs/prompts-stage-4.md y docs/memory/CURRENT.md.
**Commits** — 05bb80e, fa8b661, c99891a, 3f174c2, eb65da8 y ce8ed06.

## 2. Auditar la entrega

**Modelo de ejecución** — gpt-6.2-sol

**Mensaje literal del usuario**

> Revisa el pdf que se adjunto para verificar si se cumple con todo lo que se pide

La revisión contrastó la definición de terminado y la rúbrica con el repositorio. Identificó faltantes
en c100, los dashboards, el formato del informe y la transcripción de prompts. La revisión se entregó
en el chat y no modificó archivos.

## 3. Repetir c100 y completar el registro

**Modelo de ejecución** — gpt-6.2-sol

**Mensaje literal del usuario**

> hagamos la c100 y ademas crea un registro de prompts para todo lo ya implementado, de la misma manera que esta en los stages anteriores, puedes basarte en la carpeta donde estan los prompts de las carpetas anteriores

**Prompt de trabajo reconstruido**

~~~text
Repite c100 con el baseline y la aplicación paginada en revisiones separadas.
Conserva la base benchmark, JDK 21, los 512 MB, las cuatro rutas y el arranque
simultáneo de 100 usuarios. Ejecuta los calentamientos y tres mediciones por
herramienta si el servidor permite completarlas. Aplica el criterio de 0% de
errores del PDF. Conserva JTL, resúmenes y salidas AB como evidencia, e identifica
cada ejecución inválida. Actualiza el informe y la memoria con el resultado observado.
Usa los apéndices previos para registrar en orden cada mensaje literal disponible,
las instrucciones técnicas reconstruidas y los archivos que cambiaron.
~~~

**Archivos** — docs/prompts-stage-4.md, docs/benchmark-stage-4.md, docs/memory/CURRENT.md y
la evidencia del reintento en docs/bench/.

## 4. Mantener el heap de la pauta y reintentar la aceptación

**Modelo de esta revisión** — gpt-6.2-sol

**Mensajes literales del usuario, en orden**

> Agregale mas memoria entonces, si quieres hasta 4g pero quiero que este todo listo

> espera, si pide 512, hagamoslo solo con eso pero dice que tiene que pasar todas las pruebas o que tenemos que hacer que pase?

> intenta hacer lo que pide el pdf, en caso de que no se cumpla, intenta hacer que al menos intenten pasar

**Trabajo realizado** — Se canceló el ensayo exploratorio con más memoria. El nuevo reintento conservó 512 MB, la
base de datos de benchmark, las cuatro rutas y el inicio simultáneo de 100 usuarios. Se probó IPv4 local
para aislar la resolución de localhost. Se corrigió el criterio de aceptación del runner, y se archivaron los
dashboards HTML y los rangos de las corridas válidas.

**Archivos** — docs/bench/run-benchmark.ps1, docs/bench/baseline/jmeter-dashboards.zip,
docs/bench/after/jmeter-dashboards.zip, docs/benchmark-stage-4.md, docs/prompts-stage-4.md,
docs/memory/CURRENT.md y la evidencia del reintento IPv4.

## 5. Diagnosticar el fallo de c100

**Modelo de esta revisión** — gpt-6.2-sol

**Mensaje literal del usuario**

> intenta solucionar lo de que no pasan, buscando como solucionarlo, en caso de que no pueda solucionarse, entrega un informe de porque para que el profesor lo revise

**Trabajo realizado** — Se reprodujeron y separaron los fallos de TCP, memoria y acceso a SQLite. Se probaron una
cola TCP mayor, el filtro de préstamos vencidos en SQL y un límite de trabajadores HTTP en copias aisladas.
Se conservaron los parches, los JTL y las capturas de hilos. El informe de revisión distingue los experimentos
de la serie oficial exigida por la pauta.

**Archivos** — docs/informe-c100-stage-4.md, docs/benchmark-stage-4.md, docs/prompts-stage-4.md,
docs/memory/CURRENT.md y la evidencia bajo docs/bench/.

## 6. Repetir la serie con ajustes compartidos

**Modelo de esta revisión** — gpt-6.2-sol

**Mensaje literal del usuario**

> intenta realizarlo

**Trabajo realizado** — Se repitió c100 en dos copias aisladas con la misma configuración de
Jetty, el mismo filtro de préstamos vencidos en SQL, los 100 usuarios de JMeter y el mismo heap
de 512 MB. Se hicieron tres mediciones por herramienta y versión, se excluyeron los
calentamientos y se separaron los resultados del baseline original.

**Archivos** — docs/informe-c100-stage-4.md, docs/benchmark-stage-4.md, docs/memory/CURRENT.md,
docs/prompts-stage-4.md y docs/bench/{baseline,after}/c100-common20/.

## 7. Reconstruir el plan en la interfaz

**Modelo de ejecución** — gpt-6.2-sol

**Mensaje literal del usuario**

> entonces haz lo que pide la pauta

**Trabajo realizado** — Se creó un Test Plan vacío en JMeter 5.6.3 y se añadió y configuró el Thread
Group desde la interfaz. Con Merge se incorporaron los componentes HTTP, CSV y listeners ya verificados.
El archivo resultante se guardó desde la interfaz y se verificó por CLI con la revisión original y
el límite de memoria de la pauta.

**Archivos** — docs/bench/library.jmx, docs/prompts-stage-4.md, docs/benchmark-stage-4.md,
docs/informe-c100-stage-4.md, docs/memory/CURRENT.md y los registros de la nueva verificación.

## 8. Consolidar la entrega en el repositorio

**Modelo de ejecución** — gpt-6.2-sol

**Mensaje literal del usuario**

> dejalo así, solo deja todo bien tal cual lo pide la rubrica pero en el repositorio

**Trabajo realizado** — Se contrastaron los archivos con la rúbrica y se corrigió el README para describir el resultado real de c100. Se actualizó el informe editable para destacar que el baseline original no pasó los calentamientos del plan guardado desde la GUI y que la comparación ajustada tuvo una regresión de p95. Se regeneró visualmente el PDF desde el informe y se guardó junto a su fuente Markdown en `docs/`. El apéndice se amplió con este mensaje literal.

**Archivos** — README.md, docs/benchmark-stage-4.md, docs/informe-c100-stage-4.md, docs/informe-c100-stage-4.pdf, docs/prompts-stage-4.md y docs/memory/CURRENT.md.
