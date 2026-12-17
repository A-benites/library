# Project Library C4 diagrams

## Level 1 Context

The library operator manages records in the browser. The client operator runs the member client. The client belongs to the library system because it ships with the project. SQLite also belongs to the system because the application owns its file. The browser retrieves styles from the two external CDNs.

```plantuml
@startuml
!include <C4/C4_Context>
!pragma layout smetana
title C4 Level 1 - Project Library context
Person(librarian, "Library operator", "Manages books, members, loans and reservations.")
Person(clientUser, "Client operator", "Runs the member command line client.")
System(library, "Project Library", "Manages the library catalog and lending records.")
System_Ext(bulma, "jsDelivr", "Delivers the browser's Bulma stylesheet.")
System_Ext(icons, "cdnjs", "Delivers the browser's Font Awesome stylesheet.")
Rel(librarian, library, "Manages library records")
Rel(clientUser, library, "Queries members")
Rel(library, bulma, "Loads UI styles through the browser")
Rel(library, icons, "Loads icons through the browser")
SHOW_LEGEND()
@enduml
```

## Level 2 Containers

The REST and gRPC servers share a JVM and database. This avoids a network call between services. A failure in the JVM can stop both servers. Javalin serves the browser files from the application classpath.

| C4 container | Compose service |
|---|---|
| Browser UI | None, runs in the user's browser |
| REST server | `library` |
| gRPC server | `library` |
| Library database | `library-data` volume |
| Member CLI | `member-client` with the `tools` profile |

```plantuml
@startuml
!include <C4/C4_Container>
!pragma layout smetana
title C4 Level 2 - Project Library containers
Person(librarian, "Library operator", "Manages library records.")
Person(clientUser, "Client operator", "Runs the member client.")
System_Ext(bulma, "jsDelivr", "Delivers Bulma CSS.")
System_Ext(icons, "cdnjs", "Delivers Font Awesome CSS.")
System_Boundary(library, "Project Library") {
  Container(browser, "Browser UI", "HTML and JavaScript", "Displays and manages library records.")
  Container(client, "Member CLI", "Java 21", "Runs member RPCs from the command line.")
  Container_Boundary(jvm, "Application JVM") {
    Container(rest, "REST server", "Java 21 / Javalin", "Serves static UI files and REST routes.")
    Container(grpc, "gRPC server", "Java 21 / gRPC Netty", "Exposes member RPCs.")
  }
  ContainerDb(db, "Library database", "SQLite", "Stores books, members, loans and reservations.")
}
Rel(librarian, browser, "Uses", "Browser UI")
Rel(clientUser, client, "Runs", "Command line")
Rel(browser, rest, "Loads UI and calls REST routes", "HTTP 7070 / JSON")
Rel(browser, bulma, "Loads stylesheet", "HTTPS 443")
Rel(browser, icons, "Loads icons", "HTTPS 443")
Rel(client, grpc, "Calls member RPCs", "gRPC 50051 / protobuf")
Rel(rest, db, "Reads and writes records", "JDBC / SQLite SQL")
Rel(grpc, db, "Reads and writes members", "JDBC / SQLite SQL")
SHOW_LEGEND()
@enduml
```

## Level 3 Components

The application has 15 components in this view. ReservationService has the most connections among the components shown. It has one incoming arrow and five outgoing arrows. LoanService and ReservationService read member data through MemberDao and book data through BookService and BookDao. ReservationService also reads loans through LoanDao. Database creates the schema and seed data at startup.

```plantuml
@startuml
!include <C4/C4_Component>
!pragma layout smetana
title C4 Level 3 - Library application components
Container(browser, "Browser UI", "HTML and JavaScript", "Calls REST routes.")
Container(client, "Member CLI", "Java 21", "Calls member RPCs.")
ContainerDb(db, "Library database", "SQLite", "Stores library records.")
Container_Boundary(app, "Library application JVM") {
  Component(books, "BookController", "Javalin handler", "Catalog routes.")
  Component(members, "MemberController", "Javalin handler", "Member routes.")
  Component(loans, "LoanController", "Javalin handler", "Loan routes.")
  Component(reservations, "ReservationController", "Javalin handler", "Reservation routes.")
  Component(adapter, "MemberGrpcService", "gRPC adapter", "Converts member RPCs.")
  Component(bookService, "BookService", "Java service", "Catalog and inventory.")
  Component(memberService, "MemberService", "Java service", "Member operations.")
  Component(loanService, "LoanService", "Java service", "Checkout and returns.")
  Component(reservationService, "ReservationService", "Java service", "Reservation operations.")
  Component(bookDao, "BookDao", "ORMLite DAO", "Persists books.")
  Component(memberDao, "MemberDao", "ORMLite DAO", "Persists members.")
  Component(loanDao, "LoanDao", "ORMLite DAO", "Persists loans.")
  Component(reservationDao, "ReservationDao", "ORMLite DAO", "Persists reservations.")
  Component(database, "Database", "ORMLite / JDBC", "Creates schema and seeds data.")
  Component(policy, "LoanPolicy", "Java domain policy", "Loan duration and daily fee.")
}
Rel(browser, books, "Calls routes", "HTTP 7070 / JSON")
Rel(browser, members, "Calls routes", "HTTP 7070 / JSON")
Rel(browser, loans, "Calls routes", "HTTP 7070 / JSON")
Rel(browser, reservations, "Calls routes", "HTTP 7070 / JSON")
Rel(client, adapter, "Calls member RPCs", "gRPC 50051 / protobuf")
Rel(books, bookService, "Calls", "Java method")
Rel(members, memberService, "Calls", "Java method")
Rel(loans, loanService, "Calls", "Java method")
Rel(reservations, reservationService, "Calls", "Java method")
Rel(adapter, memberService, "Calls", "Java method")
Rel(bookService, bookDao, "Calls", "Java method")
Rel(memberService, memberDao, "Calls", "Java method")
Rel(loanService, loanDao, "Calls", "Java method")
Rel(loanService, memberDao, "Calls", "Java method")
Rel(loanService, bookService, "Calls", "Java method")
Rel(loanService, policy, "Calls", "Java method")
Rel(reservationService, reservationDao, "Calls", "Java method")
Rel(reservationService, memberDao, "Calls", "Java method")
Rel(reservationService, loanDao, "Calls", "Java method")
Rel(reservationService, bookService, "Calls", "Java method")
Rel(reservationService, policy, "Calls", "Java method")
Rel(bookDao, db, "Accesses records or schema", "JDBC / SQLite SQL")
Rel(memberDao, db, "Accesses records or schema", "JDBC / SQLite SQL")
Rel(loanDao, db, "Accesses records or schema", "JDBC / SQLite SQL")
Rel(reservationDao, db, "Accesses records or schema", "JDBC / SQLite SQL")
Rel(database, db, "Accesses records or schema", "JDBC / SQLite SQL")
SHOW_LEGEND()
@enduml
```
