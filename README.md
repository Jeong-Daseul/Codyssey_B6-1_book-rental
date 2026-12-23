# 도서 대여 관리 데이터베이스 (SQL 미션)

도서관의 분류 · 도서 · 회원 · 대여 기록을 관계형 데이터베이스로 설계하고,
**테이블 설계 → 데이터 입력 → 요구사항을 SQL로 해결**하는 과정을 담은 결과물입니다.
백엔드 프레임워크, 뷰, 프로시저, 트리거는 사용하지 않았습니다.

- DB: **SQLite 3** (파일 기반이라 서버나 비밀번호가 필요 없음)
- 실행 도구: 맥에 기본으로 있는 **`sqlite3`** (윈도우는 1-8 참고)

## 1. 시연 명령어 (맥 터미널)

터미널을 열고 위에서부터 순서대로 복사해 붙여넣습니다. 맥에 기본으로 있는 `sqlite3`를 사용합니다.

### 1-1. 내려받기

```bash
git clone https://github.com/Jeong-Daseul/Codyssey_B6-1_book-rental.git
```
```bash
cd Codyssey_B6-1_book-rental
```

### 1-2. DB에 들어가기

```bash
mkdir -p db
```
```bash
sqlite3 db/library.db
```

`sqlite>`가 보이면 들어온 것입니다. **여기서부터는 모두 `sqlite>`에 붙여넣습니다.**

### 1-3. 테이블 만들고 데이터 넣기

```
.read sql/01_schema.sql
```
```
.read sql/02_seed.sql
```
```
.headers on
```
```
.mode column
```

처음 상태로 되돌릴 때도 이 명령을 다시 실행합니다.

### 1-4. 테이블 구조 확인하기

테이블 목록

```
.tables
```

PK, FK, 제약조건

```
.schema
```

테이블별 행 수

```sql
SELECT 'category' AS table_name, COUNT(*) AS row_count FROM category
UNION ALL SELECT 'book', COUNT(*) FROM book
UNION ALL SELECT 'member', COUNT(*) FROM member
UNION ALL SELECT 'rental', COUNT(*) FROM rental;
```

### 1-5. 테이블 각각 조회하기

```sql
SELECT * FROM category;
```
```sql
SELECT * FROM book;
```
```sql
SELECT * FROM member;
```
```sql
SELECT * FROM rental;
```

### 1-6. 쿼리 하나씩 실행하기

Q14(수정)와 Q15(삭제)는 데이터를 바꾸므로 순서대로 실행합니다.

#### 기본 조회 (4개)

**Q1.** 정가 15000원 이상인 도서를 가격 높은 순으로 상위 5개 조회

```sql
SELECT title, author, price
FROM book
WHERE price >= 15000
ORDER BY price DESC
LIMIT 5;
```

**Q2.** 현재 대여 중인(아직 반납하지 않은) 대여 목록 조회

```sql
SELECT rental_id, member_id, book_id, rental_date, due_date
FROM rental
WHERE return_date IS NULL
ORDER BY due_date;
```

**Q3.** 제목에 '사람'이 들어간 도서를 가격 낮은 순으로 검색

```sql
SELECT title, author, price
FROM book
WHERE title LIKE '%사람%'
ORDER BY price ASC;
```

**Q4.** 기준일(2026-09-25)로부터 최근 30일 이내 대여 기록을 최신순으로 조회

```sql
SELECT rental_id, member_id, book_id, rental_date, status
FROM rental
WHERE rental_date >= date('2026-09-25', '-30 day')  -- date() 날짜 계산은 [SQLite 전용]
ORDER BY rental_date DESC, rental_id;
```

#### 조인 (4개)

**Q5.** 최근 대여 기록 10건에 대여한 회원 이름을 함께 조회 (INNER JOIN)

```sql
SELECT r.rental_id, m.name AS member_name, r.rental_date, r.status
FROM rental r
INNER JOIN member m ON m.member_id = r.member_id
ORDER BY r.rental_date DESC, r.rental_id
LIMIT 10;
```

**Q6.** 대여된 책의 제목과 분류를 함께 조회 (대여+도서+분류, INNER JOIN 2번)

