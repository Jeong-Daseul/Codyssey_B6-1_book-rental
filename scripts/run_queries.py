"""sql/03_queries.sql 의 쿼리를 실행한다.

사용법
  python scripts/run_queries.py        전체 실행. DB를 새로 만든 뒤 Q1~Q22 결과를 results/ 에 저장
  python scripts/run_queries.py 1      Q1만 실행해 화면에 출력
  python scripts/run_queries.py 1 2 3  여러 개를 골라 실행
"""
import pathlib
import re
import sqlite3
import sys
import unicodedata

import build_db

ROOT = pathlib.Path(__file__).resolve().parent.parent
QUERIES_PATH = ROOT / "sql" / "03_queries.sql"
RESULTS_DIR = ROOT / "results"


def load_queries():
    """'-- Qn. 설명' 줄을 기준으로 나눠 {번호: (설명, 결과 파일명, [SQL문, ...])} 로 돌려준다."""
    text = QUERIES_PATH.read_text(encoding="utf-8")
    parts = re.split(r"^-- Q(\d+)\. (.+)\n-- 결과: results/(\S+)\n", text, flags=re.M)
    queries = {}
    for i in range(1, len(parts), 4):
        num, desc, fname, body = parts[i:i + 4]
        statements, buf = [], ""
        for line in body.splitlines():
            if not buf and (not line.strip() or line.startswith("--")):
                continue  # 문장 사이의 빈 줄과 주석
            buf += line + "\n"
            if sqlite3.complete_statement(buf):
                statements.append(buf.strip())
                buf = ""
        queries[int(num)] = (desc, fname, statements)
    return queries


def pad(value, width):
    """한글은 화면에서 2칸을 차지하므로 그만큼 고려해 오른쪽을 채운다."""
    return value + " " * (width - text_width(value))


def text_width(value):
    return sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in value)


def format_result(cur):
    if cur.description is None:
        if cur.rowcount >= 0:
            return f"(영향받은 행 수: {cur.rowcount})"
        return "(실행 완료)"
    table = [[d[0] for d in cur.description]]
    table += [["NULL" if v is None else str(v) for v in row] for row in cur.fetchall()]
    if len(table) == 1:
        return "(결과 없음 - 0 rows)"
    widths = [max(text_width(row[i]) for row in table) for i in range(len(table[0]))]
    lines = [" | ".join(pad(v, w) for v, w in zip(row, widths)).rstrip() for row in table]
    lines.insert(1, "-+-".join("-" * w for w in widths))
    return "\n".join(lines) + f"\n\n({len(table) - 1} rows)"


def run_query(con, num, desc, statements):
    out = [f"-- Q{num}. {desc}"]
    for stmt in statements:
        try:
            result = format_result(con.execute(stmt))
            con.commit()
        except sqlite3.Error as e:
            con.rollback()
            result = f"[ERROR] {type(e).__name__}: {e}"
        out += ["", stmt, "", result]
    return "\n".join(out) + "\n"


def main():
    # 결과를 파일로 넘기거나 구형 콘솔에서 실행해도 한글 때문에 멈추지 않게 한다.
    sys.stdout.reconfigure(errors="replace")

    queries = load_queries()
    try:
        selected = [int(a) for a in sys.argv[1:]]
    except ValueError:
        sys.exit(__doc__)
    unknown = [n for n in selected if n not in queries]
    if unknown:
        sys.exit(f"없는 쿼리 번호입니다: {unknown} (1~{max(queries)} 중에서 고르세요)")

    if not selected:
        build_db.main()
        print()
    elif not build_db.DB_PATH.exists():
        sys.exit("DB가 없습니다. 먼저 python scripts/build_db.py 를 실행하세요.")

    con = sqlite3.connect(build_db.DB_PATH)
    con.execute("PRAGMA foreign_keys = ON;")
    if selected:
        for num in selected:
            desc, _, statements = queries[num]
            print(run_query(con, num, desc, statements))
    else:
        RESULTS_DIR.mkdir(exist_ok=True)
        index = ["# 쿼리 실행 결과 목록", ""]
        for num, (desc, fname, statements) in queries.items():
            text = run_query(con, num, desc, statements)
            with open(RESULTS_DIR / fname, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
            index.append(f"- [`{fname}`]({fname}) : Q{num}. {desc}")
            print(f"저장: results/{fname}")
        with open(RESULTS_DIR / "README.md", "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(index) + "\n")
        print(f"\n쿼리 {len(queries)}개 실행 완료 -> results/ 폴더 확인")
    con.close()


if __name__ == "__main__":
    main()
