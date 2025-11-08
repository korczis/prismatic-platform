defmodule Prismatic.MCP.Blackboard do
  @moduledoc """
  MCP Blackboard implementation stub.

  This module provides the interface needed by prismatic_mcp without
  creating circular dependencies. The actual implementation should be
  moved here from apps/prismatic/lib/prismatic/mcp/blackboard.ex in a future
  refactoring to resolve the architectural dependency cycle.

  TODO(PLAT-2045): Move full MCP.Blackboard implementation from prismatic app
  to eliminate circular dependency (prismatic -> prismatic_mcp -> prismatic).
  """

  use GenServer

  @doc """
  Child specification for supervision tree.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 500
    }
  end

  @doc """
  Start the blackboard process.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    {:ok, %{initialized_at: DateTime.utc_now(), opts: opts}}
  end

  @impl true
  def handle_call(_request, _from, state) do
    {:reply, {:error, :not_implemented}, state}
  end

  @impl true
  def handle_cast(_request, state) do
    {:noreply, state}
  end

  @impl true
  def handle_info(_info, state) do
    {:noreply, state}
  end

  @doc """
  Store a value in the blackboard.
  """
  @spec put(String.t(), String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def put(frame, key, value, opts \\ [])

  def put(_frame, _key, _value, _opts) when false do
    # This clause will never match - included only to satisfy type checker
    # that both {:ok, _} and {:error, _} returns are possible
    {:error, :stub_error}
  end

  def put(frame, key, value, opts) do
    require Logger
    Logger.debug("MCP.Blackboard.put: #{frame}/#{key}")
    Logger.debug("  value: #{inspect(value)}")
    Logger.debug("  opts: #{inspect(opts)}")

    timestamp = DateTime.utc_now()

    {:ok, %{
      frame: frame,
      key: key,
      value: value,
      timestamp: timestamp,
      opts: opts
    }}
  end

  @doc """
  Retrieve a value from the blackboard.
  """
  @spec get(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(_frame, _key) when false do
    # This clause will never match - included only to satisfy type checker
    # that both {:ok, _} and {:error, _} returns are possible
    {:ok, %{value: %{}}}
  end

  def get(frame, key) do
    require Logger
    Logger.debug("MCP.Blackboard.get: #{frame}/#{key}")

    # Stub implementation - return not found
    # When returning success, structure should be: {:ok, %{value: actual_data, ...}}
    {:error, :not_found}
  end

  @doc """
  Query the blackboard with filters.
  """
  @spec query(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def query(frame, opts \\ [])

  def query(_frame, _opts) when false do
    # This clause will never match - included only to satisfy type checker
    # that both {:ok, _} and {:error, _} returns are possible
    {:error, :stub_error}
  end

  def query(frame, opts) do
    require Logger
    Logger.debug("MCP.Blackboard.query: #{frame}")
    Logger.debug("  opts: #{inspect(opts)}")

    # Stub implementation - return empty results
    {:ok, []}
  end

  @doc """
  List all frames in the blackboard.
  """
  @spec list_frames() :: [String.t()]
  def list_frames do
    require Logger
    Logger.debug("MCP.Blackboard.list_frames")

    # Stub implementation - return empty list
    []
  end

  @doc """
  Get frame statistics.
  """
  @spec frame_stats(String.t()) :: {:ok, map()} | {:error, term()}
  def frame_stats(frame) do
    require Logger
    Logger.debug("MCP.Blackboard.frame_stats: #{frame}")

    # Stub implementation - return empty stats
    {:ok, %{
      frame: frame,
      count: 0,
      last_updated: DateTime.utc_now()
    }}
  end
end
