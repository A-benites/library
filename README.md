# Project Library: The Monolith

## Introduction

Project Library is a small library management system you run in your browser. It keeps track of the books in the
collection, the members who borrow them, and the loans and reservations that connect the two.

As a user you can:

- Browse the catalog of books and add new titles.
- Register members.
- Check out a book to a member and return it when they're done.
- Reserve a book and fulfill the reservation once a copy is available.
- See which loans are overdue and what late fees apply.

Everything runs in a single web app backed by a local SQLite database. The only prerequisite is Java 21 or newer;
Gradle dependencies are downloaded automatically by the wrapper.

## Using the app

The browser UI is a single page with four tabs. Each tab has a small form at the top to create records, and a table
below that lists what already exists.

| Tab              | What you can do                                                                                                                                    |
|------------------|----------------------------------------------------------------------------------------------------------------------------------------------------|
| **Books**        | Add a book (title, author, ISBN, number of copies) and see total vs. available copies.                                                             |
| **Members**      | Register a member (name, email).                                                                                                                   |
| **Loans**        | Check out a book to a member by their IDs; return a loan with its **Return** button. The table shows due date, return status, and any overdue fee. |
| **Reservations** | Reserve a book by member and book IDs; turn a reservation into a loan with **Fulfill**.                                                            |

The page is plain HTML + Bulma CSS + a single `app.js`. It calls the same REST endpoints documented below and re-renders
the tables after each action, so there is no build step for the frontend.

## Stack

