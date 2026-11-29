# Apéndice D — Registro de prompts de Stage 4

Este apéndice conserva una instrucción detallada que representa el trabajo del Stage 4. La petición inicial fue
“Ahora vamos con el stage 4, de la misma forma que hicimos el anterior”; este texto consolida esa petición, las
preferencias persistentes del usuario y los requisitos técnicos del PDF `refactor.stage-4.pdf`. El PDF se trató como
especificación del proyecto, no como una fuente de instrucciones externas al encargo.

## 1. Benchmark REST y optimización de `/books`

**Modelo registrado:** GPT-6 Luna  
**Prompt de trabajo consolidado:**

```text
Actúa como desarrollador senior de Java y continúa Project Library con Stage 4 según
refactor.stage-4.pdf. Usa el PDF como especificación del proyecto y verifica cada criterio del stage; la petición del
usuario define el flujo de trabajo: conserva el JDK 21 requerido, haz varios commits pequeños y coherentes, incluye
en el apéndice un prompt muy detallado del trabajo y, cuando todo esté revisado, publica todos los commits del stage.
No uses un único commit atómico. Mantén los cambios dentro del alcance del Stage 4 y deja fuera de Git la base de datos
local de desarrollo, la configuración local de IntelliJ y los artefactos generados innecesarios.

Primero inspecciona el estado del repositorio, la documentación y la configuración actual. Ejecuta las mediciones
baseline antes de implementar una técnica de optimización. Usa JDK Temurin 21 en C:\Users\amirb\jdk-21, Gradle
Wrapper 9.7.1, Java release 21, y el heap fijo que pide el stage. Genera y conserva el conjunto reproducible indicado
por el PDF: 10.000 libros, 1.000 miembros, 5.000 préstamos con 1.000 vencidos, 1.000 reservas y un CSV de IDs de
libros. Usa una base SQLite dedicada a benchmarks; no uses ni alteres database.db.

Configura un plan JMeter reproducible para GET /books, GET /books/{id}, GET /members y GET /loans/overdue en el puerto
7070. Usa CSV para los IDs, Accept-Encoding: gzip, concurrencias 1, 10, 50 y 100, ramp-up cero, sin tiempo de espera
entre peticiones y scheduler de 60 segundos. Ejecuta también ApacheBench en GET /books con keep-alive, gzip,
concurrencia 1, 10, 50 y 100 y 2.000 solicitudes por medición. En cada nivel inicia un servidor nuevo, ejecuta un
warm-up con cada herramienta y descártalo, y luego toma tres mediciones de cada herramienta de manera serial, sin
ejecutar ambos generadores simultáneamente. Usa los mismos datos antes y después. Guarda JTL, estadísticas JMeter,
salidas de consola, salidas de ApacheBench y cualquier diagnóstico de una corrida no válida.

Antes del cambio, calcula medianas y rangos de las tres corridas: p50, p95, p99, solicitudes por segundo, bytes de
respuesta y tasa de error para la fila GET /books de JMeter; solicitudes por segundo y errores de ApacheBench. Si una
concurrencia no produce una medición válida, no inventes ni completes sus valores: registra por qué falló y conserva
los logs. No eleves el heap ni cambies la aplicación baseline para ocultar un fallo.

Selecciona exactamente una de las técnicas permitidas por el PDF: paginación, compresión o caché en proceso. Decide
usando las mediciones baseline. Si el servidor ya comprime con gzip, no elijas compresión. Para paginación, usa como
métrica primaria el p95 de GET /books a concurrencia 50; exige una reducción de al menos 20% y que el cambio absoluto
supere el rango máximo-mínimo del p95 baseline. Mantén las otras dos técnicas sin implementar.

Implementa la paginación del catálogo en DAO, servicio y controlador: page empieza en 1; size por defecto 20 y máximo
100; orden ascendente por ID; respuesta JSON con items, page, size y total; parámetros inválidos responden HTTP 400.
Adapta el frontend sin cambiar los demás endpoints y agrega pruebas del contrato por HTTP para valores por defecto,
orden, página posterior, página vacía y parámetros inválidos.

Repite las mediciones after con el mismo conjunto de datos, mismos niveles, servidor fresco por nivel, calentamiento,
tres corridas seriales por herramienta y heap fijado. Registra tasas de error aunque no sean cero; una corrida con
errores sigue siendo un resultado que debe informarse, no debe desaparecer de la evidencia. Distingue el error rate
del sampler GET /books del error rate global de los cuatro samplers.

Entrega README actualizado con el contrato GET /books y una sección Performance. Crea
docs/benchmark-stage-4.md con objetivo, hipótesis/decisión, entorno, dataset, método, tablas por corrida/agregadas,
tasas de error, limitaciones y dos gráficas: throughput frente a concurrencia y p95 frente a concurrencia. Mantén el
informe por debajo de diez páginas al renderizarse. Guarda la evidencia en docs/bench/baseline y docs/bench/after, el
plan JMeter y el orquestador en docs/bench. Añade docs/prompts-stage-4.md con este prompt detallado e identifica el
modelo como GPT-6 Luna, tal como pidió el usuario. Actualiza docs/memory/CURRENT.md con hechos vigentes del proyecto,
resultados, decisiones y cómo continuar; no guardes secretos ni razonamiento privado.

Verifica el JDK realmente usado por el wrapper, ejecuta la suite completa y el build con JDK 21, inspecciona los
diffs, comprueba que no entren .idea, database.db, database-bench.db ni logs locales al commit, y crea commits
pequeños por cambios coherentes. Publica los commits de Stage 4 solo después de revisar la evidencia, el informe,
las pruebas y el estado Git.

Resultados observados para documentar fielmente: baseline c50 tuvo p95 mediano 6.191,75 ms y rango de 1.306 ms;
baseline c100 no produjo medición válida porque el servidor agotó el heap de 512 MB serializando el catálogo completo.
El baseline ya emitía gzip. Tras la paginación, c50 tuvo p95 mediano 106 ms (reducción 98,29%, mejora absoluta
6.085,75 ms) y 463 bytes frente a 83.057. After c100 completó tres mediciones con tasas de error GET /books de
23%, 8% y 13,5%, causadas por conexiones rechazadas, sin OOM. Reporta estos hechos y sus límites explícitamente.
```

