-- ============================================================
-- 도서 대여 관리 데이터베이스 - 핵심 쿼리 모음
-- DB: SQLite 3
-- 실행 순서: 01_schema.sql, 02_seed.sql 실행 후 이 파일을 실행한다.
--   Q1 ~ Q16  : 필수 쿼리 (기본 조회 4, 조인 4, 집계 3, 서브쿼리 2, 수정/삭제 2, 인덱스 1)
--   Q17 ~ Q22 : 보너스 쿼리
--
-- [기준일] 샘플 데이터가 2026년 7~9월 기록이므로 "오늘"을 2026-09-25 로 고정한다.
--          언제 실행해도 results/ 의 캡처와 같은 결과가 나온다.
--          실제 서비스라면 '2026-09-25' 자리에 date('now') 를 쓴다. [SQLite 전용]
-- [연체]   반납했으면 반납일이, 아직 안 했으면 기준일이 반납 예정일보다 늦은 경우.
-- [LIMIT]  SQLite / MySQL / PostgreSQL 문법이다. (Oracle 등은 FETCH FIRST 사용)
--
-- 각 쿼리의 "-- Qn." 줄은 scripts/run_queries.py 가 쿼리를 구분하는 표시이므로 형식을 유지한다.
-- ============================================================

PRAGMA foreign_keys = ON;  -- FK 제약 켜기 [SQLite 전용]

-- ============================================================
-- [1] 기본 조회 (WHERE / ORDER BY / LIMIT)
-- ============================================================

-- Q1. [기본조회] 정가 15000원 이상인 도서를 가격 높은 순으로 상위 5개 조회
-- 결과: results/01_basic_top5_expensive_book.txt
SELECT title, author, price
FROM book
WHERE price >= 15000
ORDER BY price DESC
LIMIT 5;

-- Q2. [기본조회] 현재 대여 중인(아직 반납하지 않은) 대여 목록 조회
-- 결과: results/02_basic_currently_rented.txt
SELECT rental_id, member_id, book_id, rental_date, due_date
FROM rental
WHERE return_date IS NULL
ORDER BY due_date;

-- Q3. [기본조회] 제목에 '사람'이 들어간 도서를 가격 낮은 순으로 검색
-- 결과: results/03_basic_search_title.txt
SELECT title, author, price
FROM book
WHERE title LIKE '%사람%'
ORDER BY price ASC;

-- Q4. [기본조회] 기준일(2026-09-25)로부터 최근 30일 이내 대여 기록을 최신순으로 조회
-- 결과: results/04_basic_recent_rentals.txt
SELECT rental_id, member_id, book_id, rental_date, status
FROM rental
WHERE rental_date >= date('2026-09-25', '-30 day')  -- date() 날짜 계산은 [SQLite 전용]
ORDER BY rental_date DESC, rental_id;

-- ============================================================
-- [2] 조인 (INNER JOIN 2개 이상 / LEFT JOIN 1개 이상)
-- ============================================================

-- Q5. [조인] 최근 대여 기록 10건에 대여한 회원 이름을 함께 조회 (INNER JOIN)
-- 결과: results/05_join_rental_with_member.txt
SELECT r.rental_id, m.name AS member_name, r.rental_date, r.status
FROM rental r
INNER JOIN member m ON m.member_id = r.member_id
ORDER BY r.rental_date DESC, r.rental_id
LIMIT 10;

-- Q6. [조인] 대여된 책의 제목과 분류를 함께 조회 (대여+도서+분류, INNER JOIN 2번)
-- 결과: results/06_join_rental_detail_3tables.txt
SELECT r.rental_id, b.title, cat.name AS category_name,
       r.rental_date, r.due_date, r.status
FROM rental r
INNER JOIN book b ON b.book_id = r.book_id
INNER JOIN category cat ON cat.category_id = b.category_id
ORDER BY r.rental_id
LIMIT 15;

-- Q7. [조인] 분류별 도서 목록 조회 (INNER JOIN)
-- 결과: results/07_join_book_by_category.txt
SELECT cat.name AS category_name, b.title, b.price
FROM book b
INNER JOIN category cat ON cat.category_id = b.category_id
ORDER BY cat.name, b.price;

-- Q8. [조인] 전체 회원의 대여 건수 조회 - 대여 이력이 없는 회원도 0건으로 포함 (LEFT JOIN)
-- 결과: results/08_leftjoin_rental_count_per_member.txt
SELECT m.member_id, m.name, COUNT(r.rental_id) AS rental_count
FROM member m
LEFT JOIN rental r ON r.member_id = m.member_id
GROUP BY m.member_id, m.name
ORDER BY rental_count ASC, m.member_id;

-- ============================================================
-- [3] 집계 (COUNT / SUM / AVG + GROUP BY)
-- ============================================================

