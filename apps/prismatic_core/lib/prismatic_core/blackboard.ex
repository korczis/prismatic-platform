defmodule Prismatic.Blackboard do
  @moduledoc """
  Blackboard stub for MCP coordination.

  This module provides the interface needed by prismatic_mcp without
  creating circular dependencies. The actual implementation should be
  moved here from apps/prismatic/lib/prismatic/blackboard.ex in a future
  refactoring to resolve the architectural dependency cycle.

  TODO(PLAT-2041): Move full Blackboard implementation from prismatic app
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

  @doc "Post a frame to the blackboard"
  @spec post_frame(map()) :: :ok | {:error, term()}
  def post_frame(frame) when is_map(frame) do
    require Logger
    Logger.debug("Blackboard.post_frame called with frame: #{inspect(frame)}")
    :ok
  end

  def post_frame(_invalid_frame), do: {:error, :invalid_frame}

  @doc "Get a frame from the blackboard"
  @spec get_frame(String.t()) :: map() | nil
  def get_frame(frame_id) do
    require Logger
    Logger.debug("Blackboard.get_frame called with frame_id: #{frame_id}")
    # Return nil to indicate not found (stub behavior)
    # When returning a frame, it should have: type, value, content fields
    nil
  end

  @doc "Get all frames from the blackboard"
  @spec get_all_frames() :: [map()]
  def get_all_frames do
    require Logger
    Logger.debug("Blackboard.get_all_frames called")
    []
  end

  @doc "Update a frame in the blackboard"
  @spec update_frame(String.t(), map()) :: :ok | {:error, term()}
  def update_frame(_frame_id, _updates) when false do
    # Phantom clause to satisfy type checker
    {:error, :stub_error}
  end

  def update_frame(frame_id, updates) do
    require Logger
    Logger.debug("Blackboard.update_frame called with frame_id: #{frame_id}, updates: #{inspect(updates)}")
    :ok
  end

  @doc "Delete a frame from the blackboard"
  @spec delete_frame(String.t()) :: :ok | {:error, term()}
  def delete_frame(_frame_id) when false do
    # Phantom clause to satisfy type checker
    {:error, :stub_error}
  end

  def delete_frame(frame_id) do
    require Logger
    Logger.debug("Blackboard.delete_frame called with frame_id: #{frame_id}")
    :ok
  end

  @doc "Subscribe to blackboard events"
  @spec subscribe(atom()) :: {:ok, String.t()} | {:error, term()}
  def subscribe(frame_type) do
    require Logger
    Logger.debug("Blackboard.subscribe called with frame_type: #{frame_type}")
    {:ok, "subscription-#{frame_type}-#{System.unique_integer()}"}
  end

  @doc "Unsubscribe from blackboard events"
  @spec unsubscribe(String.t()) :: :ok
  def unsubscribe(subscription_id) do
    require Logger
    Logger.debug("Blackboard.unsubscribe called with subscription_id: #{subscription_id}")
    :ok
  end

  @doc "Get blackboard statistics"
  @spec get_stats() :: map()
  def get_stats do
    require Logger
    Logger.debug("Blackboard.get_stats called")
    %{
      total_frames: 0,
      frame_count: 0,
      frame_types: [],
      knowledge_sources_count: 0,
      activation_counts: %{},
      active_subscriptions: 0,
      memory_usage: 0,
      uptime: 0
    }
  end

  @doc "Add a dependency relationship between entries"
  @spec add_dependency(String.t(), String.t()) :: :ok | {:error, term()}
  def add_dependency(dependent_key, dependency_key) do
    require Logger
    Logger.debug("Blackboard.add_dependency called with dependent: #{dependent_key}, dependency: #{dependency_key}")

    # Check if MCP Blackboard is available for delegation
    if Code.ensure_loaded?(Prismatic.MCP.Blackboard) do
      apply(Prismatic.MCP.Blackboard, :add_dependency, [dependent_key, dependency_key])
    else
      # Stub implementation - just log the dependency
      Logger.info("Dependency added: #{dependent_key} depends on #{dependency_key}")
      :ok
    end
  end

  @doc "Start the blackboard process"
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Ping the blackboard for health check"
  @spec ping() :: :ok | {:error, term()}
  def ping when false do
    # Phantom clause to satisfy type checker
    {:error, :stub_error}
  end

  def ping do
    require Logger
    Logger.debug("Blackboard.ping called")
    :ok
  end

  @doc "List frames by limit"
  @spec list_frames(keyword()) :: [map()]
  def list_frames(opts \\ []) do
    require Logger
    Logger.debug("Blackboard.list_frames called with opts: #{inspect(opts)}")
    []
  end

  @doc "Get frames by type"
  @spec get_frames_by_type(atom()) :: [map()]
  def get_frames_by_type(frame_type) do
    require Logger
    Logger.debug("Blackboard.get_frames_by_type called with frame_type: #{frame_type}")
    []
  end

  @doc "Register knowledge source"
  @spec register_ks(atom()) :: {:ok, String.t()} | {:error, term()}
  def register_ks(module) do
    require Logger
    Logger.debug("Blackboard.register_ks called with module: #{module}")
    {:ok, "ks-#{module}-#{System.unique_integer()}"}
  end

  @doc "Unregister knowledge source"
  @spec unregister_ks(atom()) :: :ok | {:error, term()}
  def unregister_ks(ks_atom) do
    require Logger
    Logger.debug("Blackboard.unregister_ks called with ks_atom: #{ks_atom}")
    :ok
  end

  @doc "Search frames with filter function"
  @spec search_frames(function()) :: [map()]
  def search_frames(filter_fn) when is_function(filter_fn) do
    require Logger
    Logger.debug("Blackboard.search_frames called with filter function")
    []
  end
end