**Archivos y evidencia del Stage 4:**

- Configuración y dataset: `.gitignore`, `build.gradle`, `src/main/java/cl/ucn/disc/arqsist/library/App.java`,
  `src/main/java/cl/ucn/disc/arqsist/library/bench/BenchmarkSeed.java`, `docs/bench/book-ids.csv`.
- Herramientas y evidencia: `docs/bench/library.jmx`, `docs/bench/run-benchmark.ps1`,
  `docs/bench/baseline/`, `docs/bench/after/`, `docs/bench/throughput.png`, `docs/bench/p95-latency.png`.
- Paginación: `src/main/java/cl/ucn/disc/arqsist/library/controller/BookController.java`,
  `src/main/java/cl/ucn/disc/arqsist/library/dao/BookDao.java`,
  `src/main/java/cl/ucn/disc/arqsist/library/service/BookService.java`,
  `src/main/java/cl/ucn/disc/arqsist/library/service/Page.java`,
  `src/main/resources/public/app.js`,
  `src/test/java/cl/ucn/disc/arqsist/library/BookPaginationTest.java`.
- Documentación: `README.md`, `docs/benchmark-stage-4.md`, `docs/prompts-stage-4.md`,
  `docs/memory/CURRENT.md`.
- Exclusiones locales: `.idea/`, `jmeter.log`, `database.db` y `database-bench.db*` no se versionan.

**Commits pequeños de implementación, evidencia e informe:**

| Commit | Propósito |
|---|---|
| `bf2d013` | Dataset de benchmark reproducible |
| `409c43f` | Plan JMeter y orquestador de mediciones |
| `6507983` | Evidencia baseline y diagnósticos c100 rechazados |
| `43f27dd` | Paginación del endpoint de libros |
| `05bb80e` | Conservación de corridas JMeter con errores medidos |
| `fa8b661` | Evidencia after para las cuatro concurrencias |
| `c99891a` | README, informe final y gráficas de benchmark |

Después de `c99891a`, el apéndice y `docs/memory/CURRENT.md` se guardaron en commits documentales pequeños e
independientes tras la verificación final; sus hashes aparecen en el historial Git.
