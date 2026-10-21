defmodule Prismatic.Repo.MigrationsInventoryTest do
  @moduledoc """
  Regression tests for #1938: the `osint_tool_runs` and provenance migrations must sit
  on the path `Prismatic.Repo` actually migrates from.

  They used to live under `apps/prismatic_web/priv/repo/migrations/`. No runner loads
  that directory (`PrismaticWeb.Repo` is a `defdelegate` stub and both release
  modules call `Ecto.Migrator.run/3` with `Prismatic.Repo`'s default path), so the
  tables behind `PrismaticOsintCore.Schemas.{ToolRun, ProvenanceArtifact,
  ProvenanceAssertion}` were created nowhere and every write to them failed with
  `undefined_table`.

  The tests pin three things:

  - the inventory: `Ecto.Migrator.migrations(Prismatic.Repo)` lists all five files by
    version and name, and none of the five versions is left in the prismatic_web
    directory;
  - the outcome: the test database, migrated by the `test` alias, holds the three
    tables with every column the schemas read, the artifact foreign key and the
    unique content-hash index that artifact deduplication relies on;
  - the conditional DDL: re-running each migration against a database that already
    holds its objects is a no-op, and a database missing part of them gets that part
    restored instead of failing the run;
  - the recorded-but-incomplete state (#1902): a database whose `schema_migrations`
    records all five versions but lacks their columns, foreign key or tables is
    repaired by the next `Ecto.Migrator.run/3`, through
    `20261021120000_ensure_osint_provenance_schema.exs`. The migrator selects pending
    migrations by version alone, so the five moved files never run there again.

  The expected columns come from the schemas' own `__schema__/1` reflection, so a
  field added to a schema without a migration turns the column check red.
  """

  use Prismatic.DataCase, async: false

  @moduletag :unit

  @files [
    "20260223120000_create_osint_tool_runs.exs",
    "20260328110000_add_entity_case_to_tool_runs.exs",
    "20260721090000_create_provenance_artifacts.exs",
    "20260721090500_add_provenance_to_osint_tool_runs.exs",
    "20260721091000_create_provenance_assertions.exs"
  ]

  @ensure_file "20261021120000_ensure_osint_provenance_schema.exs"
  @all_files @files ++ [@ensure_file]

  @schemas [
    PrismaticOsintCore.Schemas.ToolRun,
    PrismaticOsintCore.Schemas.ProvenanceArtifact,
    PrismaticOsintCore.Schemas.ProvenanceAssertion
  ]

  @artifact_fk "osint_tool_runs_artifact_id_fkey"

  # __DIR__ is apps/prismatic/test/prismatic/repo; four levels up is apps/.
  @web_app_dir Path.expand("../../../../prismatic_web", __DIR__)

  describe "inventory" do
    test "Ecto.Migrator.migrations(Prismatic.Repo) lists the five files and the repair" do
      listed =
        for {_status, version, name} <- Ecto.Migrator.migrations(Repo), do: {version, name}

      for file <- @all_files do
        {version, name} = version_and_name(file)

        assert {version, name} in listed,
               "#{file} is not on the migration path of Prismatic.Repo"

        assert Enum.count(listed, fn {v, _} -> v == version end) == 1,
               "version #{version} is defined more than once on the migration path"
      end
    end

    test "each file defines a Prismatic.Repo migration module" do
      for file <- @all_files do
        module = load_migration!(file)

        assert ["Prismatic", "Repo", "Migrations" | _] = Module.split(module),
               "#{file} defines #{inspect(module)}"
      end
    end

    test "the repair migration sorts after all five it repairs" do
      {ensure_version, _} = version_and_name(@ensure_file)

      for file <- @files do
        {version, _} = version_and_name(file)
        assert version < ensure_version, "#{file} would run after the repair"
      end
    end

    test "the expected columns are read from the three schemas" do
      # Positive control: an empty reflection would make the column check vacuous.
      for {table, columns} <- expected_columns() do
        assert "id" in columns and "inserted_at" in columns,
               "#{table}: reflection returned #{inspect(columns)}"
      end

      assert Map.keys(expected_columns()) |> Enum.sort() ==
               ~w(osint_tool_runs provenance_artifacts provenance_assertions)
    end

    test "no copy of the five versions is left under prismatic_web" do
      # Positive control: a wrong relative path would make the check below vacuous.
      assert File.regular?(Path.join(@web_app_dir, "mix.exs")),
             "expected the prismatic_web app at #{@web_app_dir}"

      web_migrations =
        case File.ls(Path.join(@web_app_dir, "priv/repo/migrations")) do
          {:ok, files} -> files
          {:error, :enoent} -> []
        end

      for file <- @files do
        {version, _name} = version_and_name(file)
        prefix = "#{version}_"

        assert Enum.filter(web_migrations, &String.starts_with?(&1, prefix)) == [],
               "a #{prefix}* migration still sits under prismatic_web, which no runner loads"
      end
    end
  end

  describe "migrated test database" do
    test "holds the three tables with every column the schemas use" do
      for {table, expected} <- expected_columns() do
        missing = MapSet.difference(MapSet.new(expected), columns(table))

        assert MapSet.size(missing) == 0,
               "#{table} lacks #{inspect(Enum.sort(missing))}"
      end
    end

    test "links osint_tool_runs.artifact_id to provenance_artifacts" do
      assert artifact_fk_exists?()
    end

    test "keeps provenance_artifacts.content_hash unique" do
      %{rows: rows} =
        Repo.query!(
          "SELECT indexdef FROM pg_indexes WHERE schemaname = current_schema() AND indexname = $1",
          ["provenance_artifacts_content_hash_index"]
        )

      assert [[indexdef]] = rows
      assert indexdef =~ ~r/^CREATE UNIQUE INDEX/
    end
  end

  describe "conditional DDL" do
    test "re-running every migration over its existing objects changes nothing" do
      before = Map.new(expected_columns(), fn {table, _} -> {table, columns(table)} end)

      for file <- @all_files do
        assert :ok = run_forward!(file), "#{file} failed on objects that already exist"
      end

      for {table, cols} <- before do
        assert columns(table) == cols
      end

      assert artifact_fk_exists?()
    end

    test "restores entity_id and dd_case_id when the table lacks them" do
      Repo.query!("ALTER TABLE osint_tool_runs DROP COLUMN entity_id, DROP COLUMN dd_case_id")
      refute MapSet.member?(columns("osint_tool_runs"), "entity_id")

      assert :ok = run_forward!("20260328110000_add_entity_case_to_tool_runs.exs")

      assert MapSet.subset?(MapSet.new(~w(entity_id dd_case_id)), columns("osint_tool_runs"))
      assert index_exists?("osint_tool_runs_entity_id_index")
      assert index_exists?("osint_tool_runs_entity_id_tool_slug_index")
    end

    test "restores the artifact foreign key when only the columns exist" do
      Repo.query!("ALTER TABLE osint_tool_runs DROP CONSTRAINT #{@artifact_fk}")
      refute artifact_fk_exists?()

      assert :ok = run_forward!("20260721090500_add_provenance_to_osint_tool_runs.exs")

      assert artifact_fk_exists?()
    end

    test "an artifact foreign key under another name is not duplicated" do
      Repo.query!("""
      ALTER TABLE osint_tool_runs
        DROP CONSTRAINT #{@artifact_fk},
        ADD CONSTRAINT legacy_tool_runs_artifact_fk
          FOREIGN KEY (artifact_id) REFERENCES provenance_artifacts (id)
      """)

      assert artifact_fks() == ["legacy_tool_runs_artifact_fk"]

      assert :ok = run_forward!("20260721090500_add_provenance_to_osint_tool_runs.exs")
      assert :ok = run_forward!(@ensure_file)

      assert artifact_fks() == ["legacy_tool_runs_artifact_fk"]
    end

    test "down/0 of the two alter migrations removes their objects and up/0 restores them" do
      added = ~w(entity_id dd_case_id artifact_id content_hash)
      assert MapSet.subset?(MapSet.new(added), columns("osint_tool_runs"))

      assert :ok = run_migration!("20260721090500_add_provenance_to_osint_tool_runs.exs", :down)
      assert :ok = run_migration!("20260328110000_add_entity_case_to_tool_runs.exs", :down)

      assert MapSet.disjoint?(MapSet.new(added), columns("osint_tool_runs"))
      refute artifact_fk_exists?()
      refute index_exists?("osint_tool_runs_entity_id_index")
      refute index_exists?("osint_tool_runs_artifact_id_index")

      # The conditional removals tolerate objects that are already gone.
      assert :ok = run_migration!("20260328110000_add_entity_case_to_tool_runs.exs", :down)

      assert :ok = run_forward!("20260328110000_add_entity_case_to_tool_runs.exs")
      assert :ok = run_forward!("20260721090500_add_provenance_to_osint_tool_runs.exs")

      assert MapSet.subset?(MapSet.new(added), columns("osint_tool_runs"))
      assert artifact_fk_exists?()
    end
  end

  describe "versions recorded, objects missing (#1902)" do
    test "the next migrate restores the columns and the foreign key" do
      Repo.query!("""
      ALTER TABLE osint_tool_runs
        DROP COLUMN entity_id,
        DROP COLUMN dd_case_id,
        DROP COLUMN artifact_id CASCADE,
        DROP COLUMN content_hash
      """)

      refute artifact_fk_exists?()
      forget_version!(@ensure_file)

      # The five owning migrations stay recorded, so only the repair is pending.
      for file <- @files do
        {version, _} = version_and_name(file)
        assert version_recorded?(version), "#{file} is not recorded in schema_migrations"
      end

      {ensure_version, _} = version_and_name(@ensure_file)
      assert migrate_pending!() == [ensure_version]

      expected = MapSet.new(expected_columns()["osint_tool_runs"])

      assert MapSet.subset?(expected, columns("osint_tool_runs")),
             "osint_tool_runs lacks " <>
               inspect(Enum.sort(MapSet.difference(expected, columns("osint_tool_runs"))))

      assert artifact_fk_exists?()

      for index <- ~w(osint_tool_runs_entity_id_index osint_tool_runs_dd_case_id_index
                      osint_tool_runs_entity_id_tool_slug_index
                      osint_tool_runs_artifact_id_index osint_tool_runs_content_hash_index) do
        assert index_exists?(index), "#{index} was not restored"
      end
    end

    test "the next migrate recreates the three tables when they are gone" do
      Repo.query!("DROP TABLE osint_tool_runs, provenance_assertions, provenance_artifacts")
      forget_version!(@ensure_file)

      {ensure_version, _} = version_and_name(@ensure_file)
      assert migrate_pending!() == [ensure_version]

      for {table, expected} <- expected_columns() do
        missing = MapSet.difference(MapSet.new(expected), columns(table))
        assert MapSet.size(missing) == 0, "#{table} lacks #{inspect(Enum.sort(missing))}"
      end

      assert artifact_fk_exists?()
      assert index_exists?("provenance_artifacts_content_hash_index")
    end
  end

  # Column names of every field of every schema, keyed by table.
  defp expected_columns do
    Map.new(@schemas, fn schema ->
      columns =
        for field <- schema.__schema__(:fields),
            do: Atom.to_string(schema.__schema__(:field_source, field))

      {schema.__schema__(:source), columns}
    end)
  end

  defp forget_version!(file) do
    {version, _} = version_and_name(file)
    Repo.query!("DELETE FROM schema_migrations WHERE version = $1", [version])
    refute version_recorded?(version)
  end

  defp version_recorded?(version) do
    %{rows: [[recorded]]} =
      Repo.query!("SELECT EXISTS (SELECT 1 FROM schema_migrations WHERE version = $1)", [
        version
      ])

    recorded
  end

  # The public entry point a release uses (`Prismatic.Release.migrate/0`), inside the
  # test's sandbox transaction, so the rows and DDL roll back with the test. The
  # migration lock is off: it holds the shared sandbox connection in an outer
  # transaction while the migrator's task waits for that same connection. Pending
  # migrations are still selected by version, exactly as in a release.
  defp migrate_pending! do
    with_module_conflicts_ignored(fn ->
      Ecto.Migrator.run(Repo, :up, all: true, log: false, migration_lock: false)
    end)
  end

  defp with_module_conflicts_ignored(fun) do
    previous = Code.get_compiler_option(:ignore_module_conflict)
    Code.put_compiler_option(:ignore_module_conflict, true)

    try do
      fun.()
    after
      Code.put_compiler_option(:ignore_module_conflict, previous)
    end
  end

  defp version_and_name(file) do
    [version, rest] = String.split(file, "_", parts: 2)
    {String.to_integer(version), Path.rootname(rest)}
  end

  # Migrations live under priv/ and are not compiled into the application. Compile
  # the file the way Ecto.Migrator does, tolerating a module already loaded by the
  # `ecto.migrate` step of the `test` alias.
  defp load_migration!(file) do
    path = Path.join(Ecto.Migrator.migrations_path(Repo), file)

    modules = with_module_conflicts_ignored(fn -> Code.compile_file(path) end)

    migrations =
      for {module, _binary} <- modules,
          function_exported?(module, :__migration__, 0),
          do: module

    case migrations do
      [module] -> module
      found -> flunk("#{file} defines #{length(found)} migration modules, expected 1")
    end
  end

  defp run_forward!(file), do: run_migration!(file, :up)

  # The migration DSL needs the runner's process context; Ecto.Migration.Runner
  # provides it inside the test's sandbox transaction without going near
  # schema_migrations. PostgreSQL runs DDL transactionally, so nothing survives.
  # The tuple mirrors what Ecto.Migrator passes for an explicit up/0 or down/0
  # (direction :forward); it is ecto_sql-internal and pinned by mix.lock.
  defp run_migration!(file, operation) when operation in [:up, :down] do
    module = load_migration!(file)

    {:ok, runner} =
      Ecto.Migration.Runner.start_link(
        {self(), Repo, Repo.config(), module, :forward, operation, %{level: false, sql: false}}
      )

    Ecto.Migration.Runner.metadata(runner, [])

    try do
      cond do
        function_exported?(module, operation, 0) -> apply(module, operation, [])
        operation == :up -> module.change()
        true -> flunk("#{file} has no down/0")
      end

      Ecto.Migration.Runner.flush()
      :ok
    after
      Ecto.Migration.Runner.stop()
    end
  end

  defp columns(table) do
    %{rows: rows} =
      Repo.query!(
        """
        SELECT column_name FROM information_schema.columns
        WHERE table_schema = current_schema() AND table_name = $1
        """,
        [table]
      )

    MapSet.new(rows, fn [column] -> column end)
  end

  defp index_exists?(name) do
    %{rows: [[exists]]} =
      Repo.query!(
        "SELECT EXISTS (SELECT 1 FROM pg_indexes WHERE schemaname = current_schema() " <>
          "AND indexname = $1)",
        [name]
      )

    exists
  end

  # Names of every foreign key from osint_tool_runs(artifact_id) to provenance_artifacts.
  defp artifact_fks do
    %{rows: rows} =
      Repo.query!("""
      SELECT c.conname FROM pg_constraint c
      JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = ANY (c.conkey)
      WHERE c.contype = 'f'
        AND c.conrelid = to_regclass('osint_tool_runs')
        AND c.confrelid = to_regclass('provenance_artifacts')
        AND a.attname = 'artifact_id'
      ORDER BY c.conname
      """)

    Enum.map(rows, fn [name] -> name end)
  end

  defp artifact_fk_exists? do
    %{rows: [[exists]]} =
      Repo.query!(
        """
        SELECT EXISTS (
          SELECT 1 FROM pg_constraint
          WHERE conname = $1
            AND contype = 'f'
            AND conrelid = to_regclass('osint_tool_runs')
            AND confrelid = to_regclass('provenance_artifacts')
        )
        """,
        [@artifact_fk]
      )

    exists
  end
end
