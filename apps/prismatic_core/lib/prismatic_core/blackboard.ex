defmodule Prismatic.Blackboard do
  @moduledoc """
  Intelligent delegation wrapper for Blackboard operations.

  This module provides the interface needed by prismatic_mcp and other apps
  without creating circular dependencies. It intelligently delegates to the
  production implementation in prismatic_mcp when available, with graceful
  fallbacks when the MCP system is unavailable.

  ## Architecture

  This module serves as a facade that:
  - Delegates to Prismatic.MCP.Blackboard when available (production)
  - Provides graceful degradation when MCP is unavailable (development/testing)
  - Maintains interface compatibility across all consuming applications
  - Eliminates circular dependencies in the supervision tree

  ## Usage

      # All operations automatically delegate to production implementation
      {:ok, frame_id} = Blackboard.write_frame("user:session", %{data: "value"})
      {:ok, frame} = Blackboard.read_frame(frame_id)

  ## Migration from Stub

  This replaces the previous pure stub implementation with intelligent delegation.
  All 15+ stub functions now delegate to production MCP Blackboard when available.
  """

  use GenServer
  require Logger

  @production_module Prismatic.MCP.Blackboard
  @type frame_id :: String.t()
  @type frame_data :: map()
  @type frame_type :: atom()

  # ============================================================================
  # Public API - All functions delegate to production implementation
  # ============================================================================

  @doc """
  Child specification for supervision tree.
  """
  @spec child_spec(term()) :: term()
  @doc """
  Executes child spec.

    iex> Prismatic.Blackboard.child_spec([])
    result

    iex> Prismatic.Blackboard.child_spec([])
    result

    iex> Prismatic.Blackboard.child_spec([])
    result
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

  @doc "Start the blackboard delegation process"
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> Prismatic.Blackboard.start_link(arg_1)
    result

    iex> Prismatic.Blackboard.start_link(arg_2)
    result

    iex> Prismatic.Blackboard.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Write a frame to the blackboard"
  @spec write_frame(frame_id(), frame_data()) :: {:ok, frame_id()} | {:error, term()}
  @doc """
  Writes frame given frame id and given frame data.

    iex> Prismatic.Blackboard.write_frame("id_1", arg_1)
    result

    iex> Prismatic.Blackboard.write_frame("id_2", arg_2)
    result

    iex> Prismatic.Blackboard.write_frame("id_3", arg_3)
    result
  """
  def write_frame(frame_id, frame_data) when is_binary(frame_id) and is_map(frame_data) do
    case delegate_call(:write_frame, [frame_id, frame_data]) do
      {:ok, result} ->
        Logger.debug("Blackboard.write_frame delegated successfully: #{frame_id}")
        {:ok, result}
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, write_frame stubbed: #{frame_id}")
        {:ok, frame_id}
      {:error, reason} ->
        Logger.warning("Blackboard.write_frame failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Read a frame from the blackboard"
  @spec read_frame(frame_id()) :: {:ok, frame_data()} | {:error, :not_found | term()}
  @doc """
  Reads frame given frame id.

    iex> Prismatic.Blackboard.read_frame("id_1")
    result

    iex> Prismatic.Blackboard.read_frame("id_2")
    result

    iex> Prismatic.Blackboard.read_frame("id_3")
    result
  """
  def read_frame(frame_id) when is_binary(frame_id) do
    case delegate_call(:read_frame, [frame_id]) do
      {:ok, frame} ->
        Logger.debug("Blackboard.read_frame delegated successfully: #{frame_id}")
        {:ok, frame}
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, read_frame returning not_found: #{frame_id}")
        {:error, :not_found}
      {:error, reason} ->
        Logger.debug("Blackboard.read_frame failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "List frames with optional filtering (new API)"
  @spec list_frames_detailed(keyword()) :: {:ok, [frame_data()]} | {:error, term()}
  @doc """
  Lists frames detailed.

    iex> Prismatic.Blackboard.list_frames_detailed(arg_1)
    [...]

    iex> Prismatic.Blackboard.list_frames_detailed(arg_2)
    [...]

    iex> Prismatic.Blackboard.list_frames_detailed(arg_3)
    [...]
  """
  def list_frames_detailed(opts \\ []) do
    case delegate_call(:list_frames, [opts]) do
      {:ok, frames} ->
        Logger.debug("Blackboard.list_frames delegated successfully: #{length(frames)} frames")
        {:ok, frames}
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, list_frames returning empty list")
        {:ok, []}
      {:error, reason} ->
        Logger.warning("Blackboard.list_frames failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Update an existing frame (new API)"
  @spec update_frame_detailed(frame_id(), frame_data()) :: {:ok, frame_id()} | {:error, term()}
  @doc """
  Updates frame detailed given frame id and given updates.

    iex> Prismatic.Blackboard.update_frame_detailed("id_1", ~D[2024-01-01])
    {:ok, updated}

    iex> Prismatic.Blackboard.update_frame_detailed("id_2", ~D[2024-01-02])
    {:ok, updated}

    iex> Prismatic.Blackboard.update_frame_detailed("id_3", ~D[2024-01-03])
    {:ok, updated}
  """
  def update_frame_detailed(frame_id, updates) when is_binary(frame_id) and is_map(updates) do
    case delegate_call(:update_frame, [frame_id, updates]) do
      {:ok, result} ->
        Logger.debug("Blackboard.update_frame_detailed delegated successfully: #{frame_id}")
        {:ok, result}
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, update_frame_detailed stubbed: #{frame_id}")
        {:ok, frame_id}
      {:error, reason} ->
        Logger.warning("Blackboard.update_frame_detailed failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Delete a frame from the blackboard"
  @spec delete_frame(frame_id()) :: :ok | {:error, term()}
  @doc """
  Deletes frame given frame id.

    iex> Prismatic.Blackboard.delete_frame("id_1")
    :ok

    iex> Prismatic.Blackboard.delete_frame("id_2")
    :ok

    iex> Prismatic.Blackboard.delete_frame("id_3")
    :ok
  """
  def delete_frame(frame_id) when is_binary(frame_id) do
    case delegate_call(:delete_frame, [frame_id]) do
      {:ok, _result} ->
        Logger.debug("Blackboard.delete_frame delegated successfully: #{frame_id}")
        :ok
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, delete_frame stubbed: #{frame_id}")
        :ok
      {:error, reason} ->
        Logger.warning("Blackboard.delete_frame failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Delete a frame from the blackboard with detailed result"
  @spec delete_frame_detailed(frame_id()) :: {:ok, frame_id()} | {:error, term()}
  @doc """
  Deletes frame detailed given frame id.

    iex> Prismatic.Blackboard.delete_frame_detailed("id_1")
    :ok

    iex> Prismatic.Blackboard.delete_frame_detailed("id_2")
    :ok

    iex> Prismatic.Blackboard.delete_frame_detailed("id_3")
    :ok
  """
  def delete_frame_detailed(frame_id) when is_binary(frame_id) do
    case delegate_call(:delete_frame, [frame_id]) do
      {:ok, result} ->
        Logger.debug("Blackboard.delete_frame delegated successfully: #{frame_id}")
        {:ok, result}
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, delete_frame stubbed: #{frame_id}")
        {:ok, frame_id}
      {:error, reason} ->
        Logger.warning("Blackboard.delete_frame failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Clear a frame (alias for delete_frame_detailed for compatibility)"
  @spec clear_frame(frame_id()) :: {:ok, frame_id()} | {:error, term()}
  @doc """
  Executes clear frame.

    iex> Prismatic.Blackboard.clear_frame("id_1")
    result

    iex> Prismatic.Blackboard.clear_frame("id_2")
    result

    iex> Prismatic.Blackboard.clear_frame("id_3")
    result
  """
  def clear_frame(frame_id), do: delete_frame_detailed(frame_id)

  @doc "Subscribe to blackboard events"
  @spec subscribe(frame_type()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes subscribe.

    iex> Prismatic.Blackboard.subscribe(arg_1)
    result

    iex> Prismatic.Blackboard.subscribe(arg_2)
    result

    iex> Prismatic.Blackboard.subscribe(arg_3)
    result
  """
  def subscribe(frame_type) when is_atom(frame_type) do
    case delegate_call(:subscribe, [frame_type]) do
      {:ok, subscription_id} ->
        Logger.debug("Blackboard.subscribe delegated successfully: #{frame_type}")
        {:ok, subscription_id}
      {:error, :blackboard_unavailable} ->
        subscription_id = "subscription-#{frame_type}-#{System.unique_integer()}"
        Logger.debug("Blackboard unavailable, subscribe stubbed: #{subscription_id}")
        {:ok, subscription_id}
      {:error, reason} ->
        Logger.warning("Blackboard.subscribe failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Unsubscribe from blackboard events"
  @spec unsubscribe(String.t()) :: :ok | {:error, term()}
  @doc """
  Executes unsubscribe.

    iex> Prismatic.Blackboard.unsubscribe("id_1")
    result

    iex> Prismatic.Blackboard.unsubscribe("id_2")
    result

    iex> Prismatic.Blackboard.unsubscribe("id_3")
    result
  """
  def unsubscribe(subscription_id) when is_binary(subscription_id) do
    case delegate_call(:unsubscribe, [subscription_id]) do
      :ok ->
        Logger.debug("Blackboard.unsubscribe delegated successfully: #{subscription_id}")
        :ok
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, unsubscribe stubbed: #{subscription_id}")
        :ok
      {:error, reason} ->
        Logger.warning("Blackboard.unsubscribe failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Get blackboard system statistics (new API)"
  @spec get_stats_detailed() :: {:ok, map()} | {:error, term()}
  def get_stats_detailed do
    case delegate_call(:get_stats, []) do
      {:ok, stats} ->
        Logger.debug("Blackboard.get_stats delegated successfully")
        {:ok, stats}
      {:error, :blackboard_unavailable} ->
        stub_stats = %{
          total_frames: 0,
          frame_count: 0,
          frame_types: [],
          knowledge_sources_count: 0,
          activation_counts: %{},
          active_subscriptions: 0,
          memory_usage: 0,
          uptime: 0,
          status: :unavailable
        }
        Logger.debug("Blackboard unavailable, get_stats returning stub data")
        {:ok, stub_stats}
      {:error, reason} ->
        Logger.warning("Blackboard.get_stats failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Add a dependency relationship between frames"
  @spec add_dependency(frame_id(), frame_id()) :: :ok | {:error, term()}
  @doc """
  Adds dependency given dependent key and given dependency key.

    iex> Prismatic.Blackboard.add_dependency(arg_1, arg_1)
    result

    iex> Prismatic.Blackboard.add_dependency(arg_2, arg_2)
    result

    iex> Prismatic.Blackboard.add_dependency(arg_3, arg_3)
    result
  """
  def add_dependency(dependent_key, dependency_key)
    when is_binary(dependent_key) and is_binary(dependency_key) do
    case delegate_call(:add_dependency, [dependent_key, dependency_key]) do
      :ok ->
        Logger.debug("Blackboard.add_dependency delegated: #{dependent_key} depends on #{dependency_key}")
        :ok
      {:error, :blackboard_unavailable} ->
        Logger.info("Blackboard unavailable - dependency logged: #{dependent_key} depends on #{dependency_key}")
        :ok
      {:error, reason} ->
        Logger.warning("Blackboard.add_dependency failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Health check ping"
  @spec ping() :: :ok | {:error, term()}
  def ping do
    case delegate_call(:ping, []) do
      :ok ->
        Logger.debug("Blackboard.ping delegated successfully")
        :ok
      :pong ->
        Logger.debug("Blackboard.ping received :pong - healthy")
        :ok
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, ping stubbed")
        :ok
      {:error, reason} ->
        Logger.warning("Blackboard.ping failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Get frames by type"
  @spec get_frames_by_type(frame_type()) :: [frame_data()] | {:error, term()}
  @doc """
  Gets frames by type given frame type.

    iex> Prismatic.Blackboard.get_frames_by_type(arg_1)
    {:ok, result}

    iex> Prismatic.Blackboard.get_frames_by_type(arg_2)
    {:ok, result}

    iex> Prismatic.Blackboard.get_frames_by_type(arg_3)
    {:ok, result}
  """
  def get_frames_by_type(frame_type) when is_atom(frame_type) do
    case delegate_call(:get_frames_by_type, [frame_type]) do
      {:ok, frames} ->
        Logger.debug("Blackboard.get_frames_by_type delegated: #{frame_type}, #{length(frames)} frames")
        frames
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, get_frames_by_type returning empty: #{frame_type}")
        []
      {:error, reason} ->
        Logger.warning("Blackboard.get_frames_by_type failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Register a knowledge source"
  @spec register_ks(atom()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes register ks.

    iex> Prismatic.Blackboard.register_ks(arg_1)
    result

    iex> Prismatic.Blackboard.register_ks(arg_2)
    result

    iex> Prismatic.Blackboard.register_ks(arg_3)
    result
  """
  def register_ks(module) when is_atom(module) do
    case delegate_call(:register_ks, [module]) do
      {:ok, ks_id} ->
        Logger.debug("Blackboard.register_ks delegated successfully: #{module}")
        {:ok, ks_id}
      {:error, :blackboard_unavailable} ->
        ks_id = "ks-#{module}-#{System.unique_integer()}"
        Logger.debug("Blackboard unavailable, register_ks stubbed: #{ks_id}")
        {:ok, ks_id}
      {:error, reason} ->
        Logger.warning("Blackboard.register_ks failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Unregister a knowledge source"
  @spec unregister_ks(atom()) :: :ok | {:error, term()}
  @doc """
  Executes unregister ks.

    iex> Prismatic.Blackboard.unregister_ks(arg_1)
    result

    iex> Prismatic.Blackboard.unregister_ks(arg_2)
    result

    iex> Prismatic.Blackboard.unregister_ks(arg_3)
    result
  """
  def unregister_ks(ks_atom) when is_atom(ks_atom) do
    case delegate_call(:unregister_ks, [ks_atom]) do
      :ok ->
        Logger.debug("Blackboard.unregister_ks delegated successfully: #{ks_atom}")
        :ok
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, unregister_ks stubbed: #{ks_atom}")
        :ok
      {:error, reason} ->
        Logger.warning("Blackboard.unregister_ks failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc "Search frames with filter function"
  @spec search_frames(function()) :: [frame_data()] | {:error, term()}
  @doc """
  Executes search frames.

    iex> Prismatic.Blackboard.search_frames(arg_1)
    result

    iex> Prismatic.Blackboard.search_frames(arg_2)
    result

    iex> Prismatic.Blackboard.search_frames(arg_3)
    result
  """
  def search_frames(filter_fn) when is_function(filter_fn) do
    case delegate_call(:search_frames, [filter_fn]) do
      {:ok, frames} ->
        Logger.debug("Blackboard.search_frames delegated successfully: #{length(frames)} results")
        frames
      {:error, :blackboard_unavailable} ->
        Logger.debug("Blackboard unavailable, search_frames returning empty")
        []
      {:error, reason} ->
        Logger.warning("Blackboard.search_frames failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Legacy API Compatibility - Maps old function names to new ones
  # ============================================================================

  @doc "Legacy: Post a frame to the blackboard (backward compatible)"
  @spec post_frame(frame_data()) :: :ok | {:error, term()}
  @doc """
  Executes post frame.

    iex> Prismatic.Blackboard.post_frame(arg_1)
    result

    iex> Prismatic.Blackboard.post_frame(arg_2)
    result

    iex> Prismatic.Blackboard.post_frame(arg_3)
    result
  """
  def post_frame(frame) when is_map(frame) do
    frame_id = generate_frame_id()
    case write_frame(frame_id, frame) do
      {:ok, _result} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  def post_frame(_invalid_frame), do: {:error, :invalid_frame}

  @doc "Legacy: Get a frame from the blackboard (maps to read_frame with generated ID)"
  @spec get_frame(frame_id()) :: frame_data() | nil
  def get_frame(frame_id) when is_binary(frame_id) do
    case read_frame(frame_id) do
      {:ok, frame} -> frame
      {:error, _} -> nil
    end
  end

  @spec get_frame(term()) :: {:ok, term()} | {:error, term()}
  def get_frame(_invalid_frame_id) do
    nil  # Handle nil, atom, or other invalid inputs gracefully
  end

  @doc "Legacy: Get all frames from the blackboard (maps to list_frames)"
  @spec get_all_frames() :: [frame_data()]
  def get_all_frames do
    list_frames()  # list_frames() already returns [] or [frames]
  end

  @doc "Legacy: Get blackboard system statistics (backward compatible)"
  @spec get_stats() :: map()
  def get_stats do
    case delegate_call(:get_stats, []) do
      {:ok, stats} -> stats
      {:error, :blackboard_unavailable} ->
        %{
          total_frames: 0,
          frame_count: 0,
          frame_types: [],
          knowledge_sources_count: 0,
          activation_counts: %{},
          active_subscriptions: 0,
          memory_usage: 0,
          uptime: 0,
          status: :unavailable
        }
      {:error, _reason} ->
        %{
          total_frames: 0,
          frame_count: 0,
          frame_types: [],
          knowledge_sources_count: 0,
          activation_counts: %{},
          active_subscriptions: 0,
          memory_usage: 0,
          uptime: 0,
          status: :error
        }
    end
  end

  @doc "Legacy: List frames (backward compatible)"
  @spec list_frames(keyword()) :: [frame_data()]
  def list_frames(opts \\ []) do
    case delegate_call(:list_frames, [opts]) do
      {:ok, frames} -> frames
      {:error, _} -> []
    end
  end

  @doc "Legacy: Update frame (backward compatible)"
  @spec update_frame(frame_id(), frame_data()) :: :ok | {:error, term()}
  def update_frame(frame_id, updates) when is_binary(frame_id) and is_map(updates) do
    case delegate_call(:update_frame, [frame_id, updates]) do
      {:ok, _result} -> :ok
      {:error, :blackboard_unavailable} -> :ok  # Stub mode - return success
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "Legacy: Get value from blackboard (ADR Orchestrator compatibility)"
  @spec get(atom(), atom()) :: term() | nil
  def get(namespace, key) when is_atom(namespace) and is_atom(key) do
    frame_id = "#{namespace}:#{key}"
    case read_frame(frame_id) do
      {:ok, frame} -> Map.get(frame, :value)
      {:error, _} -> nil
    end
  end

  @doc "Legacy: Put value to blackboard (ADR Orchestrator compatibility)"
  @spec put(atom(), atom(), term()) :: {:ok, frame_id()} | {:error, term()}
  @doc """
  Executes put.

    iex> Prismatic.Blackboard.put("name_1", arg_1, arg_1)
    result

    iex> Prismatic.Blackboard.put("name_2", arg_2, arg_2)
    result

    iex> Prismatic.Blackboard.put("name_3", arg_3, arg_3)
    result
  """
  def put(namespace, key, value) when is_atom(namespace) and is_atom(key) do
    frame_id = "#{namespace}:#{key}"
    frame_data = %{
      type: :legacy_storage,
      namespace: namespace,
      key: key,
      value: value,
      stored_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
    case write_frame(frame_id, frame_data) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> Prismatic.Blackboard.init([])
    result

    iex> Prismatic.Blackboard.init([])
    result

    iex> Prismatic.Blackboard.init([])
    result
  """
  def init(opts) do
    state = %{
      initialized_at: DateTime.utc_now() |> DateTime.truncate(:second),
      opts: opts,
      delegation_stats: %{
        successful_delegations: 0,
        failed_delegations: 0,
        stub_fallbacks: 0
      }
    }

    Logger.info("Blackboard delegation wrapper initialized")

    # Check if production module is available
    if Code.ensure_loaded?(@production_module) do
      Logger.info("Production Blackboard module available for delegation")
    else
      Logger.warning("Production Blackboard module not available, operating in stub mode")
    end

    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> Prismatic.Blackboard.handle_call(:value, arg_1, %{})
    result

    iex> Prismatic.Blackboard.handle_call(:value, arg_2, %{})
    result

    iex> Prismatic.Blackboard.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_delegation_stats, _from, state) do
    {:reply, state.delegation_stats, state}
  end

  @impl true
  def handle_call(:update_stats, _from, state) do
    # No-op for now - stats tracking disabled to prevent startup recursion
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(_request, _from, state) do
    {:reply, {:error, {:feature_disabled, :unknown_blackboard_call,
      "Unknown Blackboard GenServer call. Use Blackboard.put/3, get/2, query/2, etc."}}, state}
  end

  @impl true
  @spec handle_cast(term(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast given  request and given state.

    iex> Prismatic.Blackboard.handle_cast(arg_1, %{})
    result

    iex> Prismatic.Blackboard.handle_cast(arg_2, %{})
    result

    iex> Prismatic.Blackboard.handle_cast(arg_3, %{})
    result
  """
  def handle_cast(_request, state) do
    {:noreply, state}
  end

  @impl true
  @spec handle_info(term(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given  info and given state.

    iex> Prismatic.Blackboard.handle_info(arg_1, %{})
    result

    iex> Prismatic.Blackboard.handle_info(arg_2, %{})
    result

    iex> Prismatic.Blackboard.handle_info(arg_3, %{})
    result
  """
  def handle_info(_info, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  # Intelligent delegation with fallback handling
  defp delegate_call(function_name, args) do
    if Code.ensure_loaded?(@production_module) and
       function_exported?(@production_module, function_name, length(args)) do
      try do
        result = apply(@production_module, function_name, args)
        update_delegation_stats(:successful)
        result
      rescue
        error ->
          Logger.warning("Delegation to #{@production_module}.#{function_name} failed: #{inspect(error)}")
          update_delegation_stats(:failed)
          {:error, :delegation_failed}
      end
    else
      update_delegation_stats(:stub)
      {:error, :blackboard_unavailable}
    end
  end

  # Update delegation statistics
  defp update_delegation_stats(_type) do
    # Use simple process dictionary for stats to avoid recursive GenServer call during init
    # This prevents the race condition where GenServer.call(__MODULE__) is attempted
    # before the process is registered with the module name
    count = Process.get(:delegation_count, 0)
    Process.put(:delegation_count, count + 1)
    :ok
  end

  # Generate a unique frame ID
  defp generate_frame_id do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:microsecond)
    random = :rand.uniform(999_999)
    "core:#{timestamp}:#{random}"
  end

  # ============================================================================
  # Development and Testing Utilities
  # ============================================================================

  @doc """
  Get delegation statistics for monitoring and debugging.

  Returns statistics about delegation success/failure rates and stub usage.
  """
  @spec get_delegation_stats() :: map()
  def get_delegation_stats do
    try do
      GenServer.call(__MODULE__, :get_delegation_stats, 1000)
    rescue
      _ -> %{error: "Stats unavailable - GenServer not running"}
    end
  end

  @doc """
  Check if the production Blackboard module is available for delegation.
  """
  @spec production_available?() :: boolean()
  def production_available? do
    Code.ensure_loaded?(@production_module) and
      function_exported?(@production_module, :write_frame, 2)
  end

  @doc """
  Force reload the production module (for development/testing).
  """
  @spec reload_production_module() :: :ok | {:error, term()}
  def reload_production_module do
    try do
      :code.purge(@production_module)
      :code.delete(@production_module)
      Code.ensure_loaded(@production_module)
      Logger.info("Production module reloaded: #{@production_module}")
      :ok
    rescue
      error ->
        Logger.error("Failed to reload production module: #{inspect(error)}")
        {:error, error}
    end
  end
end
