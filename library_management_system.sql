-- =====================================================================
-- LIBRARY MANAGEMENT SYSTEM: SQL PROJECT (PostgreSQL)
-- Run the sections in order. Section 2 (loading the CSVs) is manual.
-- =====================================================================


-- =====================================================================
-- SECTION 1: CREATE TABLES
-- =====================================================================
DROP TABLE IF EXISTS return_status CASCADE;
DROP TABLE IF EXISTS issued_status CASCADE;
DROP TABLE IF EXISTS books CASCADE;
DROP TABLE IF EXISTS members CASCADE;
DROP TABLE IF EXISTS employees CASCADE;
DROP TABLE IF EXISTS branch CASCADE;

CREATE TABLE branch
(
    branch_id      VARCHAR(10) PRIMARY KEY,
    manager_id     VARCHAR(10),
    branch_address VARCHAR(55),
    contact_no     VARCHAR(55)
);

CREATE TABLE employees
(
    emp_id    VARCHAR(10) PRIMARY KEY,
    emp_name  VARCHAR(25),
    position  VARCHAR(30),
    salary    INT,
    branch_id VARCHAR(15)   -- FK added in Section 3
);

CREATE TABLE books
(
    isbn         VARCHAR(30) PRIMARY KEY,
    book_title   VARCHAR(75),
    category     VARCHAR(20),
    rental_price FLOAT,
    status       VARCHAR(15),
    author       VARCHAR(25),
    publisher    VARCHAR(25)
);

CREATE TABLE members
(
    member_id      VARCHAR(5) PRIMARY KEY,
    member_name    VARCHAR(20),
    member_address VARCHAR(20),
    reg_date       DATE
);

CREATE TABLE issued_status
(
    issued_id        VARCHAR(10) PRIMARY KEY,
    issued_member_id VARCHAR(20),
    issued_book_name VARCHAR(75),
    issued_date      DATE,
    issued_book_isbn VARCHAR(25),
    issued_emp_id    VARCHAR(10)
);

CREATE TABLE return_status
(
    return_id        VARCHAR(10) PRIMARY KEY,
    issued_id        VARCHAR(20),
    return_book_name VARCHAR(75),
    return_date      DATE,
    return_book_isbn VARCHAR(25),
    book_quality     VARCHAR(15) DEFAULT 'Good'   -- used by Tasks 14 and 18
);


-- =====================================================================
-- SECTION 2: LOAD THE DATA (manual step)
-- In pgAdmin: right-click each table > Import/Export Data > pick the CSV.
-- Load order: branch, employees, members, books, issued_status, return_status
-- For return_status, tick every column EXCEPT book_quality so it defaults to 'Good'.
--
-- Optional: mark some returns as damaged so Task 18 has data to find, e.g.
-- UPDATE return_status SET book_quality = 'Damaged' WHERE issued_id IN ('IS112', 'IS117', 'IS118');
-- =====================================================================


-- =====================================================================
-- SECTION 3: FOREIGN KEYS (run after the data is loaded)
-- =====================================================================

-- Some return records point to issue IDs that are not in issued_status.
-- Remove them first, otherwise the foreign key below will fail.
DELETE FROM return_status
WHERE issued_id NOT IN (SELECT issued_id FROM issued_status);

ALTER TABLE issued_status
ADD CONSTRAINT fk_members
FOREIGN KEY (issued_member_id) REFERENCES members(member_id);

ALTER TABLE issued_status
ADD CONSTRAINT fk_books
FOREIGN KEY (issued_book_isbn) REFERENCES books(isbn);

ALTER TABLE issued_status
ADD CONSTRAINT fk_employees
FOREIGN KEY (issued_emp_id) REFERENCES employees(emp_id);

ALTER TABLE employees
ADD CONSTRAINT fk_branch
FOREIGN KEY (branch_id) REFERENCES branch(branch_id);

ALTER TABLE return_status
ADD CONSTRAINT fk_issued_status
FOREIGN KEY (issued_id) REFERENCES issued_status(issued_id);


-- =====================================================================
-- SECTION 4: PART 1 TASKS (CRUD AND BASIC ANALYSIS)
-- =====================================================================

-- Task 1: Create a new book record
INSERT INTO books(isbn, book_title, category, rental_price, status, author, publisher)
VALUES ('978-1-60129-456-2', 'To Kill a Mockingbird', 'Classic', 6.00, 'yes',
        'Harper Lee', 'J.B. Lippincott & Co.');

SELECT * FROM books;

-- Task 2: Update an existing member's address
UPDATE members
SET member_address = '125 Oak St'
WHERE member_id = 'C103';

SELECT * FROM members;

-- Task 3: Delete the record with issued_id = 'IS121' from issued_status
DELETE FROM issued_status
WHERE issued_id = 'IS121';

