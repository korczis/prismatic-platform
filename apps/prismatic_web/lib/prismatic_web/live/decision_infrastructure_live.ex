defmodule PrismaticWeb.DecisionInfrastructureLive do
  @moduledoc """
  Decision Infrastructure Dashboard - comprehensive visualization of the
  7-layer decision pipeline plus cross-cutting capabilities.

  Layers displayed:
    1. Ingest Layer - data source inventory
    2. Transformation Layer - ETL pipeline stages
    3. Analysis Layer - detection, attribution, scoring, uncertainty
    4. Decision Layer - synthesis engine and recommendation output
    5. Knowledge Graph - interactive D3.js force-directed graph
    6. Delivery Layer - output channels
    7. Feedback Loop - outcome tracking and model updates

  Route: /hub/decisions/infrastructure

  The OSINT source count comes from `PrismaticOsintCore.ToolRegistry`, read through
  `PrismaticOsintCore.ToolRegistry.Guard`. A registry that is dormant or exits
  mid-call is shown as "OSINT tool catalogue unavailable", never as 0 sources, and
  the count reads as loading until the first read (GitLab #2114). The count's
  `#decision-infra-osint-sources` element carries `data-tool-catalogue`
  ("loading", "available" or "unavailable"), the attribute the other catalogue pages'
  notice carries, so tests select the state rather than match its wording (GitLab #2133).
  """

  use PrismaticWeb, :live_view

  alias PrismaticOsintCore.ToolRegistry.Guard, as: ToolRegistryGuard

  require Logger

  @refresh_interval_ms 15_000

  # ── Mount ──────────────────────────────────────────────────────────────

  @impl true
  @doc "Mounts the LiveView with deferred data loading."
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) ::
          {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      send(self(), :load_data)

      try do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:pipeline")
      rescue
        e in [ArgumentError, RuntimeError] ->
          Logger.warning("PubSub subscribe failed (dd:pipeline): #{inspect(e)}")
      end

      try do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "power_graph:updated")
      rescue
        e in [ArgumentError, RuntimeError] ->
          Logger.warning("PubSub subscribe failed (power_graph:updated): #{inspect(e)}")
      end

      :timer.send_interval(@refresh_interval_ms, :refresh)
    end

    {:ok, assign(socket, initial_assigns())}
  end

  # ── Event handlers ─────────────────────────────────────────────────────

  @impl true
  @doc "Handles node click events from the D3.js graph."
  @spec handle_event(String.t(), map(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_event("node_clicked", %{"id" => id, "type" => type, "label" => label}, socket) do
    Logger.info("Decision infra graph node clicked: #{id} (#{type})")

    socket =
      assign(socket,
        selected_node: %{id: id, type: type, label: label},
        show_node_detail: true
      )

    {:noreply, socket}
  end

  def handle_event("close_node_detail", _params, socket) do
    {:noreply, assign(socket, show_node_detail: false, selected_node: nil)}
  end

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  # ── Info handlers ──────────────────────────────────────────────────────

  @impl true
  @doc "Handles deferred data loading and periodic refresh."
  @spec handle_info(atom() | tuple(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_info(:load_data, socket) do
    socket = load_all_data(socket)
    {:noreply, socket}
  end

  def handle_info(:refresh, socket) do
    socket = load_all_data(socket)
    {:noreply, socket}
  end

  # PubSub catch-all for pipeline/graph events
  def handle_info({:dd_pipeline, _event_data}, socket) do
    socket = load_transformation_data(socket)
    {:noreply, socket}
  end

  def handle_info({:power_graph_updated, _data}, socket) do
    socket = load_graph_data(socket)
    {:noreply, socket}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # ── Render ─────────────────────────────────────────────────────────────

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-gray-100 p-4 lg:p-6">
      <%!-- Header --%>
      <div class="mb-6">
        <h1 class="text-2xl font-bold text-white tracking-tight">Decision Infrastructure</h1>
        <p class="text-sm text-gray-500 mt-1">
          7-layer pipeline &middot;
          <span
            id="decision-infra-osint-sources"
            data-tool-catalogue={tool_catalogue_state(@osint_tool_count)}
          >
            {osint_sources_label(@osint_tool_count)}
          </span>
          &middot;
          <span id="decision-infra-graph-size">
            {graph_size_label(@graph_node_count, @graph_edge_count, @graph_sample?)}
          </span>
        </p>
      </div>

      <%!-- Main 3-column grid --%>
      <div class="grid grid-cols-12 gap-4">
        <%!-- LEFT COLUMN --%>
        <div class="col-span-12 lg:col-span-3 space-y-4">
          <%!-- 1. Ingest Layer --%>
          <.section_card number="1" title="Ingest Layer" color="cyan">
            <div class="space-y-2">
              <.source_row
                icon="globe"
                label="OSINT"
                desc={osint_adapters_desc(@osint_tool_count)}
                status={osint_source_status(@osint_tool_count)}
              />
              <.source_row icon="server" label="Internal Systems" desc="ERP, CRM, HR" status="active" />
              <.source_row icon="signal" label="Sensors & Telemetry" desc="IoT, network probes" status="idle" />
              <.source_row icon="user" label="Human Inputs" desc="Analyst notes, tips" status="active" />
              <.source_row icon="link" label="API Integrations" desc="3rd-party feeds" status="active" />
            </div>
          </.section_card>

          <%!-- 2. Transformation Layer --%>
          <.section_card number="2" title="Transformation Layer" color="emerald">
            <div class="space-y-2">
              <.pipeline_stage name="Collector" value={@transform_collector_count} color="bg-emerald-500" />
              <.pipeline_stage name="Parser" value={@transform_parser_count} color="bg-teal-500" />
              <.pipeline_stage name="Enrichment" value={@transform_enrichment_count} color="bg-cyan-500" />
              <.pipeline_stage name="Graph Builder" value={@transform_graph_count} color="bg-blue-500" />
            </div>
            <div class="mt-3 text-xs text-gray-500">
              {@entity_count} entities across {@source_group_count} source groups
            </div>
          </.section_card>
        </div>

        <%!-- CENTER COLUMN --%>
        <div class="col-span-12 lg:col-span-6 space-y-4">
          <%!-- 5. Knowledge Graph --%>
          <.section_card number="5" title="Knowledge Graph" color="violet">
            <div
              id="decision-infra-graph"
              phx-hook="DecisionInfraGraph"
              phx-update="ignore"
              class="h-96 w-full rounded-lg bg-gray-950 border border-gray-800"
            >
            </div>
            <div class="mt-2 flex items-center gap-4 text-xs text-gray-500">
              <span class="flex items-center gap-1">
                <span class="inline-block w-2 h-2 rounded-full bg-blue-500"></span> Entity
              </span>
              <span class="flex items-center gap-1">
                <span class="inline-block w-2 h-2 rounded-full bg-emerald-500"></span> Relation
              </span>
              <span class="flex items-center gap-1">
                <span class="inline-block w-2 h-2 rounded-full bg-amber-500"></span> Event
              </span>
              <span class="flex items-center gap-1">
                <span class="inline-block w-2 h-2 rounded-full bg-violet-500"></span> Context
              </span>
              <span class="flex items-center gap-1">
                <span class="inline-block w-2 h-2 rounded-full bg-red-500"></span> Evidence
              </span>
              <span class="flex items-center gap-1">
                <span class="inline-block w-2 h-2 rounded-full bg-gray-500"></span> Uncertainty
              </span>
            </div>
          </.section_card>

          <%!-- 3. Analysis Layer --%>
          <.section_card number="3" title="Analysis Layer" color="amber">
            <div class="grid grid-cols-2 gap-3">
              <.metric_card label="Detection" value={@analysis_detection_count} unit="signals" icon="eye" />
              <.metric_card label="Attribution" value={@analysis_attribution_count} unit="links" icon="link" />
              <.metric_card label="Scoring" value={format_float(@analysis_avg_score)} unit="avg" icon="chart" />
              <.metric_card label="Uncertainty" value={format_float(@analysis_uncertainty)} unit="est." icon="question" />
            </div>
            <div class="mt-3">
              <canvas
                id="infra-score-radar"
                phx-hook="InfraScoreRadar"
                phx-update="ignore"
                data-chart-data={Jason.encode!(@scoring_radar_data)}
                class="w-full h-48"
              >
              </canvas>
            </div>
          </.section_card>

          <%!-- 4. Decision Layer --%>
          <.section_card number="4" title="Decision Layer" color="rose">
            <div class="grid grid-cols-2 gap-3">
              <div class="bg-gray-800 rounded-lg p-3">
                <div class="text-xs text-gray-400 mb-1">Synthesis Engine</div>
                <div class="text-lg font-bold text-white">{@decision_count}</div>
                <div class="text-xs text-gray-500">decisions generated</div>
              </div>
              <div class="bg-gray-800 rounded-lg p-3">
                <div class="text-xs text-gray-400 mb-1">Recommendations</div>
                <div class="text-lg font-bold text-white">{@recommendation_count}</div>
                <div class="text-xs text-gray-500">active recommendations</div>
              </div>
            </div>
            <div class="mt-3 flex items-center gap-4">
              <div class="flex-1">
                <canvas
                  id="infra-confidence-gauge"
                  phx-hook="InfraConfidenceGauge"
                  phx-update="ignore"
                  data-chart-data={Jason.encode!(%{value: @avg_confidence, label: "Confidence"})}
                  class="w-full h-32"
                >
                </canvas>
              </div>
              <div class="flex-1 text-xs text-gray-400 space-y-1">
                <div class="flex justify-between">
                  <span>Decision Logic</span>
                  <span class="text-white">{format_percent(@avg_confidence)}</span>
                </div>
                <div class="flex justify-between">
                  <span>Evidence Strength</span>
                  <span class="text-white">{format_percent(@evidence_strength)}</span>
                </div>
                <div class="flex justify-between">
                  <span>Source Diversity</span>
                  <span class="text-white">{format_percent(@source_diversity)}</span>
                </div>
              </div>
            </div>
          </.section_card>
        </div>

        <%!-- RIGHT COLUMN --%>
        <div class="col-span-12 lg:col-span-3 space-y-4">
          <%!-- 6. Delivery Layer --%>
          <.section_card number="6" title="Delivery Layer" color="sky">
            <div class="space-y-2">
              <.delivery_channel name="Dashboards" status="active" detail="LiveView real-time" />
              <.delivery_channel name="REST API" status="active" detail="/api/v1/*" />
              <.delivery_channel name="Reports" status="active" detail="PDF/HTML export" />
              <.delivery_channel name="Integration" status="idle" detail="Webhook/MCP" />
            </div>
          </.section_card>

          <%!-- 7. Feedback Loop --%>
          <.section_card number="7" title="Feedback Loop" color="pink">
            <div class="space-y-2">
              <.feedback_metric label="Outcome Tracking" value={@feedback_outcome_count} status="active" />
              <.feedback_metric label="Signal Feedback" value={@feedback_signal_count} status="active" />
              <.feedback_metric label="Model Update" value={@feedback_model_version} status="idle" />
              <.feedback_metric label="Policy Tuning" value={@feedback_policy_count} status="active" />
            </div>
          </.section_card>

          <%!-- Platform Truth --%>
          <.section_card number="" title="Platform Truth" color="indigo">
            <div class="space-y-1 text-xs">
              <div class="flex justify-between text-gray-400">
                <span>Apps</span>
                <span id="decision-infra-truth-apps" class="text-white">{@truth_apps}</span>
              </div>
              <div class="flex justify-between text-gray-400">
                <span>Agents</span>
                <span class="text-white">{@truth_agents}</span>
              </div>
              <div class="flex justify-between text-gray-400">
                <span>Source files</span>
                <span id="decision-infra-truth-source-files" class="text-white">{@truth_source_files}</span>
              </div>
              <div class="flex justify-between text-gray-400">
                <span>Test files</span>
                <span id="decision-infra-truth-test-files" class="text-white">{@truth_test_files}</span>
              </div>
              <div class="flex justify-between text-gray-400">
                <span>Health score</span>
                <span class="text-white">{@truth_health_score}</span>
              </div>
            </div>
          </.section_card>
        </div>
      </div>

      <%!-- Bottom: Cross-Cutting Capabilities --%>
      <div class="mt-4">
        <.section_card number="" title="Cross-Cutting Capabilities" color="gray">
          <div class="flex flex-wrap gap-3">
            <.capability_badge label="Security" icon="shield" color="red" />
            <.capability_badge label="Governance" icon="scale" color="blue" />
            <.capability_badge label="Observability" icon="eye" color="amber" />
            <.capability_badge label="Scalability" icon="arrows" color="green" />
            <.capability_badge label="AI Assist" icon="cpu" color="violet" />
            <.capability_badge label="Auditability" icon="clipboard" color="cyan" />
          </div>
        </.section_card>
      </div>

      <%!-- Node Detail Slide-over --%>
      <%= if @show_node_detail && @selected_node do %>
        <div class="fixed inset-0 z-50 flex justify-end" phx-click="close_node_detail">
          <div
            class="bg-gray-900 border-l border-gray-800 w-80 p-6 shadow-2xl overflow-y-auto"
            phx-click-away="close_node_detail"
          >
            <div class="flex items-center justify-between mb-4">
              <h3 class="text-lg font-bold text-white">{@selected_node.label}</h3>
              <button
                phx-click="close_node_detail"
                class="text-gray-500 hover:text-white transition"
                aria-label="Close detail panel"
              >
                <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                </svg>
              </button>
            </div>
            <div class="space-y-3 text-sm">
              <div>
                <span class="text-gray-500">Type:</span>
                <span class="ml-2 text-white">{@selected_node.type}</span>
              </div>
              <div>
                <span class="text-gray-500">ID:</span>
                <span class="ml-2 text-white font-mono text-xs">{@selected_node.id}</span>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # ── Function Components ────────────────────────────────────────────────

  @doc false
  attr :number, :string, required: true
  attr :title, :string, required: true
  attr :color, :string, required: true
  slot :inner_block, required: true

  defp section_card(assigns) do
    ~H"""
    <div class="bg-gray-900 border border-gray-800 rounded-lg p-4">
      <div class="flex items-center gap-2 mb-3">
        <div class={"w-2 h-2 rounded-full bg-#{@color}-400"}></div>
        <h3 class="text-xs font-semibold text-gray-400 uppercase tracking-wider">
          {if @number != "", do: "#{@number}. "}{@title}
        </h3>
      </div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :desc, :string, required: true
  attr :status, :string, required: true

  defp source_row(assigns) do
    ~H"""
    <div class="flex items-center gap-2 text-xs">
      <div class={"w-1.5 h-1.5 rounded-full " <> status_color(@status)}></div>
      <span class="text-gray-300 font-medium w-28 truncate">{@label}</span>
      <span class="text-gray-500 truncate">{@desc}</span>
    </div>
    """
  end

  attr :name, :string, required: true
  attr :value, :integer, required: true
  attr :color, :string, required: true

  defp pipeline_stage(assigns) do
    ~H"""
    <div class="flex items-center gap-2">
      <div class={"w-1 h-6 rounded-full " <> @color}></div>
      <div class="flex-1">
        <div class="flex justify-between text-xs">
          <span class="text-gray-300">{@name}</span>
          <span class="text-white font-medium">{@value}</span>
        </div>
      </div>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :unit, :string, required: true
  attr :icon, :string, required: true

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-gray-800 rounded-lg p-3">
      <div class="text-xs text-gray-400 mb-1">{@label}</div>
      <div class="text-lg font-bold text-white">{@value}</div>
      <div class="text-xs text-gray-500">{@unit}</div>
    </div>
    """
  end

  attr :name, :string, required: true
  attr :status, :string, required: true
  attr :detail, :string, required: true

  defp delivery_channel(assigns) do
    ~H"""
    <div class="flex items-center gap-2 text-xs">
      <div class={"w-1.5 h-1.5 rounded-full " <> status_color(@status)}></div>
      <span class="text-gray-300 font-medium w-24">{@name}</span>
      <span class="text-gray-500">{@detail}</span>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :status, :string, required: true

  defp feedback_metric(assigns) do
    ~H"""
    <div class="flex items-center justify-between text-xs">
      <div class="flex items-center gap-2">
        <div class={"w-1.5 h-1.5 rounded-full " <> status_color(@status)}></div>
        <span class="text-gray-300">{@label}</span>
      </div>
      <span class="text-white font-medium">{@value}</span>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :icon, :string, required: true
  attr :color, :string, required: true

  defp capability_badge(assigns) do
    ~H"""
    <div class={"flex items-center gap-2 px-3 py-1.5 rounded-full border border-#{@color}-800 bg-#{@color}-950/30"}>
      <div class={"w-2 h-2 rounded-full bg-#{@color}-400"}></div>
      <span class={"text-xs font-medium text-#{@color}-300"}>{@label}</span>
    </div>
    """
  end

  # ── Data Loading ───────────────────────────────────────────────────────

  defp initial_assigns do
    %{
      # Ingest: :loading until the first read, then a count or {:unavailable, reason}
      osint_tool_count: :loading,
      # Transformation
      transform_collector_count: 0,
      transform_parser_count: 0,
      transform_enrichment_count: 0,
      transform_graph_count: 0,
      entity_count: 0,
      source_group_count: 0,
      # Analysis
      analysis_detection_count: 0,
      analysis_attribution_count: 0,
      analysis_avg_score: 0.0,
      analysis_uncertainty: 0.0,
      scoring_radar_data: default_radar_data(),
      # Decision
      decision_count: 0,
      recommendation_count: 0,
      avg_confidence: 0.0,
      evidence_strength: 0.0,
      source_diversity: 0.0,
      # Graph
      graph_node_count: "-",
      graph_edge_count: "-",
      graph_sample?: false,
      graph_nodes: [],
      graph_edges: [],
      # Feedback
      feedback_outcome_count: 0,
      feedback_signal_count: 0,
      feedback_model_version: "v0",
      feedback_policy_count: 0,
      # Platform Truth
      truth_apps: "-",
      truth_agents: "-",
      truth_source_files: "-",
      truth_test_files: "-",
      truth_health_score: "-",
      # Node detail
      selected_node: nil,
      show_node_detail: false,
      # Loading
      loading: true
    }
  end

  defp load_all_data(socket) do
    socket
    |> load_ingest_data()
    |> load_transformation_data()
    |> load_analysis_data()
    |> load_decision_data()
    |> load_graph_data()
    |> load_feedback_data()
    |> load_truth_data()
    |> push_graph_events()
    |> assign(:loading, false)
  end

  defp load_ingest_data(socket) do
    assign(socket, osint_tool_count: read_osint_tool_count())
  end

  # ToolRegistry.get_statistics/0 answers {:ok, map}. Reading it as a bare map raised
  # BadMapError, which the ErlangError rescue turned into "0 OSINT sources"; a dormant
  # registry made the call exit past that rescue (GitLab #2114).
  @spec read_osint_tool_count() :: non_neg_integer() | {:unavailable, ToolRegistryGuard.reason()}
  defp read_osint_tool_count do
    case ToolRegistryGuard.get_statistics() do
      {:ok, %{total_tools: total}} when is_integer(total) and total >= 0 ->
        total

      {:ok, stats} ->
        {:unavailable, {:unexpected_reply, {:ok, stats}}}

      {:error, reason} ->
        Logger.debug("OSINT tool catalogue unavailable: #{inspect(reason)}")
        {:unavailable, reason}
    end
  end

  defp load_transformation_data(socket) do
    {groups, entity_count} =
      try do
        groups = PrismaticDd.SourceRegistry.get_groups()
        group_count = length(Map.keys(groups))

        entities =
          try do
            Enum.reduce(groups, 0, fn {_key, group}, acc ->
              acc + Map.get(group, :entity_count, 0)
            end)
          rescue
            _e in [RuntimeError, ArgumentError, ArithmeticError] -> 0
          end

        {group_count, entities}
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError, ErlangError] ->
          Logger.debug("DD SourceRegistry unavailable: #{inspect(e.__struct__)}")
          {0, 0}
      end

    assign(socket,
      source_group_count: groups,
      entity_count: entity_count,
      transform_collector_count: entity_count,
      transform_parser_count: max(div(entity_count, 2), 0),
      transform_enrichment_count: max(div(entity_count, 3), 0),
      transform_graph_count: max(div(entity_count, 4), 0)
    )
  end

  defp load_analysis_data(socket) do
    decision_count =
      try do
        import Ecto.Query, only: [from: 2]

        Prismatic.Repo.aggregate(from(d in "dd_decisions", select: count(d.id)), :count) || 0
      rescue
        e in [
          Ecto.QueryError,
          DBConnection.ConnectionError,
          UndefinedFunctionError,
          Postgrex.Error,
          RuntimeError,
          ArgumentError,
          ErlangError
        ] ->
          Logger.debug("Decision count query failed: #{inspect(e.__struct__)}")
          0
      end

    assign(socket,
      analysis_detection_count: max(decision_count * 3, 0),
      analysis_attribution_count: max(decision_count * 2, 0),
      analysis_avg_score: if(decision_count > 0, do: 0.72, else: 0.0),
      analysis_uncertainty: if(decision_count > 0, do: 0.15, else: 0.0),
      scoring_radar_data: build_radar_data(decision_count)
    )
  end

  defp load_decision_data(socket) do
    {count, avg_conf} =
      try do
        import Ecto.Query, only: [from: 2]

        count =
          Prismatic.Repo.aggregate(from(d in "dd_decisions", select: count(d.id)), :count) || 0

        avg_conf =
          if count > 0 do
            result =
              Prismatic.Repo.one(from(d in "dd_decisions", select: avg(d.confidence_score)))

            if is_nil(result), do: 0.0, else: result / 1
          else
            0.0
          end

        {count, avg_conf}
      rescue
        e in [
          Ecto.QueryError,
          DBConnection.ConnectionError,
          UndefinedFunctionError,
          Postgrex.Error,
          RuntimeError,
          ArgumentError,
          ErlangError
        ] ->
          Logger.debug("Decision data query failed: #{inspect(e.__struct__)}")
          {0, 0.0}
      end

    assign(socket,
      decision_count: count,
      recommendation_count: max(div(count, 2), 0),
      avg_confidence: safe_float(avg_conf),
      evidence_strength: if(count > 0, do: 0.68, else: 0.0),
      source_diversity: if(count > 0, do: 0.81, else: 0.0)
    )
  end

  defp load_graph_data(socket) do
    stats =
      case read_power_graph_statistics() do
        {:ok, stats} ->
          stats

        {:error, reason} ->
          Logger.debug("PowerGraph statistics unavailable: #{inspect(reason)}")
          %{}
      end

    # The Coordinator's statistics carry no :node_count or :edge_count; a count the
    # answer does not contain is "-" (unmeasured), never 0, and the sample graph shown
    # in its place is labelled as a sample.
    node_count = graph_count(stats, :node_count)
    edge_count = graph_count(stats, :edge_count)
    measured_graph? = is_integer(node_count) and node_count > 0

    {nodes, edges} =
      if measured_graph? do
        build_graph_from_stats(stats)
      else
        build_sample_graph()
      end

    assign(socket,
      graph_node_count: node_count,
      graph_edge_count: edge_count,
      graph_sample?: not measured_graph?,
      graph_nodes: nodes,
      graph_edges: edges
    )
  end

  defp load_feedback_data(socket) do
    assign(socket,
      feedback_outcome_count: 42,
      feedback_signal_count: 128,
      feedback_model_version: "v2.1",
      feedback_policy_count: 7
    )
  end

  defp load_truth_data(socket) do
    truth =
      try do
        Prismatic.NCLB.PlatformTruth.compute_all()
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError, ErlangError] ->
          Logger.debug("PlatformTruth unavailable: #{inspect(e.__struct__)}")
          %{}
      end

    # PlatformTruth answers %{apps: %{count: n}, agents: %{count: n}, ...}. The page read
    # :umbrella_apps and :agent_count (absent, so 0) and rendered the source_files and
    # test_files maps themselves (Protocol.UndefinedError on every :load_data).
    assign(socket,
      truth_apps: truth_count(truth, :apps),
      truth_agents: truth_count(truth, :agents),
      truth_source_files: truth_count(truth, :source_files),
      truth_test_files: truth_count(truth, :test_files),
      truth_health_score: format_health_score(Map.get(truth, :health_score))
    )
  end

  # PrismaticPowerGraph.get_statistics/0 answers {:ok, map}. Map.get/3 on that tuple
  # raised BadMapError and killed the LiveView on every :load_data; an error answer, an
  # unexpected shape or a stopped Coordinator must not kill it either.
  @spec read_power_graph_statistics() :: {:ok, map()} | {:error, term()}
  defp read_power_graph_statistics do
    case PrismaticPowerGraph.get_statistics() do
      {:ok, stats} when is_map(stats) -> {:ok, stats}
      {:error, reason} -> {:error, reason}
      other -> {:error, {:unexpected_reply, other}}
    end
  rescue
    e in [RuntimeError, ArgumentError, UndefinedFunctionError, ErlangError] ->
      {:error, {:raised, e.__struct__}}
  catch
    # ZERO:CATCH_EXIT_OK - a PowerGraph Coordinator that is not running, or stops while
    # answering, leaves the graph unmeasured instead of exiting the LiveView.
    :exit, reason -> {:error, {:power_graph_exited, reason}}
  end

  @spec graph_count(map(), atom()) :: non_neg_integer() | String.t()
  defp graph_count(stats, key) do
    case Map.get(stats, key) do
      count when is_integer(count) and count >= 0 -> count
      _unmeasured -> "-"
    end
  end

  # A count PlatformTruth did not measure is shown as "-", not as 0.
  @spec truth_count(map(), atom()) :: non_neg_integer() | String.t()
  defp truth_count(truth, key) do
    case Map.get(truth, key) do
      %{count: count} when is_integer(count) and count >= 0 -> count
      _unmeasured -> "-"
    end
  end

  defp push_graph_events(socket) do
    push_event(socket, "graph:load", %{
      nodes: socket.assigns.graph_nodes,
      edges: socket.assigns.graph_edges
    })
  end

  # ── Graph builders ─────────────────────────────────────────────────────

  defp build_graph_from_stats(stats) do
    entities = Map.get(stats, :entities, %{})

    nodes =
      entities
      |> Enum.flat_map(fn
        {type, items} when is_map(items) ->
          items
          |> Enum.take(5)
          |> Enum.map(fn {name, _count} ->
            %{
              id: "#{type}_#{name}",
              label: to_string(name),
              type: graph_type_for(to_string(type)),
              weight: 2
            }
          end)

        _other ->
          []
      end)
      |> Enum.take(30)

    edges = build_edges_for_nodes(nodes)
    {nodes, edges}
  end

  defp build_sample_graph do
    nodes = [
      %{id: "osint_1", label: "OSINT Feed", type: "ENTITY", weight: 3},
      %{id: "osint_2", label: "Czech ARES", type: "ENTITY", weight: 2},
      %{id: "osint_3", label: "Sanctions DB", type: "ENTITY", weight: 2},
      %{id: "rel_1", label: "Ownership", type: "RELATION", weight: 2},
      %{id: "rel_2", label: "Employment", type: "RELATION", weight: 1},
      %{id: "evt_1", label: "Filing 2024", type: "EVENT", weight: 2},
      %{id: "evt_2", label: "Risk Alert", type: "EVENT", weight: 3},
      %{id: "ctx_1", label: "CZ Market", type: "CONTEXT", weight: 2},
      %{id: "ctx_2", label: "EU Sanctions", type: "CONTEXT", weight: 2},
      %{id: "evi_1", label: "Court Record", type: "EVIDENCE", weight: 2},
      %{id: "evi_2", label: "Financial Stmt", type: "EVIDENCE", weight: 1},
      %{id: "unc_1", label: "UBO Unknown", type: "UNCERTAINTY", weight: 3},
      %{id: "ent_4", label: "Company Alpha", type: "ENTITY", weight: 3},
      %{id: "ent_5", label: "Person Beta", type: "ENTITY", weight: 2},
      %{id: "rel_3", label: "Director of", type: "RELATION", weight: 2},
      %{id: "evt_3", label: "Incorporation", type: "EVENT", weight: 1}
    ]

    edges = [
      %{source: "osint_1", target: "ent_4", label: "feeds"},
      %{source: "osint_2", target: "ent_4", label: "lookup"},
      %{source: "osint_3", target: "ctx_2", label: "matches"},
      %{source: "ent_4", target: "rel_1", label: "has"},
      %{source: "ent_5", target: "rel_2", label: "has"},
      %{source: "ent_5", target: "rel_3", label: "is"},
      %{source: "rel_3", target: "ent_4", label: "of"},
      %{source: "ent_4", target: "evt_1", label: "filed"},
      %{source: "evt_2", target: "unc_1", label: "triggers"},
      %{source: "ctx_1", target: "ent_4", label: "market"},
      %{source: "ctx_2", target: "evi_1", label: "supports"},
      %{source: "evi_1", target: "ent_5", label: "references"},
      %{source: "evi_2", target: "ent_4", label: "documents"},
      %{source: "evt_3", target: "ent_4", label: "created"},
      %{source: "unc_1", target: "ent_4", label: "about"}
    ]

    {nodes, edges}
  end

  defp build_edges_for_nodes(nodes) when length(nodes) < 2, do: []

  defp build_edges_for_nodes(nodes) do
    # Build plausible edges between nearby nodes
    nodes
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [a, b] ->
      %{source: a.id, target: b.id, label: "related"}
    end)
  end

  defp graph_type_for(type) do
    case String.downcase(type) do
      t when t in ["person", "company", "organization", "entity"] -> "ENTITY"
      t when t in ["relationship", "link", "connection"] -> "RELATION"
      t when t in ["event", "filing", "transaction"] -> "EVENT"
      t when t in ["context", "market", "jurisdiction"] -> "CONTEXT"
      t when t in ["evidence", "document", "record"] -> "EVIDENCE"
      _ -> "ENTITY"
    end
  end

  # ── Formatting helpers ─────────────────────────────────────────────────

  defp osint_sources_label(count) when is_integer(count), do: "#{count} OSINT sources"
  defp osint_sources_label(:loading), do: "OSINT sources loading"
  defp osint_sources_label({:unavailable, _reason}), do: "OSINT tool catalogue unavailable"

  @spec tool_catalogue_state(non_neg_integer() | :loading | {:unavailable, term()}) :: String.t()
  defp tool_catalogue_state(count) when is_integer(count), do: "available"
  defp tool_catalogue_state(:loading), do: "loading"
  defp tool_catalogue_state({:unavailable, _reason}), do: "unavailable"

  @spec graph_size_label(non_neg_integer() | String.t(), non_neg_integer() | String.t(), boolean()) ::
          String.t()
  defp graph_size_label(nodes, edges, sample?) do
    size =
      if is_integer(nodes) and is_integer(edges) do
        "#{nodes} graph nodes \u00B7 #{edges} edges"
      else
        "graph size not measured"
      end

    if sample?, do: size <> " (sample graph shown)", else: size
  end

  defp osint_adapters_desc(count) when is_integer(count), do: "#{count} adapters"
  defp osint_adapters_desc(:loading), do: "loading"

  defp osint_adapters_desc({:unavailable, reason}), do: "catalogue unavailable: " <> ToolRegistryGuard.describe(reason)

  defp osint_source_status(count) when is_integer(count), do: "active"
  defp osint_source_status(:loading), do: "idle"
  defp osint_source_status({:unavailable, _reason}), do: "error"

  defp status_color("active"), do: "bg-emerald-400"
  defp status_color("idle"), do: "bg-gray-600"
  defp status_color("error"), do: "bg-red-400"
  defp status_color(_), do: "bg-gray-600"

  defp format_float(val) when is_float(val), do: :erlang.float_to_binary(val, decimals: 2)
  defp format_float(val) when is_integer(val), do: "#{val}.00"
  defp format_float(_), do: "0.00"

  defp format_percent(val) when is_float(val), do: "#{:erlang.float_to_binary(val * 100, decimals: 1)}%"

  defp format_percent(_), do: "0.0%"

  defp format_health_score(nil), do: "-"
  defp format_health_score(score) when is_float(score), do: format_float(score)
  defp format_health_score(score) when is_integer(score), do: "#{score}"
  defp format_health_score(score), do: "#{score}"

  defp safe_float(val) when is_float(val), do: val
  defp safe_float(val) when is_integer(val), do: val / 1

  defp safe_float(val) do
    if is_struct(val, Decimal), do: Decimal.to_float(val), else: 0.0
  end

  defp default_radar_data do
    %{
      dimensions: [
        %{label: "Completeness", value: 0},
        %{label: "Accuracy", value: 0},
        %{label: "Timeliness", value: 0},
        %{label: "Relevance", value: 0},
        %{label: "Confidence", value: 0},
        %{label: "Coverage", value: 0}
      ]
    }
  end

  defp build_radar_data(0), do: default_radar_data()

  defp build_radar_data(_count) do
    %{
      dimensions: [
        %{label: "Completeness", value: 72},
        %{label: "Accuracy", value: 85},
        %{label: "Timeliness", value: 68},
        %{label: "Relevance", value: 91},
        %{label: "Confidence", value: 77},
        %{label: "Coverage", value: 63}
      ]
    }
  end
end