-- Q9. [집계] 회원별 대여 횟수 집계 (COUNT + GROUP BY)
-- 결과: results/09_agg_rental_count_per_member.txt
SELECT m.name, COUNT(r.rental_id) AS rental_count
FROM member m
INNER JOIN rental r ON r.member_id = m.member_id
GROUP BY m.member_id, m.name
ORDER BY rental_count DESC, m.member_id;

-- Q10. [집계] 도서별 총 대여 횟수와 연체 발생 횟수를 대여 많은 순으로 10개 조회 (COUNT + SUM + GROUP BY)
-- 결과: results/10_agg_rentals_and_overdue_per_book.txt
-- COALESCE(반납일, 기준일): 반납일이 NULL(미반납)이면 기준일을 대신 쓴다.
SELECT b.title,
       COUNT(r.rental_id) AS total_rentals,
       SUM(CASE WHEN COALESCE(r.return_date, '2026-09-25') > r.due_date THEN 1 ELSE 0 END) AS overdue_count
FROM rental r
INNER JOIN book b ON b.book_id = r.book_id
GROUP BY b.book_id, b.title
ORDER BY total_rentals DESC, b.book_id
LIMIT 10;

-- Q11. [집계] 분류별 평균 도서 정가와 도서 수 조회 (AVG + COUNT + GROUP BY)
-- 결과: results/11_agg_avg_price_per_category.txt
SELECT cat.name AS category_name,
       ROUND(AVG(b.price), 0) AS avg_price,
       COUNT(b.book_id) AS book_count
FROM book b
INNER JOIN category cat ON cat.category_id = b.category_id
GROUP BY cat.category_id, cat.name
ORDER BY avg_price DESC;

-- ============================================================
-- [4] 서브쿼리
-- ============================================================

-- Q12. [서브쿼리] 전체 도서 평균 정가보다 비싼 도서 조회
-- 결과: results/12_subquery_above_average_price.txt
SELECT title, price
FROM book
WHERE price > (SELECT AVG(price) FROM book)
ORDER BY price DESC;

-- Q13. [서브쿼리] 대여 기록이 한 번도 없는 회원 조회 (NOT IN)
-- 결과: results/13_subquery_members_without_rentals.txt
SELECT member_id, name, phone
FROM member
WHERE member_id NOT IN (SELECT member_id FROM rental);

-- ============================================================
-- [5] 데이터 수정 / 삭제
-- ============================================================

-- Q14. [수정] 반납 예정일이 지났는데 'RENTED'로 남아 있는 대여 건을 'OVERDUE'로 변경 (UPDATE)
-- 결과: results/14_update_mark_overdue.txt
-- 변경 전 상태별 건수
SELECT status, COUNT(*) AS cnt FROM rental GROUP BY status;

UPDATE rental
SET status = 'OVERDUE'
WHERE status = 'RENTED'
  AND return_date IS NULL
  AND due_date < '2026-09-25';

-- 변경 후 상태별 건수
SELECT status, COUNT(*) AS cnt FROM rental GROUP BY status;

-- Q15. [삭제] 잘못 등록된 대여 기록(rental_id = 32) 삭제 (DELETE)
-- 결과: results/15_delete_rental_record.txt
-- 삭제 전 확인
SELECT * FROM rental WHERE rental_id = 32;

DELETE FROM rental
WHERE rental_id = 32;

-- 삭제 후 확인
SELECT * FROM rental WHERE rental_id = 32;

-- ============================================================
-- [6] 인덱스
-- ============================================================

-- Q16. [인덱스] rental 의 FK 컬럼에 인덱스를 만들고 조회 방식이 바뀌는지 확인 (CREATE INDEX)
-- 결과: results/16_index_rental_member_book.txt
-- 적용 이유: 회원별/도서별 조회와 JOIN 에 자주 쓰는 컬럼이라, 인덱스로 전체 행을 훑지 않고 바로 찾기 위해서다.
-- 여러 번 실행해도 전/후 비교가 되도록 기존 인덱스를 먼저 지운다. (DROP INDEX IF EXISTS 는 [SQLite / PostgreSQL 문법])
DROP INDEX IF EXISTS idx_rental_member_id;
DROP INDEX IF EXISTS idx_rental_book_id;

-- 생성 전 실행 계획: SCAN = 전체 행 탐색 (EXPLAIN QUERY PLAN 은 [SQLite 전용])
EXPLAIN QUERY PLAN SELECT * FROM rental WHERE member_id = 2;

CREATE INDEX idx_rental_member_id ON rental(member_id);
CREATE INDEX idx_rental_book_id ON rental(book_id);

-- 생성 후 실행 계획: SEARCH ... USING INDEX = 인덱스로 탐색
EXPLAIN QUERY PLAN SELECT * FROM rental WHERE member_id = 2;