SELECT * FROM issued_status;

-- Task 4: All books issued by employee E101
SELECT * FROM issued_status
WHERE issued_emp_id = 'E101';

-- Task 5: Members who have issued more than one book
SELECT
    issued_member_id,
    COUNT(*) AS total_book_issued
FROM issued_status
GROUP BY issued_member_id
HAVING COUNT(*) > 1;

-- Task 6: CTAS: number of times each book has been issued
DROP TABLE IF EXISTS book_issued_cnt;
CREATE TABLE book_issued_cnt AS
SELECT
    b.isbn,
    b.book_title,
    COUNT(ist.issued_id) AS issue_count
FROM issued_status AS ist
JOIN books AS b
    ON ist.issued_book_isbn = b.isbn
GROUP BY b.isbn, b.book_title;

SELECT * FROM book_issued_cnt;

-- Task 7: All books in the 'Classic' category
SELECT * FROM books
WHERE category = 'Classic';

-- Task 8: Total rental income by category
SELECT
    b.category,
    SUM(b.rental_price) AS total_income,
    COUNT(*)            AS times_issued
FROM books AS b
JOIN issued_status AS ist
    ON ist.issued_book_isbn = b.isbn
GROUP BY b.category
ORDER BY total_income DESC;

-- Task 9: Members who registered in the last 1000 days
SELECT * FROM members
WHERE reg_date >= CURRENT_DATE - INTERVAL '1000 days';

-- Task 10: Employees with their branch manager's name and branch details
SELECT
    e1.*,
    b.manager_id,
    e2.emp_name AS manager
FROM employees AS e1
JOIN branch AS b
    ON b.branch_id = e1.branch_id
JOIN employees AS e2
    ON e2.emp_id = b.manager_id;

-- Task 11: CTAS: books with rental price above $7
DROP TABLE IF EXISTS expensive_books;
CREATE TABLE expensive_books AS
SELECT * FROM books
WHERE rental_price > 7.00;

SELECT * FROM expensive_books;

-- Task 12: Books that have not yet been returned
SELECT DISTINCT ist.issued_book_name
FROM issued_status AS ist
LEFT JOIN return_status AS rs
    ON ist.issued_id = rs.issued_id
WHERE rs.return_id IS NULL;


-- =====================================================================
-- SECTION 5: PART 2 TASKS (ADVANCED OPERATIONS)
-- =====================================================================

-- Task 13: Members with overdue books (30-day return period)
SELECT
    ist.issued_member_id,
    m.member_name,
    bk.book_title,
    ist.issued_date,
    CURRENT_DATE - ist.issued_date - 30 AS days_overdue
FROM issued_status AS ist
JOIN members AS m
    ON m.member_id = ist.issued_member_id
JOIN books AS bk
    ON bk.isbn = ist.issued_book_isbn
LEFT JOIN return_status AS rs
    ON rs.issued_id = ist.issued_id
WHERE rs.return_date IS NULL
  AND CURRENT_DATE - ist.issued_date > 30
ORDER BY 1;


