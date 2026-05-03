# ECT Ecto Best Practices Policy

**Full Name**: Ecto + Database Best Practices Doctrine
**Acronym**: ECT
**Authority Level**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: Level 2 MODERATE — Pre-commit advisory + CI advisory (escalates to Level 3 BLOCKING in v2.0)
**Version**: 1.0.0
**Created**: 2026-05-04
**Author**: Tomáš Korčák (korczis)
**Motto**: *"Ecto contexts: žádné N+1, žádné raw SQL bez parametrizace, žádné implicitní transakce"*

---

## Doctrine Statement (česky)

**Veškerá Ecto persistence vrstva v Prismatic Platform MUSÍ následovat oficiální Ecto 3.x + ecto_sql best practices, používat parametrizovaný SQL a explicitní transakce. Anti-patterns (N+1 dotazy, neparametrizovaný SQL, business logika ve schématech) jsou ZAKÁZANÉ.**

ECT je 21. doktrínní pilíř.

## Doctrine Statement (English mirror)

**All Ecto persistence layer code MUST follow Ecto 3.x + ecto_sql official best practices: parametrized SQL, explicit transactions, no N+1 queries, no business logic in schemas. Anti-patterns are FORBIDDEN.**

---

## Hard Invariants (BANNED PATTERNS — automatic rejection)

### 1. N+1 query — iteration with implicit DB hit

```elixir
# ❌ BANNED — fires N queries for N posts
posts = Repo.all(Post)
Enum.map(posts, fn p -> p.author.name end)

# ✅ REQUIRED — preload assoc explicitly
posts = Repo.all(from p in Post, preload: [:author])
Enum.map(posts, fn p -> p.author.name end)
```

### 2. Raw SQL with string interpolation (SQL injection)

```elixir
# ❌ BANNED — interpolation = injection
Repo.query("SELECT * FROM users WHERE email = '#{email}'")

# ✅ REQUIRED — parameterized via Ecto.Query OR Repo.query/2 with params list
from(u in User, where: u.email == ^email) |> Repo.all()
Repo.query("SELECT * FROM users WHERE email = $1", [email])
```

### 3. Implicit transactions / missing `Repo.transaction/1` for multi-step writes

```elixir
# ❌ BANNED — partial state on failure
def transfer(from_id, to_id, amount) do
  Accounts.debit(from_id, amount)
  Accounts.credit(to_id, amount)  # if this fails, debit is permanent
end

# ✅ REQUIRED
def transfer(from_id, to_id, amount) do
  Repo.transaction(fn ->
    with {:ok, _} <- Accounts.debit(from_id, amount),
         {:ok, _} <- Accounts.credit(to_id, amount) do
      :ok
    else
      {:error, reason} -> Repo.rollback(reason)
    end
  end)
end

# OR Ecto.Multi (preferred for >2 operations)
Ecto.Multi.new()
|> Ecto.Multi.update(:debit, debit_changeset)
|> Ecto.Multi.update(:credit, credit_changeset)
|> Repo.transaction()
```

### 4. Business logic inside schema modules

```elixir
# ❌ BANNED — schema is data shape, not behavior
defmodule MyApp.User do
  use Ecto.Schema
  schema "users" do ... end

  def send_welcome_email(user), do: ...   # belongs in context
  def calculate_tax(user), do: ...        # belongs in context
end

# ✅ REQUIRED — context module owns operations
defmodule MyApp.Accounts do
  alias MyApp.{User, Mailer}
  def send_welcome_email(%User{} = user), do: Mailer.deliver(...)
  def calculate_tax(%User{} = user), do: ...
end
```

### 5. `Repo.all/1` without `limit/2` on user-input queries

```elixir
# ❌ BANNED — DoS via massive resultset
def search(query), do: Repo.all(from u in User, where: ilike(u.email, ^"%#{query}%"))

# ✅ REQUIRED — explicit limit + pagination
def search(query, opts \\ []) do
  limit = Keyword.get(opts, :limit, 50)
  Repo.all(from u in User, where: ilike(u.email, ^"%#{query}%"), limit: ^limit)
end
```

### 6. Mass-assignment via `cast/3` allowing privileged fields

```elixir
# ❌ BANNED — :is_admin should never be user-castable
def changeset(user, attrs) do
  user |> cast(attrs, [:email, :name, :is_admin])
end

# ✅ REQUIRED — split changesets by trust level
def changeset(user, attrs), do: cast(user, attrs, [:email, :name])
def admin_changeset(user, attrs), do: cast(user, attrs, [:email, :name, :is_admin])
```

### 7. Missing `unique_constraint/3` on schemas with DB unique index

```elixir
# ❌ BANNED — DB raises Postgrex.Error instead of validation error
def changeset(user, attrs) do
  user |> cast(attrs, [:email]) |> validate_required([:email])
end

# ✅ REQUIRED — translate constraint to changeset error
def changeset(user, attrs) do
  user
  |> cast(attrs, [:email])
  |> validate_required([:email])
  |> unique_constraint(:email)
end
```

### 8. `Repo.preload/2` inside hot loop

```elixir
# ❌ BANNED — same N+1 pattern, just hidden
Enum.map(posts, fn p -> p |> Repo.preload(:author) |> ... end)

# ✅ REQUIRED — preload once at the source
posts = Repo.all(from p in Post, preload: [:author])
```

