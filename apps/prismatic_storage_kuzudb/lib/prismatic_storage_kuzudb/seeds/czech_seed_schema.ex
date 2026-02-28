defmodule PrismaticStorageKuzudb.Seeds.CzechSeedSchema do
  @moduledoc """
  KuzuDB schema management for Czech seed datasets.

  Handles CREATE TABLE statements, schema validation, and
  table lifecycle management (create/drop/exists checks).
  """

  @doc """
  Apply KuzuDB schema for Czech dataset version.

  Executes DDL statements to create node and relationship tables.
  Idempotent - safe to run multiple times.
  """
  @spec apply_schema(PrismaticStorageKuzudb.t(), atom(), atom()) :: :ok | {:error, term()}
  def apply_schema(adapter, dataset, version) do
    with {:ok, ddl_statements} <- get_schema_ddl(dataset, version),
         :ok <- execute_ddl_statements(adapter, ddl_statements) do
      :ok
    end
  end

  @doc """
  Drop all tables for Czech dataset.

  Removes both node and relationship tables.
  Used for reset operations.
  """
  @spec drop_schema(PrismaticStorageKuzudb.t(), atom(), atom()) :: :ok | {:error, term()}
  def drop_schema(adapter, dataset, version) do
    with {:ok, drop_statements} <- get_drop_statements(dataset, version),
         :ok <- execute_ddl_statements(adapter, drop_statements) do
      :ok
    end
  end

  @doc """
  Check if schema tables exist in KuzuDB.
  """
  @spec schema_exists?(PrismaticStorageKuzudb.t(), atom(), atom()) :: boolean()
  def schema_exists?(adapter, dataset, version) do
    required_tables = get_required_tables(dataset, version)

    Enum.all?(required_tables, fn table_name ->
      table_exists?(adapter, table_name)
    end)
  end

  # Private helpers

  defp get_schema_ddl(dataset, version) do
    dataset_str = Atom.to_string(dataset)
    version_str = Atom.to_string(version)
    filename = "#{dataset_str}_seed_#{version_str}.cypher"

    case get_schema_file_path(filename) do
      {:ok, schema_path} ->
        case File.read(schema_path) do
          {:ok, content} ->
            statements = parse_cypher_statements(content)
            {:ok, statements}

          error ->
            error
        end

      error ->
        error
    end
  end

  defp get_drop_statements(dataset, version) do
    # Generate DROP TABLE statements for all tables
    required_tables = get_required_tables(dataset, version)

    # Drop relationship tables first (they depend on node tables)
    rel_tables = Enum.filter(required_tables, &String.contains?(&1, "_"))
    node_tables = required_tables -- rel_tables

    drop_statements =
      (rel_tables ++ node_tables)
      |> Enum.map(fn table -> "DROP TABLE IF EXISTS #{table};" end)

    {:ok, drop_statements}
  end

  defp get_required_tables(_dataset, _version) do
    [
      # Node tables
      "Jurisdiction",
      "Person",
      "Company",
      "Organization",
      "SeedMetadata",

      # Relationship tables
      "ADVISES_PC",
      "ADVISES_PO",
      "ASSOCIATED_WITH_PP",
      "ASSOCIATED_WITH_PC",
      "ASSOCIATED_WITH_CC",
      "ASSOCIATED_WITH_CO",
      "BOARD_OF_PC",
      "BOARD_OF_PO",
      "INVOLVED_IN_PC",
      "INVOLVED_IN_PO",
      "LOCATED_IN_CJ",
      "LOCATED_IN_OJ",
      "LOCATED_IN_PJ",
      "OWNS_PC",
      "OWNS_CC",
      "WORKS_AT_PC",
      "WORKS_AT_PO"
    ]
  end

  defp get_schema_file_path(filename) do
    case :code.priv_dir(:prismatic_storage_kuzudb) do
      {:error, :bad_name} ->
        # Development fallback
        app_dir = Application.app_dir(:prismatic_storage_kuzudb, "priv")
        path = Path.join([app_dir, "seeds", "schemas", filename])
        {:ok, path}

      priv_dir ->
        path = Path.join([to_string(priv_dir), "seeds", "schemas", filename])
        {:ok, path}
    end
  end

  defp parse_cypher_statements(content) do
    content
    |> String.split(~r/;\s*\n/)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(fn statement ->
      String.starts_with?(statement, "--") or String.trim(statement) == ""
    end)
    |> Enum.map(fn statement ->
      # Ensure statements end with semicolon
      if String.ends_with?(statement, ";") do
        statement
      else
        statement <> ";"
      end
    end)
  end

  defp execute_ddl_statements(adapter, statements) do
    Enum.reduce_while(statements, :ok, fn statement, :ok ->
      case PrismaticStorageKuzudb.query(adapter, statement) do
        {:ok, _result} ->
          {:cont, :ok}

        {:error, reason} ->
          {:halt, {:error, {:ddl_execution_failed, statement, reason}}}
      end
    end)
  end

  defp table_exists?(adapter, table_name) do
    # Query KuzuDB system tables to check if table exists
    # KuzuDB uses SHOW TABLES or information schema queries
    query = "SHOW TABLES;"

    case PrismaticStorageKuzudb.query(adapter, query) do
      {:ok, result} ->
        # Check if table_name appears in result
        # This is a simplified check - actual implementation may need
        # to parse the result structure from KuzuDB
        result_str = inspect(result)
        String.contains?(result_str, table_name)

      {:error, _reason} ->
        false
    end
  end
end
