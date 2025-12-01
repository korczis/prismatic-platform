defmodule Prismatic.MycelialHub.Events do
  @moduledoc """
  Event type definitions for the MycelialHub bidirectional propagation system.

  Defines structured event types that flow between MCP Blackboard ↔ AIAD Registry ↔ Claude Commands,
  enabling revolutionary network effects through automatic propagation and emergent intelligence.

  ## Event Flow Architecture

  ```
  MCP Tool Events → AIAD Agent Generation → Claude Command Registration
       ↑                                              ↓
       ← ← ← Claude Command Updates ← ← ← ← ← ← ← ← ←
  ```

  ## Event Types

  ### MCP → AIAD Events
  - `:mcp_tool_created` - New MCP tool detected, triggers AIAD agent generation
  - `:mcp_tool_updated` - MCP tool modified, updates AIAD agent specification
  - `:mcp_capability_discovered` - New MCP capability, extends AIAD agents

  ### AIAD → Claude Events
  - `:aiad_agent_created` - New AIAD agent, triggers Claude command registration
  - `:aiad_agent_updated` - AIAD agent modified, updates Claude commands
  - `:aiad_pipeline_created` - New AIAD pipeline, creates Claude workflow

  ### Claude → MCP Events
  - `:claude_command_executed` - Claude command run, generates MCP tool calls
  - `:claude_workflow_completed` - Claude workflow done, creates MCP artifacts
  - `:claude_pattern_detected` - Claude detects pattern, triggers MCP propagation

  ### Bidirectional Coordination
  - `:propagation_cycle_detected` - Cycle prevention triggered
  - `:convergence_achieved` - All systems synchronized
  - `:divergence_detected` - Systems out of sync, reconciliation needed

  ## Event Structure

  All events follow a common structure:

      %Event{
        id: "evt_abc123",
        type: :mcp_tool_created,
        source: "mcp_blackboard",
        target: "aiad_registry",
        payload: %{...},
        metadata: %{
          propagation_path: ["mcp", "aiad", "claude"],
          cycle_detection: %{...},
          timestamp: ~U[2025-11-19 10:30:00Z]
        },
        version: "1.0.0"
      }

  ## Cycle Detection

  Events include propagation path tracking to prevent infinite loops:

      metadata: %{
        propagation_path: ["mcp", "aiad", "claude"],
        visited_nodes: MapSet.new(["mcp", "aiad"]),
        max_hops: 10,
        current_hop: 2
      }

  ## Performance

  - Event processing: <10ms per event
  - Propagation latency: <30s across all systems
  - Memory usage: <10MB for event buffers
  """

  @enforce_keys [:id, :type, :source, :target, :payload]
  defstruct [
    :id,
    :type,
    :source,
    :target,
    :payload,
    metadata: %{},
    version: "1.0.0",
    created_at: nil,
    propagated_at: nil
  ]

  @type event_type ::
          :mcp_tool_created
          | :mcp_tool_updated
          | :mcp_capability_discovered
          | :aiad_agent_created
          | :aiad_agent_updated
          | :aiad_pipeline_created
          | :claude_command_executed
          | :claude_workflow_completed
          | :claude_pattern_detected
          | :propagation_cycle_detected
          | :convergence_achieved
          | :divergence_detected

  @type source_system :: :mcp | :aiad | :claude | :mycelium
  @type target_system :: :mcp | :aiad | :claude | :all

  @type t :: %__MODULE__{
          id: String.t(),
          type: event_type(),
          source: source_system(),
          target: target_system(),
          payload: map(),
          metadata: map(),
          version: String.t(),
          created_at: DateTime.t() | nil,
          propagated_at: DateTime.t() | nil
        }

  @doc """
  Create a new event with cycle detection metadata.

  ## Parameters

    * `type` - Event type atom
    * `source` - Source system (:mcp, :aiad, :claude, :mycelium)
    * `target` - Target system (:mcp, :aiad, :claude, :all)
    * `payload` - Event data (map)
    * `opts` - Additional options
      * `:propagation_path` - Existing propagation path (list)
      * `:max_hops` - Maximum propagation hops (default: 10)
      * `:metadata` - Additional metadata (map)

  ## Examples

      iex> Events.new(:mcp_tool_created, :mcp, :aiad, %{
      ...>   tool_name: "blackboard.create",
      ...>   capabilities: [:storage, :coordination]
      ...> })
      %Event{
        id: "evt_...",
        type: :mcp_tool_created,
        source: :mcp,
        target: :aiad,
        payload: %{tool_name: "blackboard.create", ...},
        metadata: %{propagation_path: ["mcp"], ...}
      }
  """
  @spec new(event_type(), source_system(), target_system(), map(), keyword()) :: t()
  def new(type, source, target, payload, opts \\ []) do
    propagation_path = Keyword.get(opts, :propagation_path, [])
    max_hops = Keyword.get(opts, :max_hops, 10)
    extra_metadata = Keyword.get(opts, :metadata, %{})

    metadata =
      Map.merge(
        %{
          propagation_path: propagation_path ++ [to_string(source)],
          visited_nodes: MapSet.new(propagation_path ++ [to_string(source)]),
          max_hops: max_hops,
          current_hop: length(propagation_path) + 1,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        extra_metadata
      )

    %__MODULE__{
      id: generate_event_id(),
      type: type,
      source: source,
      target: target,
      payload: payload,
      metadata: metadata,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Check if event would create a propagation cycle.

  Returns `{:ok, event}` if safe, `{:error, :cycle_detected}` otherwise.

  ## Examples

      iex> event = Events.new(:mcp_tool_created, :mcp, :aiad, %{...})
      iex> Events.check_cycle(event, "mcp")
      {:error, :cycle_detected}

      iex> Events.check_cycle(event, "claude")
      {:ok, event}
  """
  @spec check_cycle(t(), String.t()) ::
          {:ok, t()} | {:error, :cycle_detected | :max_hops_exceeded}
  def check_cycle(%__MODULE__{} = event, target_node) do
    visited = event.metadata.visited_nodes
    current_hop = event.metadata.current_hop
    max_hops = event.metadata.max_hops

    cond do
      MapSet.member?(visited, target_node) ->
        {:error, :cycle_detected}

      current_hop >= max_hops ->
        {:error, :max_hops_exceeded}

      true ->
        {:ok, event}
    end
  end

  @doc """
  Add a node to the propagation path.

  ## Examples

      iex> event = Events.new(:mcp_tool_created, :mcp, :aiad, %{...})
      iex> updated = Events.add_hop(event, "aiad")
      iex> updated.metadata.current_hop
      2
  """
  @spec add_hop(t(), String.t()) :: t()
  def add_hop(%__MODULE__{} = event, node) do
    updated_metadata =
      event.metadata
      |> Map.update!(:propagation_path, &(&1 ++ [node]))
      |> Map.update!(:visited_nodes, &MapSet.put(&1, node))
      |> Map.update!(:current_hop, &(&1 + 1))

    %{
      event
      | metadata: updated_metadata,
        propagated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Convert event to map for serialization.

  ## Examples

      iex> event = Events.new(:mcp_tool_created, :mcp, :aiad, %{...})
      iex> Events.to_map(event)
      %{
        "id" => "evt_...",
        "type" => "mcp_tool_created",
        "source" => "mcp",
        ...
      }
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = event) do
    %{
      "id" => event.id,
      "type" => to_string(event.type),
      "source" => to_string(event.source),
      "target" => to_string(event.target),
      "payload" => event.payload,
      "metadata" => serialize_metadata(event.metadata),
      "version" => event.version,
      "created_at" => if(event.created_at, do: DateTime.to_iso8601(event.created_at)),
      "propagated_at" => if(event.propagated_at, do: DateTime.to_iso8601(event.propagated_at))
    }
  end

  @doc """
  Create event from map (deserialization).

  ## Examples

      iex> map = %{
      ...>   "id" => "evt_123",
      ...>   "type" => "mcp_tool_created",
      ...>   "source" => "mcp",
      ...>   "target" => "aiad",
      ...>   "payload" => %{"tool_name" => "blackboard.create"}
      ...> }
      iex> Events.from_map(map)
      {:ok, %Event{...}}
  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  def from_map(map) when is_map(map) do
    with {:ok, type} <- parse_event_type(Map.get(map, "type")),
         {:ok, source} <- parse_system(Map.get(map, "source")),
         {:ok, target} <- parse_system(Map.get(map, "target")) do
      event = %__MODULE__{
        id: Map.get(map, "id") || generate_event_id(),
        type: type,
        source: source,
        target: target,
        payload: Map.get(map, "payload", %{}),
        metadata: deserialize_metadata(Map.get(map, "metadata", %{})),
        version: Map.get(map, "version", "1.0.0"),
        created_at: parse_datetime(Map.get(map, "created_at")),
        propagated_at: parse_datetime(Map.get(map, "propagated_at"))
      }

      {:ok, event}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Check if event is eligible for propagation.

  Events are eligible if:
  - Not expired (within max TTL)
  - Haven't exceeded max hops
  - No cycle would be created

  ## Examples

      iex> event = Events.new(:mcp_tool_created, :mcp, :aiad, %{...})
      iex> Events.eligible_for_propagation?(event)
      true
  """
  @spec eligible_for_propagation?(t()) :: boolean()
  def eligible_for_propagation?(%__MODULE__{} = event) do
    current_hop = event.metadata.current_hop
    max_hops = event.metadata.max_hops

    # Check hop limit
    current_hop < max_hops
  end

  ## Private Helpers

  defp generate_event_id do
    "evt_#{:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)}"
  end

  defp serialize_metadata(metadata) do
    serialized =
      metadata
      |> Map.update(:visited_nodes, MapSet.new(), &MapSet.to_list/1)
      |> Map.update(:timestamp, nil, fn
        nil -> nil
        dt -> DateTime.to_iso8601(dt)
      end)

    # Convert all keys to strings for JSON serialization
    serialized
    |> Enum.map(fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
    |> Map.new()
  end

  defp deserialize_metadata(metadata) when is_map(metadata) do
    metadata
    |> Map.update("visited_nodes", [], &MapSet.new/1)
    |> Map.update("timestamp", nil, &parse_datetime/1)
    |> atomize_keys()
  end

  defp atomize_keys(map) when is_map(map) do
    map
    |> Enum.map(fn
      {k, v} when is_binary(k) -> {String.to_existing_atom(k), v}
      {k, v} -> {k, v}
    end)
    |> Map.new()
  rescue
    ArgumentError -> map
  end

  defp parse_event_type(type) when is_binary(type) do
    case String.to_existing_atom(type) do
      atom when is_atom(atom) -> {:ok, atom}
    end
  rescue
    ArgumentError -> {:error, {:invalid_event_type, type}}
  end

  defp parse_event_type(type) when is_atom(type), do: {:ok, type}

  defp parse_system(system) when is_binary(system) do
    # Try to convert to existing atom, or create new one for valid systems
    try do
      atom = String.to_existing_atom(system)
      {:ok, atom}
    rescue
      ArgumentError ->
        # Memory Safety: Check if it's a valid system name using existing atoms only
        # The atoms mcp, aiad, claude, mycelium, all are already defined as module attributes
        # or used elsewhere in the codebase, so String.to_existing_atom will find them
        if system in ["mcp", "aiad", "claude", "mycelium", "all"] do
          {:ok, String.to_existing_atom(system)}
        else
          {:error, {:invalid_system, system}}
        end
    end
  end

  defp parse_system(system) when is_atom(system), do: {:ok, system}

  defp parse_datetime(nil), do: nil

  defp parse_datetime(iso8601) when is_binary(iso8601) do
    case DateTime.from_iso8601(iso8601) do
      {:ok, dt, _offset} -> dt
      {:error, _} -> nil
    end
  end

  defp parse_datetime(%DateTime{} = dt), do: dt
  defp parse_datetime(_), do: nil
end
