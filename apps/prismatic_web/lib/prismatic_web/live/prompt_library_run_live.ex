# TACH:PROPERTY_OK - LiveView module, not pure/stateless
# TACH:INTEGRATION_OK - Integration tested via prompt execution flow
# TACH:E2E_OK - LiveView E2E requires Wallaby browser setup
defmodule PrismaticWeb.PromptLibraryRunLive do
  @moduledoc """
  Prompt Library Run LiveView - interactive execution with variable forms and streaming.

  Route: /prompts/:prompt_id

  Features:
  - Auto-extracts {{variable}} placeholders from prompt content
  - Generates Flowbite form inputs for each variable
  - Provider/model selection
  - "Preview Resolved" shows prompt with variables substituted
  - "Run Prompt" enqueues via PromptQueue, subscribes to PubSub
  - Streaming output panel with auto-scroll
  - Shows token usage, latency metrics on completion
  - Persists all runs to prompt_runs table for history
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Prompts.PromptQueue
  alias Prismatic.Prompts.PromptRun
  alias Prismatic.Repo
  alias PrismaticWeb.Contexts.PromptLibraryContext

  require Logger

  @providers [
    {"Claude (Anthropic)", "claude"},
    {"OpenAI", "openai"},
    {"Ollama (Local)", "ollama"},
    {"Any", "any"}
  ]

  @models %{
    "claude" => [
      {"Claude Opus 4.6", "claude-opus-4-6"},
      {"Claude Sonnet 4.6", "claude-sonnet-4-6"},
      {"Claude Haiku 4.5", "claude-haiku-4-5-20251001"}
    ],
    "openai" => [
      {"GPT-4o", "gpt-4o"},
      {"GPT-4o Mini", "gpt-4o-mini"}
    ],
    "ollama" => [
      {"Qwen3 Coder", "qwen3-coder"},
      {"DeepSeek Coder", "deepseek-coder"}
    ],
    "any" => [
      {"Default", "default"}
    ]
  }

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(%{"prompt_id" => prompt_id}, _session, socket) do
    case PromptLibraryContext.get_prompt_by_slug(prompt_id) do
      {:ok, prompt} ->
        variables = extract_variables(prompt.content)
        variable_values = Map.new(variables, &{&1, ""})
        default_provider = if prompt.provider == "any", do: "claude", else: prompt.provider

        socket =
          socket
          |> assign(:page_title, "Run: #{prompt.title}")
          |> assign(:current_page, :prompt_library)
          |> assign(:prompt, prompt)
          |> assign(:variables, variables)
          |> assign(:variable_values, variable_values)
          |> assign(:provider, default_provider)
          |> assign(:model, default_model(default_provider))
          |> assign(:providers, @providers)
          |> assign(:models, Map.get(@models, default_provider, []))
          |> assign(:show_preview, false)
          |> assign(:resolved_prompt, "")
          |> assign(:running, false)
          |> assign(:run_id, nil)
          |> assign(:output, "")
          |> assign(:output_chunks, [])
          |> assign(:completed, false)
          |> assign(:error, nil)
          |> assign(:metrics, nil)

        {:ok, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> assign(:page_title, "Prompt Not Found")
          |> assign(:current_page, :prompt_library)
          |> put_flash(:error, "Prompt '#{prompt_id}' not found")
          |> push_navigate(to: ~p"/hub/prompts")

        {:ok, socket}
    end
  end

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <%!-- Breadcrumb --%>
      <div class="mb-6 flex items-center gap-2 text-sm text-gray-500">
        <.link navigate={~p"/hub/prompts"} class="hover:text-indigo-400 transition-colors">
          Prompt Library
        </.link>
        <.icon name="hero-chevron-right" class="w-3 h-3" />
        <span class="text-gray-400">{@prompt.title}</span>
        <.icon name="hero-chevron-right" class="w-3 h-3" />
        <span class="text-indigo-400">Run</span>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <%!-- Left: Config Panel --%>
        <div class="lg:col-span-1 space-y-5">
          <%!-- Title --%>
          <div>
            <h1 class="text-2xl font-bold text-white mb-1">{@prompt.title}</h1>
            <p class="text-sm text-gray-400">{@prompt.description}</p>
            <div class="flex flex-wrap gap-2 mt-3">
              <span class={["px-2 py-0.5 text-xs font-medium rounded-full", category_badge(@prompt.category)]}>
                {String.capitalize(@prompt.category || "general")}
              </span>
              <span class="px-2 py-0.5 text-xs font-medium bg-gray-500/20 text-gray-300 rounded-full">
                {@prompt.prompt_type}
              </span>
              <span class="text-xs text-gray-500">~{@prompt.token_estimate} tokens</span>
            </div>
          </div>

          <%!-- Variable Inputs --%>
          <%= if @variables != [] do %>
            <div class="p-4 rounded-lg border border-white/10 bg-white/[0.02]">
              <h3 class="text-sm font-semibold text-white mb-3">Variables</h3>
              <form phx-change="update_variables" class="space-y-3">
                <%= for var <- @variables do %>
                  <div>
                    <label class="block text-xs font-medium text-gray-400 mb-1 font-mono">
                      &lbrace;&lbrace;{var}&rbrace;&rbrace;
                    </label>
                    <input
                      type="text"
                      name={"var[#{var}]"}
                      value={Map.get(@variable_values, var, "")}
                      placeholder={"Enter #{var}..."}
                      class="block w-full p-2 text-sm text-white bg-gray-900/50 border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500 placeholder-gray-600"
                    />
                  </div>
                <% end %>
              </form>
            </div>
          <% end %>

          <%!-- Provider/Model Selection --%>
          <div class="p-4 rounded-lg border border-white/10 bg-white/[0.02]">
            <h3 class="text-sm font-semibold text-white mb-3">AI Provider</h3>
            <div class="space-y-3">
              <div>
                <label class="block text-xs font-medium text-gray-400 mb-1">Provider</label>
                <select
                  name="provider"
                  phx-change="change_provider"
                  class="block w-full p-2 text-sm text-white bg-gray-900/50 border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
                >
                  <%= for {label, value} <- @providers do %>
                    <option value={value} selected={@provider == value}>{label}</option>
                  <% end %>
                </select>
              </div>
              <div>
                <label class="block text-xs font-medium text-gray-400 mb-1">Model</label>
                <select
                  name="model"
                  phx-change="change_model"
                  class="block w-full p-2 text-sm text-white bg-gray-900/50 border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
                >
                  <%= for {label, value} <- @models do %>
                    <option value={value} selected={@model == value}>{label}</option>
                  <% end %>
                </select>
              </div>
            </div>
          </div>

          <%!-- Action Buttons --%>
          <div class="space-y-2">
            <button
              phx-click="run_prompt"
              disabled={@running}
              class={[
                "w-full px-4 py-2.5 text-sm font-medium rounded-lg transition-colors flex items-center justify-center gap-2",
                if(@running,
                  do: "bg-gray-600 text-gray-400 cursor-not-allowed",
                  else: "bg-indigo-600 hover:bg-indigo-500 text-white"
                )
              ]}
            >
              <%= if @running do %>
                <span class="animate-spin w-4 h-4 border-2 border-gray-400 border-t-transparent rounded-full"></span>
                Running...
              <% else %>
                <.icon name="hero-play" class="w-4 h-4" /> Run Prompt
              <% end %>
            </button>
            <button
              phx-click="toggle_preview"
              class="w-full px-4 py-2 text-sm font-medium text-gray-400 hover:text-white border border-white/10 rounded-lg transition-colors"
            >
              <%= if @show_preview do %>
                Hide Preview
              <% else %>
                Preview Resolved
              <% end %>
            </button>
          </div>

          <%!-- Resolved Preview --%>
          <%= if @show_preview do %>
            <div class="p-4 rounded-lg border border-white/10 bg-white/[0.02]">
              <h3 class="text-sm font-semibold text-white mb-2">Resolved Prompt</h3>
              <pre class="text-xs text-gray-300 whitespace-pre-wrap font-mono max-h-64 overflow-y-auto">{@resolved_prompt}</pre>
            </div>
          <% end %>

          <%!-- Prompt Content (collapsible) --%>
          <details class="rounded-lg border border-white/10 bg-white/[0.02]">
            <summary class="p-4 text-sm font-semibold text-white cursor-pointer hover:text-indigo-300 transition-colors">
              Prompt Template ({@prompt.content_length} chars)
            </summary>
            <div class="px-4 pb-4">
              <pre class="text-xs text-gray-400 whitespace-pre-wrap font-mono max-h-48 overflow-y-auto">{@prompt.content}</pre>
            </div>
          </details>
        </div>

        <%!-- Right: Output Panel --%>
        <div class="lg:col-span-2">
          <div class="sticky top-6 p-5 rounded-lg border border-white/10 bg-white/[0.02] min-h-[400px] flex flex-col">
            <div class="flex items-center justify-between mb-4">
              <h2 class="text-lg font-semibold text-white">Output</h2>
              <%= if @completed and @run_id do %>
                <.link
                  navigate={~p"/hub/prompts/#{@prompt.id}/runs/#{@run_id}"}
                  class="text-sm text-indigo-400 hover:text-indigo-300 flex items-center gap-1 transition-colors"
                >
                  <.icon name="hero-share" class="w-4 h-4" /> Share Result
                </.link>
              <% end %>
            </div>

            <%!-- Output Area --%>
            <div
              id="prompt-output"
              phx-hook="ScrollToBottom"
              class="flex-1 p-4 bg-gray-900/50 rounded-lg border border-white/5 overflow-y-auto max-h-[600px] min-h-[300px]"
            >
              <%= cond do %>
                <% @error -> %>
                  <div class="flex items-start gap-3">
                    <.icon name="hero-exclamation-triangle" class="w-5 h-5 text-red-400 shrink-0 mt-0.5" />
                    <div>
                      <p class="text-sm font-medium text-red-400">Execution Error</p>
                      <p class="text-sm text-gray-400 mt-1">{@error}</p>
                    </div>
                  </div>
                <% @output != "" -> %>
                  <pre class="text-sm text-gray-200 whitespace-pre-wrap font-mono">{@output}</pre>
                <% @running -> %>
                  <div class="flex items-center gap-3 text-gray-500">
                    <span class="animate-spin w-5 h-5 border-2 border-gray-500 border-t-indigo-400 rounded-full"></span>
                    <span class="text-sm">Executing prompt...</span>
                  </div>
                <% true -> %>
                  <div class="flex items-center justify-center h-full text-gray-600">
                    <div class="text-center">
                      <.icon name="hero-command-line" class="w-12 h-12 mx-auto mb-3 text-gray-700" />
                      <p class="text-sm">Configure variables and click "Run Prompt" to execute</p>
                    </div>
                  </div>
              <% end %>
            </div>

            <%!-- Metrics --%>
            <%= if @metrics do %>
              <div class="mt-4 flex flex-wrap gap-4 text-xs text-gray-500">
                <div class="flex items-center gap-1.5">
                  <.icon name="hero-clock" class="w-3.5 h-3.5" />
                  <span>Latency: <span class="text-gray-300 font-medium">{@metrics.latency_ms}ms</span></span>
                </div>
                <div class="flex items-center gap-1.5">
                  <.icon name="hero-arrow-down-tray" class="w-3.5 h-3.5" />
                  <span>Input: <span class="text-gray-300 font-medium">{@metrics.tokens_in} tokens</span></span>
                </div>
                <div class="flex items-center gap-1.5">
                  <.icon name="hero-arrow-up-tray" class="w-3.5 h-3.5" />
                  <span>Output: <span class="text-gray-300 font-medium">{@metrics.tokens_out} tokens</span></span>
                </div>
                <div class="flex items-center gap-1.5">
                  <.icon name="hero-cpu-chip" class="w-3.5 h-3.5" />
                  <span>Provider: <span class="text-gray-300 font-medium">{@provider}/{@model}</span></span>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Event Handlers
  # ---------------------------------------------------------------------------

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_event("update_variables", %{"var" => vars}, socket) do
    variable_values = Map.merge(socket.assigns.variable_values, vars)
    resolved = resolve_prompt(socket.assigns.prompt.content, variable_values)

    socket =
      socket
      |> assign(:variable_values, variable_values)
      |> assign(:resolved_prompt, resolved)

    {:noreply, socket}
  end

  def handle_event("change_provider", %{"provider" => provider}, socket) do
    models = Map.get(@models, provider, [])
    model = default_model(provider)

    socket =
      socket
      |> assign(:provider, provider)
      |> assign(:model, model)
      |> assign(:models, models)

    {:noreply, socket}
  end

  def handle_event("change_model", %{"model" => model}, socket) do
    {:noreply, assign(socket, :model, model)}
  end

  def handle_event("toggle_preview", _params, socket) do
    show = !socket.assigns.show_preview
    resolved = resolve_prompt(socket.assigns.prompt.content, socket.assigns.variable_values)

    socket =
      socket
      |> assign(:show_preview, show)
      |> assign(:resolved_prompt, resolved)

    {:noreply, socket}
  end

  def handle_event("run_prompt", _params, socket) do
    if socket.assigns.running do
      {:noreply, socket}
    else
      resolved = resolve_prompt(socket.assigns.prompt.content, socket.assigns.variable_values)

      # Create the prompt run record in DB (graceful fallback if DB unavailable)
      run_attrs = %{
        executor_type: "prompt_library",
        executor_ref: socket.assigns.prompt.title,
        vars: socket.assigns.variable_values,
        rendered_content: resolved,
        status: "running",
        started_at: DateTime.utc_now() |> DateTime.truncate(:microsecond),
        metadata: %{
          "provider" => socket.assigns.provider,
          "model" => socket.assigns.model,
          "prompt_slug" => socket.assigns.prompt.id
        }
      }

      # Try DB persistence, fall back to in-memory run_id if DB unavailable
      run_id =
        case insert_prompt_run(run_attrs) do
          {:ok, run} -> run.id
          {:error, _reason} -> Ecto.UUID.generate()
        end

      # Subscribe to PubSub for streaming results
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "prompt_run:#{run_id}")

      # Try PromptQueue first, fall back to async execution
      try_enqueue_or_execute(run_id, resolved, socket.assigns.provider, socket.assigns.model)

      socket =
        socket
        |> assign(:running, true)
        |> assign(:run_id, run_id)
        |> assign(:output, "")
        |> assign(:output_chunks, [])
        |> assign(:completed, false)
        |> assign(:error, nil)
        |> assign(:metrics, nil)

      {:noreply, socket}
    end
  end

  def handle_event(_event, _params, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_info(term(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_info({:prompt_chunk, chunk}, socket) do
    output = socket.assigns.output <> chunk

    socket =
      socket
      |> assign(:output, output)
      |> assign(:output_chunks, socket.assigns.output_chunks ++ [chunk])

    {:noreply, socket}
  end

  def handle_info({:prompt_complete, result}, socket) do
    metrics = %{
      latency_ms: Map.get(result, :latency_ms, 0),
      tokens_in: Map.get(result, :tokens_in, 0),
      tokens_out: Map.get(result, :tokens_out, 0)
    }

    output = Map.get(result, :output, socket.assigns.output)

    socket =
      socket
      |> assign(:running, false)
      |> assign(:completed, true)
      |> assign(:output, output)
      |> assign(:metrics, metrics)

    {:noreply, socket}
  end

  def handle_info({:prompt_error, reason}, socket) do
    socket =
      socket
      |> assign(:running, false)
      |> assign(:error, inspect(reason))

    {:noreply, socket}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # ---------------------------------------------------------------------------
  # Private Helpers
  # ---------------------------------------------------------------------------

  @spec extract_variables(String.t()) :: [String.t()]
  defp extract_variables(content) do
    # Match {{variable}}, {{user-email}}, {{first.name}}, {{api_key}} etc.
    ~r/\{\{([\w.\-]+)\}\}/
    |> Regex.scan(content)
    |> Enum.map(fn [_, var] -> var end)
    |> Enum.uniq()
  end

  @spec resolve_prompt(String.t(), map()) :: String.t()
  defp resolve_prompt(template, variable_values) do
    Enum.reduce(variable_values, template, fn {key, value}, acc ->
      String.replace(acc, "{{#{key}}}", value)
    end)
  end

  @spec default_model(String.t()) :: String.t()
  defp default_model(provider) do
    case Map.get(@models, provider) do
      [{_label, value} | _] -> value
      _ -> "default"
    end
  end

  @spec insert_prompt_run(map()) :: {:ok, PromptRun.t()} | {:error, term()}
  defp insert_prompt_run(attrs) do
    changeset = PromptRun.create_changeset(attrs)
    Repo.insert(changeset)
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.warning("[PromptLibrary] DB insert failed: #{Exception.message(e)}")
      {:error, :db_unavailable}
  end

  @spec try_enqueue_or_execute(String.t(), String.t(), String.t(), String.t()) :: :ok
  defp try_enqueue_or_execute(run_id, resolved_prompt, provider, model) do
    try do
      PromptQueue.enqueue(%{
        uuid: run_id,
        source: "prompt_library",
        client: "web",
        priority: 100,
        payload: %{
          "prompt" => resolved_prompt,
          "provider" => provider,
          "model" => model,
          "run_id" => run_id
        }
      })

      :ok
    rescue
      e ->
        # Queue not running, execute asynchronously
        Logger.debug("[PromptLibrary] Queue unavailable (#{inspect(e)}), using async execution")
        spawn_async_execution(run_id, resolved_prompt, provider, model)
        :ok
    end
  end

  @spec spawn_async_execution(String.t(), String.t(), String.t(), String.t()) :: :ok
  defp spawn_async_execution(run_id, resolved_prompt, provider, model) do
    Task.start(fn ->
      start_time = System.monotonic_time()

      result =
        try do
          response = execute_llm_call(resolved_prompt, provider, model)
          latency = System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)
          tokens_in = estimate_tokens(resolved_prompt)
          tokens_out = estimate_tokens(response)

          # Persist result to database
          persist_run_result(run_id, %{
            output: response,
            status: "completed",
            duration_ms: latency,
            usage: %{
              "input_tokens" => tokens_in,
              "output_tokens" => tokens_out,
              "total_tokens" => tokens_in + tokens_out
            }
          })

          %{
            output: response,
            latency_ms: latency,
            tokens_in: tokens_in,
            tokens_out: tokens_out
          }
        rescue
          e ->
            error_msg = Exception.message(e)

            # Persist error to database
            persist_run_error(run_id, error_msg)

            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "prompt_run:#{run_id}",
              {:prompt_error, error_msg}
            )

            nil
        end

      if result do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "prompt_run:#{run_id}",
          {:prompt_complete, result}
        )
      end
    end)

    :ok
  end

  @spec persist_run_result(String.t(), map()) :: :ok
  defp persist_run_result(run_id, attrs) do
    case Repo.get(PromptRun, run_id) do
      nil ->
        Logger.warning("[PromptLibrary] Run #{run_id} not found for result persistence")

      run ->
        run
        |> PromptRun.complete_changeset(attrs)
        |> Repo.update()
    end

    :ok
  rescue
    e ->
      Logger.warning("[PromptLibrary] Failed to persist run result: #{Exception.message(e)}")
      :ok
  end

  @spec persist_run_error(String.t(), String.t()) :: :ok
  defp persist_run_error(run_id, error_message) do
    case Repo.get(PromptRun, run_id) do
      nil ->
        Logger.warning("[PromptLibrary] Run #{run_id} not found for error persistence")

      run ->
        run
        |> PromptRun.error_changeset(%{error_message: error_message})
        |> Repo.update()
    end

    :ok
  rescue
    e ->
      Logger.warning("[PromptLibrary] Failed to persist run error: #{Exception.message(e)}")
      :ok
  end

  @spec execute_llm_call(String.t(), String.t(), String.t()) :: String.t()
  defp execute_llm_call(prompt, provider, model) do
    provider_atom =
      case provider do
        "claude" -> :claude
        "openai" -> :openai
        "ollama" -> :local
        _ -> :claude
      end

    case Prismatic.LLM.Client.chat(prompt, %{}, provider: provider_atom, model: model) do
      {:ok, response} -> response
      {:error, reason} -> "Error from #{provider}/#{model}: #{inspect(reason)}"
    end
  rescue
    e in [UndefinedFunctionError] ->
      Logger.warning("[PromptLibrary] LLM client module not available: #{Exception.message(e)}")
      "Error: LLM client module not loaded. Check that #{provider} provider is configured."

    e ->
      Logger.warning("[PromptLibrary] LLM call failed: #{Exception.message(e)}")
      "Error: #{Exception.message(e)}"
  end

  @spec estimate_tokens(String.t()) :: non_neg_integer()
  defp estimate_tokens(text), do: div(String.length(text), 4)

  @spec category_badge(String.t() | nil) :: String.t()
  defp category_badge("system"), do: "bg-blue-500/20 text-blue-300"
  defp category_badge("persona"), do: "bg-purple-500/20 text-purple-300"
  defp category_badge("osint"), do: "bg-red-500/20 text-red-300"
  defp category_badge("development"), do: "bg-green-500/20 text-green-300"
  defp category_badge("fragment"), do: "bg-gray-500/20 text-gray-300"
  defp category_badge(_), do: "bg-indigo-500/20 text-indigo-300"
end
