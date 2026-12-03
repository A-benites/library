# Stage 4 — REST benchmark and pagination

**Date:** 29 November 2026  
**Scope:** Compare the REST catalog endpoint before and after one performance change, using the Stage 4 benchmark plan.

## Result

The selected technique was **database pagination** for `GET /books`. At the primary load level, JMeter concurrency
50, the median of three p95 measurements fell from **6,191.75 ms to 106 ms**: a **98.29% reduction** (6,085.75 ms).
The baseline p95 spread was 1,306 ms, so the observed reduction exceeds both the Stage 4 threshold of 20% and the
baseline run-to-run spread. The median response body for this endpoint also fell from 83,057 to 463 bytes.

Compression was not selected because the unmodified Javalin server already returned gzip responses when the benchmark
sent `Accept-Encoding: gzip`. In-process caching remains unimplemented, so only pagination was added.

## Environment and dataset

| Component | Value |
|---|---|
| Operating system | Windows 11 Home, build 26300 |
| CPU | AMD Ryzen 7 4800H, 8 cores / 16 logical processors |
| Memory | 35.4 GiB RAM |
| Java | Eclipse Temurin 21.0.4+7-LTS (`C:\Users\amirb\jdk-21`) |
| Gradle | Wrapper 9.7.1; Java release 21 |
| HTTP application | Javalin 7.2.3, Jetty 12.1.12; port 7070 |
| Database | SQLite JDBC 3.53.4.0; same `database-bench.db` for baseline and after |
| Application heap | Fixed `-Xms512m -Xmx512m` |
| Load tools | Apache JMeter 5.6.3; ApacheBench 2.3 from Apache HTTP Server 2.4.71 (Win64) |

The benchmark database contains 10,000 books, 1,000 members, 5,000 loans (including 1,000 overdue loans), and 1,000
reservations. JMeter reads book IDs from `docs/bench/book-ids.csv`. The normal `database.db` is separate and was not
used or modified by the benchmark.

## Method

- ApacheBench requested `GET /books` with keep-alive (`-k`), gzip acceptance, 2,000 requests, and concurrency 1, 10,
  50, or 100.
- JMeter ran the four Stage 4 routes (`GET /books`, `GET /books/{id}`, `GET /members`, and `GET /loans/overdue`),
  using the CSV IDs, zero ramp-up, no think time, and a 60-second scheduled thread group. The results below report the
  `GET /books` sampler only.
- At each concurrency, the runner started a fresh application process, ran one warm-up with each tool, then performed
  three measured runs per tool. JMeter and ApacheBench were serialized; the same server and seeded database remained
  in place for the six measured runs at that level. The application was restarted before moving to the next level.
- The JMeter scheduler stops starting work after 60 seconds; requests already in flight drain afterward, so the
  console's elapsed time can exceed 60 seconds. The HTTP response timeout was raised from 30 to 120 seconds for the
  final plan to retain slow c100 samples. The valid baseline c1/c10/c50 p99 values were all below 8 seconds, so this
  timeout adjustment does not affect the primary c50 comparison.
- JMeter generated a JTL and dashboard for every run. The repository retains each JTL, the per-run
  `statistics.json`, and console output; ApacheBench text output is also retained. Complete HTML dashboards for the original measured runs are retained in the
  [baseline](bench/baseline/jmeter-dashboards.zip) and [after](bench/after/jmeter-dashboards.zip) ZIPs.
  Extract a ZIP and open a run's index.html.
- Table values are medians across the three runs. The charts show the median with the min–max run range. Percentiles
  are JMeter's p50, p95, and p99; throughput is sampler requests per second; bytes are median successful-sample
  response bytes. Error rate is reported separately and is for `GET /books` unless explicitly labeled global.

## JMeter results — `GET /books`