```sql
SELECT r.rental_id, b.title, cat.name AS category_name,
       r.rental_date, r.due_date, r.status
FROM rental r
INNER JOIN book b ON b.book_id = r.book_id
INNER JOIN category cat ON cat.category_id = b.category_id
ORDER BY r.rental_id
LIMIT 15;
```

**Q7.** 분류별 도서 목록 조회 (INNER JOIN)

```sql
SELECT cat.name AS category_name, b.title, b.price
FROM book b
INNER JOIN category cat ON cat.category_id = b.category_id
ORDER BY cat.name, b.price;
```

**Q8.** 전체 회원의 대여 건수 조회 - 대여 이력이 없는 회원도 0건으로 포함 (LEFT JOIN)

```sql
SELECT m.member_id, m.name, COUNT(r.rental_id) AS rental_count
FROM member m
LEFT JOIN rental r ON r.member_id = m.member_id
GROUP BY m.member_id, m.name
ORDER BY rental_count ASC, m.member_id;
```

#### 집계 (3개)

**Q9.** 회원별 대여 횟수 집계 (COUNT + GROUP BY)

```sql
SELECT m.name, COUNT(r.rental_id) AS rental_count
FROM member m
INNER JOIN rental r ON r.member_id = m.member_id
GROUP BY m.member_id, m.name
ORDER BY rental_count DESC, m.member_id;
```

**Q10.** 도서별 총 대여 횟수와 연체 발생 횟수를 대여 많은 순으로 10개 조회 (COUNT + SUM + GROUP BY)

```sql
SELECT b.title,
       COUNT(r.rental_id) AS total_rentals,
       SUM(CASE WHEN COALESCE(r.return_date, '2026-09-25') > r.due_date THEN 1 ELSE 0 END) AS overdue_count
FROM rental r
INNER JOIN book b ON b.book_id = r.book_id
GROUP BY b.book_id, b.title
ORDER BY total_rentals DESC, b.book_id
LIMIT 10;
```

**Q11.** 분류별 평균 도서 정가와 도서 수 조회 (AVG + COUNT + GROUP BY)

```sql
SELECT cat.name AS category_name,
       ROUND(AVG(b.price), 0) AS avg_price,
       COUNT(b.book_id) AS book_count
FROM book b
INNER JOIN category cat ON cat.category_id = b.category_id
GROUP BY cat.category_id, cat.name
ORDER BY avg_price DESC;
```

#### 서브쿼리 (2개)

**Q12.** 전체 도서 평균 정가보다 비싼 도서 조회

```sql
SELECT title, price
FROM book
WHERE price > (SELECT AVG(price) FROM book)
ORDER BY price DESC;
```

**Q13.** 대여 기록이 한 번도 없는 회원 조회 (NOT IN)

```sql
SELECT member_id, name, phone
FROM member
WHERE member_id NOT IN (SELECT member_id FROM rental);
```

#### 수정 / 삭제 (2개)

**Q14.** 반납 예정일이 지났는데 'RENTED'로 남아 있는 대여 건을 'OVERDUE'로 변경 (UPDATE)

```sql
SELECT status, COUNT(*) AS cnt FROM rental GROUP BY status;

UPDATE rental
SET status = 'OVERDUE'
WHERE status = 'RENTED'
  AND return_date IS NULL
  AND due_date < '2026-09-25';

SELECT status, COUNT(*) AS cnt FROM rental GROUP BY status;
```

**Q15.** 잘못 등록된 대여 기록(rental_id = 32) 삭제 (DELETE)

```sql
SELECT * FROM rental WHERE rental_id = 32;

DELETE FROM rental
WHERE rental_id = 32;

SELECT * FROM rental WHERE rental_id = 32;
```

#### 인덱스 (1개)

**Q16.** rental 의 FK 컬럼에 인덱스를 만들고 조회 방식이 바뀌는지 확인 (CREATE INDEX)

```sql
DROP INDEX IF EXISTS idx_rental_member_id;

DROP INDEX IF EXISTS idx_rental_book_id;

EXPLAIN QUERY PLAN SELECT * FROM rental WHERE member_id = 2;

CREATE INDEX idx_rental_member_id ON rental(member_id);

CREATE INDEX idx_rental_book_id ON rental(book_id);

EXPLAIN QUERY PLAN SELECT * FROM rental WHERE member_id = 2;
```

