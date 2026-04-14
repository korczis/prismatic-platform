# FLLM:EXEMPT - Dynamic progress bar widths require inline style= for data-driven percentages
defmodule PrismaticWeb.DD.EntityProfileLive do
  @moduledoc """
  Intelligence Profile LiveView for DD entities.

  Renders a dynamic intelligence overlay showing hypothesis scoring,
  trait vectors, signal confidence, recommended actions, and expected
  outcomes -- all wired to real DecisionEngine pipeline data.

  Route: /hub/dd/entities/:id/profile
  """
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Flowbite.CircularProgress
  import PrismaticWeb.Components.Flowbite.StatusBadge
  import PrismaticWeb.DD.DDLayout

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Intelligence Profile")
      |> assign(:entity, nil)
      |> assign(:pipeline, nil)
      |> assign(:findings, [])
      |> assign(:loading, true)
      |> assign(:error, nil)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => entity_id}, _uri, socket) do
    if connected?(socket) do
      send(self(), {:load_profile, entity_id})
    end

    {:noreply, assign(socket, :entity_id, entity_id)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, loading: false, error: "Invalid entity ID")}
  end

  @impl true
  def handle_info({:load_profile, entity_id}, socket) do
    socket =
      try do
        load_entity_profile(socket, entity_id)
      rescue
        e in [RuntimeError, Ecto.QueryError, DBConnection.ConnectionError, ArgumentError] ->
          Logger.warning("[EntityProfile] Load failed: #{Exception.message(e)}")
          assign(socket, loading: false, error: "Failed to load entity profile")
      end

    {:noreply, socket}
  end

  def handle_info(msg, socket) do
    Logger.debug("[EntityProfile] Unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  defp load_entity_profile(socket, entity_id) do
    case PrismaticDd.get_entity(entity_id) do
      {:ok, entity} ->
        # Try to run decision pipeline if entity has a case
        pipeline = run_pipeline_safe(entity)
        findings = get_findings_safe(entity_id)

        socket
        |> assign(:entity, entity)
        |> assign(:pipeline, pipeline)
        |> assign(:findings, findings)
        |> assign(:loading, false)
        |> assign(:page_title, "Profile: #{entity.name}")

      {:error, _reason} ->
        assign(socket, loading: false, error: "Entity not found")
    end
  end

  defp run_pipeline_safe(entity) do
    # Find case for this entity, run decision pipeline
    case find_case_for_entity(entity) do
      {:ok, case_id} ->
        case PrismaticDd.DecisionEngine.run_full_pipeline(case_id) do
          {:ok, result} ->
            result

          other ->
            Logger.debug("[EntityProfile] Pipeline returned non-ok: #{inspect(other)}")
            nil
        end

      {:error, reason} ->
        Logger.debug("[EntityProfile] No case for entity: #{inspect(reason)}")
        nil
    end
  rescue
    e in [RuntimeError, Ecto.QueryError, DBConnection.ConnectionError, ArgumentError] ->
      Logger.warning("[EntityProfile] Pipeline failed: #{Exception.message(e)}")
      nil
  end

  defp find_case_for_entity(entity) do
    cases = PrismaticDd.list_cases()

    case Enum.find(cases, fn c ->
           c.subject_name == entity.name or
             Map.get(c, :entity_id) == entity.id
         end) do
      nil -> {:error, :no_case}
      c -> {:ok, c.id}
    end
  rescue
    _e in [RuntimeError, Ecto.QueryError, DBConnection.ConnectionError] ->
      {:error, :unavailable}
  end

  defp get_findings_safe(entity_id) do
    case PrismaticDd.Investigation.run_for_entity(entity_id, [], []) do
      {:ok, %{findings: findings}} ->
        findings

      other ->
        Logger.debug("[EntityProfile] Findings returned non-ok: #{inspect(other)}")
        []
    end
  rescue
    _e in [RuntimeError, Ecto.QueryError, DBConnection.ConnectionError, ArgumentError] -> []
  end

  # -- Render --

  @impl true
  def render(assigns) do
    ~H"""
    <.dd_layout current_tab="entities">
      <div
        class="px-3 py-4 sm:px-4 md:p-6 bg-gray-950 min-h-screen"
        x-data="{
          showHypotheses: true,
          showTraits: true,
          showActions: true,
          showSignal: true,
          showSources: true,
          showOutcomes: true,
          showCalibration: true,
          refreshing: false
        }"
      >
        <%= if @loading do %>
          <.loading_skeleton />
        <% else %>
          <%= if @error do %>
            <.error_state message={@error} />
          <% else %>
            <.profile_header entity={@entity} pipeline={@pipeline} />

            <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 mt-6">
              <div class="lg:col-span-2 space-y-4">
                <div
                  x-show="showHypotheses"
                  x-transition:enter="transition ease-out duration-300"
                  x-transition:enter-start="opacity-0 -translate-y-2"
                  x-transition:enter-end="opacity-100 translate-y-0"
                >
                  <.hypotheses_panel pipeline={@pipeline} />
                </div>
                <div
                  x-show="showTraits"
                  x-transition:enter="transition ease-out duration-300 delay-100"
                  x-transition:enter-start="opacity-0 -translate-y-2"
                  x-transition:enter-end="opacity-100 translate-y-0"
                >
                  <.trait_vector pipeline={@pipeline} />
                </div>
                <div
                  x-show="showActions"
                  x-transition:enter="transition ease-out duration-300 delay-200"
                  x-transition:enter-start="opacity-0 -translate-y-2"
                  x-transition:enter-end="opacity-100 translate-y-0"
                >
                  <.recommended_actions pipeline={@pipeline} />
                </div>
              </div>

              <div class="space-y-4">
                <div
                  x-show="showSignal"
                  x-transition:enter="transition ease-out duration-300 delay-100"
                  x-transition:enter-start="opacity-0 translate-x-2"
                  x-transition:enter-end="opacity-100 translate-x-0"
                >
                  <.signal_panel pipeline={@pipeline} />
                </div>
                <div
                  x-show="showSources"
                  x-transition:enter="transition ease-out duration-300 delay-200"
                  x-transition:enter-start="opacity-0 translate-x-2"
                  x-transition:enter-end="opacity-100 translate-x-0"
                >
                  <.data_sources findings={@findings} pipeline={@pipeline} />
                </div>
                <div
                  x-show="showOutcomes"
                  x-transition:enter="transition ease-out duration-300 delay-300"
                  x-transition:enter-start="opacity-0 translate-x-2"
                  x-transition:enter-end="opacity-100 translate-x-0"
                >
                  <.expected_outcomes pipeline={@pipeline} />
                </div>
                <div
                  x-show="showCalibration"
                  x-transition:enter="transition ease-out duration-300 delay-[400ms]"
                  x-transition:enter-start="opacity-0 translate-x-2"
                  x-transition:enter-end="opacity-100 translate-x-0"
                >
                  <.calibration_panel pipeline={@pipeline} />
                </div>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </.dd_layout>
    """
  end

  # -- Components --

  defp loading_skeleton(assigns) do
    ~H"""
    <div class="animate-pulse space-y-4 p-6">
      <div class="h-8 bg-white/5 rounded-lg w-1/3"></div>
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div class="lg:col-span-2 space-y-4">
          <div class="h-48 bg-white/5 rounded-lg"></div>
          <div class="h-32 bg-white/5 rounded-lg"></div>
        </div>
        <div class="space-y-4">
          <div class="h-28 bg-white/5 rounded-lg"></div>
          <div class="h-28 bg-white/5 rounded-lg"></div>
        </div>
      </div>
    </div>
    """
  end

  defp error_state(assigns) do
    ~H"""
    <div class="flex items-center justify-center min-h-[400px]">
      <div class="text-center">
        <div class="text-red-400 text-lg font-semibold mb-2">{@message}</div>
        <.link
          navigate={~p"/hub/dd/entities"}
          class="text-blue-400 hover:text-blue-300 text-sm"
        >
          Back to Entities
        </.link>
      </div>
    </div>
    """
  end

  defp profile_header(assigns) do
    verdict = get_in_safe(assigns.pipeline, [:recommendation, :verdict])
    confidence = get_in_safe(assigns.pipeline, [:recommendation, :confidence])
    risk_level = get_in_safe(assigns.pipeline, [:recommendation, :risk_level])

    assigns =
      assigns
      |> assign(:verdict, verdict)
      |> assign(:confidence, confidence)
      |> assign(:risk_level, risk_level)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-6 border border-white/5">
      <div class="flex items-start justify-between">
        <div>
          <div class="flex items-center gap-3 mb-2">
            <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{entity_type_class(@entity.type)}"}>
              {entity_type_label(@entity.type)}
            </span>
            <%= if @verdict do %>
              <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{verdict_class(@verdict)}"}>
                {verdict_label(@verdict)}
              </span>
            <% end %>
          </div>
          <h1 class="text-2xl font-bold text-white">{@entity.name}</h1>
          <p class="text-gray-400 text-sm mt-1">
            ID: {String.slice(@entity.id, 0, 8)}...
            <%= if Map.get(@entity, :identifiers) do %>
              | {format_identifiers(@entity.identifiers)}
            <% end %>
          </p>
        </div>

        <div class="text-right flex items-center gap-4">
          <%= if @confidence do %>
            <.circular_progress
              value={round(@confidence * 100)}
              size="md"
              color={confidence_progress_color(@confidence)}
              label="Confidence"
              animate={true}
            />
          <% else %>
            <.status_badge status={:idle} label="No pipeline data" />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp hypotheses_panel(assigns) do
    hypotheses =
      case assigns.pipeline do
        %{hypotheses: h} when is_list(h) -> Enum.take(h, 5)
        _ -> []
      end

    assigns = assign(assigns, :hypotheses, hypotheses)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-4">
        Hypotheses
      </h3>

      <%= if @hypotheses == [] do %>
        <p class="text-gray-500 text-sm">No hypotheses generated. Run decision pipeline first.</p>
      <% else %>
        <div class="space-y-3">
          <%= for {h, idx} <- Enum.with_index(@hypotheses) do %>
            <% conf = to_float(Map.get(h, "confidence", 0)) %>
            <% label = Map.get(h, "label", "Hypothesis #{idx + 1}") %>
            <div>
              <div class="flex items-center justify-between mb-1">
                <span class="text-sm text-gray-300 truncate mr-4">
                  <span class="text-gray-500 font-mono text-xs mr-1">
                    {String.upcase(<<?A + idx::utf8>>)}.
                  </span>
                  {label}
                </span>
                <span class={"text-sm font-mono font-semibold #{confidence_color(conf)}"}>
                  P={Float.round(conf, 2)}
                </span>
              </div>
              <div class="w-full bg-gray-800 rounded-full h-2">
                <div
                  class={"h-2 rounded-full transition-all duration-700 #{confidence_bar_color(conf)}"}
                  style={"width: #{Float.round(conf * 100, 1)}%"}
                >
                </div>
              </div>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp trait_vector(assigns) do
    dimensions =
      case assigns.pipeline do
        %{scorecard: %{dimension_details: d}} when is_map(d) ->
          Enum.map(d, fn {key, val} ->
            %{
              name: Map.get(val, "name", key),
              score: to_float(Map.get(val, "score", 0)) / 100
            }
          end)
          |> Enum.sort_by(& &1.score, :desc)

        _ ->
          []
      end

    assigns = assign(assigns, :dimensions, dimensions)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-4">
        Trait Vector
      </h3>

      <%= if @dimensions == [] do %>
        <p class="text-gray-500 text-sm">No dimension scores available.</p>
      <% else %>
        <div class="space-y-2">
          <%= for dim <- @dimensions do %>
            <div class="flex items-center justify-between">
              <span class="text-sm text-gray-300 w-40 truncate">{dim.name}</span>
              <div class="flex items-center gap-2 flex-1 ml-4">
                <div class="flex-1 bg-gray-800 rounded-full h-1.5">
                  <div
                    class="h-1.5 rounded-full bg-orange-500/80"
                    style={"width: #{Float.round(dim.score * 100, 1)}%"}
                  >
                  </div>
                </div>
                <span class="text-sm font-mono text-gray-400 w-10 text-right">
                  {Float.round(dim.score, 2)}
                </span>
              </div>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp signal_panel(assigns) do
    confidence = to_float(get_in_safe(assigns.pipeline, [:recommendation, :confidence]) || 0)
    noise = to_float(get_in_safe(assigns.pipeline, [:uncertainty, :total]) || 0)

    assigns =
      assigns
      |> assign(:confidence_val, confidence)
      |> assign(:noise_val, noise)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-4">
        Signal Analysis
      </h3>

      <div class="flex items-center justify-center gap-6 py-2">
        <.circular_progress
          value={round(@confidence_val * 100)}
          size="sm"
          color="green"
          label="Signal"
          animate={true}
        />
        <.circular_progress
          value={round(@noise_val * 100)}
          size="sm"
          color="red"
          label="Noise"
          animate={true}
        />
      </div>

      <div class="space-y-2 mt-3">
        <div class="flex items-center justify-between text-xs">
          <span class="text-gray-500">Confidence</span>
          <span class="font-mono text-emerald-400">{Float.round(@confidence_val, 2)}</span>
        </div>
        <div class="w-full bg-gray-800 rounded-full h-1.5">
          <div
            class="h-1.5 rounded-full bg-emerald-500 transition-all duration-700"
            style={"width: #{Float.round(@confidence_val * 100, 1)}%"}
          >
          </div>
        </div>
        <div class="flex items-center justify-between text-xs">
          <span class="text-gray-500">Noise</span>
          <span class="font-mono text-red-400">{Float.round(@noise_val, 2)}</span>
        </div>
        <div class="w-full bg-gray-800 rounded-full h-1.5">
          <div
            class="h-1.5 rounded-full bg-red-500/70 transition-all duration-700"
            style={"width: #{Float.round(@noise_val * 100, 1)}%"}
          >
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp data_sources(assigns) do
    sources =
      case assigns.pipeline do
        %{envelope: %{evidence_refs: refs}} when is_list(refs) ->
          Enum.take(refs, 8)

        _ ->
          assigns.findings
          |> Enum.map(fn f -> Map.get(f, :source_ref) || Map.get(f, :source) || "unknown" end)
          |> Enum.uniq()
          |> Enum.take(8)
      end

    assigns = assign(assigns, :sources, sources)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-4">
        Data Sources
      </h3>

      <%= if @sources == [] do %>
        <p class="text-gray-500 text-sm">No sources available.</p>
      <% else %>
        <ul class="space-y-1">
          <%= for src <- @sources do %>
            <li class="flex items-center gap-2 text-sm text-gray-300">
              <span class="w-1.5 h-1.5 rounded-full bg-blue-400 flex-shrink-0"></span>
              <span class="truncate">{format_source(src)}</span>
            </li>
          <% end %>
        </ul>
      <% end %>
    </div>
    """
  end

  defp recommended_actions(assigns) do
    actions =
      case assigns.pipeline do
        %{recommendation: %{what_would_change: wc}} when is_list(wc) ->
          Enum.take(wc, 4)

        %{explanation: %{next_steps: ns}} when is_list(ns) ->
          Enum.take(ns, 4)

        _ ->
          []
      end

    assigns = assign(assigns, :actions, actions)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-4">
        Recommended Actions
      </h3>

      <%= if @actions == [] do %>
        <p class="text-gray-500 text-sm">Run decision pipeline to generate recommendations.</p>
      <% else %>
        <ul class="space-y-2">
          <%= for action <- @actions do %>
            <li class="flex items-start gap-2 text-sm text-gray-300">
              <span class="text-blue-400 mt-0.5 flex-shrink-0">-></span>
              <span>{action}</span>
            </li>
          <% end %>
        </ul>
      <% end %>
    </div>
    """
  end

  defp expected_outcomes(assigns) do
    hypotheses =
      case assigns.pipeline do
        %{hypotheses: h} when is_list(h) -> Enum.take(h, 3)
        _ -> []
      end

    assigns = assign(assigns, :outcomes, hypotheses)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-4">
        Expected Outcomes
      </h3>

      <%= if @outcomes == [] do %>
        <p class="text-gray-500 text-sm">No outcome predictions available.</p>
      <% else %>
        <div class="space-y-2">
          <%= for h <- @outcomes do %>
            <% conf = to_float(Map.get(h, "confidence", 0)) %>
            <% cat = Map.get(h, "category", "unknown") %>
            <div class="flex items-center justify-between">
              <span class="text-sm text-gray-300 truncate mr-2">{cat}</span>
              <div class="flex items-center gap-2">
                <div class="w-20 bg-gray-800 rounded-full h-2">
                  <div
                    class={"h-2 rounded-full #{outcome_color(cat)}"}
                    style={"width: #{Float.round(conf * 100, 1)}%"}
                  >
                  </div>
                </div>
                <span class="text-xs font-mono text-gray-400 w-8 text-right">
                  {Float.round(conf, 2)}
                </span>
              </div>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp calibration_panel(assigns) do
    stability = to_float(get_in_safe(assigns.pipeline, [:uncertainty, :evidence_stability]) || 0)
    epistemic = to_float(get_in_safe(assigns.pipeline, [:uncertainty, :epistemic]) || 0)
    aleatoric = to_float(get_in_safe(assigns.pipeline, [:uncertainty, :aleatoric]) || 0)
    reducibility = to_float(get_in_safe(assigns.pipeline, [:uncertainty, :reducibility]) || 0)

    drift =
      cond do
        epistemic > 0.3 -> "HIGH"
        epistemic > 0.15 -> "MODERATE"
        true -> "LOW"
      end

    bias =
      if get_in_safe(assigns.pipeline, [:scorecard, :contradiction_index]) |> Kernel.||(0) > 0.3 do
        "detected"
      else
        "minimal"
      end

    assigns =
      assigns
      |> assign(:calibration, Float.round(stability, 2))
      |> assign(:drift, drift)
      |> assign(:bias, bias)
      |> assign(:epistemic, epistemic)
      |> assign(:aleatoric, aleatoric)
      |> assign(:reducibility, reducibility)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-4">
        Model Diagnostics
      </h3>

      <div class="space-y-2 text-sm">
        <div class="flex justify-between">
          <span class="text-gray-400">Model Calibration</span>
          <span class="font-mono text-white font-semibold">{@calibration}</span>
        </div>
        <div class="flex items-center justify-between">
          <span class="text-gray-400">Drift</span>
          <.status_badge
            status={drift_status(@drift)}
            label={@drift}
          />
        </div>
        <div class="flex items-center justify-between">
          <span class="text-gray-400">Bias Detected</span>
          <.status_badge
            status={bias_status(@bias)}
            label={@bias}
          />
        </div>

        <div class="border-t border-white/5 pt-2 mt-2">
          <div class="flex justify-between">
            <span class="text-gray-500">Epistemic</span>
            <span class="font-mono text-gray-400">{Float.round(@epistemic, 3)}</span>
          </div>
          <div class="flex justify-between">
            <span class="text-gray-500">Aleatoric</span>
            <span class="font-mono text-gray-400">{Float.round(@aleatoric, 3)}</span>
          </div>
          <div class="flex justify-between">
            <span class="text-gray-500">Reducibility</span>
            <span class="font-mono text-gray-400">{format_pct(@reducibility)}</span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # -- Helpers --

  defp get_in_safe(nil, _path), do: nil

  defp get_in_safe(map, [key | rest]) when is_map(map) do
    val = Map.get(map, key) || Map.get(map, to_string(key))
    if rest == [], do: val, else: get_in_safe(val, rest)
  end

  defp get_in_safe(_other, _path), do: nil

  defp confidence_progress_color(c) when c >= 0.7, do: "green"
  defp confidence_progress_color(c) when c >= 0.4, do: "yellow"
  defp confidence_progress_color(_c), do: "red"

  defp confidence_color(c) when c >= 0.7, do: "text-emerald-400"
  defp confidence_color(c) when c >= 0.4, do: "text-amber-400"
  defp confidence_color(_c), do: "text-red-400"

  defp confidence_bar_color(c) when c >= 0.7, do: "bg-emerald-500"
  defp confidence_bar_color(c) when c >= 0.4, do: "bg-amber-500"
  defp confidence_bar_color(_c), do: "bg-red-500"

  defp outcome_color("opportunity"), do: "bg-emerald-500"
  defp outcome_color("risk"), do: "bg-red-500"
  defp outcome_color("neutral"), do: "bg-gray-500"
  defp outcome_color(_), do: "bg-blue-500"

  defp drift_status("LOW"), do: :completed
  defp drift_status("MODERATE"), do: :warning
  defp drift_status("HIGH"), do: :error
  defp drift_status(_), do: :idle

  defp bias_status("minimal"), do: :completed
  defp bias_status("detected"), do: :error
  defp bias_status(_), do: :idle

  defp verdict_class("proceed"), do: "bg-emerald-500/20 text-emerald-300"
  defp verdict_class("proceed_with_conditions"), do: "bg-amber-500/20 text-amber-300"
  defp verdict_class("caution"), do: "bg-orange-500/20 text-orange-300"
  defp verdict_class("halt"), do: "bg-red-500/20 text-red-300"
  defp verdict_class(_), do: "bg-gray-500/20 text-gray-300"

  defp verdict_label("proceed"), do: "PROCEED"
  defp verdict_label("proceed_with_conditions"), do: "PROCEED W/ CONDITIONS"
  defp verdict_label("caution"), do: "CAUTION"
  defp verdict_label("halt"), do: "HALT"
  defp verdict_label(v) when is_binary(v), do: String.upcase(v)
  defp verdict_label(_), do: "PENDING"

  defp entity_type_class(:company), do: "bg-blue-500/20 text-blue-300"
  defp entity_type_class(:person), do: "bg-purple-500/20 text-purple-300"
  defp entity_type_class(:domain), do: "bg-cyan-500/20 text-cyan-300"
  defp entity_type_class(:asset), do: "bg-amber-500/20 text-amber-300"
  defp entity_type_class(_), do: "bg-gray-500/20 text-gray-300"

  defp entity_type_label(:company), do: "COMPANY"
  defp entity_type_label(:person), do: "PERSON"
  defp entity_type_label(:domain), do: "DOMAIN"
  defp entity_type_label(:asset), do: "ASSET"
  defp entity_type_label(t), do: String.upcase(to_string(t))

  defp format_identifiers(ids) when is_map(ids) do
    ids
    |> Enum.take(3)
    |> Enum.map_join(" | ", fn {k, v} -> "#{k}: #{v}" end)
  end

  defp format_identifiers(_), do: ""

  defp format_source(src) when is_binary(src) do
    src
    |> String.replace("PrismaticOsintSources.Adapters.", "")
    |> String.replace("Elixir.", "")
  end

  defp format_source(src), do: inspect(src)

  defp format_pct(val) when is_number(val), do: "#{Float.round(val * 100 / 1, 1)}%"
  defp format_pct(_), do: "N/A"

  defp to_float(val) when is_float(val), do: val
  defp to_float(val) when is_integer(val), do: val / 1
  defp to_float(_), do: 0.0
end