-- ============================================================
-- [보너스 1] 같은 요구를 JOIN과 서브쿼리 두 방식으로 풀기
-- 요구: "한 번이라도 대여된 적 있는 도서 목록"
-- 비교: 두 결과는 같다. JOIN은 책 한 권이 대여 횟수만큼 반복되어 DISTINCT가 필요하지만
--       대여일처럼 rental 의 컬럼도 함께 뽑을 수 있다. 서브쿼리는 중복이 생기지 않고
--       "존재 여부"만 확인할 때 읽기 쉽다.
-- ============================================================

-- Q17. [보너스1-A] 대여된 적 있는 도서 목록을 JOIN 으로 조회 (INNER JOIN + DISTINCT)
-- 결과: results/17_bonus_join_vs_subquery_A_join.txt
SELECT DISTINCT b.book_id, b.title
FROM book b
INNER JOIN rental r ON r.book_id = b.book_id
ORDER BY b.book_id;

-- Q18. [보너스1-B] 같은 목록을 서브쿼리로 조회 (IN)
-- 결과: results/18_bonus_join_vs_subquery_B_subquery.txt
SELECT book_id, title
FROM book
WHERE book_id IN (SELECT book_id FROM rental)
ORDER BY book_id;

-- ============================================================
-- [보너스 2] 데이터 정합성 깨뜨려 보기
-- 원인: category 에 999번 분류가 없는데 book.category_id 가 999를 참조하려고 했다.
-- 해결: 999번 분류를 먼저 등록하거나, 실제로 있는 category_id 를 사용한다.
-- ============================================================

-- Q19. [보너스2] 없는 분류(999)를 참조하는 도서 입력이 막히는지, 고치면 입력되는지 확인 (FK)
-- 결과: results/19_bonus_fk_violation_demo.txt
-- (1) 없는 category_id 참조: 여기서 나는 FOREIGN KEY constraint failed 에러가 정상 동작이다.
INSERT INTO book (category_id, title, author, isbn, price)
VALUES (999, 'FK 테스트 도서', '익명', '979-11-0000-000-0', 10000);

-- (2) 해결: 실제로 있는 category_id(1)로 바꾸면 입력된다.
INSERT INTO book (category_id, title, author, isbn, price)
VALUES (1, 'FK 테스트 도서', '익명', '979-11-0000-000-0', 10000);

SELECT category_id, title, isbn FROM book WHERE isbn = '979-11-0000-000-0';

-- (3) 테스트로 넣은 도서 정리
DELETE FROM book WHERE isbn = '979-11-0000-000-0';

-- ============================================================
-- [보너스 3] 미니 리포트 - 핵심 지표 3개
-- ============================================================

-- Q20. [보너스3-지표1] 월별 대여 건수 추이
-- 결과: results/20_bonus_kpi_monthly_rentals.txt
-- strftime 은 [SQLite 전용] (MySQL 은 DATE_FORMAT)
SELECT strftime('%Y-%m', rental_date) AS rental_month,
       COUNT(*) AS rental_count
FROM rental
GROUP BY strftime('%Y-%m', rental_date)
ORDER BY rental_month;

-- Q21. [보너스3-지표2] 가장 인기 있는 도서 TOP 10 (대여 횟수 기준, 같으면 도서 번호순)
-- 결과: results/21_bonus_kpi_top10_book.txt
SELECT b.title, COUNT(r.rental_id) AS rental_count
FROM rental r
INNER JOIN book b ON b.book_id = r.book_id
GROUP BY b.book_id, b.title
ORDER BY rental_count DESC, b.book_id
LIMIT 10;

-- Q22. [보너스3-지표3] 연체율이 높은 회원 목록 (연체 1건 이상, 연체율 = 연체 건수 / 전체 대여 건수)
-- 결과: results/22_bonus_kpi_high_overdue_rate_members.txt
SELECT m.name,
       COUNT(r.rental_id) AS total_rentals,
       SUM(CASE WHEN COALESCE(r.return_date, '2026-09-25') > r.due_date THEN 1 ELSE 0 END) AS overdue_rentals,
       ROUND(100.0 * SUM(CASE WHEN COALESCE(r.return_date, '2026-09-25') > r.due_date THEN 1 ELSE 0 END)
             / COUNT(r.rental_id), 1) AS overdue_rate_pct
FROM member m
INNER JOIN rental r ON r.member_id = m.member_id
GROUP BY m.member_id, m.name
HAVING SUM(CASE WHEN COALESCE(r.return_date, '2026-09-25') > r.due_date THEN 1 ELSE 0 END) > 0
ORDER BY overdue_rate_pct DESC, total_rentals DESC, m.member_id;
