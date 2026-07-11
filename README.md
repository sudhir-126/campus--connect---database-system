# CampusConnect Database System 
**Engine and Version:** SQLite 3.45.0

---

## 1. Normalization Analysis

### Unnormalized Form (UNF) Visual Representation
If this system were completely unnormalized into a single flat view, it would look like this:
* `CampusConnect_Flat_View(student_id, student_name, student_email, course_id, course_name, course_credits, instructor_id, instructor_name, enrollment_date, grade)`

### 1NF (First Normal Form)
* **Rule:** Eliminate repeating groups and ensure all attributes are atomic.
* **Transition:** We ensure every cell contains exactly one scalar value. However, the composite primary key `(student_id, course_id)` has partial dependencies.
* **Dependencies:** 
  * `student_id` -> `student_name`, `student_email` (Partial dependency)
  * `course_id` -> `course_name`, `course_credits`, `instructor_id`, `instructor_name` (Partial dependency)

### 2NF (Second Normal Form)
* **Rule:** Achieve 1NF and eliminate partial key dependencies (every non-prime attribute must depend on the whole primary key).
* **Transition:** We split the flat view into three tables to separate student info, course info, and the bridge table for enrollments.
* **Tables Created:**
  * `students(student_id [PK], student_name, student_email)`
  * `courses(course_id [PK], course_name, course_credits, instructor_id, instructor_name)`
  * `enrollments(student_id [FK], course_id [FK], enrollment_date, grade)`
* **Remaining Issue:** `instructor_name` depends on `instructor_id`, which is a non-prime attribute inside the `courses` table. This is a transitive dependency.

### 3NF (Third Normal Form)
* **Rule:** Achieve 2NF and eliminate transitive dependencies (non-prime attributes cannot depend on other non-prime attributes).
* **Transition:** Extract instructor details out of the `courses` table into a dedicated `instructors` table.
* **Final 3NF Schema Architecture:**
  * `students` (Handles student core details)
  * `instructors` (Isolates instructor entities)
  * `courses` (Links courses to their respective instructor via `instructor_id` FK)
  * `enrollments` (Resolves the many-to-many relationship between students and courses)

---

## 2. Indexing Justification

### Index 1: `idx_enrollments_student_course`
* **Statement:** `CREATE INDEX idx_enrollments_student_course ON enrollments (student_id, course_id);`
* **Target Queries:** Optimization for queries involving multi-table joins and targeted structural subqueries.
* **Justification:** `student_id` and `course_id` have exceptionally high cardinality. Because these columns are heavily utilized in `JOIN` conditions and `WHERE` filters across the system, a composite index drastically increases execution speeds by converting full-table structural scans into $O(\log N)$ B-Tree lookups.

### Index 2: `idx_courses_instructor`
* **Statement:** `CREATE INDEX idx_courses_instructor ON courses (instructor_id);`
* **Target Queries:** Internal queries linking instructors to their course catalogs.
* **Justification:** While `instructor_id` holds medium cardinality, it represents a foreign key frequently queried in filtering steps. We deliberately did **not** index fields with extremely low cardinality (such as `course_credits`), as doing so would cause unnecessary database write overhead during updates without providing meaningful query optimization.

---

## 3. Concurrency & Transaction Isolation Analysis

### The Scenario
A race condition occurs when two distinct database connections attempt to manipulate the same available-seat counter simultaneously. 

### Concrete Failure Modes

#### 1. Lost Update
* **Timeline of Failure:**
  1. **Transaction A** reads `available_seats` (Value: 1) for Course 101.
  2. **Transaction B** reads `available_seats` (Value: 1) for Course 101.
  3. **Transaction A** decrements the value to 0 and updates the row.
  4. **Transaction B** decrements the old value to 0 and updates the row, successfully inserting its enrollment.
* **Outcome:** Both students are enrolled, but the counter only decrements by 1. The course becomes overbooked because Transaction B completely overwrote Transaction A's modification without seeing it.

#### 2. Dirty Read
* **Timeline of Failure:**
  1. **Transaction A** decrements `available_seats` from 1 down to 0 as part of an enrollment workflow.
  2. **Transaction B** reads the modified database and observes that `available_seats` is 0, rejecting a second student's attempt to enroll.
  3. **Transaction A** encounters an error (e.g., a payment failure or constraint violation) and issues a `ROLLBACK`.
* **Outcome:** The seat becomes available again (reverting to 1), but Transaction B acted upon uncommitted, phantom data, causing an unnecessary enrollment rejection.

### The Solution: Serializable Isolation
To structurally guarantee that neither error can manifest, the system must employ **Serializable** isolation. 

* **Why it works:** Serializable isolation forces transactions to execute as if they were running in a strict, single-threaded sequence. In SQLite, this is natively implemented by obtaining a shared/reserved lock state that transitions to an exclusive lock during modifications. 
* If **Transaction A** acquires a write lock to decrement the seat layout, **Transaction B** attempting to read or write to that same row is blocked or safely rejected with a `SQLITE_BUSY` state, completely mitigating concurrent data overwrites.
