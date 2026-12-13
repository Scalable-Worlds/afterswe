CREATE TABLE authors (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  country TEXT,
  born INTEGER
);
CREATE TABLE books (
  id INTEGER PRIMARY KEY,
  title TEXT NOT NULL,
  author_id INTEGER REFERENCES authors(id),
  genre TEXT,
  year INTEGER,
  price REAL,
  pages INTEGER,
  in_stock INTEGER,
  isbn TEXT,
  summary TEXT,
  cover BLOB
);
CREATE TABLE loans (
  id INTEGER PRIMARY KEY,
  book_id INTEGER REFERENCES books(id),
  member TEXT,
  loaned_on TEXT,
  returned_on TEXT,
  fee REAL
);
CREATE VIEW available_books AS SELECT id, title FROM books WHERE in_stock = 1;

INSERT INTO authors VALUES
 (1, 'Ursula K. Le Guin', 'US', 1929),
 (2, 'Terry Pratchett', 'UK', 1948),
 (3, 'Carl Sagan', 'US', 1934),
 (4, 'Mary Beard', 'UK', 1955),
 (5, 'Wislawa Szymborska', 'PL', 1923),
 (6, 'Rachel Carson', 'US', 1907),
 (7, 'Anonymous', NULL, NULL),
 (8, 'Sylvia Earle', '', 1935);

INSERT INTO books VALUES
 (1, 'A Wizard of Earthsea', 1, 'fantasy', 1968, 8.99, 183, 1, '978-0547773742',
  'A young wizard on an island in the sea learns the true names of things and faces a shadow.', X'89504E47'),
 (2, 'The Left Hand of Darkness', 1, 'science fiction', 1969, 9.5, 304, 1, '978-0441478125',
  'An envoy visits a cold planet whose people have no fixed sex.', NULL),
 (3, 'The Dispossessed', 1, 'science fiction', 1974, NULL, 387, 0, '978-0061054884',
  'A physicist travels between two worlds, one rich and one anarchist.', NULL),
 (4, 'Guards! Guards!', 2, 'fantasy', 1989, 7.99, 416, 1, '978-0062225757',
  'The Night Watch of a city faces a dragon summoned by a secret society.', X'FFD8FFE0'),
 (5, 'Small Gods', 2, 'fantasy', 1992, 7.99, 400, 1, NULL,
  'A novice monk discovers that his god has become a small tortoise in the desert.', NULL),
 (6, 'Mort', 2, 'fantasy', 1987, 7.99, 272, 0, '978-0062225719',
  'Death takes an apprentice.', NULL),
 (7, 'Cosmos', 3, 'science', 1980, 12.0, 396, 1, '978-0345539434',
  'The stars, the planets and the cosmic ocean of space, and the history of science.', NULL),
 (8, 'Pale Blue Dot', 3, 'science', 1994, 11.5, 429, 1, '978-0345376596',
  'Earth seen from deep space; the future of humans among the stars.', NULL),
 (9, 'SPQR', 4, 'history', 2015, 14.0, 608, 1, '978-1631492228',
  'A history of ancient Rome from its founding to the third century.', NULL),
 (10, 'View with a Grain of Sand', 5, 'poetry', 1995, 10.0, 214, 0, '978-0156002165',
  '', NULL),
 (11, 'The Sea Around Us', 6, 'science', 1951, 9.99, 250, 1, '978-0195069976',
  'The ocean: the sea floor, tides, currents and islands; the sea as the origin of life.', X'47494638'),
 (12, 'Beowulf', 7, NULL, 1000, NULL, NULL, 1, NULL,
  'A hero fights the monster Grendel, then a dragon, across the sea.', NULL),
 (13, 'Sea Change', 8, 'science', 1995, 13.0, 320, NULL, '978-0345405463',
  'A diver tells of the deep ocean and why the sea needs protection.', NULL);

INSERT INTO loans VALUES
 (1, 1, 'alice', '2024-01-05', '2024-01-19', 0.0),
 (2, 4, 'bob', '2024-01-07', '2024-02-02', 1.5),
 (3, 7, 'alice', '2024-02-01', '2024-02-10', 0.0),
 (4, 9, 'carol', '2024-02-14', NULL, NULL),
 (5, 1, 'dave', '2024-03-03', '2024-03-20', 0.0),
 (6, 11, 'alice', '2024-03-15', '2024-04-30', 3.0),
 (7, 5, 'erin', '2024-04-02', '2024-04-09', 0.0),
 (8, 8, 'bob', '2024-04-20', NULL, NULL),
 (9, 13, 'carol', '2024-05-01', '2024-05-11', 0.0),
 (10, 2, 'alice', '2024-05-18', NULL, NULL),
 (11, 4, 'frank', '2024-06-01', '2024-06-02', 0.0),
 (12, 12, 'bob', '2024-06-10', '2024-06-24', 0.5);

-- Indexes and full-text indexes: the statements that sqlite-utils 4.2.2 runs for
--   create-index library.db books genre
--   create-index library.db books author_id -- -year
--   create-index library.db books isbn --unique --name idx_books_isbn_unique
--   create-index library.db loans member -- -loaned_on
--   enable-fts library.db books title summary
--   enable-fts library.db authors name --fts4
-- written out here, so that a change to sqlite-utils does not change the fixture.
CREATE INDEX "idx_books_genre"
    ON "books" ("genre");
CREATE INDEX "idx_books_author_id_year"
    ON "books" ("author_id", "year" desc);
CREATE UNIQUE INDEX "idx_books_isbn_unique"
    ON "books" ("isbn");
CREATE INDEX "idx_loans_member_loaned_on"
    ON "loans" ("member", "loaned_on" desc);
CREATE VIRTUAL TABLE "books_fts" USING FTS5 (
    "title", "summary",
    content="books"
);
INSERT INTO "books_fts" (rowid, "title", "summary")
    SELECT rowid, "title", "summary" FROM "books";
CREATE VIRTUAL TABLE "authors_fts" USING FTS4 (
    "name",
    content="authors"
);
INSERT INTO "authors_fts" (rowid, "name")
    SELECT rowid, "name" FROM "authors";