#### 보너스 1: 같은 요구를 JOIN과 서브쿼리로 풀기

**Q17.** 대여된 적 있는 도서 목록을 JOIN 으로 조회 (INNER JOIN + DISTINCT)

```sql
SELECT DISTINCT b.book_id, b.title
FROM book b
INNER JOIN rental r ON r.book_id = b.book_id
ORDER BY b.book_id;
```

**Q18.** 같은 목록을 서브쿼리로 조회 (IN)

```sql
SELECT book_id, title
FROM book
WHERE book_id IN (SELECT book_id FROM rental)
ORDER BY book_id;
```

#### 보너스 2: 없는 값을 참조하는 입력 막기

**Q19.** 없는 분류(999)를 참조하는 도서 입력이 막히는지, 고치면 입력되는지 확인 (FK)

없는 분류 번호 999로 입력하면 `FOREIGN KEY constraint failed` 에러가 나옵니다. 이 에러가 정상입니다.

```sql
INSERT INTO book (category_id, title, author, isbn, price)
VALUES (999, 'FK 테스트 도서', '익명', '979-11-0000-000-0', 10000);
```

있는 분류 번호 1로 바꾸면 입력됩니다. 확인한 뒤 테스트 도서는 지웁니다.

```sql
INSERT INTO book (category_id, title, author, isbn, price)
VALUES (1, 'FK 테스트 도서', '익명', '979-11-0000-000-0', 10000);

SELECT category_id, title, isbn FROM book WHERE isbn = '979-11-0000-000-0';

DELETE FROM book WHERE isbn = '979-11-0000-000-0';
```

#### 보너스 3: 핵심 지표 3개

**Q20.** 월별 대여 건수 추이

```sql
SELECT strftime('%Y-%m', rental_date) AS rental_month,
       COUNT(*) AS rental_count
FROM rental
GROUP BY strftime('%Y-%m', rental_date)
ORDER BY rental_month;
```

**Q21.** 가장 인기 있는 도서 TOP 10 (대여 횟수 기준, 같으면 도서 번호순)

```sql
SELECT b.title, COUNT(r.rental_id) AS rental_count
FROM rental r
INNER JOIN book b ON b.book_id = r.book_id
GROUP BY b.book_id, b.title
ORDER BY rental_count DESC, b.book_id
LIMIT 10;
```

**Q22.** 연체율이 높은 회원 목록 (연체 1건 이상, 연체율 = 연체 건수 / 전체 대여 건수)

```sql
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
```

### 1-7. 나가기

```
.quit
```

다시 들어올 때는 `sqlite3 db/library.db`를 실행한 뒤 아래를 붙여넣습니다. SQLite는 접속할 때마다 FK 검사를 켜야 합니다.

```
PRAGMA foreign_keys = ON;
```
```
.headers on
```
```
.mode column
```

### 1-8. 윈도우에서 실행하기

윈도우에는 `sqlite3`가 기본으로 없으므로 아래 두 방법 중 하나를 씁니다. PowerShell에서 실행합니다.

#### 방법 1. `sqlite3` 설치하기 (추천)

한 번만 설치합니다.

```powershell
winget install SQLite.SQLite
```

터미널을 껐다가 다시 켠 뒤 1-1부터 맥과 똑같이 진행합니다.

#### 방법 2. 설치 없이 파이썬으로 들어가기 (Python 3.12 이상)

1-1로 내려받은 폴더에서 DB를 만듭니다.

```powershell
python scripts/build_db.py
```

DB에 들어갑니다.

```powershell
python -m sqlite3 db/library.db
```

`sqlite>`가 보이면 FK 검사를 켭니다.

```sql
PRAGMA foreign_keys = ON;
```

이제 1-5와 1-6의 SQL을 그대로 붙여넣습니다. 제목 줄 없이 값만 나오며,
`.tables`, `.schema`처럼 점으로 시작하는 명령은 `.quit` 외에는 쓸 수 없습니다.
테이블별 행 수와 PK, FK는 위의 `build_db.py` 실행 결과에서 확인합니다.

