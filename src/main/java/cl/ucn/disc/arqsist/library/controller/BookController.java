/*
 * Copyright (c) 2026. Arquitectura de Sistemas, DISC, UCN, Antofagasta.
 */
package cl.ucn.disc.arqsist.library.controller;

import cl.ucn.disc.arqsist.library.model.Book;
import cl.ucn.disc.arqsist.library.service.BookService;
import io.javalin.http.Context;
import io.javalin.config.JavalinConfig;

/** HTTP controller for catalog operations. */
public final class BookController {

    /** Service that owns book catalog and inventory operations. */
    private final BookService service;

    /**
     * Creates a controller backed by the given service.
     *
     * @param service the book service
     */
    public BookController(BookService service) {
        this.service = service;
    }

    /**
     * Registers the book routes.
     *
     * @param config the Javalin configuration
     */
    public void register(JavalinConfig config) {
        config.routes.get("/books", ctx -> {
            int page = intParam(ctx, "page", 1);
            int size = intParam(ctx, "size", 20);
            ctx.json(service.listPage(page, size));
        });
        config.routes.get("/books/{id}", ctx -> ctx.json(service.findById(Integer.parseInt(ctx.pathParam("id")))));
        config.routes.post("/books", ctx -> ctx.json(service.create(ctx.bodyAsClass(Book.class))));
    }

    /** Parses an optional integer query parameter. */
    private static int intParam(Context ctx, String name, int defaultValue) {
        String value = ctx.queryParam(name);
        return value == null ? defaultValue : Integer.parseInt(value);
    }
}
