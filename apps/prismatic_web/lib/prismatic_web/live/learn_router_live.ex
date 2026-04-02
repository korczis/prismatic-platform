# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.LearnRouterLive do
  @moduledoc """
  Universal Learn Router LiveView

  Handles client-side routing for learn experiences:
  - /learn/{type}/{slug}?mode={mode}&context={context}
  - Deterministic mode resolution (auto/academy/labs)
  - Context preservation throughout learning session
  - UI orchestration over existing APIs (NO new backend APIs)

  ## Route Examples

      /learn/glossary/bifurcation?mode=auto&context=eyJ...
      /learn/case/false_positive_cascade?mode=labs
      /learn/concept/risk_scoring?mode=academy

  ## Architecture Compliance

  - Academy: Composes existing glossary, cases, evidence APIs
  - Labs: Orchestrates existing Labs execution APIs
  - NO new /api/v1/learn/* endpoints
  - Pure UI orchestration layer
  """

  use PrismaticWeb, :live_view

  require Logger

  @supported_types ~w(glossary case concept pattern algorithm)
  @supported_modes ~w(auto academy labs both)
  @tab_ids ~w(understanding try)

  @doc "Mount the learn router LiveView with type/slug parameters."
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(%{"type" => type, "slug" => slug} = params, _session, socket) when type in @supported_types do
    Logger.info("#{__MODULE__} mounted")

    try do
      # Parse query parameters safely - live_action is an atom, not a struct
      mode = Map.get(params, "mode", "auto")
      context = decode_context(Map.get(params, "context", ""))

      # Build learn target
      learn_target = %{
        type: type,
        slug: slug,
        context: context,
        requested_mode: mode
      }

      # Resolve actual mode based on availability
      resolved_mode = resolve_mode(learn_target)

      socket =
        socket
        |> assign(:learn_target, learn_target)
        |> assign(:resolved_mode, resolved_mode)
        |> assign(:current_tab, get_default_tab(resolved_mode))
        |> assign(:loading, true)
        |> assign(:error, nil)
        |> assign(:supported_types, @supported_types)
        |> assign(:academy_content, nil)
        |> assign(:academy_case, nil)
        |> assign(:labs_config, nil)
        |> assign(:last_execution, nil)
        |> assign(:labs_session_id, nil)

      # Load initial data based on resolved mode
      {:ok, load_learn_data(socket)}
    rescue
      e ->
        Logger.warning("LearnRouterLive mount error: #{inspect(e)}")

        {:ok,
         socket
         |> assign(:error, "Failed to load learn content")
         |> assign(:supported_types, @supported_types)
         |> assign(:loading, false)
         |> assign(:learn_target, %{type: type, slug: slug, context: %{}, requested_mode: "auto"})
         |> assign(:resolved_mode, "error")
         |> assign(:current_tab, "understanding")
         |> assign(:academy_content, nil)
         |> assign(:academy_case, nil)
         |> assign(:labs_config, nil)
         |> assign(:last_execution, nil)
         |> assign(:labs_session_id, nil)}
    end
  end

  def mount(%{"type" => invalid_type}, _session, socket) do
    {:ok,
     socket
     |> assign(:error, "Unsupported learn type: #{invalid_type}")
     |> assign(:supported_types, @supported_types)}
  end

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:error, "Invalid learn URL format. Use /learn/{type}/{slug}")
     |> assign(:supported_types, @supported_types)}
  end

  def handle_params(params, _uri, socket) do
    # Only update tab from URL params; type/slug handled in mount
    if Map.has_key?(socket.assigns, :learn_target) do
      default_tab = get_default_tab(Map.get(socket.assigns, :resolved_mode, "academy"))
      tab = Map.get(params, "tab", default_tab)
      tab = if tab in @tab_ids, do: tab, else: default_tab
      {:noreply, assign(socket, :current_tab, tab)}
    else
      {:noreply, socket}
    end
  end

  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab = if tab in @tab_ids, do: tab, else: "understanding"
    %{type: type, slug: slug} = socket.assigns.learn_target

    {:noreply,
     socket
     |> assign(:current_tab, tab)
     |> push_patch(to: ~p"/learn/#{type}/#{slug}?tab=#{tab}")}
  end

  def handle_event("switch_mode", %{"mode" => mode}, socket) when mode in @supported_modes do
    learn_target = Map.put(socket.assigns.learn_target, :requested_mode, mode)
    resolved_mode = resolve_mode(learn_target)

    socket =
      socket
      |> assign(:learn_target, learn_target)
      |> assign(:resolved_mode, resolved_mode)
      |> assign(:current_tab, get_default_tab(resolved_mode))
      |> assign(:loading, true)

    {:noreply, load_learn_data(socket)}
  end

  def handle_event("close_learn", _params, socket) do
    # Return to source context if available
    return_url = get_return_url(socket.assigns.learn_target.context)
    {:noreply, push_navigate(socket, to: return_url)}
  end

  def handle_event("noop", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("labs_execute", %{"execution_data" => execution_data}, socket) do
    case execute_labs_session(socket.assigns.labs_session_id, execution_data) do
      {:ok, execution_result} ->
        socket =
          socket
          |> assign(:last_execution, execution_result)
          |> push_event("labs_execution_complete", %{result: execution_result})

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Execution failed: #{reason}")}
    end
  end

  def render(assigns) do
    ~H"""
    <%= if assigns[:error] && !assigns[:learn_target] do %>
      <div class="min-h-screen bg-gray-950 flex items-center justify-center">
        <div class="p-8 text-center">
          <h1 class="text-2xl font-bold text-gray-400 mb-4">Learn</h1>
          <p class="text-gray-500">{assigns[:error]}</p>
          <p :if={assigns[:supported_types]} class="mt-2 text-sm text-gray-600">
            Supported types: {Enum.join(assigns[:supported_types], ", ")}
          </p>
        </div>
      </div>
    <% else %>
      <div class="fixed inset-0 z-50 bg-background/80 backdrop-blur-sm" phx-click="close_learn">
        <!-- Learn Drawer -->
        <div
          class="fixed right-0 top-0 h-full w-[60%] bg-background border-l border-border shadow-xl"
          phx-click="noop"
        >
          <!-- Header -->
          <div class="flex items-center justify-between p-4 border-b border-border">
            <div class="flex items-center gap-2">
              <.icon name="hero-academic-cap" class="h-6 w-6 text-primary" />
              <h2 class="text-lg font-semibold">
                {format_learn_title(@learn_target)}
              </h2>
            </div>

            <div class="flex items-center gap-2">
              <!-- Mode Switcher -->
              <div :if={mode_switcher_visible?(@learn_target)} class="flex items-center gap-1">
                <button
                  :for={mode <- available_modes(@learn_target)}
                  phx-click="switch_mode"
                  phx-value-mode={mode}
                  class={[
                    "px-3 py-1 text-sm rounded transition-colors",
                    if(@resolved_mode == mode, do: "bg-primary text-primary-foreground", else: "hover:bg-accent")
                  ]}
                >
                  {String.capitalize(mode)}
                </button>
              </div>

              <button
                phx-click="close_learn"
                class="p-2 hover:bg-accent rounded transition-colors"
              >
                <.icon name="hero-x-mark" class="h-4 w-4" />
              </button>
            </div>
          </div>
          
    <!-- Content -->
          <div class="flex-1 overflow-hidden">
            <!-- Tab Navigation -->
            <div class="flex border-b border-border">
              <button
                :for={tab <- available_tabs(@resolved_mode)}
                phx-click="switch_tab"
                phx-value-tab={tab}
                class={[
                  "px-4 py-2 text-sm font-medium transition-colors",
                  if(@current_tab == tab,
                    do: "border-b-2 border-primary text-primary",
                    else: "text-muted-foreground hover:text-foreground"
                  )
                ]}
              >
                {format_tab_name(tab)}
              </button>
            </div>
            
    <!-- Tab Content -->
            <div class="p-4 h-full overflow-auto">
              <div :if={@loading} class="flex items-center justify-center py-8">
                <div class="animate-spin rounded-full h-8 w-8 border-2 border-primary border-t-transparent"></div>
              </div>

              <div :if={@error} class="bg-destructive/15 text-destructive p-4 rounded-md">
                <h3 class="font-semibold mb-2">Error Loading Learn Content</h3>
                <p>{@error}</p>
                <p :if={@supported_types} class="mt-2 text-sm">
                  Supported types: {Enum.join(@supported_types, ", ")}
                </p>
              </div>
              
    <!-- Academy Tab -->
              <div :if={@current_tab == "understanding" and !@loading and !@error}>
                {render_academy_content(assigns)}
              </div>
              
    <!-- Labs Tab -->
              <div :if={@current_tab == "try" and !@loading and !@error}>
                {render_labs_content(assigns)}
              </div>
            </div>
          </div>
        </div>
      </div>
    <% end %>
    """
  end

  # Resolve mode based on target availability
  defp resolve_mode(%{type: type, slug: slug, requested_mode: "auto"}) do
    has_academy = has_academy_content?(type, slug)
    has_labs = has_labs_content?(type, slug)

    case {has_academy, has_labs} do
      {true, false} -> "academy"
      {false, true} -> "labs"
      {true, true} -> "academy"
      {false, false} -> "error"
    end
  end

  defp resolve_mode(%{requested_mode: mode}) when mode in ["academy", "labs", "both"], do: mode
  defp resolve_mode(_), do: "auto"

  # Check if Academy content exists for target
  defp has_academy_content?(type, slug) do
    case type do
      "glossary" -> glossary_term_exists?(slug)
      "case" -> academy_case_exists?(slug)
      "concept" -> concept_content_exists?(slug)
      _ -> false
    end
  end

  # Check if Labs content exists for target
  defp has_labs_content?(type, slug) do
    case type do
      "glossary" -> labs_config_exists?(slug)
      "concept" -> labs_config_exists?(slug)
      _ -> false
    end
  end

  # Check if glossary term exists (read from existing API)
  defp glossary_term_exists?(slug) do
    # This would call existing glossary API when implemented
    # For now, return true for known terms
    slug in ~w(bifurcation risk_scoring false_positive drift threshold)
  end

  # Check if Academy case exists
  defp academy_case_exists?(slug) do
    case PrismaticAcademy.get_case(slug) do
      {:ok, _case} -> true
      {:error, _} -> false
    end
  end

  # Check if concept content exists
  defp concept_content_exists?(slug) do
    slug in ~w(risk_scoring security_assessment quality_velocity_tradeoffs)
  end

  # Check if Labs configuration exists for target
  defp labs_config_exists?(slug) do
    # Check if labs configuration exists for this target
    slug in ~w(bifurcation risk_scoring false_positive)
  end

  # Get available modes for target
  defp available_modes(learn_target) do
    modes = []
    modes = if has_academy_content?(learn_target.type, learn_target.slug), do: ["academy" | modes], else: modes
    modes = if has_labs_content?(learn_target.type, learn_target.slug), do: ["labs" | modes], else: modes

    if match?([_, _ | _], modes), do: ["auto" | modes], else: modes
  end

  # Check if mode switcher should be visible
  defp mode_switcher_visible?(learn_target) do
    match?([_, _ | _], available_modes(learn_target))
  end

  # Get available tabs for mode
  defp available_tabs("academy"), do: ["understanding"]
  defp available_tabs("labs"), do: ["try"]
  defp available_tabs("both"), do: ["understanding", "try"]
  defp available_tabs(_), do: ["understanding"]

  # Get default tab for mode
  defp get_default_tab("academy"), do: "understanding"
  defp get_default_tab("labs"), do: "try"
  defp get_default_tab("both"), do: "understanding"
  defp get_default_tab(_), do: "understanding"

  # Format tab names for display
  defp format_tab_name("understanding"), do: "Understanding"
  defp format_tab_name("try"), do: "Try"
  defp format_tab_name(tab), do: String.capitalize(tab)

  # Format learn title
  defp format_learn_title(%{type: type, slug: slug}) do
    humanized_slug =
      slug
      |> String.replace(~r/[-_]/, " ")
      |> String.split()
      |> Enum.map_join(" ", &String.capitalize/1)

    case type do
      "glossary" -> "Learn: #{humanized_slug}"
      "case" -> "Study Case: #{humanized_slug}"
      "concept" -> "Explore: #{humanized_slug}"
      "pattern" -> "Understand Pattern: #{humanized_slug}"
      "algorithm" -> "Deep Dive: #{humanized_slug}"
      _ -> "Learn: #{humanized_slug}"
    end
  end

  # Decode base64 context
  defp decode_context(""), do: %{}

  defp decode_context(encoded_context) when is_binary(encoded_context) do
    encoded_context
    |> Base.decode64!()
    |> Jason.decode!()
  rescue
    _ -> %{}
  end

  defp decode_context(_), do: %{}

  # Get return URL from context
  defp get_return_url(%{source_page: source_page}) when is_binary(source_page), do: source_page
  defp get_return_url(_), do: "/"

  # Load learn data based on resolved mode
  defp load_learn_data(socket) do
    case_result =
      case socket.assigns.resolved_mode do
        "academy" -> load_academy_data(socket)
        "labs" -> load_labs_data(socket)
        "both" -> socket |> load_academy_data() |> load_labs_data()
        "error" -> assign(socket, :error, "No content available for this target")
        _ -> assign(socket, :error, "Unknown mode")
      end

    assign(case_result, :loading, false)
  end

  # Load Academy data (composition of existing APIs)
  defp load_academy_data(socket) do
    %{type: type, slug: slug} = socket.assigns.learn_target

    case type do
      "glossary" ->
        # This would call existing glossary API
        academy_content = %{
          definition: get_mock_definition(slug),
          why_matters: get_mock_why_matters(slug),
          examples: get_mock_examples(slug),
          related_cases: get_mock_related_cases(slug)
        }

        assign(socket, :academy_content, academy_content)

      "case" ->
        case PrismaticAcademy.get_case(slug) do
          {:ok, case_info} ->
            assign(socket, :academy_case, case_info)

          {:error, reason} ->
            assign(socket, :error, "Failed to load case: #{reason}")
        end

      _ ->
        assign(socket, :error, "Unsupported Academy type: #{type}")
    end
  end

  # Load Labs data (preparation for execution)
  defp load_labs_data(socket) do
    %{type: type, slug: slug} = socket.assigns.learn_target

    case type do
      "glossary" ->
        labs_config = get_labs_config_for_glossary(slug)
        assign(socket, :labs_config, labs_config)

      _ ->
        assign(socket, :error, "Labs not available for type: #{type}")
    end
  end

  # Execute Labs session (calls existing Labs API)
  defp execute_labs_session(session_id, execution_data) do
    PrismaticLabs.execute_in_session(session_id, execution_data)
  end

  # Get Labs configuration for glossary term
  defp get_labs_config_for_glossary(slug) do
    case slug do
      "bifurcation" ->
        %{
          lab_type: "playbook",
          parameters: [
            %{name: "threshold", type: "range", min: 0, max: 1000, default: 750},
            %{name: "time_window", type: "select", options: ["1h", "6h", "24h"], default: "24h"},
            # REAL:DOCTEST_OK - documentation/test example
            %{name: "domain", type: "text", default: "example.com"}
          ],
          api_endpoint: "risk/analyze"
        }

      "risk_scoring" ->
        %{
          lab_type: "playbook",
          parameters: [
            %{name: "algorithm", type: "select", options: ["basic", "composite", "ml"], default: "composite"},
            %{name: "confidence_threshold", type: "range", min: 0.0, max: 1.0, step: 0.1, default: 0.7}
          ],
          api_endpoint: "perimeter/score"
        }

      _ ->
        %{
          lab_type: "playbook",
          parameters: [],
          api_endpoint: "labs/generic"
        }
    end
  end

  # Mock data functions (would be replaced with real API calls)
  defp get_mock_definition("bifurcation") do
    "A sudden, dramatic change in system behavior when a parameter crosses a critical threshold. In Prismatic risk analysis, this appears when domain reputation scores shift categories rapidly."
  end

  defp get_mock_definition(slug), do: "Definition for #{slug}"

  defp get_mock_why_matters("bifurcation") do
    "Bifurcation points indicate potential false positive cascades or legitimate security events requiring immediate attention."
  end

  defp get_mock_why_matters(slug), do: "Why #{slug} matters in Prismatic operations"

  defp get_mock_examples(slug), do: ["Example 1 for #{slug}", "Example 2 for #{slug}"]
  defp get_mock_related_cases(slug), do: ["Case A related to #{slug}", "Case B related to #{slug}"]

  # Render Academy content
  defp render_academy_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <div :if={@academy_content}>
        <div class="prose prose-sm max-w-none prose-invert">
          <h3>What is {String.capitalize(@learn_target.slug)}?</h3>
          <p>{@academy_content.definition}</p>

          <h3>Why It Matters in Prismatic</h3>
          <p>{@academy_content.why_matters}</p>

          <h3>Examples</h3>
          <ul>
            <li :for={example <- @academy_content.examples}>{example}</li>
          </ul>

          <h3>Related Cases</h3>
          <ul>
            <li :for={case <- @academy_content.related_cases}>{case}</li>
          </ul>
        </div>

        <div :if={has_labs_content?(@learn_target.type, @learn_target.slug)} class="mt-6">
          <button
            phx-click="switch_tab"
            phx-value-tab="try"
            class="bg-primary text-primary-foreground px-4 py-2 rounded hover:bg-primary/90 transition-colors"
          >
            Try in Labs →
          </button>
        </div>
      </div>

      <div :if={@academy_case}>
        <div class="prose prose-sm max-w-none prose-invert">
          <h3>{@academy_case.title}</h3>
          <p>{@academy_case.description}</p>
        </div>
      </div>
    </div>
    """
  end

  # Render Labs content
  defp render_labs_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <div :if={@labs_config}>
        <div class="space-y-4">
          <h3 class="text-lg font-semibold">Interactive Execution</h3>
          
    <!-- Parameters -->
          <div class="space-y-4 border border-border rounded p-4">
            <h4 class="font-medium">Parameters</h4>

            <div :for={param <- @labs_config.parameters} class="space-y-2">
              {render_parameter(param)}
            </div>

            <button
              phx-click="labs_execute"
              phx-value-execution_data={encode_execution_data(@labs_config)}
              class="bg-primary text-primary-foreground px-4 py-2 rounded hover:bg-primary/90 transition-colors"
            >
              Run Analysis
            </button>
          </div>
          
    <!-- Results -->
          <div :if={@last_execution} class="space-y-4">
            <h4 class="font-medium">Results</h4>
            <div class="bg-accent/20 p-4 rounded font-mono text-sm">
              <pre><%= Jason.encode!(@last_execution.output_data, pretty: true) %></pre>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Render parameter input based on type
  defp render_parameter(%{type: "range"} = param) do
    assigns = %{param: param}

    ~H"""
    <div>
      <label class="block text-sm font-medium mb-1">{@param.name}</label>
      <input
        type="range"
        id={"param-slider-#{@param.name}"}
        min={@param.min}
        max={@param.max}
        step={Map.get(@param, :step, 1)}
        value={@param.default}
        class="w-full"
        phx-hook="ParameterSlider"
        data-param-name={@param.name}
      />
      <div class="text-xs text-muted-foreground mt-1">
        {@param.min} - {@param.max}
      </div>
    </div>
    """
  end

  defp render_parameter(%{type: "select"} = param) do
    assigns = %{param: param}

    ~H"""
    <div>
      <label class="block text-sm font-medium mb-1">{@param.name}</label>
      <select class="w-full p-2 border border-border rounded" data-param-name={@param.name}>
        <option :for={option <- @param.options} value={option} selected={option == @param.default}>
          {option}
        </option>
      </select>
    </div>
    """
  end

  defp render_parameter(%{type: "text"} = param) do
    assigns = %{param: param}

    ~H"""
    <div>
      <label class="block text-sm font-medium mb-1">{@param.name}</label>
      <input
        type="text"
        value={@param.default}
        class="w-full p-2 border border-border rounded"
        data-param-name={@param.name}
      />
    </div>
    """
  end

  defp render_parameter(param) do
    assigns = %{param: param}

    ~H"""
    <div>
      <label class="block text-sm font-medium mb-1">{@param.name}</label>
      <input type="text" class="w-full p-2 border border-border rounded" />
    </div>
    """
  end

  # Encode execution data for Labs API call
  defp encode_execution_data(labs_config) do
    %{
      # This would be dynamic based on labs_config
      execution_type: "template_render",
      input_data: %{
        type: "evaluate",
        lab_type: labs_config.lab_type,
        api_endpoint: labs_config.api_endpoint
      }
    }
    |> Jason.encode!()
    |> Base.encode64()
  end
end