### 1-9. 결과 파일 다시 만들기 (Python 3.9 이상)

DB를 새로 만들고 Q1~Q22를 모두 실행해 `results/`에 저장합니다. 맥에서는 `python` 대신 `python3`을 씁니다.

```bash
python scripts/run_queries.py
```

쿼리 하나만 화면에 출력할 수도 있습니다. (번호는 1~22)

```bash
python scripts/run_queries.py 1
```

## 2. 제출물

| 제출물 | 위치 |
|---|---|
| 스키마 생성 SQL | [`sql/01_schema.sql`](sql/01_schema.sql) |
| 샘플 데이터 INSERT SQL | [`sql/02_seed.sql`](sql/02_seed.sql) |
| 쿼리 SQL (필수 16개 + 보너스 6개) | [`sql/03_queries.sql`](sql/03_queries.sql) |
| 실행 결과 텍스트 | [`results/`](results/) |
| ERD | 아래 3장 |
| 실행 스크립트 | [`scripts/`](scripts/) (SQL 파일을 읽어 실행만 함) |

## 3. 테이블 설계

| 테이블 | 역할 | 행 수 | PK | FK |
|---|---|---|---|---|
| `category` | 도서 분류 | 10 | category_id | - |
| `book` | 도서 정보 | 23 | book_id | category_id → category |
| `member` | 회원 정보 | 15 | member_id | - |
| `rental` | 누가 어떤 책을 언제 빌리고 반납했는지 | 32 | rental_id | member_id → member, book_id → book |

```mermaid
erDiagram
    CATEGORY ||--o{ BOOK : "분류한다"
    MEMBER ||--o{ RENTAL : "대여한다"
    BOOK ||--o{ RENTAL : "대여된다"

    CATEGORY {
        INTEGER category_id PK
        TEXT name UK
        TEXT description
    }
    BOOK {
        INTEGER book_id PK
        INTEGER category_id FK
        TEXT title
        TEXT author
        TEXT isbn UK
        INTEGER price
        INTEGER stock_quantity
        INTEGER published_year
    }
    MEMBER {
        INTEGER member_id PK
        TEXT name
        TEXT phone UK
        TEXT email UK
        DATE joined_at
    }
    RENTAL {
        INTEGER rental_id PK
        INTEGER member_id FK
        INTEGER book_id FK
        DATE rental_date
        DATE due_date
        DATE return_date
        TEXT status
    }
```

**제약조건**

- NOT NULL: 도서 제목·저자·정가, 회원 이름·전화번호, 대여일·반납 예정일 등
- UNIQUE: 분류명, ISBN, 회원 전화번호, 회원 이메일
- CHECK: 정가는 0보다 크고, 대여 상태는 `RENTED` / `RETURNED` / `OVERDUE` 중 하나
- FK: 없는 값을 참조할 수 없고, 대여 이력이 있는 회원과 도서는 삭제할 수 없음 (`ON DELETE RESTRICT`)

**기준일:** 샘플 데이터가 2026년 7~9월 기록이라 쿼리의 "오늘"을 `2026-09-25`로 고정했습니다.
언제 실행해도 같은 결과가 나옵니다. 실제 서비스라면 이 자리에 `date('now')`를 씁니다.

## 4. 쿼리 목록

