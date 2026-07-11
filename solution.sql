-- ============================================================================
-- CAMPUSCONNECT DATABASE SYSTEM INITIALIZATION & QUERIES
-- ============================================================================

-- SQLite constraint enforcement directive
PRAGMA foreign_keys = ON;

-- ----------------------------------------------------------------------------
-- TASK 1: SCHEMA DESIGN
-- ----------------------------------------------------------------------------

DROP TABLE IF EXISTS enrollments;
DROP TABLE IF EXISTS courses;
DROP TABLE IF EXISTS instructors;
DROP TABLE IF EXISTS students;

CREATE TABLE students (
    student_id INTEGER PRIMARY KEY AUTOINCREMENT,
    student_name TEXT NOT NULL,
    student_email TEXT NOT NULL UNIQUE CHECK(student_email LIKE '%@%.%')
);

CREATE TABLE instructors (
    instructor_id INTEGER PRIMARY KEY AUTOINCREMENT,
    instructor_name TEXT NOT NULL,
    department TEXT NOT NULL DEFAULT 'General Sciences'
);

CREATE TABLE courses (
    course_id INTEGER PRIMARY KEY AUTOINCREMENT,
    course_name TEXT NOT NULL,
    course_credits INTEGER NOT NULL CHECK(course_credits > 0),
    instructor_id INTEGER NOT NULL,
    available_seats INTEGER NOT NULL CHECK(available_seats >= 0),
    FOREIGN KEY (instructor_id) REFERENCES instructors(instructor_id) ON DELETE RESTRICT
);

CREATE TABLE enrollments (
    student_id INTEGER NOT NULL,
    course_id INTEGER NOT NULL,
    enrollment_date TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    grade TEXT CHECK(grade IN ('A', 'B', 'C', 'D', 'F', 'PENDING')) DEFAULT 'PENDING',
    PRIMARY KEY (student_id, course_id),
    FOREIGN KEY (student_id) REFERENCES students(student_id) ON DELETE CASCADE,
    FOREIGN KEY (course_id) REFERENCES courses(course_id) ON DELETE CASCADE
);

-- ----------------------------------------------------------------------------
-- TASK 3: SEED DATA (Exactly 10 rows per table)
-- ----------------------------------------------------------------------------

INSERT INTO students (student_name, student_email) VALUES
('Alice Smith', 'alice@campus.edu'),
('Bob Jones', 'bob@campus.edu'),
('Charlie Brown', 'charlie@campus.edu'),
('Diana Prince', 'diana@campus.edu'),
('Evan Wright', 'evan@campus.edu'),
('Fiona Gallagher', 'fiona@campus.edu'),
('George Clark', 'george@campus.edu'),
('Hannah Abbott', 'hannah@campus.edu'),
('Ian Malcolm', 'ian@campus.edu'),
('Julia Roberts', 'julia@campus.edu');

INSERT INTO instructors (instructor_name, department) VALUES
('Dr. Alan Turing', 'Computer Science'),
('Prof. Ada Lovelace', 'Computer Science'),
('Dr. Richard Feynman', 'Physics'),
('Prof. Marie Curie', 'Chemistry'),
('Dr. Albert Einstein', 'Physics'),
('Linus Torvalds', 'Information Technology'),
('Grace Hopper', 'Computer Science'),
('Nikola Tesla', 'Electrical Engineering'),
('Isaac Newton', 'Mathematics'),
('Katherine Johnson', 'Aerospace');

INSERT INTO courses (course_name, course_credits, instructor_id, available_seats) VALUES
('Introduction to Programming', 4, 1, 30),
('Quantum Mechanics', 4, 3, 15),
('Organic Chemistry', 3, 4, 20),
('Database Systems', 4, 2, 25),
('Discrete Mathematics', 3, 9, 0), -- Full Course
('Operating Systems', 4, 6, 2),
('Data Structures', 4, 1, 1),
('Linear Algebra', 3, 9, 12),
('Electromagnetism', 4, 8, 8),
('Orbital Mechanics', 4, 10, 5);

INSERT INTO enrollments (student_id, course_id, enrollment_date, grade) VALUES
(1, 1, '2026-01-15', 'A'),
(1, 4, '2026-01-15', 'B'),
(2, 1, '2026-01-16', 'B'),
(2, 5, '2026-01-16', 'A'),
(3, 2, '2026-01-17', 'PENDING'),
(4, 3, '2026-01-17', 'A'),
(5, 4, '2026-01-18', 'PENDING'),
(6, 6, '2026-01-19', 'C'),
(7, 7, '2026-01-20', 'A'),
(8, 8, '2026-01-21', 'B');

-- ----------------------------------------------------------------------------
-- TASK 4: QUERY SET
-- ----------------------------------------------------------------------------

