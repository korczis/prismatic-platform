defmodule PrismaticCore.Agent.Metadata do
  @moduledoc """
  Provides robust, idempotent ETS-based storage for agent metadata.

  - Ensures the ETS table is created on startup, handling race conditions and concurrent access.
  - Logs a warning only once per startup if the table was missing and had to be created.
  - Exposes safe APIs for reading/writing agent metadata.
  - Documents expected lifecycle for first run, restarts, and table persistence.

  ## Table Lifecycle

  - On first run, the ETS table will be created if missing.
  - On restart, the module checks for the table and creates it if needed.
  - The table is not persisted across VM restarts (ETS is in-memory).
  - If the table is deleted at runtime, the next access will recreate it and log a warning (once per process lifetime).

  ## Usage

      PrismaticCore.Agent.Metadata.put(:agent_id, %{foo: "bar"})
      PrismaticCore.Agent.Metadata.get(:agent_id)
  """

  @table :agent_metadata
  @warning_key :prismatic_agent_metadata_warning_logged

  require Logger

  @doc """
  Ensures the agent metadata ETS table exists, creating it if missing.
  Logs a warning only once per process if the table was missing.
  """
  def ensure_table! do
    case :ets.whereis(@table) do
      :undefined ->
        # Only log the warning once per process
        unless Process.get(@warning_key) do
          Logger.warning("Created ETS table :agent_metadata")
          Process.put(@warning_key, true)
        end

        # Idempotent, safe even if multiple processes race to create
        try do
          :ets.new(@table, [:named_table, :set, :public, read_concurrency: true])
        rescue
          ArgumentError -> :ok  # Table was created by another process
        end

      _tid ->
        :ok
    end
    :ok
  end

  @doc """
  Puts metadata for a given agent id.
  """
  @spec put(term(), term()) :: term()
  @doc """
  Executes put.

    iex> PrismaticCore.Agent.Metadata.put("id_1", arg_1)
    result

    iex> PrismaticCore.Agent.Metadata.put("id_2", arg_2)
    result

    iex> PrismaticCore.Agent.Metadata.put("id_3", arg_3)
    result
  """
  def put(agent_id, metadata) do
    ensure_table!()
    :ets.insert(@table, {agent_id, metadata})
    :ok
  end

  @doc """
  Gets metadata for a given agent id.
  Returns {:ok, metadata} if found, :error if not found.
  """
  @spec get(term()) :: {:ok, term()} | :error
  @doc """
  Executes get.

    iex> PrismaticCore.Agent.Metadata.get("id_1")
    result

    iex> PrismaticCore.Agent.Metadata.get("id_2")
    result

    iex> PrismaticCore.Agent.Metadata.get("id_3")
    result
  """
  def get(agent_id) do
    ensure_table!()
    case :ets.lookup(@table, agent_id) do
      [{^agent_id, metadata}] -> {:ok, metadata}
      _ -> :error
    end
  end

  @doc """
  Deletes metadata for a given agent id.
  """
  @spec delete(term()) :: term()
  @doc """
  Executes delete.

    iex> PrismaticCore.Agent.Metadata.delete("id_1")
    result

    iex> PrismaticCore.Agent.Metadata.delete("id_2")
    result

    iex> PrismaticCore.Agent.Metadata.delete("id_3")
    result
  """
  def delete(agent_id) do
    ensure_table!()
    :ets.delete(@table, agent_id)
    :ok
  end

  @doc """
  Returns all agent metadata as a list of {agent_id, metadata} tuples.
  """
  @spec all() :: term()
  def all do
    ensure_table!()
    :ets.tab2list(@table)
  end

  @doc """
  Clears all agent metadata.
  """
  @spec clear() :: term()
  def clear do
    ensure_table!()
    :ets.delete_all_objects(@table)
    :ok
  end
end