| Concurrency | Stage | p50 (ms) | p95 (ms) | p99 (ms) | Throughput (req/s) | Bytes | Errors |
|---:|---|---:|---:|---:|---:|---:|---:|
| 1 | Baseline | 31 | 37 | 42.1 | 6.459 | 83,057 | 0% |
| 1 | After | 1 | 2 | 3 | 7.140 | 463 | 0% |
| 10 | Baseline | 772.5 | 1,091.8 | 1,166.7 | 2.188 | 83,057 | 0% |
| 10 | After | 5 | 47 | 47 | 2.688 | 463 | 0% |
| 50 | Baseline | 4,203.5 | 6,191.75 | 7,024.79 | 2.433 | 83,057 | 0% |
| 50 | After | 25 | 106 | 106 | 3.317 | 463 | 0% |
| 100 | Baseline | No valid measurement | No valid measurement | No valid measurement | No valid measurement | — | OOM during warm-up |
| 100 | After | 76 | 171 | 174.98 | 3.945 | 463 | 13.5% median* |

\* The three after c100 `GET /books` error rates were 23%, 8%, and 13.5% (median 13.5%). Every failure in those JTLs
was a refused connection. The overall JMeter test error percentages were 5.75%, 2.00%, and 3.38%, because the test
contains four samplers. These c100 latency percentiles are therefore shown with their error rate and should not be
compared to the zero-error c50 primary metric.

At baseline c100, the server log records `OutOfMemoryError: Java heap space` while Jackson serialized the unpaginated
books response under the fixed 512 MB heap. Those attempts are preserved under `docs/bench/baseline/rejected-c100/`
and were excluded as invalid measurements. The heap was not increased, and the baseline implementation was not
changed before those attempts.

![JMeter throughput by concurrency](bench/throughput.png)

![JMeter p95 latency by concurrency](bench/p95-latency.png)

The baseline c100 point is absent from both charts because it has no valid measurement. The after c100 point is
annotated because its median `GET /books` error rate was nonzero.

### Ranges across valid runs

Each cell gives the minimum and maximum of the three measured runs. The table above gives their medians.

| Stage | Concurrency | p50 (ms) | p95 (ms) | p99 (ms) | Req/s | Bytes | Errors (%) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Baseline | 1 | 31–31 | 36–37 | 42–45 | 6.397–6.505 | 83,057–83,057 | 0–0 |
| Baseline | 10 | 675–810 | 937–1,167.4 | 1,041.2–1,917.95 | 2.104–2.314 | 83,057–83,057 | 0–0 |
| Baseline | 50 | 3,905–4,232 | 5,028.95–6,334.95 | 5,509.29–7,109.78 | 2.375–2.49 | 83,057–83,057 | 0–0 |
| After | 1 | 1–2 | 2–2 | 3–3 | 6.877–7.188 | 463–463 | 0–0 |
| After | 10 | 5–5 | 46–50 | 46–50 | 2.676–2.698 | 463–463 | 0–0 |
| After | 50 | 24–28.5 | 102–119 | 102–119 | 2.856–3.386 | 463–463 | 0–0 |

## ApacheBench results

| Concurrency | Baseline median req/s (min–max) | Baseline errors | After median req/s (min–max) | After errors |
|---:|---:|---:|---:|---:|
| 1 | 32.12 (32.12–32.18) | 0 | 1,302.36 (1,244.26–1,715.69) | 0 |
| 10 | 17.00 (16.45–17.18) | 0 | 3,485.42 (2,033.02–3,856.92) | 0 |
| 50 | 14.79 (14.72–15.50) | 0 | 2,684.98 (2,210.08–2,931.64) | 0 |
| 100 | No measured run; baseline server failed during JMeter warm-up | — | 2,669.55 (1,990.08–2,756.39) | 0 |

ApacheBench's per-second rate is not directly interchangeable with JMeter's sampler rate: the JMeter thread group
cycles over four routes, while ApacheBench repeatedly requests only `/books`.

## Change and acceptance

