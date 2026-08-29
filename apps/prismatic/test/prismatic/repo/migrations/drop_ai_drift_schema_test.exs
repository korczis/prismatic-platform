# Migrations live under priv/ and are not compiled into the application, so the module has
# to be loaded before it can be referenced. require_file/1 is a no-op if already loaded.
Code.require_file(
  Path.join(:code.priv_dir(:prismatic), "repo/migrations/20260828120000_drop_ai_drift_schema.exs")
)

defmodule Prismatic.Repo.Migrations.DropAiDriftSchemaTest do
  @moduledoc """
  End-to-end tests for the migration that retires the ai_drift schema.

  `Prismatic.Repo.TableGuard` is unit-tested separately; this exercises the migration
  itself — that `up/0` actually refuses when one of its eight tables is populated, that it
  drops them all when they are empty, that it survives tables which were never created,
  and that `down/0` refuses rather than pretend the schema can be rebuilt.

  Drop ORDER matters and is asserted directly: the tables carry real foreign keys, so a
  wrong order fails on a dependency rather than silently doing the right thing.
  """

  use Prismatic.DataCase, async: false

  @moduletag :unit

  @migration Prismatic.Repo.Migrations.DropAiDriftSchema

  # The subset that carries the foreign keys, in the dependency shape the real schema had.
  # ai_drift_audit_logs is the only table referencing ai_drift_policy_versions, so it must
  # be dropped before it; both reference ai_drift_policies, which must go last.
  defp create_schema! do
    Repo.query!("""
    CREATE TABLE ai_drift_policies (
      id serial PRIMARY KEY,
      name text
    )
    """)

    Repo.query!("""
    CREATE TABLE ai_drift_policy_versions (
      id serial PRIMARY KEY,
      policy_id integer REFERENCES ai_drift_policies(id)
    )
    """)

    Repo.query!("""
    CREATE TABLE ai_drift_audit_logs (
      id serial PRIMARY KEY,
      policy_id integer REFERENCES ai_drift_policies(id),
      policy_version_id integer REFERENCES ai_drift_policy_versions(id)
    )
    """)

    for t <- ~w(ai_drift_decisions ai_drift_calibrations ai_drift_monitoring
                ai_drift_deployments) do
      Repo.query!("""
      CREATE TABLE #{t} (
        id serial PRIMARY KEY,
        policy_id integer REFERENCES ai_drift_policies(id)
      )
      """)
    end

    Repo.query!("CREATE TABLE ai_drift_golden_cases (id serial PRIMARY KEY)")
  end

  defp table_exists?(name) do
    %{rows: [[exists]]} =
      Repo.query!("SELECT EXISTS (SELECT 1 FROM pg_tables WHERE tablename = $1)", [name])

    exists
  end

  # up/0 uses Ecto.Migration's drop_if_exists/1, which needs the migration runner's
  # process context; Ecto.Migration.Runner provides it without going near
  # schema_migrations or the real migration path.
  defp run_up! do
    {:ok, runner} =
      Ecto.Migration.Runner.start_link(
        {self(), Repo, Repo.config(), @migration, :forward, :up, %{level: false, sql: false}}
      )

    Ecto.Migration.Runner.metadata(runner, [])

    try do
      @migration.up()
      # flush/0 returns one result per queued command; collapse to a single verdict.
      Ecto.Migration.Runner.flush()
      :ok
    after
      Ecto.Migration.Runner.stop()
    end
  end

  describe "up/0 with populated tables" do
    setup do
      create_schema!()
      Repo.query!("INSERT INTO ai_drift_policies (name) VALUES ('live policy')")
      :ok
    end

    test "refuses to run" do
      assert_raise Ecto.MigrationError, ~r/Refusing to drop ai_drift_policies/, fn ->
        run_up!()
      end
    end

    test "destroys nothing when it refuses" do
      assert_raise Ecto.MigrationError, fn -> run_up!() end

      for t <- ~w(ai_drift_policies ai_drift_policy_versions ai_drift_audit_logs
                  ai_drift_decisions ai_drift_calibrations ai_drift_monitoring
                  ai_drift_deployments ai_drift_golden_cases) do
        assert table_exists?(t), "#{t} was dropped despite the guard refusing"
      end

      assert %{rows: [[1]]} = Repo.query!("SELECT COUNT(*) FROM ai_drift_policies")
    end

    test "refuses on a dependent table too, not only the root one" do
      Repo.query!("DELETE FROM ai_drift_policies")
      Repo.query!("INSERT INTO ai_drift_golden_cases DEFAULT VALUES")

      assert_raise Ecto.MigrationError, ~r/Refusing to drop ai_drift_golden_cases/, fn ->
        run_up!()
      end
    end
  end

  describe "up/0 with empty tables" do
    setup do
      create_schema!()
      :ok
    end

    test "drops all eight tables in an order the foreign keys accept" do
      assert :ok = run_up!()

      for t <- ~w(ai_drift_policies ai_drift_policy_versions ai_drift_audit_logs
                  ai_drift_decisions ai_drift_calibrations ai_drift_monitoring
                  ai_drift_deployments ai_drift_golden_cases) do
        refute table_exists?(t), "#{t} survived the migration"
      end
    end

    test "leaves unrelated tables alone" do
      Repo.query!("CREATE TABLE not_ai_drift_at_all (id serial PRIMARY KEY)")

      assert :ok = run_up!()

      assert table_exists?("not_ai_drift_at_all")
    end
  end

  describe "up/0 on a database that never had the schema" do
    test "is a no-op rather than an error" do
      refute table_exists?("ai_drift_policies")

      assert :ok = run_up!()
    end
  end

  describe "down/0" do
    test "refuses, because the schema no longer exists to rebuild from" do
      assert_raise Ecto.MigrationError, ~r/Irreversible/, fn -> @migration.down() end
    end
  end
end