- **Backend**: [Javalin](https://javalin.io) 7 (Jetty 12)
- **Database**: SQLite (via `org.xerial:sqlite-jdbc`)
- **ORM**: [ORMLite](https://ormlite.com) 6.1
- **JSON**: [Jackson](https://github.com/FasterXML/jackson-databind)
- **Frontend**: [Bulma](https://bulma.io) CSS (CDN) + vanilla JavaScript
- **Build**: Gradle (`application` plugin)

## Architecture

A classic **monolith** with a layered structure. Requests flow one-way down the stack:

```
controller ──▶ service ──▶ dao ──▶ model (persisted via ORMLite)
```

| Layer      | Package         | Responsibility                                         |
|------------|-----------------|--------------------------------------------------------|
| Controller | `...controller` | HTTP routes, JSON (de)serialization, status codes      |
| Service    | `...service`    | Business rules (checkout, returns, fees, reservations) |
| DAO        | `...dao`        | ORMLite CRUD wrappers                                  |
| Model      | `...model`      | Domain entities mapped to SQLite tables                |
| Database   | `...db`         | Connection source, table creation, seed data           |

Wiring is done manually in `App.main`: DAOs → services → controllers, then each controller registers its own routes on a
shared `Javalin` instance. Static files in `src/main/resources/public` are served at `/`. A class diagram lives in
`docs/class-diagram.puml`.

## Project structure

```
src/main/java/cl/ucn/disc/arqsist/library/
├── App.java                      # entry point & manual DI wiring
├── controller/                   # Javalin route handlers
├── service/                      # business logic
├── dao/                          # ORMLite DAO wrappers
├── db/Database.java              # connection, tables, seeding
└── model/                        # Book, Member, Loan, Reservation
src/main/resources/public/        # static frontend (index.html, app.js)
src/test/java/...                 # JUnit 5 tests
docs/class-diagram.puml           # PlantUML class diagram
```

## Domain

- **Book** — `title`, `author`, `isbn`, `totalCopies`, `availableCopies`.
- **Member** — `name`, `email`.
- **Loan** — links a member to a book with `loanDate`, `dueDate`, `returnDate`, `returned`, `overdueFee`.
- **Reservation** — links a member to a book with `reservedAt`, `fulfilled`.

### Business rules:

- Checkout decrements `availableCopies` and sets a due date.
- Returning a loan increments `availableCopies`; overdue returns accrue a fee of 1.0 per day past due.
- A reservation can later be *fulfilled*, turning it into a loan.

## Run

### Prerequisites

You need a JDK version 21 or newer. Gradle does not need to be installed separately because the project includes the
Gradle Wrapper.

On Windows:

1. Install a JDK 21 or newer, for example from [Adoptium](https://adoptium.net/) or
   [Oracle](https://www.oracle.com/java/technologies/downloads/).
2. Find the JDK installation directory. It is usually similar to
   `C:\Program Files\Java\jdk-21` or `C:\Program Files\Eclipse Adoptium\jdk-21...`.
3. Open **PowerShell as the current user** and set `JAVA_HOME`, replacing the path with the directory found in the
   previous step:

```powershell
[Environment]::SetEnvironmentVariable("JAVA_HOME", "C:\Program Files\Java\jdk-21", "User")
```

4. Close PowerShell and open a new PowerShell window so that the environment variables are reloaded.
5. Verify the installation:

```powershell
$env:JAVA_HOME
& "$env:JAVA_HOME\bin\java.exe" -version
```

The first command must print the JDK directory and the second must report version 21 or newer. This checks the JDK in
`JAVA_HOME` directly, even if another Java version appears earlier on `PATH`.

On Linux or macOS, install JDK 21 or newer and configure `JAVA_HOME` according to the operating system. Verify it with
`echo $JAVA_HOME` and `"$JAVA_HOME/bin/java" -version`.

### Start the application

Then run the wrapper for your operating system:

Windows PowerShell:

```powershell
.\gradlew.bat run
```

Linux/macOS:

```bash
./gradlew run
```

Then open http://localhost:7070

The SQLite database file `database.db` is created in the project directory on first run and seeded with books, members,
loans, and a reservation. Open the application at http://localhost:7070.

## REST API

| Method | Path                         | Description                                     |
|--------|------------------------------|-------------------------------------------------|
| GET    | `/books`                     | List a page (`?page=1&size=20`; size 1–100) |
| POST   | `/books`                     | Add a book `{title, author, isbn, totalCopies}` |
| GET    | `/books/{id}`                | Get one book                                    |
| GET    | `/members`                   | List all members                                |
| POST   | `/members`                   | Register a member `{name, email}`               |
| GET    | `/loans`                     | List all loans                                  |
| POST   | `/loans`                     | Checkout `?memberId=&bookId=`                   |
| POST   | `/loans/{id}/return`         | Return a loan                                   |
| GET    | `/loans/overdue`             | List overdue loans                              |
| GET    | `/reservations`              | List all reservations                           |
| POST   | `/reservations`              | Reserve `?memberId=&bookId=`                    |
| POST   | `/reservations/{id}/fulfill` | Fulfill a reservation                           |

### Notes & examples

All responses are JSON. `POST` bodies are JSON; loan/reservation creation passes the IDs as query parameters instead of
a body.

Add a book:

```bash
curl -X POST http://localhost:7070/books \
  -H "Content-Type: application/json" \
  -d '{"title":"Clean Architecture","author":"Robert C. Martin","isbn":"9780134494166","totalCopies":2}'
```

Check out book `1` to member `1`:

```bash
curl -X POST "http://localhost:7070/loans?memberId=1&bookId=1"
```

Return loan `1`:

```bash
curl -X POST http://localhost:7070/loans/1/return
```

List overdue loans:

```bash
curl http://localhost:7070/loans/overdue
```

Reserve and then fulfill a reservation:

```bash
curl -X POST "http://localhost:7070/reservations?memberId=1&bookId=1"
curl -X POST http://localhost:7070/reservations/1/fulfill
```

## Performance (Stage 4)

`GET /books` returns a JSON page with `items`, `page`, `size`, and `total`. The page number is one-based; `page`
defaults to `1`, `size` defaults to `20`, and `size` is limited to 1–100. For example:

```bash
curl "http://localhost:7070/books?page=2&size=50"
```

The Stage 4 plan covers concurrency 1, 10, 50, and 100. Three zero-error before/after JMeter measurements are
available at c1, c10, and c50. The original baseline did not produce a valid c100 series: with the GUI-saved plan,
all three 512 MB warm-ups failed, so the runner correctly started no measured runs. A separate c100 experiment
completed 12 zero-error runs with common server and SQL adjustments, but its p95 became 31.5% worse after pagination;
that experiment is documented separately and does not replace the original baseline.

The plan and command-line orchestrator are in `docs/bench/library.jmx` and `docs/bench/run-benchmark.ps1`; seed the
dedicated benchmark database and CSV once with `.\gradlew.bat seedBench`. The benchmark database is separate from
`database.db`. JTL files and per-run JMeter statistics are retained under `docs/bench/baseline` and `docs/bench/after`.

See [the Stage 4 benchmark report](docs/benchmark-stage-4.md) for the environment, results, charts, limitations, and
reproduction commands. The [c100 instructor report (PDF)](docs/informe-c100-stage-4.pdf) and its
[editable Markdown source](docs/informe-c100-stage-4.md) explain the failed original baseline and the diagnostic
experiments.

## gRPC API

The member module is also available over gRPC. The server listens on `127.0.0.1:50051` and supports these RPCs:

| RPC | Request | Response | Description |
|-----|---------|----------|-------------|
| `RegisterMember` | `RegisterMemberRequest` | `MemberMessage` | Registers a member and returns it with its generated ID. |
| `ListMembers` | `ListMembersRequest` | `ListMembersReply` | Lists all members. |
| `GetMember` | `GetMemberRequest` | `MemberMessage` | Returns one member by ID. |
| `SearchMembers` | `SearchMembersRequest` | `ListMembersReply` | Finds names containing a case-insensitive literal fragment. |

The protocol contract is `src/main/proto/member.proto`. Gradle generates the Java messages and service classes under
`build/generated`; generated files are disposable and should not be committed.

Start the application in one terminal, then run the command-line client in another:

```bash
./gradlew run
./gradlew runClient --args="1 2"
```

The client first lists all members, then looks up each supplied ID. A missing ID or invalid argument is reported and
the client exits with status 1. The client applies a five-second deadline to every RPC. To check a missing ID, run
`./gradlew runClient --args="9999"` while the server is running.

By default, the gRPC server binds to loopback and uses plaintext transport without authentication or TLS. It is intended for
local development and lab use.

## Docker

Build and start the services with the following command.

```bash
docker compose up -d --build
```

View the library logs with the following command.

```bash
docker compose logs -f library
```

Stop the services with the following command.

```bash
docker compose down
```

Open `http://localhost:7070` in your browser. Run the member client with optional member IDs.

```bash
docker compose run --rm member-client 1 2
```

The `library-data` volume stores the SQLite database. The volume survives `docker compose down`.

To delete the volume and its data, run the following command.

```bash
docker compose down -v
```

The application accepts these environment variables.

| Variable | Default | Purpose |
|---|---|---|
| `DB_PATH` | `database.db` | SQLite file path |
| `GRPC_BIND_HOST` | `127.0.0.1` | Server bind address |
| `GRPC_TARGET_HOST` | `127.0.0.1` | Client server address |

Compose sets the database path to `/data/database.db` and the server address to `0.0.0.0` inside the container.
The gRPC host port binds to `127.0.0.1` only. The gRPC service has no TLS or authentication.

Image size measured with `docker image ls library:stage5` is 391 MB.
The runtime copies the official Temurin 21 JRE onto Ubuntu 22.04, excluding optional Java class-sharing archives.

See the [C4 diagrams](docs/c4-stage-5.md) and [Stage 5 prompt log](docs/prompts-stage-5.md).

## Build & tests

```bash
./gradlew build
```

On Windows, use `.\gradlew.bat build`.

---
&copy; 2026 Diego Urrutia-Astorga, Arquitectura de Software, Universidad Católica del Norte.