`GET /books` now accepts one-based `page` and `size` query parameters. Defaults are page 1 and size 20; size must be
between 1 and 100. The response contains `items`, `page`, `size`, and `total`. The DAO applies ascending-ID order,
limit, and offset in SQLite and counts catalog rows separately. Invalid values return HTTP 400. The browser requests
the first page of up to 100 books and uses `total` for the catalog count.

At the primary c50 load, p95 improved by **98.29%**, exceeding the 20% target. Its 6,085.75 ms absolute reduction is
greater than the baseline p95 range of 1,306 ms. The median JMeter throughput for `GET /books` increased 36.36%,
while the response body decreased 99.44%. All nine measured c1/c10/c50 after JMeter runs had zero errors. The c100
after measurements completed without heap exhaustion; their connection-refused errors are reported above.

Focused pagination tests cover default metadata, deterministic ordering, a later page, an empty page, and HTTP 400
for invalid query parameters. The full Gradle test suite and build passed with JDK 21.

## Architectural errors

| ID | Status |
|---|---|
| #19 — Missing baseline | Partial. The protocol and three valid runs at c1, c10, and c50 are recorded. c100 still lacks a valid series. |
| #20 — Unbounded book results | Closed by database pagination and its HTTP regression test. |
| #21 — No response compression | Not applicable to this baseline because it already negotiated gzip. |
| #22 — No read cache | Open. This stage implemented pagination. |

## Limitations and evidence

This is a single-machine benchmark in which the load generators and application share CPU, memory, and local SQLite
storage. Results describe this host and test plan; they do not predict production capacity. SQLite and the operating
system page cache remain warm within each concurrency group. The c100 after result has refused connections, and the
baseline c100 response could not be serialized within the fixed heap, so c100 is diagnostic rather than a clean
before/after comparison. Baseline and after runs were made on the same host, JDK, heap, database contents, route plan,
and compression header.

Raw evidence and reproducible tooling:

- Baseline: `docs/bench/baseline/` (JTL, JMeter statistics, console and ApacheBench output); rejected c100 diagnostics:
  `docs/bench/baseline/rejected-c100/`.
- After: `docs/bench/after/` (JTL, JMeter statistics, console and ApacheBench output).
- JMeter plan: `docs/bench/library.jmx`.
- Orchestrator: `docs/bench/run-benchmark.ps1`.
- Dataset IDs: `docs/bench/book-ids.csv`; task: `.\gradlew.bat seedBench`.

To rerun the after stage from a clean checkout, set `JAVA_HOME` to JDK 21, run `.\gradlew.bat build installDist seedBench`,
then invoke `.\docs\bench\run-benchmark.ps1 -Stage after -JMeterPath <path-to-jmeter.bat> -ApacheBenchPath <path-to-ab.exe>`.
For a valid baseline reproduction, use the pre-pagination revision `6507983` with a fresh benchmark database; preserve
the database across the baseline and after runs.

## c100 recheck — 3 December 2026

The recheck used the pre-pagination revision 409c43f and the paginated revision ce8ed06, built with Temurin 21.
Both used the same existing benchmark database, the same four JMeter samplers, 100 threads with no ramp-up,
and a fixed 512 MB application heap. Under the PDF's criterion, only runs with zero errors qualify.

| JMeter run | Global errors | GET /books errors | Status |
|---|---:|---:|---|
| Baseline 1 | 108/400 (27.00%) | 24/100 (24%) | Rejected |
| Baseline 2 | 146/400 (36.50%) | 46/100 (46%) | Rejected |
| Baseline 3 | 113/400 (28.25%) | 38/100 (38%) | Rejected |
| After, initial measured attempt | 144/400 (36.00%) | 44/100 (44%) | Rejected |

The baseline logged a Java heap OOM during ApacheBench warm-up. The JMeter runs recorded refused
connections on GET /books and response timeouts on GET /loans/overdue. The original c50 comparison is unchanged.

