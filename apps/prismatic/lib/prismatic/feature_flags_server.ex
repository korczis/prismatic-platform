defmodule Prismatic.FeatureFlagsServer do
  @moduledoc """
  GenServer to manage FeatureFlags ETS table lifecycle.

  Ensures ETS table persists throughout application lifetime and
  provides process to handle table ownership.
  """
  use GenServer
  require Logger

  @table_name Prismatic.FeatureFlags

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def ensure_table_exists do
    GenServer.call(__MODULE__, :ensure_table_exists, 5_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table and take ownership
    case :ets.whereis(@table_name) do
      :undefined ->
        table = :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])
        Logger.info("[FeatureFlagsServer] Created ETS table #{@table_name}: #{inspect(table)}")
        {:ok, %{table: table}}

      existing_table ->
        Logger.info(
          "[FeatureFlagsServer] Using existing ETS table #{@table_name}: #{inspect(existing_table)}"
        )

        {:ok, %{table: existing_table}}
    end
  end

  @impl true
  def handle_call(:ensure_table_exists, _from, state) do
    case :ets.whereis(@table_name) do
      :undefined ->
        # Table doesn't exist, recreate it
        table = :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])

        Logger.warning(
          "[FeatureFlagsServer] Recreated ETS table #{@table_name}: #{inspect(table)}"
        )

        {:reply, {:ok, table}, %{table: table}}

      existing_table ->
        # Table exists
        {:reply, {:ok, existing_table}, state}
    end
  end

  @impl true
  def handle_info({:EXIT, _pid, _reason}, state) do
    Logger.warning("[FeatureFlagsServer] Received EXIT signal")
    {:noreply, state}
  end

  @impl true
  def terminate(reason, _state) do
    Logger.info("[FeatureFlagsServer] Terminating: #{inspect(reason)}")
    :ok
  end
end
