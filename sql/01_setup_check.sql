-- PostgreSQL JOIN 종합 실습
-- 01_setup_check.sql
-- 목적: DB 연결, 기본 테이블 샘플, 테이블별 건수를 확인한다.

SET search_path TO lab, public;

-- 00. DB 연결 확인
SELECT current_database() AS database_name,
       current_schema() AS schema_name;

-- 00. 테이블 샘플 확인
SELECT *
FROM student
LIMIT 5;

SELECT *
FROM enroll
LIMIT 5;

SELECT *
FROM customers
LIMIT 5;

SELECT *
FROM orders
LIMIT 5;

SELECT *
FROM emp
LIMIT 5;

-- 00. 테이블 건수 확인
SELECT 'student' AS table_name, COUNT(*) AS row_count
FROM student
UNION ALL
SELECT 'enroll', COUNT(*)
FROM enroll
UNION ALL
SELECT 'customers', COUNT(*)
FROM customers
UNION ALL
SELECT 'orders', COUNT(*)
FROM orders
UNION ALL
SELECT 'emp', COUNT(*)
FROM emp;