ApacheBench completed one valid baseline run (2,000 requests, zero failures, 5.03 req/s).
The second run was stopped after a prolonged interruption and the third was not started. The
paginated recheck produced one measured JMeter attempt, in addition to the three rejected
November measurements and the three successful November ApacheBench runs. Neither revision
has a complete, zero-error c100 JMeter series. The table above is diagnostic evidence.

- [Baseline recheck evidence](bench/baseline/c100-recheck-20261203/)
- [Paginated recheck evidence](bench/after/c100-recheck-20261203/)

### IPv4 isolation at the required heap

A diagnostic recheck used 127.0.0.1 for both load tools and kept 100 JMeter threads, zero ramp-up,
the four samplers, the existing database, and -Xms512m -Xmx512m. The benchmark plan committed
to the repository continues to default to localhost.

| Baseline JMeter run | Global errors | GET /books errors | GET /loans/overdue errors |
|---|---:|---:|---:|
| Warm-up | 42/400 (10.50%) | 42/100 | 0/100 |
| Measured 1 | 47/400 (11.75%) | 47/100 | 0/100 |
| Measured 2 | 142/400 (35.50%) | 42/100 | 100/100 |
| Measured 3 | 148/400 (37.00%) | 48/100 | 100/100 |

The baseline ApacheBench warm-up completed at 6.10 req/s. Its measured run was stopped when switching
to the paginated diagnostic. The paginated ApacheBench warm-up completed at 469.62 req/s. The earlier
ApacheBench measured runs remain the reference. These warm-ups are excluded from the report's medians.

| Paginated JMeter run | Global errors | GET /books errors | GET /loans/overdue errors |
|---|---:|---:|---:|
| Warm-up | 143/400 (35.75%) | 43/100 | 100/100 |
| Measured 1 | 148/400 (37.00%) | 48/100 | 100/100 |
| Measured 2 | 146/400 (36.50%) | 46/100 | 100/100 |
| Measured 3 | 143/400 (35.75%) | 43/100 | 100/100 |

All six measured IPv4 runs were rejected. Refused connections persisted with IPv4, and the
overdue-loan sampler reached its response timeout under mixed load. The c50 result is still the
primary comparison. See [baseline IPv4 evidence](bench/baseline/c100-ipv4-512m/) and
[paginated IPv4 evidence](bench/after/c100-ipv4-512m/).

## Follow-up diagnosis

The [instructor review report (PDF)](informe-c100-stage-4.pdf) and its [editable Markdown source](informe-c100-stage-4.md)
separate the baseline heap failure, initial TCP connection refusals, and SQLite contention. They link the experimental
patches, raw samples, and thread captures. Those experiments use the required 512 MB heap and do not replace the
original acceptance measurements.

## c100 with shared experimental settings

A separate c100 comparison used the required 512 MB and common HTTP and overdue-query settings.
Both revisions completed three JMeter and three ApacheBench measured runs without errors. The
adjusted catalog baseline had a median GET /books p95 of 31,078.05 ms, compared with 40,879 ms
after pagination. Median response bytes went from 83,057 to 463. This supplementary experiment
changes both revisions and does not replace the original Stage 3 baseline or the primary c50
result. See the [instructor report and complete evidence](informe-c100-stage-4.md#repetición-con-configuración-común-a-512-mb).

## GUI plan reconstruction and original baseline recheck

The current JMX was saved in JMeter 5.6.3 after creating the Thread Group and configuring its
load parameters in the GUI. The existing HTTP, CSV, and listener elements were incorporated
with Merge. The unmodified baseline at 512 MB rejected three c100 JMeter warm-ups with
8.25%, 15.75%, and 9.25% errors. Its [raw evidence](bench/baseline/c100-gui-plan/) is separate
from the zero-error runs with the shared experimental configuration.

The saved GUI plan passed a 60-second c10 command-line check on the paginated revision. The
[validation evidence](bench/after/gui-plan-check/) contains 220 zero-error samples across all four
routes, distinct detail IDs loaded via CSV, and the complete dashboard. This is a plan check.