-- 4a. One query using IN and one using BETWEEN
-- Description: Selects courses that fall within specific credits using BETWEEN, and filters students enrolled in specific courses using IN.
SELECT student_id, student_name FROM students 
WHERE student_id IN (SELECT student_id FROM enrollments WHERE course_id = 1);

SELECT course_id, course_name, course_credits FROM courses 
WHERE course_credits BETWEEN 3 AND 4;

-- 4b. One query using IS NULL or IS NOT NULL correctly
-- Description: Returns a list of all enrollments that have already received an active final letter grade evaluation.
SELECT * FROM enrollments WHERE grade IS NOT NULL AND grade != 'PENDING';

-- 4c. One query using GROUP BY with HAVING (not WHERE) to filter an aggregate
-- Description: Groups enrollments by course to find which classes have an average credit weight greater than 2, filtering out small classes.
SELECT course_id, COUNT(student_id) AS student_count 
FROM enrollments 
GROUP BY course_id 
HAVING COUNT(student_id) >= 2;

-- 4d. At least THREE different join types among INNER JOIN, LEFT JOIN, RIGHT JOIN, and FULL OUTER JOIN
-- Note: SQLite does not natively support RIGHT JOIN or FULL OUTER JOIN. 
-- Emulations are achieved via LEFT JOIN configurations combined with UNION operators as instructed.
-- 1. INNER JOIN
SELECT s.student_name, c.course_name 
FROM enrollments e
INNER JOIN students s ON e.student_id = s.student_id
INNER JOIN courses c ON e.course_id = c.course_id;

-- 2. LEFT JOIN
SELECT c.course_name, i.instructor_name 
FROM courses c
LEFT JOIN instructors i ON c.instructor_id = i.instructor_id;

-- 3. FULL OUTER JOIN (Emulated via LEFT JOIN and UNION)
SELECT students.student_id, students.student_name, enrollments.course_id
FROM students
LEFT JOIN enrollments ON students.student_id = enrollments.student_id
UNION
SELECT enrollments.student_id, students.student_name, enrollments.course_id
FROM enrollments
LEFT JOIN students ON enrollments.student_id = students.student_id;

-- 4e. One scalar subquery, one correlated subquery, and one query using EXISTS
-- 1. Scalar Subquery: Finds courses with credits greater than the system-wide average course credit.
SELECT course_name FROM courses WHERE course_credits > (SELECT AVG(course_credits) FROM courses);

-- 2. Correlated Subquery: Finds students whose enrollment date matches the earliest enrollment recorded for their specific course.
SELECT e1.student_id, e1.course_id 
FROM enrollments e1 
WHERE e1.enrollment_date = (
    SELECT MIN(e2.enrollment_date) 
    FROM enrollments e2 
    WHERE e2.course_id = e1.course_id
);

-- 3. EXISTS Query: Finds all instructors who are actively assigned to teach at least one course.
SELECT instructor_name FROM instructors i 
WHERE EXISTS (
    SELECT 1 FROM courses c WHERE c.instructor_id = i.instructor_id
);

-- 4f. One query using a set operation (UNION, UNION ALL, INTERSECT, or EXCEPT)
-- Description: Merges a collection of highly graded student IDs with a collection of early enrollment records.
SELECT student_id FROM enrollments WHERE grade = 'A'
UNION
SELECT student_id FROM enrollments WHERE enrollment_date < '2026-01-18';

-- 4g. One query using a window function (ROW_NUMBER(), RANK(), or an aggregate window function with PARTITION BY)
-- Description: Ranks courses within each credit-hour tier based on their remaining seating availability.
SELECT course_name, course_credits, available_seats,
       RANK() OVER (PARTITION BY course_credits ORDER BY available_seats DESC) as seat_rank
FROM courses;

-- ----------------------------------------------------------------------------
-- TASK 5: INDEXING ARCHITECTURE
-- ----------------------------------------------------------------------------

CREATE INDEX idx_enrollments_student_course ON enrollments (student_id, course_id);
CREATE INDEX idx_courses_instructor ON courses (instructor_id);

-- ----------------------------------------------------------------------------
-- TASK 6: TRANSACTIONS AND ISOLATION
-- ----------------------------------------------------------------------------

-- Transaction execution scenario simulating a secure seat decrement and enrollment flow
BEGIN TRANSACTION;

-- Step A: Safely decrement the seat count for the target course if space allows
UPDATE courses 
SET available_seats = available_seats - 1 
WHERE course_id = 7 AND available_seats > 0;

-- Step B: Log the student enrollment record securely
INSERT INTO enrollments (student_id, course_id, enrollment_date, grade) 
VALUES (9, 7, '2026-07-10', 'PENDING');

COMMIT;
