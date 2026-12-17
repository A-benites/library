# Project current state

## Runtime and build

- Project Library targets Java 21. The verified runtime is Temurin 21.0.4+7-LTS at `C:\Users\amirb\jdk-21`.
- Gradle Wrapper is 9.7.1. The Stage 4 build and tests passed using that JDK; `App.class` has class-file major version 65.
- The application benchmark runs with `-Xms512m -Xmx512m` and listens on port 7070.

## Stage 4 decision and implementation

- Stage 4 selected exactly one technique: database pagination for `GET /books`. Baseline Javalin already compressed
  responses with gzip, so compression was not selected. In-process caching remains unimplemented.
- The endpoint defaults to `page=1`, `size=20`, limits size to 100, orders by ID, returns `items/page/size/total`,
  and responds 400 to invalid query parameters. The frontend requests at most 100 books and displays the total count.
- `BenchmarkSeed` creates the dedicated ignored `database-bench.db` and `docs/bench/book-ids.csv`; do not use or
  overwrite the user's `database.db`.

## Benchmark outcome

- Host: Windows 11 Home build 26300, AMD Ryzen 7 4800H, 8 cores / 16 logical CPUs, 35.4 GiB RAM.
- Dataset: 10,000 books, 1,000 members, 5,000 loans (1,000 overdue), and 1,000 reservations.
- Primary metric: JMeter `GET /books` p95 at concurrency 50, median of three runs. It changed from 6,191.75 ms to
  106 ms (98.29% lower); the 6,085.75 ms improvement is above the 1,306 ms baseline run spread and the 20% target.
- Median response bytes changed from 83,057 to 463. All measured c1/c10/c50 after JMeter runs had zero errors.
- Baseline c100 is invalid because Jackson exhausted the fixed 512 MB heap serializing the unpaginated catalog.
  After c100 completed, but its three `GET /books` error rates were 23%, 8%, and 13.5% (connection refused); report
  those values and do not present c100 as a clean before/after comparison.
- Full results, raw JTLs, run summaries, limitations, and charts are in `docs/benchmark-stage-4.md` and
  `docs/bench/`.

## Validation and next step

- Verified with `.\gradlew.bat test build installDist` and a forced rerun `.\gradlew.bat test --rerun-tasks` under JDK 21.
- `docs/prompts-stage-4.md` records the detailed Stage 4 prompt, requested model name, changed files, and small commits.
- Keep `.idea/`, `jmeter.log`, `database.db`, and
  `database-bench.db*` out of version control.

## c100 recheck, 2026-12-03

- Baseline JMeter failed all three measured runs (27.00%, 36.50%, 28.25% global errors). The fixed heap
  again produced an OOM during ApacheBench warm-up. One measured ApacheBench run passed at 5.03 req/s.
  A prolonged interruption invalidated the next run.
- The paginated recheck had 36.00% global errors in its measured attempt (44 refused book requests and
  100 overdue-loan response timeouts). It does not qualify for the PDF's zero-error requirement.
- The Stage 4 appendix preserves the available user messages verbatim and labels the technical prompts reconstructed
  from Git and the specification. The c50 acceptance result remains valid.

## IPv4 c100 diagnostic at 512 MB

- Three measured baseline JMeter runs returned 11.75%, 35.50%, and 37.00% global errors. Three measured
  paginated runs returned 37.00%, 36.50%, and 35.75%. All were rejected by the PDF criterion.
- Both stages used the same existing database, 100 threads, no ramp-up, and the required 512 MB.
  Direct IPv4 did not resolve the refused connections or the mixed-load response timeouts.
- Original measured HTML dashboards are archived by stage. The runner now rejects JMeter results
  with any errors and leaves rejected attempts under its temporary evidence directory.

## Diagnóstico de la causa de c100

- En la versión paginada, una cola TCP de 256 eliminó los rechazos en una corrida. Los 100 errores restantes
  fueron tiempos de espera de /loans/overdue. La captura mostró 99 de 100 trabajadores de esa ruta esperando
  el monitor de la misma conexión SQLite.
- La cola de 256 más el filtro de préstamos vencidos en SQL obtuvo 800 muestras sin errores en una corrida
  exploratoria a 512 MB. Los cambios se probaron en copias aisladas. La serie oficial de c100 sigue pendiente.
- El informe para revisión docente está en docs/informe-c100-stage-4.md.

- In the unpaginated experimental build, the run with fewer HTTP workers recorded no OOM but still gave
  53/533 HTTP connection closures. Extending the connector idle timeout reproduced heap exhaustion in
  ApacheBench warm-up. The original baseline c100 remains unqualified.

## Shared experimental c100 configuration

- Both variants completed 3 JMeter and 3 ApacheBench measurements at c100 with zero errors and
  512 MB. Both had a TCP backlog of 256, a 20-thread HTTP pool, a 120-second listener idle timeout,
  and an SQL filter for overdue loans. The original Stage 3 c100 result remains a separate record.
- The adjusted c100 comparison had lower p50 and response bytes after pagination, but its p95
  rose from 31,078.05 ms to 40,879 ms. See docs/informe-c100-stage-4.md for the evidence and caveats.

## GUI plan recheck

- The JMX was rebuilt with a new GUI-created Thread Group and merged sampler, configuration, and listener
  components. It was saved by JMeter 5.6.3.
- The unmodified baseline at c100 rejected three warm-ups at 512 MB (8.25%, 15.75%, 9.25%). The complete
  zero-error c100 series remains available as a shared-configuration experiment.

## Repository delivery status, 2026-12-03

- The Stage 4 README and benchmark report now state that the unchanged baseline has no valid three-run c100 series. The latest GUI-plan recheck rejected its three warm-ups at 8.25%, 15.75%, and 9.25% global errors.
- The c100 comparison with shared experimental server/SQL settings completed 12 measured runs with zero errors, but pagination increased p95 by 31.5%; it remains diagnostic and does not replace the Stage 3 baseline.
- The instructor report is available in the repository as `docs/informe-c100-stage-4.md` and `docs/informe-c100-stage-4.pdf`. The PDF was regenerated from the editable source and visually checked.
- The strict c100 rubric item remains incomplete; the report preserves the failed attempts and supporting evidence. This closeout changed documentation only; application code, JDK, and 512 MB heap settings were left as measured.
- The latest user message and changed-file list are recorded as prompt 12 in `docs/prompts-stage-4.md`.

## Stage 5 delivery, 2026-12-17

- Added C4 context, container, and component diagrams in `docs/c4-stage-5.md`. All three rendered with PlantUML 1.2025.10.
- Added `Dockerfile`, `.dockerignore`, and `docker-compose.yaml`. The runtime uses a Temurin 21 JRE generated with `jlink` on Ubuntu 22.04. The full Temurin JRE base exceeded the image size target.
- `App` reads `DB_PATH` and `GRPC_BIND_HOST`. `MemberClientApp` reads `GRPC_TARGET_HOST`. The earlier `DB_URL` benchmark setting remains supported when `DB_PATH` is absent.
- The JDK 21 build passed. All 12 Compose acceptance cases passed. The image was 341 MB, and the container ran as UID 10001. The stop took 1.57 seconds.
- The default Gradle server and client also ran in a temporary directory. The test containers and their volume were removed.
- `docs/prompts-stage-5.md` preserves the user's exact message and lists the changed files. The model is recorded as GPT-6 because the variant ID was not exposed.