### 9. `select_merge` / `update_all` without explicit fields

```elixir
# ❌ BANNED — silently overwrites unrelated fields
Repo.update_all(User, set: %{updated_at: now})

# ✅ REQUIRED — scoped update + explicit fields
from(u in User, where: u.active == true)
|> Repo.update_all(set: [last_seen_at: now, updated_at: now])
```

### 10. Missing `Ecto.Migration.flush/0` between schema-dependent steps

```elixir
# ❌ BANNED — schema cache stale, INSERT fails
def change do
  alter table(:users) do
    add :role, :string, default: "user"
  end
  execute "UPDATE users SET role = 'admin' WHERE id IN (1,2,3)"
end

# ✅ REQUIRED
def change do
  alter table(:users) do
    add :role, :string, default: "user"
  end
  flush()
  execute "UPDATE users SET role = 'admin' WHERE id IN (1,2,3)"
end
```

### 11. Production migrations creating indexes WITHOUT `concurrently: true`

```elixir
# ❌ BANNED — locks table during deploy
create index(:posts, [:author_id])

# ✅ REQUIRED on Postgres — concurrent index, no lock
create index(:posts, [:author_id], concurrently: true)
# AND in migration head:
@disable_ddl_transaction true
@disable_migration_lock true
```

### 12. `Repo.insert!/1` / `Repo.update!/1` / `Repo.delete!/1` in non-test code paths

```elixir
# ❌ BANNED in lib/ — bang variants raise on changeset error, no graceful handling
def create_user(attrs), do: %User{} |> User.changeset(attrs) |> Repo.insert!()

# ✅ REQUIRED — return tuple, let caller decide
def create_user(attrs), do: %User{} |> User.changeset(attrs) |> Repo.insert()

# Bang variants OK in: test/, seeds.exs, mix tasks where crash = fail-fast
```

### 13. `where:` with non-pinned external var (compile error in modern Ecto, still seen in legacy)

```elixir
# ❌ BANNED
from(u in User, where: u.id == user_id)

# ✅ REQUIRED — pin operator
from(u in User, where: u.id == ^user_id)
```

### 14. Schema `belongs_to` / `has_many` without `:foreign_key` when names diverge

```elixir
# ❌ BANNED — Ecto guesses wrong, runtime error
schema "posts" do
  belongs_to :writer, User    # FK column actually `user_id`, not `writer_id`
end

# ✅ REQUIRED
schema "posts" do
  belongs_to :writer, User, foreign_key: :user_id
end
```

### 15. Querying via `Repo` directly from controllers / LiveViews

```elixir
# ❌ BANNED — bypasses context boundary
def mount(_, _, socket) do
  posts = Repo.all(Post)
  {:ok, assign(socket, posts: posts)}
end

# ✅ REQUIRED — call context function
def mount(_, _, socket) do
  posts = MyApp.Blog.list_posts()
  {:ok, assign(socket, posts: posts)}
end
```

---

## Recommended Patterns

1. **`Ecto.Multi`** for >2 dependent writes
2. **`select` clauses** to fetch only needed fields (`select: [:id, :email]`)
3. **`Ecto.Adapters.SQL.Sandbox`** in test config; use `:shared` mode only when async: false
4. **Telemetry via `Ecto.Telemetry`** — emit `[:my_app, :repo, :query]` spans
5. **`Ecto.Changeset.prepare_changes/2`** for inline pre-insert hooks (e.g., set `slug` from `title`)
6. **Read replicas** via `read_only: true` Repo config when scale demands
7. **Connection pool sizing**: `pool_size = (CPU_cores * 2)` baseline; tune per profile
8. **`@primary_key {:id, :binary_id, autogenerate: true}`** — UUIDs over integer for distributed scenarios
9. **Composable queries** — `def list_posts(opts), do: from(p in Post) |> filter_by(opts) |> sort_by(opts) |> Repo.all()`
10. **`pg_stat_statements` + `mix ecto.dump`** for migration drift detection

---

## Bypass

- **Per-file**: `# ECT:OK — <reason>` in module head
- **Per-commit**: `[skip-ect]` in subject (audited)
- **Emergency env**: `ECT_BYPASS=1`

---

## Detection (pre-commit grep)

```bash
# Rule 2: SQL interpolation
grep -nE 'Repo\.query.*"[^"]*#{' file.ex

# Rule 4: defp ending in _email/_changeset/_calculate inside schema files
grep -lE 'use Ecto\.Schema' apps/**/lib/**/*.ex | xargs grep -nE '^\s*def\s+(send_|calculate_|deliver_|notify_)'

# Rule 12: bang variants in lib/
grep -rnE 'Repo\.(insert|update|delete)!' apps/*/lib/

# Rule 13: missing pin operator (fragile heuristic)
grep -nE 'where:.*== [a-z_]+\s*[\),]' file.ex | grep -v '== \^'

# Rule 15: Repo direct call from web layer
grep -rnE 'Repo\.(all|get|one)' apps/*_web/lib/
```

---

## Validation Commands

```bash
just validate-ect             # advisory scan
mix check.doctrines           # CI gate (ECT included)
just validate-ect --fix       # auto-fix where possible
```

---

**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Status**: Pillar #21 — ACTIVE Level 2 MODERATE
**Last Updated**: 2026-05-04
