-- PostgreSQL JOIN 종합 실습
-- 02_join_practice.sql
-- 목적: INNER/OUTER/FULL/SELF/CROSS/ANTI/SEMI JOIN과 기본 집계, 서브쿼리를 실습한다.

SET search_path TO lab, public;

-- 01. 학생과 수강을 INNER JOIN하여 수강 존재 학생의 과목/성적을 조회
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       e.course,
       e.grade
FROM student AS s
INNER JOIN enroll AS e
        ON e.student_id = s.student_id
ORDER BY s.student_id, e.course
LIMIT 5;

-- 02. 모든 학생 기준으로 수강을 붙이고, 과목(없으면 NULL)까지 보이기
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       e.course,
       e.grade
FROM student AS s
LEFT JOIN enroll AS e
       ON e.student_id = s.student_id
ORDER BY s.student_id, e.course NULLS FIRST
LIMIT 5;

-- 03. 수강이 기준. 학생이 없으면 학생 정보가 NULL
SELECT e.student_id AS enroll_student_id,
       s.student_id AS matched_student_id,
       s.name AS student_name,
       s.major,
       e.course,
       e.grade
FROM student AS s
RIGHT JOIN enroll AS e
        ON e.student_id = s.student_id
ORDER BY (s.student_id IS NOT NULL), e.student_id, e.course
LIMIT 5;

-- 04. 학생/수강 모두 포함
SELECT COALESCE(s.student_id, e.student_id) AS student_id,
       s.name AS student_name,
       s.major,
       s.gpa,
       e.course,
       e.grade,
       CASE
           WHEN s.student_id IS NULL THEN 'enroll_only'
           WHEN e.student_id IS NULL THEN 'student_only'
           ELSE 'matched'
       END AS match_status
FROM student AS s
FULL OUTER JOIN enroll AS e
             ON e.student_id = s.student_id
ORDER BY CASE
             WHEN s.student_id IS NULL OR e.student_id IS NULL THEN 0
             ELSE 1
         END,
         COALESCE(s.student_id, e.student_id),
         e.course
LIMIT 5;

-- 05. 한 번도 수강하지 않은 학생 목록
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       s.gpa
FROM student AS s
LEFT JOIN enroll AS e
       ON e.student_id = s.student_id
WHERE e.student_id IS NULL
ORDER BY s.student_id
LIMIT 5;

-- 06. 한 과목 이상 수강한 학생 목록(중복 제거)
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       s.gpa
FROM student AS s
WHERE EXISTS (
    SELECT 1
    FROM enroll AS e
    WHERE e.student_id = s.student_id
)
ORDER BY s.student_id
LIMIT 5;

-- 07. 고객별 주문건수/총액
SELECT c.customer_id,
       c.customer_name,
       COUNT(o.order_id) AS order_count,
       SUM(o.amount) AS total_amount
FROM customers AS c
INNER JOIN orders AS o
        ON o.customer_id = c.customer_id
GROUP BY c.customer_id, c.customer_name
ORDER BY c.customer_id
LIMIT 5;

-- 08. 총액 상위 10명과 금액
SELECT c.customer_id,
       c.customer_name,
       SUM(o.amount) AS total_amount
FROM customers AS c
INNER JOIN orders AS o
        ON o.customer_id = c.customer_id
GROUP BY c.customer_id, c.customer_name
ORDER BY total_amount DESC, c.customer_id
LIMIT 10;

-- 09. 모든 직원과 그 매니저 이름
SELECT e.emp_id,
       e.name AS employee_name,
       e.manager_id,
       m.name AS manager_name
FROM emp AS e
LEFT JOIN emp AS m
       ON m.emp_id = e.manager_id
ORDER BY e.emp_id
LIMIT 5;

-- 10. 모든 학생 기준으로 과목 분포 보기: LEFT JOIN + 집계
SELECT COALESCE(e.course, '(수강 없음)') AS course_group,
       COUNT(DISTINCT s.student_id) AS student_count,
       COUNT(e.course) AS enroll_row_count
FROM student AS s
LEFT JOIN enroll AS e
       ON e.student_id = s.student_id
GROUP BY e.course
ORDER BY CASE WHEN e.course IS NULL THEN 1 ELSE 0 END,
         e.course
LIMIT 5;

-- 11. DB 과목을 듣지 않은 모든 학생 나열
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       s.gpa
FROM student AS s
WHERE NOT EXISTS (
    SELECT 1
    FROM enroll AS e
    WHERE e.student_id = s.student_id
      AND e.course = 'DB'
)
ORDER BY s.student_id
LIMIT 5;

