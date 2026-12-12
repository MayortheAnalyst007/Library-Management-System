# 📚 Library Management System: SQL Project

A PostgreSQL project that models a library's day-to-day operations (books, members, employees, branches, issuing and returning) and uses SQL to answer 20 practical business questions on circulation, revenue, overdue books, fines and staff performance.

**Tools:** PostgreSQL · pgAdmin 4 · SQL (joins, CTAS, aggregates, subqueries, PL/pgSQL stored procedures)

---

## 🎯 Project Objectives

1. **Design the database:** build a relational schema with primary and foreign keys and an ERD.
2. **Manage the data:** create, read, update and delete (CRUD) records.
3. **Analyse operations:** answer business questions with joins, grouping and filtering.
4. **Automate processes:** use stored procedures to issue and return books.
5. **Report:** build summary tables (CTAS) for branch performance, active members and overdue fines.

---

## 🗂️ Database Design

Six tables linked by foreign keys (see `ERD_DIAGRAM.pgerd` / ERD image in this repo).

| Table | Purpose | Key columns |
|---|---|---|
| `branch` | Library branches | `branch_id` (PK), `manager_id`, `branch_address`, `contact_no` |
| `employees` | Staff | `emp_id` (PK), `emp_name`, `position`, `salary`, `branch_id` (FK → branch) |
| `members` | Registered readers | `member_id` (PK), `member_name`, `member_address`, `reg_date` |
| `books` | Book catalogue | `isbn` (PK), `book_title`, `category`, `rental_price`, `status`, `author`, `publisher` |
| `issued_status` | Every book issued | `issued_id` (PK), `issued_member_id` (FK), `issued_book_isbn` (FK), `issued_emp_id` (FK), `issued_date` |
| `return_status` | Every book returned | `return_id` (PK), `issued_id` (FK), `return_date`, `book_quality` |

**Relationships**

- `branch` 1 → many `employees`
- `members` 1 → many `issued_status`
- `books` 1 → many `issued_status`
- `employees` 1 → many `issued_status`
- `issued_status` 1 → 0..1 `return_status`

`book_quality` is added to `return_status` after the initial load. It records the condition of a returned book (`Good` / `Damaged`) and is used for Task 18:

```sql
ALTER TABLE return_status
ADD COLUMN book_quality VARCHAR(15) DEFAULT 'Good';
```

---

## 📁 Repository Structure

```
├── README.md
├── ERD_DIAGRAM.pgerd        # pgAdmin ERD
├── data/
│   ├── books.csv
│   ├── branch.csv
│   ├── employees.csv
│   ├── members.csv
│   ├── issued_status.csv
│   └── return_status.csv
├── LSMP_1.sql               # schema, constraints, Tasks 1–12
└── LSMP_2.sql               # Tasks 13–20
```

## ⚙️ How to Run

1. Create a database in PostgreSQL (e.g. `library_project`).
2. Run the `CREATE TABLE` and `ALTER TABLE ... FOREIGN KEY` section of `LSMP_1.sql`.
3. Import the CSV files from `/data` (pgAdmin → right-click table → Import/Export). Load order: `branch`, `employees`, `members`, `books`, `issued_status`, `return_status`.
4. Add the `book_quality` column (above).
5. Run the tasks in order.

---

## ❓ Business Questions and How They Were Answered

| # | Business question | SQL technique |
|---|---|---|
| 1 | How do we add a new book to the catalogue? | `INSERT` |
| 2 | How do we correct a member's address? | `UPDATE` |
| 3 | How do we remove an incorrect issue record? | `DELETE` |
| 4 | What has a specific employee issued? | `WHERE` filter |
| 5 | Which members borrow more than one book? | `GROUP BY` + `HAVING` |
| 6 | How often is each book issued? | CTAS + `JOIN` + `COUNT` |
| 7 | Which books are in a given category? | `WHERE` |
| 8 | How much rental income does each category earn? | `JOIN` + `SUM` |
| 9 | Which members joined recently? | Date arithmetic |
| 10 | Who manages each employee's branch? | Self-`JOIN` |
| 11 | Which books are premium-priced? | CTAS |
| 12 | Which issued books have not come back? | `LEFT JOIN` + `IS NULL` |
| 13 | Which members have overdue books? | Multi-table `JOIN`, date maths |
| 14 | How do we update availability when a book is returned? | Stored procedure |
| 15 | How is each branch performing? | CTAS + aggregates |
| 16 | Which members are currently active? | CTAS + subquery |
| 17 | Which employees process the most issues? | `GROUP BY` + `ORDER BY` + `LIMIT` |
| 18 | Which members repeatedly return damaged books? | `HAVING` on filtered counts |
| 19 | How do we stop an unavailable book being issued? | Stored procedure + `IF/ELSE` |
| 20 | Who owes fines, and how much? | CTAS + `FILTER` + conditional `SUM` |

