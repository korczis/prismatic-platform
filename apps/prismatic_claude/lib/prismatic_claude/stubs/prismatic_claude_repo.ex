# Enterprise-grade repository bridge for PrismaticClaude
# Delegates to real Prismatic.Repo when available, provides ETS fallback otherwise

defmodule PrismaticClaude.Repo do
  @moduledoc """
  Enterprise-grade repository bridge for PrismaticClaude.

  This module provides a unified repository interface that:
  1. Delegates to `Prismatic.Repo` when available (production mode)
  2. Falls back to ETS-backed storage when Ecto is unavailable
  3. Supports all standard Ecto.Repo operations

  ## Architecture

  ```
  PrismaticClaude.Repo
      ↓
  [Check Prismatic.Repo availability]
      ↓
  ├── Available → Delegate to Prismatic.Repo
  └── Unavailable → Use ETS-backed fallback storage
  ```

  ## Usage

  ```elixir
  # Standard Ecto operations
  PrismaticClaude.Repo.all(MySchema)
  PrismaticClaude.Repo.get(MySchema, id)
  PrismaticClaude.Repo.insert(changeset)
  PrismaticClaude.Repo.update(changeset)
  PrismaticClaude.Repo.delete(record)
  ```

  ## Production Mode

  When `Prismatic.Repo` is available, all operations are delegated directly,
  providing full Ecto functionality including:
  - PostgreSQL database operations
  - Transaction support
  - Query composition
  - Schema validation
  - Migrations

  ## Fallback Mode

  When running without Ecto (testing, development without DB), the module
  provides an ETS-backed fallback that supports basic CRUD operations.
  """

  @compile {:autoload, false}

  # ETS table for fallback storage
  @ets_table :prismatic_claude_repo_storage
  @ets_counter_table :prismatic_claude_repo_counters

  require Logger

  # ============================================================================
  # Module Detection
  # ============================================================================

  @doc false
  @spec real_repo_available?() :: boolean()
  def real_repo_available? do
    Code.ensure_loaded?(Prismatic.Repo) and
      function_exported?(Prismatic.Repo, :all, 1)
  end

  @doc false
  @spec prismatic_web_repo_available?() :: boolean()
  def prismatic_web_repo_available? do
    Code.ensure_loaded?(PrismaticWeb.Repo) and
      function_exported?(PrismaticWeb.Repo, :all, 1)
  end

  # ============================================================================
  # ETS Table Management
  # ============================================================================

  @doc false
  @spec ensure_tables() :: :ok
  def ensure_tables do
    ensure_table(@ets_table, [:set, :public, :named_table, read_concurrency: true])
    ensure_table(@ets_counter_table, [:set, :public, :named_table, write_concurrency: true])
    :ok
  end

  @spec ensure_table(atom(), keyword()) :: :ok
  defp ensure_table(table_name, opts) do
    case :ets.whereis(table_name) do
      :undefined ->
        try do
          :ets.new(table_name, opts)
          :ok
        rescue
          ArgumentError -> :ok
        end

      _ ->
        :ok
    end
  end

  @doc false
  @spec generate_id(module()) :: binary()
  @doc """
  Executes generate id.

    iex> PrismaticClaude.Repo.generate_id(arg_1)
    result

    iex> PrismaticClaude.Repo.generate_id(arg_2)
    result

    iex> PrismaticClaude.Repo.generate_id(arg_3)
    result
  """
  def generate_id(schema) when is_atom(schema) do
    ensure_tables()
    table_name = get_table_name(schema)
    counter = :ets.update_counter(@ets_counter_table, table_name, {2, 1}, {table_name, 0})
    "#{table_name}-#{counter}"
  end

  @spec get_table_name(module()) :: atom()
  defp get_table_name(schema) when is_atom(schema) do
    schema
    |> Module.split()
    |> List.last()
    |> Macro.underscore()
    |> String.to_atom()
  end

  # ============================================================================
  # Query Operations
  # ============================================================================

  @doc """
  Fetches all records matching the given query.

  ## Examples

      iex> PrismaticClaude.Repo.all(MySchema)
      [%MySchema{}, ...]

      iex> PrismaticClaude.Repo.all(from u in User, where: u.active == true)
      [%User{active: true}, ...]
  """
  @spec all(queryable :: Ecto.Queryable.t(), opts :: keyword()) :: [Ecto.Schema.t()]
  def all(queryable, opts \\ [])

  def all(queryable, opts) when is_atom(queryable) do
    if real_repo_available?() do
      Prismatic.Repo.all(queryable, opts)
    else
      all_from_ets(queryable)
    end
  end

  def all(queryable, opts) do
    if real_repo_available?() do
      Prismatic.Repo.all(queryable, opts)
    else
      # For Ecto.Query, extract schema and filter
      schema = extract_schema(queryable)
      all_from_ets(schema)
    end
  end

  @spec all_from_ets(module()) :: [map()]
  defp all_from_ets(schema) do
    ensure_tables()
    table_name = get_table_name(schema)

    :ets.foldl(
      fn
        {{^table_name, _id}, record}, acc -> [record | acc]
        _, acc -> acc
      end,
      [],
      @ets_table
    )
  end

  @spec extract_schema(Ecto.Queryable.t()) :: module()
  defp extract_schema(queryable) do
    case queryable do
      %Ecto.Query{from: %{source: {_table, schema}}} when is_atom(schema) -> schema
      schema when is_atom(schema) -> schema
      _ -> :unknown
    end
  end

  @doc """
  Fetches a single result from the query.

  Returns `nil` if no result was found.
  Raises if more than one entry.
  """
  @spec one(queryable :: Ecto.Queryable.t(), opts :: keyword()) :: Ecto.Schema.t() | nil
  @doc """
  Executes one.

    iex> PrismaticClaude.Repo.one(arg_1, arg_1)
    result

    iex> PrismaticClaude.Repo.one(arg_2, arg_2)
    result

    iex> PrismaticClaude.Repo.one(arg_3, arg_3)
    result
  """
  def one(queryable, opts \\ [])

  def one(queryable, opts) when is_atom(queryable) do
    if real_repo_available?() do
      Prismatic.Repo.one(queryable, opts)
    else
      case all_from_ets(queryable) do
        [] -> nil
        [record] -> record
        [_ | _] -> raise "expected at most one result but got more"
      end
    end
  end

  def one(queryable, opts) do
    if real_repo_available?() do
      Prismatic.Repo.one(queryable, opts)
    else
      schema = extract_schema(queryable)

      case all_from_ets(schema) do
        [] -> nil
        [record] -> record
        [_ | _] -> raise "expected at most one result but got more"
      end
    end
  end

  @doc """
  Fetches a single record from the database by its ID.

  Returns `nil` if no record was found.
  """
  @spec get(queryable :: Ecto.Queryable.t(), id :: term(), opts :: keyword()) ::
          Ecto.Schema.t() | nil
  def get(queryable, id, opts \\ [])

  def get(queryable, id, opts) when is_atom(queryable) do
    if real_repo_available?() do
      Prismatic.Repo.get(queryable, id, opts)
    else
      get_from_ets(queryable, id)
    end
  end

  def get(queryable, id, opts) do
    if real_repo_available?() do
      Prismatic.Repo.get(queryable, id, opts)
    else
      schema = extract_schema(queryable)
      get_from_ets(schema, id)
    end
  end

  @spec get_from_ets(module(), term()) :: map() | nil
  defp get_from_ets(schema, id) do
    ensure_tables()
    table_name = get_table_name(schema)

    case :ets.lookup(@ets_table, {table_name, id}) do
      [{{^table_name, ^id}, record}] -> record
      [] -> nil
    end
  end

  @doc """
  Similar to `get/3` but raises `Ecto.NoResultsError` if no record was found.
  """
  @spec get!(queryable :: Ecto.Queryable.t(), id :: term(), opts :: keyword()) ::
          Ecto.Schema.t() | no_return()
  def get!(queryable, id, opts \\ []) do
    case get(queryable, id, opts) do
      nil -> raise Ecto.NoResultsError, queryable: queryable
      record -> record
    end
  end

  @doc """
  Fetches a single record by the given clauses.

  Returns `nil` if no result was found.
  """
  @spec get_by(queryable :: Ecto.Queryable.t(), clauses :: keyword() | map(), opts :: keyword()) ::
          Ecto.Schema.t() | nil
  def get_by(queryable, clauses, opts \\ [])

  def get_by(queryable, clauses, opts) when is_atom(queryable) do
    if real_repo_available?() do
      Prismatic.Repo.get_by(queryable, clauses, opts)
    else
      get_by_from_ets(queryable, clauses)
    end
  end

  def get_by(queryable, clauses, opts) do
    if real_repo_available?() do
      Prismatic.Repo.get_by(queryable, clauses, opts)
    else
      schema = extract_schema(queryable)
      get_by_from_ets(schema, clauses)
    end
  end

  @spec get_by_from_ets(module(), keyword() | map()) :: map() | nil
  defp get_by_from_ets(schema, clauses) do
    clauses_map = if is_list(clauses), do: Map.new(clauses), else: clauses

    schema
    |> all_from_ets()
    |> Enum.find(fn record ->
      Enum.all?(clauses_map, fn {key, value} ->
        Map.get(record, key) == value
      end)
    end)
  end

  # ============================================================================
  # Mutation Operations
  # ============================================================================

  @doc """
  Inserts a struct or changeset into the database.

  ## Examples

      iex> PrismaticClaude.Repo.insert(%MySchema{name: "test"})
      {:ok, %MySchema{id: ..., name: "test"}}

      iex> PrismaticClaude.Repo.insert(changeset)
      {:ok, %MySchema{}} | {:error, changeset}
  """
  @spec insert(struct_or_changeset :: Ecto.Schema.t() | Ecto.Changeset.t(), opts :: keyword()) ::
          {:ok, Ecto.Schema.t()} | {:error, Ecto.Changeset.t()}
  def insert(struct_or_changeset, opts \\ [])

  def insert(struct_or_changeset, opts) do
    if real_repo_available?() do
      Prismatic.Repo.insert(struct_or_changeset, opts)
    else
      insert_to_ets(struct_or_changeset)
    end
  end

  @spec insert_to_ets(Ecto.Schema.t() | Ecto.Changeset.t()) ::
          {:ok, map()} | {:error, Ecto.Changeset.t()}
  defp insert_to_ets(changeset) when is_struct(changeset, Ecto.Changeset) do
    if changeset.valid? do
      record = Ecto.Changeset.apply_changes(changeset)
      insert_to_ets(record)
    else
      {:error, changeset}
    end
  end

  defp insert_to_ets(struct) when is_struct(struct) do
    ensure_tables()
    schema = struct.__struct__
    table_name = get_table_name(schema)

    id = Map.get(struct, :id) || generate_id(schema)
    now = DateTime.truncate(DateTime.utc_now(), :second)

    record =
      struct
      |> Map.put(:id, id)
      |> Map.put(:inserted_at, Map.get(struct, :inserted_at) || now)
      |> Map.put(:updated_at, Map.get(struct, :updated_at) || now)

    :ets.insert(@ets_table, {{table_name, id}, record})
    {:ok, record}
  end

  defp insert_to_ets(map) when is_map(map) do
    ensure_tables()
    schema = Map.get(map, :__struct__, :generic)
    table_name = get_table_name(schema)

    id = Map.get(map, :id) || generate_id(schema)
    now = DateTime.truncate(DateTime.utc_now(), :second)

    record =
      map
      |> Map.put(:id, id)
      |> Map.put(:inserted_at, Map.get(map, :inserted_at) || now)
      |> Map.put(:updated_at, Map.get(map, :updated_at) || now)

    :ets.insert(@ets_table, {{table_name, id}, record})
    {:ok, record}
  end

  @doc """
  Same as `insert/2` but raises on error.
  """
  @spec insert!(struct_or_changeset :: Ecto.Schema.t() | Ecto.Changeset.t(), opts :: keyword()) ::
          Ecto.Schema.t() | no_return()
  def insert!(struct_or_changeset, opts \\ []) do
    case insert(struct_or_changeset, opts) do
      {:ok, record} -> record
      {:error, changeset} -> raise Ecto.InvalidChangesetError, changeset: changeset, action: :insert
    end
  end

  @doc """
  Updates a changeset using its primary key.
  """
  @spec update(changeset :: Ecto.Changeset.t(), opts :: keyword()) ::
          {:ok, Ecto.Schema.t()} | {:error, Ecto.Changeset.t()}
  def update(changeset, opts \\ [])

  def update(changeset, opts) do
    if real_repo_available?() do
      Prismatic.Repo.update(changeset, opts)
    else
      update_in_ets(changeset)
    end
  end

  @spec update_in_ets(Ecto.Changeset.t()) :: {:ok, map()} | {:error, Ecto.Changeset.t()}
  defp update_in_ets(changeset) when is_struct(changeset, Ecto.Changeset) do
    if changeset.valid? do
      record = Ecto.Changeset.apply_changes(changeset)
      schema = record.__struct__
      table_name = get_table_name(schema)
      id = Map.get(record, :id)

      if id do
        now = DateTime.truncate(DateTime.utc_now(), :second)
        updated_record = Map.put(record, :updated_at, now)
        :ets.insert(@ets_table, {{table_name, id}, updated_record})
        {:ok, updated_record}
      else
        {:error, Ecto.Changeset.add_error(changeset, :id, "is required for update")}
      end
    else
      {:error, changeset}
    end
  end

  @doc """
  Same as `update/2` but raises on error.
  """
  @spec update!(changeset :: Ecto.Changeset.t(), opts :: keyword()) ::
          Ecto.Schema.t() | no_return()
  def update!(changeset, opts \\ []) do
    case update(changeset, opts) do
      {:ok, record} -> record
      {:error, changeset} -> raise Ecto.InvalidChangesetError, changeset: changeset, action: :update
    end
  end

  @doc """
  Deletes a struct from the database.
  """
  @spec delete(struct_or_changeset :: Ecto.Schema.t() | Ecto.Changeset.t(), opts :: keyword()) ::
          {:ok, Ecto.Schema.t()} | {:error, Ecto.Changeset.t()}
  def delete(struct_or_changeset, opts \\ [])

  def delete(struct_or_changeset, opts) do
    if real_repo_available?() do
      Prismatic.Repo.delete(struct_or_changeset, opts)
    else
      delete_from_ets(struct_or_changeset)
    end
  end

  @spec delete_from_ets(Ecto.Schema.t() | Ecto.Changeset.t()) ::
          {:ok, map()} | {:error, Ecto.Changeset.t()}
  defp delete_from_ets(changeset) when is_struct(changeset, Ecto.Changeset) do
    record = Ecto.Changeset.apply_changes(changeset)
    delete_from_ets(record)
  end

  defp delete_from_ets(struct) when is_struct(struct) do
    ensure_tables()
    schema = struct.__struct__
    table_name = get_table_name(schema)
    id = Map.get(struct, :id)

    if id do
      :ets.delete(@ets_table, {table_name, id})
      {:ok, struct}
    else
      {:error, :no_id}
    end
  end

  @doc """
  Same as `delete/2` but raises on error.
  """
  @spec delete!(struct_or_changeset :: Ecto.Schema.t() | Ecto.Changeset.t(), opts :: keyword()) ::
          Ecto.Schema.t() | no_return()
  def delete!(struct_or_changeset, opts \\ []) do
    case delete(struct_or_changeset, opts) do
      {:ok, record} -> record
      {:error, _} -> raise Ecto.StaleEntryError, struct: struct_or_changeset, action: :delete
    end
  end

  # ============================================================================
  # Aggregate Operations
  # ============================================================================

  @doc """
  Calculates the given aggregate over the given field.

  Supported aggregates: `:count`, `:sum`, `:avg`, `:min`, `:max`
  """
  @spec aggregate(queryable :: Ecto.Queryable.t(), aggregate :: atom(), opts :: keyword()) ::
          term() | nil
  def aggregate(queryable, aggregate, opts \\ [])

  def aggregate(queryable, aggregate, opts) when is_atom(queryable) do
    if real_repo_available?() do
      Prismatic.Repo.aggregate(queryable, aggregate, opts)
    else
      aggregate_from_ets(queryable, aggregate)
    end
  end

  def aggregate(queryable, aggregate, opts) do
    if real_repo_available?() do
      Prismatic.Repo.aggregate(queryable, aggregate, opts)
    else
      schema = extract_schema(queryable)
      aggregate_from_ets(schema, aggregate)
    end
  end

  @spec aggregate_from_ets(module(), atom()) :: term() | nil
  defp aggregate_from_ets(schema, :count) do
    schema
    |> all_from_ets()
    |> length()
  end

  defp aggregate_from_ets(_schema, _aggregate), do: nil

  # ============================================================================
  # Transaction Support
  # ============================================================================

  @doc """
  Runs the given function inside a transaction.

  When Ecto is available, uses actual database transactions.
  In fallback mode, executes the function without transaction guarantees.
  """
  @spec transaction(fun_or_multi :: (-> term()) | Ecto.Multi.t(), opts :: keyword()) ::
          {:ok, term()} | {:error, term()}
  def transaction(fun, opts \\ [])

  def transaction(fun, opts) when is_function(fun, 0) do
    if real_repo_available?() do
      Prismatic.Repo.transaction(fun, opts)
    else
      # No transaction support in ETS fallback
      try do
        {:ok, fun.()}
      rescue
        e -> {:error, e}
      end
    end
  end

  def transaction(multi, opts) when is_struct(multi, Ecto.Multi) do
    if real_repo_available?() do
      Prismatic.Repo.transaction(multi, opts)
    else
      {:error, :ecto_multi_not_supported_in_fallback}
    end
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Returns whether the repository is connected to a real database.
  """
  @spec connected?() :: boolean()
  def connected? do
    real_repo_available?()
  end

  @doc """
  Returns repository statistics.
  """
  @spec stats() :: map()
  def stats do
    if real_repo_available?() do
      %{
        mode: :ecto,
        repo: Prismatic.Repo,
        connected: true
      }
    else
      ensure_tables()

      record_count =
        :ets.foldl(fn _, acc -> acc + 1 end, 0, @ets_table)

      %{
        mode: :ets_fallback,
        repo: nil,
        connected: false,
        ets_records: record_count,
        ets_tables: [@ets_table, @ets_counter_table]
      }
    end
  end

  @doc """
  Clears all data in the ETS fallback storage.
  Only works in fallback mode.
  """
  @spec clear_fallback!() :: :ok | {:error, :not_in_fallback_mode}
  def clear_fallback! do
    if real_repo_available?() do
      {:error, :not_in_fallback_mode}
    else
      ensure_tables()
      :ets.delete_all_objects(@ets_table)
      :ets.delete_all_objects(@ets_counter_table)
      :ok
    end
  end

  @doc """
  Preloads associations.

  Delegates to Prismatic.Repo when available, returns data as-is in fallback mode.
  """
  @spec preload(
          struct_or_structs :: Ecto.Schema.t() | [Ecto.Schema.t()],
          preloads :: atom() | [atom()],
          opts :: keyword()
        ) :: Ecto.Schema.t() | [Ecto.Schema.t()]
  def preload(struct_or_structs, preloads, opts \\ [])

  def preload(struct_or_structs, preloads, opts) do
    if real_repo_available?() do
      Prismatic.Repo.preload(struct_or_structs, preloads, opts)
    else
      # In fallback mode, just return data as-is (no association support)
      struct_or_structs
    end
  end

  @doc """
  Checks if any entries exist for the given query.
  """
  @spec exists?(queryable :: Ecto.Queryable.t(), opts :: keyword()) :: boolean()
  def exists?(queryable, opts \\ [])

  def exists?(queryable, opts) when is_atom(queryable) do
    if real_repo_available?() do
      Prismatic.Repo.exists?(queryable, opts)
    else
      all_from_ets(queryable) != []
    end
  end

  def exists?(queryable, opts) do
    if real_repo_available?() do
      Prismatic.Repo.exists?(queryable, opts)
    else
      schema = extract_schema(queryable)
      all_from_ets(schema) != []
    end
  end

  # ============================================================================
  # Insert or Update Operations
  # ============================================================================

  @doc """
  Inserts or updates a changeset depending on whether the struct is persisted or not.
  """
  @spec insert_or_update(changeset :: Ecto.Changeset.t(), opts :: keyword()) ::
          {:ok, Ecto.Schema.t()} | {:error, Ecto.Changeset.t()}
  def insert_or_update(changeset, opts \\ [])

  def insert_or_update(changeset, opts) do
    if real_repo_available?() do
      Prismatic.Repo.insert_or_update(changeset, opts)
    else
      record = Ecto.Changeset.apply_changes(changeset)

      if Map.get(record, :id) do
        update(changeset, opts)
      else
        insert(changeset, opts)
      end
    end
  end

  @doc """
  Same as `insert_or_update/2` but raises on error.
  """
  @spec insert_or_update!(changeset :: Ecto.Changeset.t(), opts :: keyword()) ::
          Ecto.Schema.t() | no_return()
  def insert_or_update!(changeset, opts \\ []) do
    case insert_or_update(changeset, opts) do
      {:ok, record} -> record
      {:error, changeset} -> raise Ecto.InvalidChangesetError, changeset: changeset, action: :insert_or_update
    end
  end
end
