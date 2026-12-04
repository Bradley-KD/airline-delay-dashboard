# PostgreSQL setup: project login and DBeaver connection

This guide covers two optional steps:

- a dedicated login for this project, so day-to-day work doesn't use the `postgres` superuser
- a saved DBeaver connection

Run the commands in PowerShell. They assume `psql` is on your PATH.

## 1. Create a project login role

Connect as the superuser once:

```powershell
psql -h localhost -U postgres -d postgres
```

Inside psql, run:

```sql
CREATE ROLE airline_analyst LOGIN;
\password airline_analyst
ALTER DATABASE airline_delays OWNER TO airline_analyst;
\c airline_delays
DO $$
DECLARE r record;
BEGIN
    FOR r IN
        SELECT format('ALTER %s public.%I OWNER TO airline_analyst',
                      CASE c.relkind WHEN 'v' THEN 'VIEW' ELSE 'TABLE' END, c.relname) AS stmt
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'public' AND c.relkind IN ('r', 'v')
    LOOP
        EXECUTE r.stmt;
    END LOOP;
END $$;
\q
```

- `\password` prompts for the new password twice, so it is never written into your command history.
- The `DO` block hands every table and view in `airline_delays` to the new role. Indexes follow their tables automatically.
- Because the role owns the database, it can re-run all five SQL scripts. It has no access to your other databases and no superuser rights.

## 2. Update the password file

Open the password file:

```powershell
notepad "$env:APPDATA\postgresql\pgpass.conf"
```

Add a line for the new role:

```
localhost:5432:airline_delays:airline_analyst:YOUR_NEW_PASSWORD
```

You can then delete the `postgres` line. When you do need superuser access, connect with `psql -U postgres -W`, which prompts for the password.

## 3. Set connection defaults

These user environment variables let you type plain `psql`, or the commands in the README, without `-h`, `-U` or `-d`:

```powershell
setx PGHOST localhost
setx PGUSER airline_analyst
setx PGDATABASE airline_delays
```

Open a new terminal for them to take effect. Then `psql -c "select count(*) from flights"` should return `6879484` without a password prompt.

## 4. Save the DBeaver connection

1. In DBeaver, choose **Database → New Database Connection → PostgreSQL**.
2. On the **Main** tab:
   - Host: `localhost`, Port: `5432`
   - Database: `airline_delays`
   - Authentication: *Database Native*
   - Username: `airline_analyst`
   - Password: your new password, with **Save password** ticked
3. If DBeaver offers to download the PostgreSQL driver, accept it.
4. Click **Test Connection**. It should report "Connected".
5. On the **PostgreSQL** tab, leave *Show all databases* unticked so only this project appears.
6. Name the connection `airline_delays (local)` and click **Finish**.
7. To run a script: open `sql/04_analysis.sql` with **File → Open File**, choose this connection as the active data source, then **Execute SQL Script** (Alt+X).
