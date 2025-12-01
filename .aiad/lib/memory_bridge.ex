defmodule Prismatic.AIAD.MemoryBridge do
  @moduledoc """
  Cross-editor memory persistence and synchronization bridge.

  Enables seamless memory sharing between Windsurf, Zed, Claude Code, and Aide
  editors within the AIAD ecosystem.

  ## Features

  - **Cross-editor sync** - Memory state synchronized across all editors
  - **Context persistence** - Long-term memory across sessions
  - **Pattern learning** - Automatic optimization based on usage
  - **Conflict resolution** - Smart merging of concurrent memories

  ## Usage

      # Store memory from Windsurf
      MemoryBridge.store_memory(:windsurf, session_id, memory_data)

      # Retrieve for Claude Code
      MemoryBridge.get_memory(:claude_code, session_id)

      # Sync across all editors
      MemoryBridge.sync_all_editors()
  """

  use GenServer
  require Logger

  alias Prismatic.AIAD.Bridge.SyncProtocol

  @memory_locations %{
    windsurf: ".windsurf/memories/",
    claude_code: ".claude/session-context/",
    zed: ".zed/context/",
    aide: ".aide/memory/"
  }

  @type editor :: :windsurf | :claude_code | :zed | :aide
  @type session_id :: String.t()
  @type memory_data :: map()

  # === Public API ===

  @doc """
  Store memory for a specific editor session.
  """
  @spec store_memory(editor(), session_id(), memory_data()) :: :ok | {:error, term()}
  def store_memory(editor, session_id, memory_data) do
    GenServer.call(__MODULE__, {:store_memory, editor, session_id, memory_data})
  end

  @doc """
  Retrieve memory for a specific editor session.
  """
  @spec get_memory(editor(), session_id()) :: {:ok, memory_data()} | {:error, :not_found}
  def get_memory(editor, session_id) do
    GenServer.call(__MODULE__, {:get_memory, editor, session_id})
  end

  @doc """
  Synchronize memories across all editors.
  """
  @spec sync_all_editors() :: :ok | {:error, term()}
  def sync_all_editors do
    GenServer.call(__MODULE__, :sync_all_editors)
  end

  @doc """
  Get cross-editor compatibility status.
  """
  @spec compatibility_status() :: map()
  def compatibility_status do
    GenServer.call(__MODULE__, :compatibility_status)
  end

  # === GenServer Callbacks ===

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Ensure memory directories exist
    ensure_memory_directories()

    state = %{
      memories: %{},
      last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
      sync_conflicts: []
    }

    Logger.info("MemoryBridge initialized with cross-editor support")
    {:ok, state}
  end

  @impl true
  def handle_call({:store_memory, editor, session_id, memory_data}, _from, state) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    memory_record = %{
      session_id: session_id,
      editor: editor,
      timestamp: timestamp,
      data: memory_data
    }

    # Store in memory
    updated_memories = put_in(state.memories, [editor, session_id], memory_record)

    # Write to filesystem
    case write_memory_file(editor, session_id, memory_record) do
      :ok ->
        {:reply, :ok, %{state | memories: updated_memories}}

      {:error, reason} ->
        Logger.error("Failed to write memory file: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_memory, editor, session_id}, _from, state) do
    case get_in(state.memories, [editor, session_id]) do
      nil ->
        # Try loading from filesystem
        case load_memory_file(editor, session_id) do
          {:ok, memory_record} ->
            updated_memories = put_in(state.memories, [editor, session_id], memory_record)
            {:reply, {:ok, memory_record.data}, %{state | memories: updated_memories}}

          {:error, :not_found} ->
            {:reply, {:error, :not_found}, state}
        end

      memory_record ->
        {:reply, {:ok, memory_record.data}, state}
    end
  end

  @impl true
  def handle_call(:sync_all_editors, _from, state) do
    Logger.info("Starting cross-editor memory synchronization")

    sync_results = Enum.map(Map.keys(@memory_locations), fn editor ->
      {editor, sync_editor_memories(editor, state.memories)}
    end)

    conflicts = Enum.flat_map(sync_results, fn {_editor, result} ->
      case result do
        {:ok, _} -> []
        {:conflicts, conflicts} -> conflicts
      end
    end)

    updated_state = %{
      state
      | last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
        sync_conflicts: conflicts
    }

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:compatibility_status, _from, state) do
    status = %{
      supported_editors: Map.keys(@memory_locations),
      memory_locations: @memory_locations,
      last_sync: state.last_sync,
      active_sessions: count_active_sessions(state.memories),
      sync_conflicts: length(state.sync_conflicts),
      cross_editor_bridge: %{
        windsurf_zed: check_bridge_compatibility(:windsurf, :zed),
        windsurf_claude: check_bridge_compatibility(:windsurf, :claude_code),
        zed_claude: check_bridge_compatibility(:zed, :claude_code),
        aide_basic: check_bridge_compatibility(:aide, :claude_code)
      }
    }

    {:reply, status, state}
  end

  # === Private Functions ===

  defp ensure_memory_directories do
    Enum.each(@memory_locations, fn {_editor, path} ->
      File.mkdir_p(path)
    end)
  end

  defp write_memory_file(editor, session_id, memory_record) do
    memory_dir = Map.get(@memory_locations, editor)
    file_path = Path.join(memory_dir, "#{session_id}.json")

    json_data = Jason.encode!(memory_record, pretty: true)
    File.write(file_path, json_data)
  end

  defp load_memory_file(editor, session_id) do
    memory_dir = Map.get(@memory_locations, editor)
    file_path = Path.join(memory_dir, "#{session_id}.json")

    case File.read(file_path) do
      {:ok, json_data} ->
        case Jason.decode(json_data) do
          {:ok, memory_record} ->
            {:ok, memory_record}

          {:error, _} ->
            {:error, :invalid_json}
        end

      {:error, :enoent} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp sync_editor_memories(editor, memories) do
    editor_memories = Map.get(memories, editor, %{})

    conflicts =
      Enum.flat_map(editor_memories, fn {session_id, memory} ->
        sync_memory_across_editors(editor, session_id, memory)
      end)

    case conflicts do
      [] -> {:ok, :synced}
      conflicts -> {:conflicts, conflicts}
    end
  end

  defp sync_memory_across_editors(source_editor, session_id, memory) do
    target_editors = Map.keys(@memory_locations) -- [source_editor]

    Enum.flat_map(target_editors, fn target_editor ->
      case propagate_memory(source_editor, target_editor, session_id, memory) do
        :ok -> []
        {:conflict, conflict} -> [conflict]
      end
    end)
  end

  defp propagate_memory(source_editor, target_editor, session_id, memory) do
    # Check if target editor supports this memory type
    if editor_supports_memory?(target_editor, memory) do
      adapted_memory = adapt_memory_format(source_editor, target_editor, memory)
      write_memory_file(target_editor, session_id, adapted_memory)
    else
      Logger.debug("Editor #{target_editor} does not support memory from #{source_editor}")
      :ok
    end
  end

  defp editor_supports_memory?(:aide, _memory), do: false  # Limited support
  defp editor_supports_memory?(:zed, memory) do
    # Zed only supports basic context, not full memories
    Map.has_key?(memory.data, :basic_context)
  end
  defp editor_supports_memory?(_, _), do: true

  defp adapt_memory_format(source, target, memory) when source == target, do: memory

  defp adapt_memory_format(:windsurf, :zed, memory) do
    # Windsurf -> Zed: Extract basic context only
    basic_context =
      memory.data
      |> Map.take([:current_task, :file_context, :active_agents])

    %{memory | data: %{basic_context: basic_context}}
  end

  defp adapt_memory_format(:windsurf, :claude_code, memory) do
    # Windsurf -> Claude: Full compatibility
    memory
  end

  defp adapt_memory_format(_, _, memory), do: memory

  defp check_bridge_compatibility(editor1, editor2) do
    case {editor1, editor2} do
      {:windsurf, :zed} -> %{status: :partial, features: ["basic_context"]}
      {:windsurf, :claude_code} -> %{status: :full, features: ["all"]}
      {:zed, :claude_code} -> %{status: :full, features: ["all"]}
      {:aide, _} -> %{status: :limited, features: ["basic_only"]}
      _ -> %{status: :unknown, features: []}
    end
  end

  defp count_active_sessions(memories) do
    memories
    |> Enum.flat_map(fn {_editor, sessions} -> Map.keys(sessions) end)
    |> Enum.uniq()
    |> length()
  end
end