-- Task 14: Update book status on return (stored procedure)
CREATE OR REPLACE PROCEDURE add_return_records(
    p_return_id    VARCHAR(10),
    p_issued_id    VARCHAR(10),
    p_book_quality VARCHAR(10)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_isbn      VARCHAR(50);
    v_book_name VARCHAR(80);
BEGIN
    -- record the return
    INSERT INTO return_status(return_id, issued_id, return_date, book_quality)
    VALUES (p_return_id, p_issued_id, CURRENT_DATE, p_book_quality);

    -- find the book that was issued
    SELECT issued_book_isbn, issued_book_name
    INTO v_isbn, v_book_name
    FROM issued_status
    WHERE issued_id = p_issued_id;

    -- mark the book as available again
    UPDATE books
    SET status = 'yes'
    WHERE isbn = v_isbn;

    RAISE NOTICE 'Thank you for returning the book: %', v_book_name;
END;
$$;

-- Test: issued_id IS135 is ISBN '978-0-307-58837-1'
SELECT * FROM books WHERE isbn = '978-0-307-58837-1';           -- before
SELECT * FROM return_status WHERE issued_id = 'IS135';          -- before

CALL add_return_records('RS148', 'IS135', 'Good');

SELECT * FROM books WHERE isbn = '978-0-307-58837-1';           -- after
SELECT * FROM return_status WHERE issued_id = 'IS135';          -- after


-- Task 15: Branch performance report (CTAS)
DROP TABLE IF EXISTS branch_reports;
CREATE TABLE branch_reports AS
SELECT
    b.branch_id,
    b.manager_id,
    COUNT(ist.issued_id) AS number_book_issued,
    COUNT(rs.return_id)  AS number_of_book_return,
    SUM(bk.rental_price) AS total_revenue
FROM issued_status AS ist
JOIN employees AS e
    ON e.emp_id = ist.issued_emp_id
JOIN branch AS b
    ON e.branch_id = b.branch_id
LEFT JOIN return_status AS rs
    ON rs.issued_id = ist.issued_id
JOIN books AS bk
    ON ist.issued_book_isbn = bk.isbn
GROUP BY b.branch_id, b.manager_id;

SELECT * FROM branch_reports;


-- Task 16: CTAS: active members (issued at least one book in the last 2 months)
DROP TABLE IF EXISTS active_members;
CREATE TABLE active_members AS
SELECT * FROM members
WHERE member_id IN (
    SELECT DISTINCT issued_member_id
    FROM issued_status
    WHERE issued_date >= CURRENT_DATE - INTERVAL '2 month'
);

SELECT * FROM active_members;


-- Task 17: Top 3 employees by number of book issues processed
SELECT
    e.emp_name,
    b.*,
    COUNT(ist.issued_id) AS no_book_issued
FROM issued_status AS ist
JOIN employees AS e
    ON e.emp_id = ist.issued_emp_id
JOIN branch AS b
    ON e.branch_id = b.branch_id
GROUP BY e.emp_id, e.emp_name, b.branch_id
ORDER BY no_book_issued DESC
LIMIT 3;


-- Task 18: Members who issued damaged books more than twice
SELECT
    m.member_id,
    m.member_name,
    STRING_AGG(DISTINCT bk.book_title, ', ') AS book_titles,
    COUNT(*) AS times_issued_damaged
FROM issued_status AS ist
JOIN return_status AS rs
    ON rs.issued_id = ist.issued_id
JOIN members AS m
    ON m.member_id = ist.issued_member_id
JOIN books AS bk
    ON bk.isbn = ist.issued_book_isbn
WHERE rs.book_quality = 'Damaged'
GROUP BY m.member_id, m.member_name
HAVING COUNT(*) > 2;


-- Task 19: Stored procedure: issue a book only if it is available
CREATE OR REPLACE PROCEDURE issue_book(
    p_issued_id        VARCHAR(10),
    p_issued_member_id VARCHAR(30),
    p_issued_book_isbn VARCHAR(30),
    p_issued_emp_id    VARCHAR(10)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status VARCHAR(10);
BEGIN
    -- check whether the book is available
    SELECT status
    INTO v_status
    FROM books
    WHERE isbn = p_issued_book_isbn;

    IF v_status = 'yes' THEN
        INSERT INTO issued_status(issued_id, issued_member_id, issued_date, issued_book_isbn, issued_emp_id)
        VALUES (p_issued_id, p_issued_member_id, CURRENT_DATE, p_issued_book_isbn, p_issued_emp_id);

        UPDATE books
        SET status = 'no'
        WHERE isbn = p_issued_book_isbn;

        RAISE NOTICE 'Book records added successfully for book isbn: %', p_issued_book_isbn;
    ELSE
        RAISE NOTICE 'Sorry, the book you requested is unavailable. isbn: %', p_issued_book_isbn;
    END IF;
END;
$$;

-- Tests
SELECT * FROM books WHERE isbn IN ('978-0-553-29698-2', '978-0-375-41398-8');

CALL issue_book('IS155', 'C108', '978-0-553-29698-2', 'E104');  -- available: issued
CALL issue_book('IS156', 'C108', '978-0-375-41398-8', 'E104');  -- unavailable: rejected

SELECT * FROM books WHERE isbn IN ('978-0-553-29698-2', '978-0-375-41398-8');


-- Task 20: CTAS: overdue books and fines ($0.50 per day beyond 30 days)
DROP TABLE IF EXISTS overdue_books_fines;
CREATE TABLE overdue_books_fines AS
SELECT
    m.member_id,
    COUNT(ist.issued_id) AS number_of_books_issued,
    COUNT(*) FILTER (
        WHERE rs.return_id IS NULL
          AND CURRENT_DATE - ist.issued_date > 30
    ) AS number_of_overdue_books,
    COALESCE(SUM(
        CASE
            WHEN rs.return_id IS NULL
             AND CURRENT_DATE - ist.issued_date > 30
            THEN (CURRENT_DATE - ist.issued_date - 30) * 0.50
        END
    ), 0) AS total_fines
FROM members AS m
JOIN issued_status AS ist
    ON ist.issued_member_id = m.member_id
LEFT JOIN return_status AS rs
    ON rs.issued_id = ist.issued_id
GROUP BY m.member_id
HAVING COUNT(*) FILTER (
        WHERE rs.return_id IS NULL
          AND CURRENT_DATE - ist.issued_date > 30
    ) > 0;

SELECT * FROM overdue_books_fines;