---

## 🔍 Task-by-Task Queries

### Part 1: CRUD and basic analysis

**Task 1: Add a new book**

```sql
INSERT INTO books(isbn, book_title, category, rental_price, status, author, publisher)
VALUES('978-1-60129-456-2', 'To Kill a Mockingbird', 'Classic', 6.00, 'yes',
       'Harper Lee', 'J.B. Lippincott & Co.');
```

**Task 2: Update a member's address**

```sql
UPDATE members
SET member_address = '125 Oak St'
WHERE member_id = 'C103';
```

**Task 3: Delete an issue record**

```sql
DELETE FROM issued_status
WHERE issued_id = 'IS121';
```

**Task 4: Books issued by employee E101**

```sql
SELECT * FROM issued_status
WHERE issued_emp_id = 'E101';
```

**Task 5: Members who issued more than one book**

```sql
SELECT issued_member_id, COUNT(*) AS total_book_issued
FROM issued_status
GROUP BY issued_member_id
HAVING COUNT(*) > 1;
```

*Answer:* Six members borrowed more than once. C109 is the heaviest borrower with 7 books, followed by C110 and C107 with 6 each.

**Task 6: Summary table of issues per book (CTAS)**

```sql
CREATE TABLE book_issued_cnt AS
SELECT b.isbn, b.book_title, COUNT(ist.issued_id) AS issue_count
FROM issued_status AS ist
JOIN books AS b ON ist.issued_book_isbn = b.isbn
GROUP BY b.isbn, b.book_title;
```

