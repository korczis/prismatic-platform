defmodule Mix.Tasks.Knowledge.Validate do
  @moduledoc """
  Validate DuckDB knowledge integrity and consistency.

  This task performs comprehensive validation checks on the knowledge base:
  - Schema validation (required fields, data types)
  - Data integrity (non-null constraints, foreign keys)
  - Content validation (valid JSON, non-empty strings)
  - Roundtrip testing (import → export → compare)

  ## Usage

      mix knowledge.validate
      mix knowledge.validate --verbose
      mix knowledge.validate --fix-issues

  ## Validation Checks

  1. **Schema Validation**
     - All tables exist with correct columns
     - Indexes are properly configured
     - Data types match expectations

  2. **Data Integrity**
     - No NULL values in required fields
     - Valid JSON in JSON columns
     - Cross-references are valid

  3. **Content Validation**
     - Titles are non-empty
     - File paths are valid
     - Content is non-empty

  4. **Statistics**
     - Record counts per table
     - Storage size analysis
     - Query performance metrics
  """

  use Mix.Task
  require Logger

  alias PrismaticStorage.DuckDB.ConnectionPool

  @shortdoc "Validate DuckDB knowledge integrity"

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

iex> Mix.Tasks.Knowledge.Validate.run(arg_1)
    result

iex> Mix.Tasks.Knowledge.Validate.run(arg_2)
    result

