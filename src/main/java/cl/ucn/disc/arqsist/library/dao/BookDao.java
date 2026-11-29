/*
 * Copyright (c) 2026. Arquitectura de Sistemas, DISC, UCN, Antofagasta.
 */
package cl.ucn.disc.arqsist.library.dao;

import cl.ucn.disc.arqsist.library.model.Book;
import com.j256.ormlite.support.ConnectionSource;

import java.sql.SQLException;
import java.util.List;

/**
 * Data access object for {@link Book} entities.
 * <p>Inherits CRUD and transaction support from {@link BaseDao}.</p>
 */
public final class BookDao extends BaseDao<Book> {

    /**
     * Creates a new {@code BookDao}.
     *
     * @param connectionSource the active database connection source
     */
    public BookDao(ConnectionSource connectionSource) {
        super(connectionSource, Book.class);
    }

    /**
     * Returns one page of books ordered by their generated IDs.
     *
     * @param offset the number of rows to skip
     * @param limit the maximum number of rows to return
     * @return the requested page of books
     * @throws RuntimeException if the query fails
     */
    public List<Book> listPage(long offset, int limit) {
        try {
            return dao.queryBuilder()
                    .orderBy("id", true)
                    .limit((long) limit)
                    .offset(offset)
                    .query();
        } catch (SQLException e) {
            throw new RuntimeException("Error listing books", e);
        }
    }

    /**
     * Returns the number of books in the catalog.
     *
     * @return the total number of rows
     * @throws RuntimeException if the count query fails
     */
    public long count() {
        try {
            return dao.countOf();
        } catch (SQLException e) {
            throw new RuntimeException("Error counting books", e);
        }
    }
}