| 번호 | 구분 | 무엇을 확인하는가 | 결과 |
|---|---|---|---|
| Q1 | 기본조회 | 정가 15000원 이상 도서 상위 5개 | [01](results/01_basic_top5_expensive_book.txt) |
| Q2 | 기본조회 | 아직 반납하지 않은 대여 목록 | [02](results/02_basic_currently_rented.txt) |
| Q3 | 기본조회 | 제목에 '사람'이 들어간 도서 검색 | [03](results/03_basic_search_title.txt) |
| Q4 | 기본조회 | 기준일로부터 최근 30일 대여 기록 | [04](results/04_basic_recent_rentals.txt) |
| Q5 | 조인 | 대여 기록 + 회원 이름 (INNER JOIN) | [05](results/05_join_rental_with_member.txt) |
| Q6 | 조인 | 대여 기록 + 도서 + 분류 (INNER JOIN 2번) | [06](results/06_join_rental_detail_3tables.txt) |
| Q7 | 조인 | 분류별 도서 목록 (INNER JOIN) | [07](results/07_join_book_by_category.txt) |
| Q8 | 조인 | 대여 0건 회원까지 포함한 대여 건수 (LEFT JOIN) | [08](results/08_leftjoin_rental_count_per_member.txt) |
| Q9 | 집계 | 회원별 대여 횟수 (COUNT) | [09](results/09_agg_rental_count_per_member.txt) |
| Q10 | 집계 | 도서별 대여 횟수와 연체 횟수 (COUNT, SUM) | [10](results/10_agg_rentals_and_overdue_per_book.txt) |
| Q11 | 집계 | 분류별 평균 정가 (AVG) | [11](results/11_agg_avg_price_per_category.txt) |
| Q12 | 서브쿼리 | 평균 정가보다 비싼 도서 | [12](results/12_subquery_above_average_price.txt) |
| Q13 | 서브쿼리 | 대여 기록이 없는 회원 | [13](results/13_subquery_members_without_rentals.txt) |
| Q14 | 수정 | 예정일이 지난 미반납 건을 연체로 변경 (UPDATE) | [14](results/14_update_mark_overdue.txt) |
| Q15 | 삭제 | 잘못 등록된 대여 기록 삭제 (DELETE) | [15](results/15_delete_rental_record.txt) |
| Q16 | 인덱스 | 인덱스 생성 전후의 조회 방식 비교 (CREATE INDEX) | [16](results/16_index_rental_member_book.txt) |
| Q17 | 보너스 1 | 대여된 적 있는 도서: JOIN 방식 | [17](results/17_bonus_join_vs_subquery_A_join.txt) |
| Q18 | 보너스 1 | 대여된 적 있는 도서: 서브쿼리 방식 | [18](results/18_bonus_join_vs_subquery_B_subquery.txt) |
| Q19 | 보너스 2 | FK 에러 재현과 해결 | [19](results/19_bonus_fk_violation_demo.txt) |
| Q20 | 보너스 3 | 지표 1: 월별 대여 건수 | [20](results/20_bonus_kpi_monthly_rentals.txt) |
| Q21 | 보너스 3 | 지표 2: 인기 도서 TOP 10 | [21](results/21_bonus_kpi_top10_book.txt) |
| Q22 | 보너스 3 | 지표 3: 연체율이 높은 회원 | [22](results/22_bonus_kpi_high_overdue_rate_members.txt) |

## 5. 평가 문항별 정리

### 항목 1. 구현 확인

| 문항 | 확인 방법 | 볼 것 |
|---|---|---|
| 테이블 4개 이상, 각각 PK | 1-4의 `.tables`, `.schema` | 테이블 4개와 `PRIMARY KEY` |
| FK로 만든 1:N 관계 2개 이상 | 1-4의 `.schema` | `FOREIGN KEY` 3개 |
| 없는 값 참조가 막히는가 | Q19 | `FOREIGN KEY constraint failed` |
| 테이블마다 10행 이상 | 1-4의 테이블별 행 수 | 10 / 23 / 15 / 32행 |
| 쿼리 15개 이상, 결과 첨부 | 1-6과 `results/` | 필수 16개 + 보너스 6개 |

### 항목 2. 설계 이유

**테이블을 왜 이렇게 나눴는가**

한 표에 모두 적으면 같은 책이 4번 대여될 때 제목·저자·정가도 4번 반복됩니다.
정가가 바뀌면 4곳을 모두 고쳐야 하고, 하나라도 빠뜨리면 값이 서로 달라집니다.
그래서 따로 관리되는 대상인 분류, 도서, 회원을 각각 한 테이블로 만들고, 이들 사이에서 일어난 일은 `rental`에 기록했습니다.

**1:N 관계의 실제 의미**