*Answer:* Demand is spread out. The most-issued titles (*The Great Gatsby*, *Animal Farm*, *Harry Potter and the Sorcerer's Stone*) were issued only twice each.

**Task 7: Books in the "Classic" category**

```sql
SELECT * FROM books
WHERE category = 'Classic';
```

**Task 8: Rental income by category**

```sql
SELECT b.category, SUM(b.rental_price) AS total_income, COUNT(*) AS times_issued
FROM books AS b
JOIN issued_status AS ist ON ist.issued_book_isbn = b.isbn
GROUP BY b.category
ORDER BY total_income DESC;
```

*Answer:* Classics earn the most ($59.00 from 10 issues), followed by History ($49.50) and Fantasy ($28.50). Total rental income across the dataset is $214.00.

**Task 9: Members registered in the last 1,000 days**

```sql
SELECT * FROM members
WHERE reg_date >= CURRENT_DATE - INTERVAL '1000 days';
```

**Task 10: Employees with their branch manager**

```sql
SELECT e1.*, b.manager_id, e2.emp_name AS manager
FROM employees AS e1
JOIN branch AS b ON b.branch_id = e1.branch_id
JOIN employees AS e2 ON e2.emp_id = b.manager_id;
```

**Task 11: Books priced above $7 (CTAS)**

```sql
CREATE TABLE expensive_books AS
SELECT * FROM books
WHERE rental_price > 7.00;
```

**Task 12: Books not yet returned**

```sql
SELECT DISTINCT ist.issued_book_name
FROM issued_status AS ist
LEFT JOIN return_status AS rs ON ist.issued_id = rs.issued_id
WHERE rs.return_id IS NULL;
```

*Answer:* 19 of the 34 issued books (56%) have no return record.

---

### Part 2: Advanced operations

**Task 13: Members with overdue books (30-day return period)**

```sql
SELECT
    ist.issued_member_id,
    m.member_name,
    bk.book_title,
    ist.issued_date,
    CURRENT_DATE - ist.issued_date - 30 AS days_overdue
FROM issued_status AS ist
JOIN members AS m  ON m.member_id = ist.issued_member_id
JOIN books AS bk   ON bk.isbn = ist.issued_book_isbn
LEFT JOIN return_status AS rs ON rs.issued_id = ist.issued_id
WHERE rs.return_date IS NULL
  AND CURRENT_DATE - ist.issued_date > 30
ORDER BY 1;
```

*How it answers:* `LEFT JOIN` to `return_status` keeps every issue, and `return_date IS NULL` isolates books that never came back. Subtracting the 30-day allowance gives days overdue. Nine members have overdue books, led by Eve Brown (5) and Grace Taylor (5).

**Task 14: Update book status on return (stored procedure)**

```sql
CREATE OR REPLACE PROCEDURE add_return_records(
    p_return_id VARCHAR(10),
    p_issued_id VARCHAR(10),
    p_book_quality VARCHAR(10)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_isbn VARCHAR(50);
    v_book_name VARCHAR(80);
BEGIN
    INSERT INTO return_status(return_id, issued_id, return_date, book_quality)
    VALUES (p_return_id, p_issued_id, CURRENT_DATE, p_book_quality);

    SELECT issued_book_isbn, issued_book_name
    INTO v_isbn, v_book_name
    FROM issued_status
    WHERE issued_id = p_issued_id;

    UPDATE books SET status = 'yes' WHERE isbn = v_isbn;

    RAISE NOTICE 'Thank you for returning the book: %', v_book_name;
END;
$$;

-- Test
CALL add_return_records('RS148', 'IS135', 'Good');
```

*How it answers:* One call records the return and flips the book back to available, so the catalogue never goes out of sync with the returns table.

**Task 15: Branch performance report (CTAS)**

```sql
CREATE TABLE branch_reports AS
SELECT
    b.branch_id,
    b.manager_id,
    COUNT(ist.issued_id)  AS number_book_issued,
    COUNT(rs.return_id)   AS number_of_book_return,
    SUM(bk.rental_price)  AS total_revenue
FROM issued_status AS ist
JOIN employees AS e ON e.emp_id = ist.issued_emp_id
JOIN branch AS b    ON e.branch_id = b.branch_id
LEFT JOIN return_status AS rs ON rs.issued_id = ist.issued_id
JOIN books AS bk    ON ist.issued_book_isbn = bk.isbn
GROUP BY b.branch_id, b.manager_id;
```

*Answer:* Branch B001 handles half of all issues (17 of 34) and generates $111.50 of the $214.00 revenue, but has only 9 returns. B003 and B002 issued 2 books each and have recorded no returns.

**Task 16: Active members: issued a book in the last 2 months (CTAS)**

```sql
CREATE TABLE active_members AS
SELECT * FROM members
WHERE member_id IN (
    SELECT DISTINCT issued_member_id
    FROM issued_status
    WHERE issued_date >= CURRENT_DATE - INTERVAL '2 month'
);
```

*Note:* The sample issue dates are from 2024, so this table only fills with recent activity (for example, books issued through the `issue_book` procedure).

**Task 17: Top 3 employees by books issued**

```sql
SELECT
    e.emp_name,
    b.*,
    COUNT(ist.issued_id) AS no_book_issued
FROM issued_status AS ist
JOIN employees AS e ON e.emp_id = ist.issued_emp_id
JOIN branch AS b    ON e.branch_id = b.branch_id
GROUP BY e.emp_id, e.emp_name, b.branch_id
ORDER BY no_book_issued DESC
LIMIT 3;
```

*Answer:* Laura Martinez (B005) and Michelle Ramirez (B001) lead with 6 issues each. Several employees tie at 4, so the third place is a tie-break.

**Task 18: Members who issued damaged books more than twice**

```sql
SELECT
    m.member_id,
    m.member_name,
    STRING_AGG(DISTINCT bk.book_title, ', ') AS book_titles,
    COUNT(*) AS times_issued_damaged
FROM issued_status AS ist
JOIN return_status AS rs ON rs.issued_id = ist.issued_id
JOIN members AS m        ON m.member_id = ist.issued_member_id
JOIN books AS bk         ON bk.isbn = ist.issued_book_isbn
WHERE rs.book_quality = 'Damaged'
GROUP BY m.member_id, m.member_name
HAVING COUNT(*) > 2;
```

*How it answers:* Damage is recorded at return time in `return_status.book_quality`, not in `books.status` (which only tracks availability). Filtering on `'Damaged'` and applying `HAVING COUNT(*) > 2` flags repeat offenders; `STRING_AGG` lists the affected titles in one row.

**Task 19: Issue a book only if it is available (stored procedure)**

```sql
CREATE OR REPLACE PROCEDURE issue_book(
    p_issued_id VARCHAR(10),
    p_issued_member_id VARCHAR(30),
    p_issued_book_isbn VARCHAR(30),
    p_issued_emp_id VARCHAR(10)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status VARCHAR(10);
BEGIN
    SELECT status INTO v_status
    FROM books
    WHERE isbn = p_issued_book_isbn;

    IF v_status = 'yes' THEN
        INSERT INTO issued_status(issued_id, issued_member_id, issued_date, issued_book_isbn, issued_emp_id)
        VALUES (p_issued_id, p_issued_member_id, CURRENT_DATE, p_issued_book_isbn, p_issued_emp_id);

        UPDATE books SET status = 'no' WHERE isbn = p_issued_book_isbn;

        RAISE NOTICE 'Book records added successfully for book isbn: %', p_issued_book_isbn;
    ELSE
        RAISE NOTICE 'Sorry, the book you requested is unavailable. isbn: %', p_issued_book_isbn;
    END IF;
END;
$$;

-- Tests
CALL issue_book('IS155', 'C108', '978-0-553-29698-2', 'E104');  -- available: issued
CALL issue_book('IS156', 'C108', '978-0-375-41398-8', 'E104');  -- unavailable: rejected
```

**Task 20: Overdue books and fines (CTAS)**

```sql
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
JOIN issued_status AS ist ON ist.issued_member_id = m.member_id
LEFT JOIN return_status AS rs ON rs.issued_id = ist.issued_id
GROUP BY m.member_id
HAVING COUNT(*) FILTER (
        WHERE rs.return_id IS NULL
          AND CURRENT_DATE - ist.issued_date > 30
    ) > 0;
```

*How it answers:* The fine is $0.50 per day beyond the 30-day limit (a book 40 days after issue is 10 days late and costs $5.00). `FILTER` and `CASE` keep the total-issued count intact while counting only overdue books. Fines grow every day a book stays out.

---

## 💡 Key Insights

- **Returns are the biggest problem.** 19 of 34 issued books (56%) are still out, and all 15 books that were returned came back after the 30-day window.
- **Overdue books are concentrated.** Nine members hold overdue books, and two of them (Eve Brown and Grace Taylor) account for 10 of the 19.
- **Branch B001 carries the load.** It processes 50% of issues and 52% of revenue, while B002 and B003 are barely used.
- **Classics and History drive income.** Together they earn about 51% of rental revenue ($108.50 of $214.00).
- **Borrowing is concentrated in a few members.** C109, C110 and C107 account for 19 of the 34 issues.

## ✅ Recommendations

1. Send automated reminders before the 30-day mark, and escalate on overdue books using the fines table.
2. Review staffing and promotion for under-used branches (B002, B003).
3. Stock more Classics and History titles, which earn the most per issue.
4. Check `book_quality` at return and flag members with repeated damage.

## 🧠 Skills Demonstrated

Database design (PK/FK, ERD) · CRUD · joins (inner, left, self) · aggregation with `GROUP BY`/`HAVING` · subqueries · `CREATE TABLE AS` · `FILTER` and conditional aggregation · date arithmetic · PL/pgSQL stored procedures

## 👤 Author

**[Your Name]** · [LinkedIn](https://linkedin.com/in/your-profile) · [GitHub](https://github.com/your-username)