-- 12. course_owner 매핑 후 과목별 수강 인원 + 책임 매니저 이름 리포트
WITH courses AS (
    SELECT course,
           ROW_NUMBER() OVER (ORDER BY course) AS course_no
    FROM (
        SELECT DISTINCT course
        FROM enroll
    ) AS distinct_courses
),
managers AS (
    SELECT emp_id,
           name AS manager_name,
           ROW_NUMBER() OVER (ORDER BY emp_id) AS manager_no,
           COUNT(*) OVER () AS manager_count
    FROM emp
    WHERE name LIKE 'Mgr\_%' ESCAPE '\'
),
course_owner AS (
    SELECT c.course,
           m.emp_id AS manager_id,
           m.manager_name
    FROM courses AS c
    INNER JOIN managers AS m
            ON ((c.course_no - 1) % m.manager_count) + 1 = m.manager_no
)
SELECT co.course,
       COUNT(DISTINCT e.student_id) AS enrolled_students,
       co.manager_id,
       co.manager_name
FROM course_owner AS co
LEFT JOIN enroll AS e
       ON e.course = co.course
GROUP BY co.course, co.manager_id, co.manager_name
ORDER BY co.course
LIMIT 5;

-- 13. 학생 x 과목 전체 조합으로 학생별 과목 추천 후보 샘플 100건
WITH courses AS (
    SELECT DISTINCT course
    FROM enroll
)
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       c.course AS recommended_course
FROM student AS s
CROSS JOIN courses AS c
LEFT JOIN enroll AS e
       ON e.student_id = s.student_id
      AND e.course = c.course
WHERE e.student_id IS NULL
ORDER BY s.student_id, c.course
LIMIT 100;

-- 14. 스칼라 서브쿼리(SELECT 절) 사용: 학생 + 소속 학과명
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       (
           SELECT d.major_name
           FROM (
               VALUES
                   ('BIO', 'Biology'),
                   ('CE', 'Civil Engineering'),
                   ('CS', 'Computer Science'),
                   ('EE', 'Electrical Engineering'),
                   ('HR', 'Human Resources'),
                   ('ME', 'Mechanical Engineering')
           ) AS d(major, major_name)
           WHERE d.major = s.major
       ) AS major_name,
       s.gpa
FROM student AS s
ORDER BY s.student_id
LIMIT 5;

-- 15. 평균 GPA 보다 높은 학생(WHERE 서브쿼리)
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       s.gpa
FROM student AS s
WHERE s.gpa > (
    SELECT AVG(gpa)
    FROM student
)
ORDER BY s.gpa DESC, s.student_id
LIMIT 5;

-- 16. 자신의 학과 평균 GPA보다 높은 학생(Correlated subquery)
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       s.gpa
FROM student AS s
WHERE s.gpa > (
    SELECT AVG(s2.gpa)
    FROM student AS s2
    WHERE s2.major = s.major
)
ORDER BY s.major, s.gpa DESC, s.student_id
LIMIT 5;

-- 17. 수강(enroll) 기록이 있는 학생만
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       s.gpa
FROM student AS s
WHERE EXISTS (
    SELECT 1
    FROM enroll AS e
    WHERE e.student_id = s.student_id
)
ORDER BY s.student_id
LIMIT 5;

-- 18. 한 번도 수강하지 않은 학생
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       s.gpa
FROM student AS s
WHERE NOT EXISTS (
    SELECT 1
    FROM enroll AS e
    WHERE e.student_id = s.student_id
)
ORDER BY s.student_id
LIMIT 5;

-- 19. HR 학과 학생 일부와의 비교 데모
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       s.gpa,
       (
           SELECT MIN(hr.gpa)
           FROM student AS hr
           WHERE hr.major = 'HR'
       ) AS hr_min_gpa
FROM student AS s
WHERE s.major <> 'HR'
  AND s.gpa > ANY (
      SELECT hr.gpa
      FROM student AS hr
      WHERE hr.major = 'HR'
  )
ORDER BY s.gpa DESC, s.student_id
LIMIT 5;

-- 20. CS 학과 학생 또는 DB 과목을 수강한 학생 목록
SELECT s.student_id,
       s.name AS student_name,
       s.major,
       s.gpa,
       CASE
           WHEN s.major = 'CS'
            AND EXISTS (
                SELECT 1
                FROM enroll AS e
                WHERE e.student_id = s.student_id
                  AND e.course = 'DB'
            ) THEN 'CS major + DB course'
           WHEN s.major = 'CS' THEN 'CS major'
           ELSE 'DB course'
       END AS inclusion_reason
FROM student AS s
WHERE s.major = 'CS'
   OR EXISTS (
       SELECT 1
       FROM enroll AS e
       WHERE e.student_id = s.student_id
         AND e.course = 'DB'
   )
ORDER BY s.student_id
LIMIT 5;
