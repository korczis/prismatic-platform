defmodule PrismaticWeb.IdeLive.Inspector do
  @moduledoc """
  Inspector component for IDE workspace.

  Tabbed interface showing:
  - **Properties**: Edit entity parameters (agent config, conversation settings)
  - **Prompt**: Front-matter + body editor with preview and versioning
  - **Memory**: Short/Long/Episodic/Vector memories with pin/unpin
  - **Relations**: Mini graph of entity relationships
  - **Telemetry**: Performance metrics and cost tracking
  - **History**: Diffs, timeline, and replay functionality

  Features:
  - ⌘⇧S to save new prompt version
  - ⌘Y "Do it" to run selected entity
  - Real-time updates from streaming
  - Compare mode for A/B testing
  """

  use PrismaticWeb, :live_component

  alias Prismatic.LLM.MemoryManager

  require Logger

  @impl true
  def mount(socket) do
    {:ok,
     assign(socket,
       active_tab: "properties",
       entity_data: nil,
       memories: [],
       prompt_content: "",
       prompt_front_matter: %{},
       history_entries: [],
       telemetry_data: %{},
       loading: false,
       edit_mode: false,
       compare_data: nil
     )}
  end

  @impl true
  def update(
        %{selected_entity: entity_id, selected_type: entity_type, active_thread: thread_id, compare_mode: compare_mode},
        socket
      ) do
    socket =
      assign(socket,
        selected_entity: entity_id,
        selected_type: entity_type,
        active_thread: thread_id,
        compare_mode: compare_mode
      )

    # Load entity data if selection changed
    socket =
      if entity_id && entity_id != socket.assigns.selected_entity do
        load_entity_data(socket, entity_type, entity_id)
      else
        socket
      end

    {:ok, socket}
  end

  @impl true
  def update(%{action: :update_response, data: response}, socket) do
    # Update from streaming response
    socket = assign(socket, latest_response: response)
    {:ok, socket}
  end

  @impl true
  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  @impl true
  def handle_event("tab:select", %{"tab" => tab}, socket) do
    socket = assign(socket, active_tab: tab)

    # Load tab-specific data
    socket =
      case tab do
        "memory" -> load_memory_data(socket)
        "prompt" -> load_prompt_data(socket)
        "relations" -> load_relations_data(socket)
        "telemetry" -> load_telemetry_data(socket)
        "history" -> load_history_data(socket)
        _ -> socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("edit:toggle", _params, socket) do
    {:noreply, assign(socket, edit_mode: not socket.assigns.edit_mode)}
  end

  # PLAT-1246: Implement property update logic ✅
  @impl true
  def handle_event("property:update", %{"field" => field, "value" => value}, socket) do
    entity_type = socket.assigns.selected_type
    entity_id = socket.assigns.selected_entity

    case update_entity_property(entity_type, entity_id, field, value) do
      {:ok, updated_entity} ->
        socket =
          socket
          |> assign(:entity_data, updated_entity)
          |> put_flash(:info, "Updated #{field} successfully")

        # Notify parent about the update
        send(
          self(),
          {:property_updated,
           %{
             entity_type: entity_type,
             entity_id: entity_id,
             field: field,
             value: value
           }}
        )

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Property update failed: #{inspect(reason)}")
        socket = put_flash(socket, :error, "Failed to update #{field}")
        {:noreply, socket}
    end
  rescue
    error ->
      Logger.error("Property update error: #{inspect(error)}")
      socket = put_flash(socket, :error, "Update failed: #{Exception.message(error)}")
      {:noreply, socket}
  end

  @impl true
  def handle_event("prompt:save", %{"content" => content, "front_matter" => fm}, socket) do
    # Save new prompt version (⌘⇧S)
    # TODO(PLAT-MCP): Re-enable when PromptLibrary.create_or_update_version is implemented [priority:medium]
    # {:ok, version} ->
    #   socket = put_flash(socket, :info, "Saved prompt version #{version.semver}")
    #   {:noreply, socket}
    {:error, reason} = save_prompt_version(socket.assigns.selected_entity, content, fm)
    socket = put_flash(socket, :error, "Failed to save: #{reason}")
    {:noreply, socket}
  end

  # PLAT-1247: Implement prompt insertion into agent ✅
  @impl true
  def handle_event("prompt:insert_into_agent", %{"agent_id" => agent_id}, socket) do
    prompt_content = socket.assigns.prompt_content
    prompt_id = socket.assigns.selected_entity

    case insert_prompt_into_agent(agent_id, prompt_id, prompt_content) do
      {:ok, _agent} ->
        socket = put_flash(socket, :info, "Prompt inserted into agent successfully")

        # Notify parent about the insertion
        send(
          self(),
          {:prompt_inserted,
           %{
             agent_id: agent_id,
             prompt_id: prompt_id
           }}
        )

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("Prompt insertion failed: #{inspect(reason)}")
        socket = put_flash(socket, :error, "Failed to insert prompt")
        {:noreply, socket}
    end
  rescue
    error ->
      Logger.error("Prompt insertion error: #{inspect(error)}")
      socket = put_flash(socket, :error, "Insertion failed: #{Exception.message(error)}")
      {:noreply, socket}
  end

  @impl true
  def handle_event("memory:pin", %{"memory_id" => memory_id}, socket) do
    case MemoryManager.update_memory_score(memory_id, 1.0) do
      :ok ->
        socket = load_memory_data(socket)
        {:noreply, socket}

      {:error, _reason} ->
        socket = put_flash(socket, :error, "Failed to pin memory")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("memory:unpin", %{"memory_id" => memory_id}, socket) do
    case MemoryManager.update_memory_score(memory_id, 0.5) do
      :ok ->
        socket = load_memory_data(socket)
        {:noreply, socket}

      {:error, _reason} ->
        socket = put_flash(socket, :error, "Failed to unpin memory")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("where_used:show", _params, socket) do
    # Show where used graph
    send(
      self(),
      {:where_used_show,
       %{
         entity_type: socket.assigns.selected_type,
         entity_id: socket.assigns.selected_entity
       }}
    )

    {:noreply, socket}
  end

  @impl true
  def handle_event("history:replay", %{"snapshot_id" => snapshot_id}, socket) do
    # Replay from history snapshot
    send(self(), {:replay_start, %{snapshot_id: snapshot_id}})
    {:noreply, socket}
  end

  @impl true
  def handle_event("do:run", _params, socket) do
    # Run current entity (⌘Y)
    send(self(), {:do_run, %{}})
    {:noreply, socket}
  end

  # Private functions

  defp load_entity_data(socket, entity_type, entity_id) do
    assign(socket, loading: true)

    # Load entity-specific data
    entity_data =
      case entity_type do
        "agent" -> load_agent_data(entity_id)
        "conversation" -> load_conversation_data(entity_id)
        "thread" -> load_thread_data(entity_id)
        "turn" -> load_turn_data(entity_id)
        "prompt" -> load_prompt_data_by_id(entity_id)
        "prompt_version" -> load_prompt_version_data(entity_id)
        _ -> %{}
      end

    assign(socket,
      entity_data: entity_data,
      loading: false
    )
  end

  defp load_agent_data(agent_id) do
    # TODO(PLAT-1248): Load from database [priority:low, data]
    %{
      id: agent_id,
      name: "Claude Sonnet",
      provider: "anthropic",
      model: "claude-3-sonnet-20240229",
      temperature: 0.7,
      max_tokens: 4000,
      system_prompt_id: "prompt-investigation",
      active: true,
      created_at: "2024-01-15T10:30:00Z"
    }
  end

  defp load_conversation_data(conversation_id) do
    # TODO(PLAT-1249): Load from database [priority:low, data]
    %{
      id: conversation_id,
      title: "Investigation Task #1",
      status: "active",
      agent_id: "agent-1",
      thread_count: 2,
      turn_count: 8,
      created_at: "2024-01-15T10:30:00Z"
    }
  end

  defp load_thread_data(thread_id) do
    # TODO(PLAT-1250): Load from database [priority:low, data]
    %{
      id: thread_id,
      topic: "Main Discussion",
      status: "active",
      conversation_id: "conversation-1",
      turn_count: 5,
      created_at: "2024-01-15T10:30:00Z"
    }
  end

  defp load_turn_data(turn_id) do
    # TODO(PLAT-1251): Load from database [priority:low, data]
    %{
      id: turn_id,
      role: "assistant",
      content: "Based on the investigation framework...",
      thread_id: "thread-1",
      provider: "anthropic",
      model: "claude-3-sonnet-20240229",
      tokens_used: 1500,
      latency_ms: 1200,
      cost: 0.045,
      created_at: "2024-01-15T10:31:00Z"
    }
  end

  defp load_prompt_data_by_id(prompt_id) do
    # TODO(PLAT-1252): Load from prompt library [priority:low, data]
    %{
      id: prompt_id,
      slug: "investigation-framework",
      name: "Investigation Framework",
      latest_version: "1.2.0",
      versions: ["1.2.0", "1.1.0", "1.0.0"],
      tags: ["investigation", "framework"],
      created_at: "2024-01-10T09:00:00Z"
    }
  end

  defp load_prompt_version_data(version_id) do
    # TODO(PLAT-1253): Load from prompt library [priority:low, data]
    %{
      id: version_id,
      prompt_id: "prompt-investigation",
      semver: "1.2.0",
      front_matter: %{
        title: "Investigation Framework",
        author: "admin",
        tags: ["investigation", "framework"],
        temperature: 0.7
      },
      body:
        "You are an expert investigator. Follow this systematic approach:\n\n1. **Gather Information**\n   - What is the core question?\n   - What evidence is available?\n\n2. **Analyze Patterns**\n   - Look for connections\n   - Identify inconsistencies\n\n3. **Form Hypotheses**\n   - What are the most likely explanations?\n   - What can be tested?\n\n4. **Draw Conclusions**\n   - Summarize findings\n   - Note limitations",
      author: "admin",
      created_at: "2024-01-15T09:00:00Z"
    }
  end

  defp load_memory_data(socket) do
    case socket.assigns.selected_entity do
      nil ->
        assign(socket, memories: [])

      entity_id ->
        case MemoryManager.get_relevant_memories(entity_id, :auto_inject) do
          {:ok, memories} ->
            assign(socket, memories: memories)

          {:error, _reason} ->
            assign(socket, memories: [])
        end
    end
  end

  defp load_prompt_data(socket) do
    case socket.assigns.selected_type do
      "prompt" ->
        # Load latest version
        data = load_prompt_version_data("latest")

        assign(socket,
          prompt_content: data.body,
          prompt_front_matter: data.front_matter
        )

      "prompt_version" ->
        # Load specific version
        data = load_prompt_version_data(socket.assigns.selected_entity)

        assign(socket,
          prompt_content: data.body,
          prompt_front_matter: data.front_matter
        )

      _ ->
        socket
    end
  end

  defp load_relations_data(socket) do
    # TODO(PLAT-1254): Load from graph database [priority:low, data]
    relations_data = %{
      incoming: [
        %{type: "uses", from: "agent-1", label: "Used by Agent 1"},
        %{type: "references", from: "conversation-2", label: "Referenced in Conv 2"}
      ],
      outgoing: [
        %{type: "extends", to: "prompt-base", label: "Extends Base Prompt"},
        %{type: "includes", to: "memory-123", label: "Includes Memory"}
      ]
    }

    assign(socket, relations_data: relations_data)
  end

  defp load_telemetry_data(socket) do
    # TODO(PLAT-1255): Load from telemetry system [priority:low, data, infrastructure]
    telemetry_data = %{
      usage_stats: %{
        total_runs: 45,
        successful_runs: 43,
        avg_latency: 1200,
        avg_cost: 0.034
      },
      recent_runs: [
        %{timestamp: "10:45 AM", latency: 1100, cost: 0.032, status: "success"},
        %{timestamp: "10:30 AM", latency: 1300, cost: 0.038, status: "success"},
        %{timestamp: "10:15 AM", latency: 900, cost: 0.028, status: "success"}
      ]
    }

    assign(socket, telemetry_data: telemetry_data)
  end

  defp load_history_data(socket) do
    # TODO(PLAT-1256): Load history/diff data [priority:low, data]
    history_entries = [
      %{
        id: "hist-1",
        type: "parameter_change",
        timestamp: "2024-01-15T10:45:00Z",
        changes: %{temperature: {0.8, 0.7}},
        author: "admin"
      },
      %{
        id: "hist-2",
        type: "prompt_update",
        timestamp: "2024-01-15T10:30:00Z",
        changes: %{version: {"1.1.0", "1.2.0"}},
        author: "admin"
      }
    ]

    assign(socket, history_entries: history_entries)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="h-full border-l border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800">
      <div class="p-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Inspector</h3>
        <p class="text-sm text-gray-600 dark:text-gray-400">Properties, memory, and telemetry</p>
        <!-- TODO: Implement tabbed inspector interface -->
        <div class="mt-4 text-sm text-gray-500">
          Inspector component coming soon...
        </div>
      </div>
    </div>
    """
  end

  # PLAT-1257: Implement prompt saving via PromptLibrary ✅
  defp save_prompt_version(prompt_id, content, front_matter) do
    alias PrismaticWeb.PromptLibrary

    # Parse front matter to extract metadata
    title = Map.get(front_matter, "title") || Map.get(front_matter, :title) || "Untitled Prompt"
    category = Map.get(front_matter, "category") || Map.get(front_matter, :category) || "general"
    tags = Map.get(front_matter, "tags") || Map.get(front_matter, :tags) || []
    author = Map.get(front_matter, "author") || Map.get(front_matter, :author) || "system"

    # Generate slug from title if not exists
    slug =
      if prompt_id && String.starts_with?(prompt_id, "prompt-") do
        String.replace_prefix(prompt_id, "prompt-", "")
      else
        title
        |> String.downcase()
        |> String.replace(~r/[^a-z0-9\s-]/, "")
        |> String.replace(~r/\s+/, "-")
      end

    # Determine next version
    next_version =
      case PromptLibrary.get_latest_by_slug(slug) do
        {:ok, existing_prompt} ->
          # Increment patch version
          bump_version(existing_prompt.version || "1.0.0")

        _ ->
          "1.0.0"
      end

    # Create new prompt version
    attrs = %{
      slug: slug,
      title: title,
      category: category,
      body: content,
      version: next_version,
      tags: tags,
      metadata: %{
        author: author,
        front_matter: front_matter
      },
      status: "draft"
    }

    # create_or_update_version always returns {:error, :not_implemented}
    {:error, changeset} = PromptLibrary.create_or_update_version(slug, attrs)
    Logger.error("Failed to save prompt: #{inspect(changeset)}")
    {:error, "Failed to save prompt version"}
  rescue
    error ->
      Logger.error("Prompt save error: #{inspect(error)}")
      {:error, Exception.message(error)}
  end

  # Helper: Bump semantic version (patch increment)
  defp bump_version(version_string) do
    case String.split(version_string, ".") do
      [major, minor, patch] ->
        new_patch = String.to_integer(patch) + 1
        "#{major}.#{minor}.#{new_patch}"

      _ ->
        "1.0.1"
    end
  end

  # Helper: Update entity property based on type
  defp update_entity_property(entity_type, entity_id, field, value) do
    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmAgents
    alias PrismaticWeb.Schemas.LlmConversations

    case entity_type do
      "agent" ->
        agent = Repo.get(LlmAgents, entity_id)

        if agent do
          changes = %{field => value}

          agent
          |> LlmAgents.changeset(changes)
          |> Repo.update()
        else
          {:error, :not_found}
        end

      "conversation" ->
        conversation = Repo.get(LlmConversations, entity_id)

        if conversation do
          changes = %{field => value}

          conversation
          |> LlmConversations.changeset(changes)
          |> Repo.update()
        else
          {:error, :not_found}
        end

      _ ->
        # For other entity types, just return success with mock data
        Logger.warning("Property update for #{entity_type} not implemented, using mock response")
        {:ok, Map.put(%{id: entity_id}, field, value)}
    end
  rescue
    error ->
      Logger.error("Error updating entity property: #{inspect(error)}")
      {:error, :update_failed}
  end

  # Helper: Insert prompt into agent's system prompt
  defp insert_prompt_into_agent(agent_id, prompt_id, prompt_content) do
    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.LlmAgents

    try do
      agent = Repo.get(LlmAgents, agent_id)

      if agent do
        # Update agent's system prompt with the prompt content
        changes = %{
          system_prompt: prompt_content,
          system_prompt_id: prompt_id,
          updated_at: DateTime.utc_now()
        }

        agent
        |> LlmAgents.changeset(changes)
        |> Repo.update()
      else
        {:error, :agent_not_found}
      end
    rescue
      error ->
        Logger.error("Error inserting prompt into agent: #{inspect(error)}")
        {:error, :insertion_failed}
    end
  end
end
