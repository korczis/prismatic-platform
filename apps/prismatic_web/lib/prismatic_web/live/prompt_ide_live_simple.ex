defmodule PrismaticWeb.PromptIdeLiveSimple do
  @moduledoc """
  Simple Prompt IDE interface for the Archer Supreme command implementation.

  Provides a form-based interface for creating prompts, running them
  with live streaming, and viewing results with replay/diff capabilities.
  """

  use PrismaticWeb, :live_view

  import Ecto.Query, only: [order_by: 2, limit: 2]

  alias Prismatic.Prompts.PromptQueue
  alias Prismatic.Prompts.PromptRun
  alias Prismatic.Repo

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    user_id = get_user_id(socket)
    session_id = get_session_id(socket)

    # Telemetry: Mount event
    :telemetry.execute(
      [:prismatic_web, :prompt_ide, :mount],
      %{count: 1, system_time: System.system_time()},
      %{user_id: user_id, session_id: session_id, timestamp: DateTime.truncate(DateTime.utc_now(), :second)}
    )

    # Blackboard: Session tracking
    try do
      Prismatic.Blackboard.post_frame(%{
        frame_id: "prompt_ide:session:#{session_id}",
        type: :session_tracking,
        data: %{
          user_id: user_id,
          mounted_at: DateTime.truncate(DateTime.utc_now(), :second),
          last_activity: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        },
        # 1 day in seconds
        metadata: %{ttl: 86_400}
      })
    rescue
      error ->
        Logger.warning("Failed to write session to Blackboard: #{inspect(error)}")
    end

    {:ok,
     socket
     |> assign(:loading_run, false)
     |> assign(:prompt_form, to_form(%{}, as: :prompt))
     |> assign(:current_run, nil)
     |> assign(:stream_content, "")
     |> assign(:stream_status, :idle)
     |> assign(:recent_runs, [])
     |> assign(:selected_client, "local")
     |> assign(:available_clients, ["local", "claude", "openrouter"])
     # K1: LLM Runtime Integration - UI State
     |> assign(:llm_runtime, :auto)
     |> assign(:llm_models, [])
     |> assign(:llm_health, %{ollama: :unknown, llamacpp: :unknown, lmstudio: :unknown})
     |> assign(:streaming_active, false)
     |> assign(:fallback_banner, nil)
     |> assign(:selected_model, nil)
     |> load_recent_runs()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_prompt", %{"prompt" => prompt_params}, socket) do
    user_id = get_user_id(socket)

    # Validate required fields
    with {:ok, validated_params} <- validate_prompt_params(prompt_params),
         {:ok, prompt_run} <- create_prompt_run(validated_params, user_id) do
      # Subscribe to run updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "prompt_run:#{prompt_run.id}")

      # Enqueue for execution using new durable queue API
      queue_payload = %{
        payload: %{
          "prompt" => validated_params["prompt"],
          "context" => %{
            "run_id" => prompt_run.id,
            "user_id" => user_id
          },
          "timeout" => 30_000
        },
        source: "prompt_ide",
        client: validated_params["client"] || "default",
        priority: 100
      }

      case PromptQueue.enqueue(queue_payload) do
        {:ok, queue_uuid} ->
          # Telemetry: Run started
          :telemetry.execute(
            [:prismatic_web, :prompt_ide, :run_started],
            %{count: 1},
            %{user_id: user_id, run_id: prompt_run.id, queue_uuid: queue_uuid, client: validated_params["client"]}
          )

          {:noreply,
           socket
           |> assign(:loading_run, true)
           |> assign(:current_run, prompt_run)
           |> assign(:queue_uuid, queue_uuid)
           |> assign(:stream_content, "")
           |> assign(:stream_status, :running)
           |> put_flash(:info, "Prompt queued for execution (UUID: #{String.slice(queue_uuid, 0, 8)}...)")}

        {:error, reason} ->
          Logger.error("Failed to enqueue prompt run: #{inspect(reason)}")
          {:noreply, put_flash(socket, :error, "Failed to start prompt execution")}
      end
    else
      {:error, :validation_failed} ->
        {:noreply, put_flash(socket, :error, "Please fill in all required fields")}

      {:error, reason} ->
        Logger.error("Failed to create prompt run: #{inspect(reason)}")
        {:noreply, put_flash(socket, :error, "Failed to create prompt run")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("client_changed", %{"client" => client}, socket) do
    {:noreply, assign(socket, :selected_client, client)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("replay_run", %{"run_id" => run_id}, socket) do
    case Repo.get(PromptRun, run_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Run not found")}

      run ->
        # Show the completed result
        {:noreply,
         socket
         |> assign(:current_run, run)
         |> assign(:stream_content, get_run_result(run))
         |> assign(:stream_status, :completed)
         |> put_flash(:info, "Replaying run #{String.slice(run_id, 0, 8)}...")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_output", _params, socket) do
    {:noreply,
     socket
     |> assign(:current_run, nil)
     |> assign(:stream_content, "")
     |> assign(:stream_status, :idle)}
  end

  # K1: LLM Runtime Control Event Handlers (UI Placeholders)
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_runtime", %{"value" => runtime}, socket) do
    # K1: Placeholder - Backend integration in K2
    runtime_atom = String.to_existing_atom(runtime)

    {:noreply,
     socket
     |> assign(:llm_runtime, runtime_atom)
     |> put_flash(:info, "Runtime selected: #{runtime}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_model", %{"value" => model_id}, socket) do
    # K1: Placeholder - Backend integration in K2
    {:noreply,
     socket
     |> assign(:selected_model, model_id)
     |> put_flash(:info, "Model selected: #{model_id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_stream", _params, socket) do
    # K1: Placeholder - Backend integration in K2
    {:noreply,
     socket
     |> assign(:streaming_active, false)
     |> put_flash(:warning, "Stream stopped")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_health", _params, socket) do
    # K1: Placeholder - Backend integration in K2
    {:noreply,
     socket
     |> assign(:llm_health, %{ollama: :unknown, llamacpp: :unknown, lmstudio: :unknown})
     |> put_flash(:info, "Health check initiated")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("dismiss_banner", _params, socket) do
    # K1: Dismiss fallback banner
    {:noreply, assign(socket, :fallback_banner, nil)}
  end

  # PubSub event handlers
  @impl true
  def handle_info({:start, data}, socket) do
    Logger.debug("Run started: #{inspect(data)}")
    {:noreply, assign(socket, :stream_status, :running)}
  end

  @impl true
  def handle_info({:chunk, %{content: content}}, socket) do
    new_content = socket.assigns.stream_content <> content
    {:noreply, assign(socket, :stream_content, new_content)}
  end

  @impl true
  def handle_info({:complete, data}, socket) do
    Logger.info("Run completed: #{inspect(data)}")

    {:noreply,
     socket
     |> assign(:loading_run, false)
     |> assign(:stream_status, :completed)
     |> load_recent_runs()
     |> put_flash(:info, "Prompt execution completed!")}
  end

  @impl true
  def handle_info({:error, %{error: error_message}}, socket) do
    Logger.error("Run failed: #{error_message}")

    {:noreply,
     socket
     |> assign(:loading_run, false)
     |> assign(:stream_status, :error)
     |> assign(:stream_content, socket.assigns.stream_content <> "\n\n❌ Error: #{error_message}")
     |> load_recent_runs()
     |> put_flash(:error, "Prompt execution failed: #{error_message}")}
  end

  ## Private Functions

  defp validate_prompt_params(params) do
    required_fields = ["name", "template", "client"]

    if Enum.all?(required_fields, &Map.has_key?(params, &1)) and
         Enum.all?(required_fields, &(String.trim(params[&1] || "") != "")) do
      {:ok, params}
    else
      {:error, :validation_failed}
    end
  end

  defp create_prompt_run(params, _user_id) do
    # Parse variables from JSON string
    variables =
      case Jason.decode(params["variables"] || "{}") do
        {:ok, vars} when is_map(vars) -> vars
        _ -> %{}
      end

    run_attrs = %{
      agent_id: params["name"],
      client_id: params["client"],
      params_used:
        Map.merge(variables, %{
          "template" => params["template"],
          "kind" => params["kind"] || "task"
        }),
      template: params["template"]
    }

    run_attrs
    |> PromptRun.create_changeset()
    |> Repo.insert()
  end

  defp load_recent_runs(socket) do
    recent_runs =
      PromptRun
      |> order_by(desc: :started_at)
      |> limit(10)
      |> Repo.all()

    assign(socket, :recent_runs, recent_runs)
  end

  defp get_run_result(run) do
    # search_frames expects a filter function, so we search for matching frame
    filter_fn = fn frame ->
      case frame do
        %{type: :llm, tags: tags} when is_list(tags) ->
          Enum.any?(tags, fn tag ->
            case tag do
              {:prompt_run, id} when id == run.id -> true
              _ -> false
            end
          end)

        _ ->
          false
      end
    end

    # search_frames currently returns [] (stub implementation)
    # When fully implemented, it will return frames matching the filter
    _frames = Prismatic.Blackboard.search_frames(filter_fn)
    "Result not available (stub implementation)"
  end

  defp get_user_id(_socket), do: "user-#{:erlang.unique_integer()}"
  defp get_session_id(_socket), do: "session-#{:erlang.unique_integer()}"

  ## Template

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto p-6 space-y-6">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Prompt IDE</h1>
            <p class="text-gray-600 dark:text-gray-400 mt-1">
              Design, test, and execute prompts with live streaming results
            </p>
          </div>
          <div class="flex items-center space-x-2 text-sm text-gray-500 dark:text-gray-400">
            <span class="flex items-center">
              <span class={[
                "w-2 h-2 rounded-full mr-2",
                case @stream_status do
                  :running -> "bg-yellow-400 animate-pulse"
                  :completed -> "bg-green-400"
                  :error -> "bg-red-400"
                  _ -> "bg-gray-400"
                end
              ]}>
              </span>
              {case @stream_status do
                :running -> "Running"
                :completed -> "Completed"
                :error -> "Error"
                _ -> "Idle"
              end}
            </span>
          </div>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Input Form -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Prompt Configuration
          </h2>

          <.form for={@prompt_form} phx-submit="run_prompt" class="space-y-4">
            <!-- Prompt Name -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Prompt Name
              </label>
              <input
                type="text"
                name="prompt[name]"
                class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white"
                placeholder="e.g., code-review, analysis-task"
                required
              />
            </div>
            
    <!-- Prompt Kind -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Kind
              </label>
              <select
                name="prompt[kind]"
                class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white"
              >
                <option value="task">Task</option>
                <option value="system">System</option>
                <option value="agent">Agent</option>
              </select>
            </div>
            
    <!-- LLM Client -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                LLM Client
              </label>
              <select
                name="prompt[client]"
                phx-change="client_changed"
                class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white"
              >
                <%= for client <- @available_clients do %>
                  <option value={client} selected={to_string(@selected_client) == client}>
                    {String.capitalize(client)}
                  </option>
                <% end %>
              </select>
            </div>
            
    <!-- Template -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Prompt Template
              </label>
              <textarea
                name="prompt[template]"
                rows="6"
                class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white"
                placeholder="Enter your prompt template here. Use {{variable}} for substitutions."
                required
              ></textarea>
            </div>
            
    <!-- Variables -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Variables (JSON)
              </label>
              <textarea
                name="prompt[variables]"
                rows="3"
                class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-white font-mono text-sm"
                placeholder='{"variable1": "value1", "variable2": "value2"}'
              >{}</textarea>
            </div>
            
    <!-- Submit Button -->
            <button
              type="submit"
              disabled={@loading_run}
              class="w-full flex items-center justify-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed"
            >
              <%= if @loading_run do %>
                <svg
                  class="animate-spin -ml-1 mr-3 h-5 w-5 text-white"
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 24 24"
                >
                  <circle
                    class="opacity-25"
                    cx="12"
                    cy="12"
                    r="10"
                    stroke="currentColor"
                    stroke-width="4"
                  >
                  </circle>
                  <path
                    class="opacity-75"
                    fill="currentColor"
                    d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                  >
                  </path>
                </svg>
                Running...
              <% else %>
                Run Prompt
              <% end %>
            </button>
          </.form>
        </div>
        
    <!-- Output Panel -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Output</h2>
            <div class="flex space-x-2">
              <%= if @current_run do %>
                <button
                  phx-click="clear_output"
                  class="px-3 py-1 text-xs font-medium text-gray-600 dark:text-gray-400 bg-gray-100 dark:bg-gray-700 rounded-md hover:bg-gray-200 dark:hover:bg-gray-600"
                >
                  Clear
                </button>
              <% end %>
            </div>
          </div>

          <div class="bg-gray-50 dark:bg-gray-900 rounded-md p-4 font-mono text-sm h-96 overflow-y-auto">
            <%= if @stream_content != "" do %>
              <pre class="whitespace-pre-wrap text-gray-800 dark:text-gray-200"><%= @stream_content %></pre>
            <% else %>
              <div class="flex items-center justify-center h-full text-gray-500 dark:text-gray-400">
                {case @stream_status do
                  :running -> "Waiting for response..."
                  :idle -> "No output yet. Run a prompt to see results here."
                  _ -> "No output available."
                end}
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Recent Runs -->
      <%= if length(@recent_runs) > 0 do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Recent Runs</h2>
          <div class="space-y-2">
            <%= for run <- @recent_runs do %>
              <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-md">
                <div class="flex items-center space-x-3">
                  <span class={[
                    "w-2 h-2 rounded-full",
                    case run.status do
                      "ok" -> "bg-green-400"
                      "error" -> "bg-red-400"
                      "running" -> "bg-yellow-400"
                      _ -> "bg-gray-400"
                    end
                  ]}>
                  </span>
                  <div>
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      {run.agent_id || "Unnamed"}
                    </div>
                    <div class="text-xs text-gray-500 dark:text-gray-400">
                      {run.client_id} • {format_datetime(run.started_at)}
                    </div>
                  </div>
                </div>
                <button
                  phx-click="replay_run"
                  phx-value-run_id={run.id}
                  class="px-3 py-1 text-xs font-medium text-blue-600 dark:text-blue-400 bg-blue-50 dark:bg-blue-900 rounded-md hover:bg-blue-100 dark:hover:bg-blue-800"
                >
                  Replay
                </button>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp format_datetime(%DateTime{} = datetime) do
    datetime
    |> DateTime.to_naive()
    |> NaiveDateTime.to_string()
    |> String.slice(0, 16)
  end

  defp format_datetime(_), do: "Unknown"
end