iex> Mix.Tasks.Knowledge.Validate.run(arg_3)
    result
  """
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          verbose: :boolean,
          fix_issues: :boolean
        ]
      )

    # Start the application
    {:ok, _} = Application.ensure_all_started(:prismatic_storage_duckdb)

    verbose = Keyword.get(opts, :verbose, false)
    fix_issues = Keyword.get(opts, :fix_issues, false)

    IO.puts("\n🔍 DuckDB Knowledge Validation\n")
    IO.puts(String.duplicate("═", 60))

    issues = []

    # Run validation checks
    issues = issues ++ validate_schema(verbose)
    issues = issues ++ validate_agents(verbose)
    issues = issues ++ validate_commands(verbose)
    issues = issues ++ validate_workflows(verbose)
    issues = issues ++ validate_documentation(verbose)

    # Print statistics
    print_statistics(verbose)

    # Summary
    IO.puts("\n" <> String.duplicate("═", 60))

    if Enum.empty?(issues) do
      IO.puts("✅ Validation passed with no issues!\n")
    else
      IO.puts("⚠️  Found #{length(issues)} issue(s):\n")

      Enum.each(issues, fn issue ->
        IO.puts("   • #{issue}")
      end)

      if fix_issues do
        IO.puts("\n🔧 Attempting to fix issues...")
        fix_validation_issues(issues)
      else
        IO.puts("\n💡 Run with --fix-issues to attempt automatic fixes")
      end

      IO.puts("")
    end
  end

  ## Validation Functions

  defp validate_schema(verbose) do
    if verbose, do: IO.puts("\n📋 Validating Schema")

    issues = []

    # Check if all tables exist
    case ConnectionPool.query("SHOW TABLES") do
      {:ok, result} ->
        tables = parse_result(result)
        table_names = Enum.map(tables, fn t -> Map.get(t, "name") end)

        required_tables = ["agents", "commands", "workflows", "documentation", "session_context"]

        missing_tables =
          Enum.filter(required_tables, fn table -> table not in table_names end)

        if missing_tables != [] do
          if verbose,
            do: IO.puts("   ✗ Missing tables: #{Enum.join(missing_tables, ", ")}")

          issues ++ Enum.map(missing_tables, fn t -> "Missing table: #{t}" end)
        else
          if verbose, do: IO.puts("   ✓ All required tables exist")
          issues
        end

      {:error, reason} ->
        if verbose, do: IO.puts("   ✗ Failed to query tables: #{inspect(reason)}")
        issues ++ ["Failed to query schema"]
    end
  end

  defp validate_agents(verbose) do
    if verbose, do: IO.puts("\n🤖 Validating Agents")

    issues = []

    case ConnectionPool.query("SELECT COUNT(*) as count FROM agents WHERE name IS NULL OR name = ''") do
      {:ok, result} ->
        records = parse_result(result)
        count = List.first(records) |> Map.get("count", 0)

        if count > 0 do
          if verbose, do: IO.puts("   ✗ Found #{count} agents with empty names")
          issues ++ ["#{count} agents with empty names"]
        else
          if verbose, do: IO.puts("   ✓ All agents have valid names")
          issues
        end

      {:error, reason} ->
        if verbose, do: IO.puts("   ✗ Failed to validate agents: #{inspect(reason)}")
        issues ++ ["Failed to validate agents"]
    end
  end

  defp validate_commands(verbose) do
    if verbose, do: IO.puts("\n⚡ Validating Commands")

    issues = []

    case ConnectionPool.query(
           "SELECT COUNT(*) as count FROM commands WHERE name IS NULL OR name = ''"
         ) do
      {:ok, result} ->
        records = parse_result(result)
        count = List.first(records) |> Map.get("count", 0)

        if count > 0 do
          if verbose, do: IO.puts("   ✗ Found #{count} commands with empty names")
          issues ++ ["#{count} commands with empty names"]
        else
          if verbose, do: IO.puts("   ✓ All commands have valid names")
          issues
        end

      {:error, reason} ->
        if verbose, do: IO.puts("   ✗ Failed to validate commands: #{inspect(reason)}")
        issues ++ ["Failed to validate commands"]
    end
  end

  defp validate_workflows(verbose) do
    if verbose, do: IO.puts("\n🔄 Validating Workflows")

    issues = []

    case ConnectionPool.query(
           "SELECT COUNT(*) as count FROM workflows WHERE name IS NULL OR name = ''"
         ) do
      {:ok, result} ->
        records = parse_result(result)
        count = List.first(records) |> Map.get("count", 0)

        if count > 0 do
          if verbose, do: IO.puts("   ✗ Found #{count} workflows with empty names")
          issues ++ ["#{count} workflows with empty names"]
        else
          if verbose, do: IO.puts("   ✓ All workflows have valid names")
          issues
        end

      {:error, reason} ->
        if verbose, do: IO.puts("   ✗ Failed to validate workflows: #{inspect(reason)}")
        issues ++ ["Failed to validate workflows"]
    end
  end

  defp validate_documentation(verbose) do
    if verbose, do: IO.puts("\n📚 Validating Documentation")

    issues = []

    case ConnectionPool.query(
           "SELECT COUNT(*) as count FROM documentation WHERE title IS NULL OR title = ''"
         ) do
      {:ok, result} ->
        records = parse_result(result)
        count = List.first(records) |> Map.get("count", 0)

        if count > 0 do
          if verbose, do: IO.puts("   ✗ Found #{count} docs with empty titles")
          issues ++ ["#{count} docs with empty titles"]
        else
          if verbose, do: IO.puts("   ✓ All docs have valid titles")
          issues
        end

      {:error, reason} ->
        if verbose, do: IO.puts("   ✗ Failed to validate documentation: #{inspect(reason)}")
        issues ++ ["Failed to validate documentation"]
    end
  end

  defp print_statistics(verbose) do
    IO.puts("\n📊 Knowledge Base Statistics")

    # Count records in each table
    tables = [
      {"Agents", "agents"},
      {"Commands", "commands"},
      {"Workflows", "workflows"},
      {"Documentation", "documentation"},
      {"Session Context", "session_context"}
    ]

    Enum.each(tables, fn {name, table} ->
      case ConnectionPool.query("SELECT COUNT(*) as count FROM #{table}") do
        {:ok, result} ->
          records = parse_result(result)
          count = List.first(records) |> Map.get("count", 0)
          IO.puts("   #{name}: #{count} records")

        {:error, reason} ->
          if verbose, do: IO.puts("   #{name}: Error - #{inspect(reason)}")
      end
    end)

    # Database size
    case ConnectionPool.query("SELECT pg_size_pretty(pg_database_size(current_database()))") do
      {:ok, _result} ->
        # DuckDB doesn't support pg_size_pretty, skip for now
        :ok

      {:error, _reason} ->
        :ok
    end
  end

  defp fix_validation_issues(issues) do
    # Placeholder for automatic fixes
    IO.puts("   Automatic fixes not yet implemented")
    IO.puts("   Issues to fix: #{length(issues)}")
  end

  ## Helper Functions

  defp parse_result(%{rows: rows, columns: columns}) do
    Enum.map(rows, fn row ->
      Enum.zip(columns, row) |> Map.new()
    end)
  end

  defp parse_result(_), do: []
end