| 관계 | 의미 | 데이터 예시 |
|---|---|---|
| `category` 1 : N `book` | 한 분류에 책이 여러 권 있다 | IT·프로그래밍 → 도서 4권 (Q7) |
| `member` 1 : N `rental` | 한 회원이 여러 번 빌린다 | 신서준 → 대여 4건 (Q9) |
| `book` 1 : N `rental` | 한 책이 여러 번 대여된다 | 세계사를 바꾼 열흘 → 대여 4건 (Q10) |

**컬럼 타입을 왜 그렇게 골랐는가**

| 타입 | 컬럼 | 이유 |
|---|---|---|
| INTEGER | 각 id, 정가, 재고, 출판 연도 | 크기 비교와 계산을 한다 |
| TEXT | 이름, 제목, 상태 | 글자 데이터다 |
| TEXT | 전화번호, ISBN | 계산하지 않고, 숫자로 저장하면 맨 앞의 0과 하이픈이 사라진다 |
| DATE | 대여일, 반납 예정일, 반납일, 가입일 | 날짜임을 드러낸다. SQLite에는 날짜 전용 저장 형식이 없어 `YYYY-MM-DD` 문자열로 저장되며, 이 형식은 문자열 순서와 날짜 순서가 같아 비교와 정렬이 된다 |

**인덱스를 어떤 컬럼에 왜 걸었는가**

`rental.member_id`와 `rental.book_id`에 걸었습니다.

- 회원별·도서별 조회와 JOIN에서 계속 쓰는 컬럼입니다.
- 대여 기록은 가장 빨리 늘어나는 테이블이라 전체를 훑는 비용이 점점 커집니다.
- PK와 UNIQUE 컬럼은 이미 빠르게 찾을 수 있지만, SQLite는 FK 컬럼에 인덱스를 자동으로 만들지 않습니다.
- Q16에서 조회 방식이 `SCAN rental`(전체 탐색)에서 `SEARCH rental USING INDEX`(인덱스 탐색)로 바뀝니다.
- 모든 컬럼에 걸지 않은 이유는, 데이터를 넣고 고칠 때마다 인덱스도 함께 갱신해야 하기 때문입니다.

### 항목 3. 개념 설명

**엑셀과 데이터베이스의 차이**

| | 엑셀 | 이 데이터베이스 |
|---|---|---|
| 관계 | 시트 사이의 관계를 강제하지 못한다 | FK로 테이블을 연결한다 |
| 잘못된 값 | 없는 회원 번호도 입력된다 | FK가 막는다 (Q19) |
| 중복 | 같은 정보를 여러 행에 반복해 적기 쉽다 | 책 정보는 `book`에 한 번만 저장한다 |
| 조회 | 필터나 함수로 시트를 직접 맞춘다 | JOIN으로 여러 테이블을 한 번에 조회한다 (Q6) |

**PK와 FK**

- PK는 한 행을 구분하는 번호입니다. 예: `member.member_id = 14`는 신서준 한 명입니다.
- FK는 다른 테이블의 PK를 가리키는 값입니다. 예: `rental.member_id = 14`는 신서준의 대여라는 뜻입니다.
- PK 값은 한 번만 나오고 FK 값은 여러 번 나올 수 있습니다. 그래서 회원 1명에 대여 여러 건이 연결됩니다.

**SELECT / INSERT / UPDATE / DELETE**

| 명령 | 쓰는 때 | 예시 |
|---|---|---|
| SELECT | 조회할 때 | 미반납 목록 (Q2) |
| INSERT | 새로 추가할 때 | 샘플 데이터 (`02_seed.sql`) |
| UPDATE | 있는 행의 값을 바꿀 때 | 연체 상태로 변경 (Q14) |
| DELETE | 행을 지울 때 | 잘못된 대여 기록 삭제 (Q15) |

**INNER JOIN과 LEFT JOIN의 차이**

- Q8 LEFT JOIN은 **15명**입니다. 대여 기록이 없는 서건우도 0건으로 나옵니다.
- Q9 INNER JOIN은 **14명**입니다. 양쪽에 모두 있는 행만 남으므로 서건우가 빠집니다.
- Q8에서 `COUNT(*)`를 쓰면 서건우가 1건으로 잘못 나옵니다. LEFT JOIN이 만든 빈 행도 세기 때문이며, 그래서 NULL을 세지 않는 `COUNT(r.rental_id)`를 썼습니다.

