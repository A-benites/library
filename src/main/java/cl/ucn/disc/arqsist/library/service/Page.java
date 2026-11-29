/*
 * Copyright (c) 2026. Arquitectura de Sistemas, DISC, UCN, Antofagasta.
 */
package cl.ucn.disc.arqsist.library.service;

import java.util.List;

/** One immutable page of results and its catalog metadata. */
public record Page<T>(List<T> items, int page, int size, long total) {

    /** Copies the result list so the page cannot be changed by its caller. */
    public Page {
        items = List.copyOf(items);
    }
}
