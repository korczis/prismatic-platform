defmodule PrismaticPatterns.ETSPreInit do
  @moduledoc """
  ETS Pre-Initialization Pattern - Race-condition-free ETS table creation.

  Creates ETS tables BEFORE supervision tree starts to prevent race conditions
  where child processes start before required ETS tables exist. Based on the
  pattern observed in PrismaticWeb.Application (FeatureFlags).

  ## Usage

  ```elixir
  defmodule MyApp.Application do
    use Application

    def start(_type, _args) do
      # Create ETS tables BEFORE supervision tree
      ETSPreInit.ensure_table(:my_cache, [:set, :public, :named_table])
      ETSPreInit.ensure_table(:my_stats, [:ordered_set, :public, :named_table])

      # Now start supervision tree - children can safely use tables
      children = [...]
      Supervisor.start_link(children, opts)
    end
  end

  # In your GenServer or other process
  def init(_) do
    # Table is guaranteed to exist
    :ets.insert(:my_cache, {"key", "value"})
    {:ok, %{}}
  end
  ```

  ## Table Management

  - Automatic cleanup on application stop
  - Table ownership transfer
  - Backup and restore capabilities
  - Table existence validation
  """

  require Logger

  @type table_name :: atom()
  @type ets_options :: [
          :set | :ordered_set | :bag | :duplicate_bag |
          :public | :protected | :private |
          :named_table | :compressed | {:heir, pid(), term()} | term()
        ]

  @doc """
  Ensures an ETS table exists with the specified options.

  Creates the table if it doesn't exist, or validates existing table options.
  """
  @spec ensure_table(table_name(), ets_options()) :: :ok | {:error, term()}
  def ensure_table(name, options \\ [:set, :public, :named_table])
      when is_atom(name) and is_list(options) do
    case :ets.info(name) do
      :undefined ->
        create_table(name, options)

      info when is_list(info) ->
        validate_table_options(name, options, info)
    end
  end

  @doc """
  Creates multiple ETS tables in sequence.
  """
  @spec ensure_tables([{table_name(), ets_options()}]) :: :ok | {:error, {table_name(), term()}}
  def ensure_tables(table_specs) when is_list(table_specs) do
    Enum.reduce_while(table_specs, :ok, fn {name, options}, :ok ->
      case ensure_table(name, options) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, {name, reason}}}
      end
    end)
  end

  @doc """
  Pre-initializes tables with data for faster application startup.
  """
  @spec preload_table(table_name(), [{term(), term()}]) :: :ok | {:error, term()}
  def preload_table(name, data) when is_atom(name) and is_list(data) do
    case :ets.info(name) do
      :undefined ->
        {:error, :table_not_found}

      _info ->
        try do
          :ets.insert(name, data)
          Logger.debug("Preloaded #{length(data)} entries into #{name}")
          :ok
        rescue
          error ->
            Logger.error("Failed to preload table #{name}: #{inspect(error)}")
            {:error, error}
        end
    end
  end

  @doc """
  Transfers table ownership to a new process.

  Useful when the creating process needs to terminate but the table should persist.
  """
  @spec transfer_ownership(table_name(), pid()) :: :ok | {:error, term()}
  def transfer_ownership(name, new_owner) when is_atom(name) and is_pid(new_owner) do
    case :ets.info(name, :owner) do
      :undefined ->
        {:error, :table_not_found}

      owner when owner == self() ->
        try do
          :ets.give_away(name, new_owner, nil)
          Logger.debug("Transferred ownership of #{name} to #{inspect(new_owner)}")
          :ok
        rescue
          error ->
            Logger.error("Failed to transfer ownership of #{name}: #{inspect(error)}")
            {:error, error}
        end

      _other_owner ->
        {:error, :not_owner}
    end
  end

  @doc """
  Creates a backup of table data for recovery purposes.
  """
  @spec backup_table(table_name()) :: {:ok, [{term(), term()}]} | {:error, term()}
  def backup_table(name) when is_atom(name) do
    case :ets.info(name) do
      :undefined ->
        {:error, :table_not_found}

      _info ->
        try do
          data = :ets.tab2list(name)
          Logger.debug("Backed up #{length(data)} entries from #{name}")
          {:ok, data}
        rescue
          error ->
            Logger.error("Failed to backup table #{name}: #{inspect(error)}")
            {:error, error}
        end
    end
  end

  @doc """
  Restores table data from a backup.
  """
  @spec restore_table(table_name(), [{term(), term()}]) :: :ok | {:error, term()}
  def restore_table(name, backup_data) when is_atom(name) and is_list(backup_data) do
    case :ets.info(name) do
      :undefined ->
        {:error, :table_not_found}

      _info ->
        try do
          :ets.delete_all_objects(name)
          :ets.insert(name, backup_data)
          Logger.info("Restored #{length(backup_data)} entries to #{name}")
          :ok
        rescue
          error ->
            Logger.error("Failed to restore table #{name}: #{inspect(error)}")
            {:error, error}
        end
    end
  end

  @doc """
  Validates that all required tables exist.
  """
  @spec validate_tables([table_name()]) :: :ok | {:error, [table_name()]}
  def validate_tables(table_names) when is_list(table_names) do
    missing_tables =
      table_names
      |> Enum.filter(fn name -> :ets.info(name) == :undefined end)

    case missing_tables do
      [] -> :ok
      missing -> {:error, missing}
    end
  end

  @doc """
  Gets information about all managed ETS tables.
  """
  @spec table_info() :: %{table_name() => keyword()}
  def table_info do
    :ets.all()
    |> Enum.filter(&is_atom/1)
    |> Enum.reduce(%{}, fn name, acc ->
      case :ets.info(name) do
        :undefined -> acc
        info -> Map.put(acc, name, info)
      end
    end)
  end

  @doc """
  Cleanly shuts down all managed tables.
  """
  @spec cleanup_tables([table_name()]) :: :ok
  def cleanup_tables(table_names) when is_list(table_names) do
    Enum.each(table_names, fn name ->
      case :ets.info(name, :owner) do
        :undefined ->
          :ok

        owner when owner == self() ->
          :ets.delete(name)
          Logger.debug("Cleaned up table #{name}")

        _other_owner ->
          Logger.debug("Skipping cleanup of #{name} (not owner)")
      end
    end)
  end

  # Private implementation

  defp create_table(name, options) do
    try do
      _table_ref = :ets.new(name, options)
      Logger.debug("Created ETS table #{name} with options #{inspect(options)}")

      # Verify table was created correctly
      case :ets.info(name) do
        :undefined ->
          {:error, :creation_failed}

        _info ->
          :ok
      end
    rescue
      error ->
        Logger.error("Failed to create ETS table #{name}: #{inspect(error)}")
        {:error, error}
    end
  end

  defp validate_table_options(name, expected_options, actual_info) do
    # Extract key properties from actual table info
    actual_type = Keyword.get(actual_info, :type)
    actual_protection = Keyword.get(actual_info, :protection)
    actual_named_table = Keyword.get(actual_info, :named_table, false)

    # Extract expected properties from options
    expected_type = extract_table_type(expected_options)
    expected_protection = extract_protection(expected_options)
    expected_named_table = :named_table in expected_options

    errors = []

    errors =
      if actual_type != expected_type do
        ["type mismatch: expected #{expected_type}, got #{actual_type}" | errors]
      else
        errors
      end

    errors =
      if actual_protection != expected_protection do
        ["protection mismatch: expected #{expected_protection}, got #{actual_protection}" | errors]
      else
        errors
      end

    errors =
      if actual_named_table != expected_named_table do
        ["named_table mismatch: expected #{expected_named_table}, got #{actual_named_table}" | errors]
      else
        errors
      end

    case errors do
      [] ->
        Logger.debug("Validated existing table #{name}")
        :ok

      errors ->
        error_msg = Enum.join(errors, "; ")
        Logger.error("Table #{name} validation failed: #{error_msg}")
        {:error, {:validation_failed, errors}}
    end
  end

  defp extract_table_type(options) do
    cond do
      :set in options -> :set
      :ordered_set in options -> :ordered_set
      :bag in options -> :bag
      :duplicate_bag in options -> :duplicate_bag
      true -> :set  # default
    end
  end

  defp extract_protection(options) do
    cond do
      :public in options -> :public
      :protected in options -> :protected
      :private in options -> :private
      true -> :protected  # default
    end
  end
end