**GROUP BY와 집계 함수**

Q10과 Q11 결과에서 볼 수 있습니다. GROUP BY가 같은 값을 가진 행을 한 묶음으로 만들고, 집계 함수가 묶음마다 값 하나를 계산합니다.

- COUNT: '세계사를 바꾼 열흘'의 대여 기록 4행을 세어 4가 됩니다. (Q10)
- SUM: 그 4행을 연체면 1, 아니면 0으로 바꿔 더하면 연체 2건이 됩니다. (Q10)
- AVG: 예술 분류의 23000원과 24500원을 평균 내어 23750원이 됩니다. (Q11)

### 항목 4. 복잡했던 쿼리와 어려웠던 부분

**가장 복잡한 쿼리: Q22 연체율이 높은 회원**

1. **연결:** `member`와 `rental`을 INNER JOIN해 회원 이름과 대여 기록을 붙입니다.
2. **연체 판정:** `COALESCE(return_date, 기준일) > due_date`로 비교합니다. 반납했으면 반납일을, 미반납이면 기준일을 씁니다.
3. **숫자로 변환:** `CASE WHEN`으로 연체는 1, 아니면 0으로 바꿉니다.
4. **회원별 집계:** `GROUP BY`로 묶어 `COUNT`는 전체 대여, `SUM`은 연체 건수를 구합니다.
5. **비율 계산:** `100.0 * 연체 / 전체`로 계산합니다. `100`이 아닌 `100.0`을 써야 소수점이 버려지지 않습니다.
6. **거르기와 정렬:** `HAVING`으로 연체가 있는 회원만 남기고 연체율이 높은 순으로 정렬합니다. 집계가 끝난 값의 조건이라 `WHERE`가 아닌 `HAVING`을 씁니다.

예: 조예준은 대여 2건 중 늦게 반납 1건, 미반납 연체 1건이라 연체율이 100%입니다.

**어려웠던 부분과 해결 방법**

| 문제 | 원인 | 해결 |
|---|---|---|
| 시간이 지나자 "최근 30일 대여"가 0건으로 나옴 | `date('now')`를 써서 실행한 날에 따라 결과가 바뀜 | 기준일을 `2026-09-25`로 고정 |
| 늦게 반납한 책이 연체 횟수에서 빠짐 | 미반납 건만 연체로 셈 | `COALESCE`로 반납 건과 미반납 건을 함께 판정 |
| SQLite에서 FK를 선언해도 기본 설정에서는 검사하지 않음 | FK 검사가 연결마다 꺼진 상태로 시작함 | 연결할 때마다 `PRAGMA foreign_keys = ON` 실행 |

### 항목 5. 보너스

**보너스 1. JOIN과 서브쿼리 비교 (Q17, Q18)**

두 쿼리 모두 같은 도서 목록이 나옵니다.

| | JOIN (Q17) | 서브쿼리 (Q18) |
|---|---|---|
| 중복 | 대여 횟수만큼 책이 반복되어 `DISTINCT` 필요 | 중복 없음 |
| 장점 | 대여일 등 `rental`의 컬럼도 함께 조회 가능 | "있는가"만 확인할 때 읽기 쉬움 |

**보너스 2. FK 에러 (Q19)**

- 시도: 분류 번호 999로 도서를 입력
- 결과: `FOREIGN KEY constraint failed`
- 원인: `category`에 999번이 없음
- 해결: 999번 분류를 먼저 등록하거나, 있는 분류 번호를 사용. Q19에서 1번으로 바꾸면 입력되는 것까지 확인

**보너스 3. 핵심 지표 3개 (Q20, Q21, Q22)**

| 지표 | 정의 | 활용 |
|---|---|---|
| 월별 대여 건수 | 대여일의 연-월별 대여 수 | 이용량 변화 파악 |
| 인기 도서 TOP 10 | 도서별 대여 횟수 상위 10개 | 추가 구매할 책 선정 |
| 회원별 연체율 | 연체 건수 ÷ 전체 대여 건수 | 반납 안내 대상 선정 |
