# ByteBites

Food rescue and surplus food marketplace, built with Flask and MySQL 8.0 (raw SQL, no ORM).

## How the database works in this team

Every member runs **their own local MySQL server**. The database itself is not shared; the **repository is the single source of truth**:

| File | What it does |
|---|---|
| `sql/schema.sql` | Drops and recreates the `bytebites` database: tables, keys, constraints and triggers |
| `sql/seed.py` | Fills the tables with realistic sample data (same data on every computer, fixed random seed) |

Anyone can rebuild an identical database from these two files in about a minute.

## First-time setup

### 1. MySQL server

Either install **MySQL Server 8.0 + MySQL Workbench** from https://dev.mysql.com/downloads/installer/ (remember the root password you choose), or run it with Docker:

```
docker run -d --name bytebites-db -e MYSQL_ROOT_PASSWORD=password -p 127.0.0.1:3306:3306 mysql:8.0
```

### 2. Python environment

```
python -m venv .venv
.venv\Scripts\activate          (macOS/Linux: source .venv/bin/activate)
pip install -r requirements.txt
```

### 3. `.env`

Copy `.env.example` to `.env` and set `DB_PASSWORD` to your own MySQL root password. `.env` is in `.gitignore`: never commit it.

### 4. Create the database

**MySQL Workbench:** open the *Local instance 3306* connection → *File → Open SQL Script* → `sql/schema.sql` → click the lightning icon (Execute all) → refresh the *Schemas* panel; `bytebites` appears with 12 tables.

**Or from a terminal:**

```
mysql -u root -p < sql/schema.sql
```

### 5. Load the sample data

```
python sql/seed.py --size full --password YOUR_MYSQL_PASSWORD
```

Check in Workbench: `SELECT COUNT(*) FROM bytebites.listings;` should return about 11,000 rows.

### 6. Run the app

```
flask run --debug
```

Open http://127.0.0.1:5000.

## Every time someone changes the schema

```
git pull
mysql -u root -p < sql/schema.sql                   (or run it in Workbench)
python sql/seed.py --size full --password YOUR_MYSQL_PASSWORD
```

`schema.sql` drops the old database first, so this always gives a clean, up-to-date copy.

## Other SQL files

| File | What it does |
|---|---|
| `sql/schema_<name>.sql` | Each member's own tables (the same definitions as in `schema.sql`) |
| `sql/crud_<name>.sql` | Example INSERT / SELECT / UPDATE / DELETE operations on that member's tables |
| `sql/queries_<name>.sql` | That member's complex queries from Milestone 2 |
| `sql/tests_<name>.sql` | Integrity constraint tests: each statement marked *Expected: ERROR* must fail. Runs in one transaction and rolls back, so it leaves no data. Run with `mysql -u root -p --force < sql/tests_<name>.sql`, or in Workbench turn off *Query → Stop Script Execution on Errors* first |

Run these only after `schema.sql` and `seed.py`.

## Team rules

1. Change the database **only through `sql/schema.sql`** (each member edits their own tables) and commit the change. Changes made only in your local Workbench are lost on the next rebuild and do not reach the others.
2. After changing the schema, check that `seed.py` still runs, then tell the group: "schema changed, pull and rebuild".
3. The database name is always lowercase `bytebites`.
4. Commit only your own parts, from your own GitHub account, with clear messages.
