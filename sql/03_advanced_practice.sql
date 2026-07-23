-- PostgreSQL JOIN 종합 실습
-- 03_advanced_practice.sql
-- 목적: GROUP BY ROLLUP, WITH RECURSIVE, Window Function, LAG를 실습한다.

SET search_path TO lab, public;

-- 21. 학과별/GPA 구간별 인원 집계 + ROLLUP 소계/총계
WITH student_gpa_tier AS (
    SELECT major,
           CASE
               WHEN gpa < 3.0 THEN '3.0 미만'
               WHEN gpa <= 3.5 THEN '3.0~3.5'
               ELSE '3.5 초과'
           END AS gpa_tier
    FROM student
)
SELECT CASE
           WHEN GROUPING(major) = 1 THEN '전체'
           ELSE major
       END AS major,
       CASE
           WHEN GROUPING(gpa_tier) = 1 THEN '소계'
           ELSE gpa_tier
       END AS gpa_tier,
       COUNT(*) AS student_count,
       GROUPING(major) AS grouping_major,
       GROUPING(gpa_tier) AS grouping_gpa_tier
FROM student_gpa_tier
GROUP BY ROLLUP(major, gpa_tier)
ORDER BY GROUPING(major),
         major,
         GROUPING(gpa_tier),
         CASE gpa_tier
             WHEN '3.0 미만' THEN 1
             WHEN '3.0~3.5' THEN 2
             WHEN '3.5 초과' THEN 3
             ELSE 4
         END
LIMIT 5;

-- 22-1. WITH RECURSIVE로 CEO에서 시작하는 조직 트리 탐색
WITH RECURSIVE org_tree AS (
    SELECT emp_id,
           name,
           manager_id,
           0 AS depth,
           name::text AS path
    FROM emp
    WHERE manager_id IS NULL

    UNION ALL

    SELECT e.emp_id,
           e.name,
           e.manager_id,
           ot.depth + 1 AS depth,
           ot.path || ' > ' || e.name AS path
    FROM emp AS e
    INNER JOIN org_tree AS ot
            ON e.manager_id = ot.emp_id
)
SELECT emp_id,
       name AS employee_name,
       manager_id,
       depth,
       path
FROM org_tree
ORDER BY path
LIMIT 5;

-- 22-2. 매니저별 직속 부하 직원 수 집계(direct_reports)
SELECT m.emp_id AS manager_id,
       m.name AS manager_name,
       COUNT(e.emp_id) AS direct_reports
FROM emp AS m
LEFT JOIN emp AS e
       ON e.manager_id = m.emp_id
WHERE EXISTS (
    SELECT 1
    FROM emp AS child
    WHERE child.manager_id = m.emp_id
)
GROUP BY m.emp_id, m.name
ORDER BY m.emp_id
LIMIT 5;

-- 23-1. Window Function: 학과별 GPA 상위 3명 추출(서브쿼리 방식)
SELECT ranked.student_id,
       ranked.name AS student_name,
       ranked.major,
       ranked.gpa,
       ranked.rn,
       ranked.rank_no,
       ranked.dense_rank_no,
       ranked.total_in_major
FROM (
    SELECT s.student_id,
           s.name,
           s.major,
           s.gpa,
           ROW_NUMBER() OVER (
               PARTITION BY s.major
               ORDER BY s.gpa DESC, s.student_id ASC
           ) AS rn,
           RANK() OVER (
               PARTITION BY s.major
               ORDER BY s.gpa DESC
           ) AS rank_no,
           DENSE_RANK() OVER (
               PARTITION BY s.major
               ORDER BY s.gpa DESC
           ) AS dense_rank_no,
           COUNT(*) OVER (PARTITION BY s.major) AS total_in_major
    FROM student AS s
) AS ranked
WHERE ranked.rn <= 3
ORDER BY ranked.major, ranked.rn, ranked.student_id
LIMIT 5;

-- 23-2. Window Function: 학과별 GPA 상위 3명 추출(CTE 방식)
WITH ranked_students AS (
    SELECT s.student_id,
           s.name AS student_name,
           s.major,
           s.gpa,
           ROW_NUMBER() OVER (
               PARTITION BY s.major
               ORDER BY s.gpa DESC, s.student_id ASC
           ) AS rn,
           RANK() OVER (
               PARTITION BY s.major
               ORDER BY s.gpa DESC
           ) AS rank_no,
           DENSE_RANK() OVER (
               PARTITION BY s.major
               ORDER BY s.gpa DESC
           ) AS dense_rank_no,
           COUNT(*) OVER (PARTITION BY s.major) AS total_in_major
    FROM student AS s
)
SELECT student_id,
       student_name,
       major,
       gpa,
       rn,
       rank_no,
       dense_rank_no,
       total_in_major
FROM ranked_students
WHERE rn <= 3
ORDER BY major, rn, student_id
LIMIT 5;

-- 24. LAG()로 이전 수강 과목 대비 성적 변화 계산
WITH scored_enroll AS (
    SELECT e.student_id,
           e.course,
           e.grade,
           CASE e.grade
               WHEN 'A' THEN 4
               WHEN 'B' THEN 3
               WHEN 'C' THEN 2
               WHEN 'D' THEN 1
           END AS score
    FROM enroll AS e
),
enroll_with_windows AS (
    SELECT se.student_id,
           se.course,
           se.grade,
           se.score,
           LAG(se.score) OVER (
               PARTITION BY se.student_id
               ORDER BY se.course
           ) AS prev_score,
           MAX(se.score) OVER (PARTITION BY se.student_id)
             - MIN(se.score) OVER (PARTITION BY se.student_id) AS score_range
    FROM scored_enroll AS se
)
SELECT student_id,
       course,
       grade,
       score,
       prev_score,
       score - prev_score AS diff,
       CASE
           WHEN prev_score IS NULL THEN '이전 과목 없음'
           WHEN score - prev_score > 0 THEN '상승'
           WHEN score - prev_score = 0 THEN '유지'
           ELSE '하락'
       END AS change_status,
       score_range
FROM enroll_with_windows
ORDER BY student_id, course
LIMIT 5;

-- 25-1. orders 주문별 누적 주문금액, 3개 주문 이동평균, 고객별 누적 구매금액
SELECT o.order_id,
       o.customer_id,
       o.amount,
       SUM(o.amount) OVER (
           ORDER BY o.order_id
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_total_amount,
       AVG(o.amount) OVER (
           ORDER BY o.order_id
           ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
       ) AS moving_avg_3_orders,
       SUM(o.amount) OVER (
           PARTITION BY o.customer_id
           ORDER BY o.order_id
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS customer_running_total_amount
FROM orders AS o
ORDER BY o.order_id
LIMIT 5;

-- 25-2. 누적합이 전체 주문금액의 50%를 초과하는 첫 번째 order_id 찾기
WITH order_running_total AS (
    SELECT o.order_id,
           o.customer_id,
           o.amount,
           SUM(o.amount) OVER (
               ORDER BY o.order_id
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
           ) AS running_total_amount,
           SUM(o.amount) OVER () AS grand_total_amount
    FROM orders AS o
)
SELECT order_id,
       customer_id,
       amount,
       running_total_amount,
       grand_total_amount,
       running_total_amount / grand_total_amount AS running_total_ratio
FROM order_running_total
WHERE running_total_amount > grand_total_amount * 0.5
ORDER BY order_id
LIMIT 1;
