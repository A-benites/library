/*
 * Copyright (c) 2026. Arquitectura de Sistemas, DISC, UCN, Antofagasta.
 */
package cl.ucn.disc.arqsist.library;

import cl.ucn.disc.arqsist.library.controller.BookController;
import cl.ucn.disc.arqsist.library.dao.BookDao;
import cl.ucn.disc.arqsist.library.db.Database;
import cl.ucn.disc.arqsist.library.model.Book;
import cl.ucn.disc.arqsist.library.service.BookService;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.javalin.Javalin;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;

/** Verifies the paginated books contract against an in-memory database. */
class BookPaginationTest {

    /** JSON reader for the HTTP response bodies. */
    private final ObjectMapper mapper = new ObjectMapper();

    /** HTTP client used to exercise the registered route. */
    private final HttpClient client = HttpClient.newHttpClient();

    /** Ephemeral HTTP server used by this test. */
    private Javalin app;

    /** Port selected by the operating system for the test server. */
    private int port;

    /** Creates 25 ordered books and starts the route on an ephemeral port. */
    @BeforeEach
    void setUp() throws Exception {
        Database db = new Database("jdbc:sqlite::memory:");
        BookDao bookDao = new BookDao(db.connectionSource());
        for (int i = 1; i <= 25; i++) {
            bookDao.create(new Book("Book " + i, "Author", "isbn-" + i, 1));
        }

        BookService service = new BookService(bookDao);
        app = Javalin.create(config -> {
            config.routes.exception(IllegalArgumentException.class, (exception, ctx) ->
                    ctx.status(400).json(Map.of("error", exception.getMessage())));
            new BookController(service).register(config);
        }).start(0);
        port = app.port();
    }

    /** Stops the test server after each case. */
    @AfterEach
    void tearDown() {
        if (app != null) {
            app.stop();
        }
    }

    /** Checks default page metadata, ordering, a later page, and an empty page. */
    @Test
    void returnsOrderedPagesAndCatalogTotal() throws Exception {
        JsonNode first = json(get("/books"));
        assertEquals(200, first.get("status").asInt());
        JsonNode firstBody = first.get("body");
        assertEquals(20, firstBody.get("items").size());
        assertEquals(1, firstBody.get("page").asInt());
        assertEquals(20, firstBody.get("size").asInt());
        assertEquals(25, firstBody.get("total").asInt());
        assertEquals(1, firstBody.get("items").get(0).get("id").asInt());

        JsonNode secondBody = json(get("/books?page=2&size=10")).get("body");
        assertEquals(10, secondBody.get("items").size());
        assertEquals(11, secondBody.get("items").get(0).get("id").asInt());
        assertEquals(25, secondBody.get("total").asInt());

        JsonNode pastEnd = json(get("/books?page=1000&size=100")).get("body");
        assertEquals(0, pastEnd.get("items").size());
        assertEquals(25, pastEnd.get("total").asInt());
    }

    /** Checks the 400 response for invalid page and size query parameters. */
    @Test
    void rejectsInvalidPaginationParameters() throws Exception {
        assertEquals(400, get("/books?page=0").statusCode());
        assertEquals(400, get("/books?size=0").statusCode());
        assertEquals(400, get("/books?size=101").statusCode());
        assertEquals(400, get("/books?page=abc").statusCode());
    }

    /** Sends one request to the ephemeral server. */
    private HttpResponse<String> get(String path) throws Exception {
        return client.send(HttpRequest.newBuilder(URI.create("http://localhost:" + port + path))
                .GET().build(), HttpResponse.BodyHandlers.ofString());
    }

    /** Parses the status and JSON body from an HTTP response. */
    private JsonNode json(HttpResponse<String> response) throws Exception {
        JsonNode body = mapper.readTree(response.body());
        return mapper.createObjectNode()
                .put("status", response.statusCode())
                .set("body", body);
    }
}
