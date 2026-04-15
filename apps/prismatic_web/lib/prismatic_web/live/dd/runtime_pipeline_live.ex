# TACH:INTEGRATION_OK - Cross-app integration tested
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - UI display LiveView, logging handled at domain layer
defmodule PrismaticWeb.DD.RuntimePipelineLive do
  @moduledoc """
  Interactive LiveView for the Decision Engine 10-stage runtime pipeline.

  Accepts raw text inputs (one per line) and shows the complete pipeline output:
  signal analysis, source reliability, anomalies, actor profiles, scorecard,
  uncertainty classification, verdict, risk factors, reasoning trace.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DD.DDLayout

  alias PrismaticDd.DecisionEngine

  @example_raw_input """
  Company XYZ reported revenue of 50M EUR with strong growth trajectory.
  XYZ faces potential regulatory investigation for environmental violations.
  CEO Jan Novak praised for transparency and corporate governance.
  Sources confirm XYZ is definitely hiding critical debt obligations.
  Fine of 2M EUR imposed by Czech EPA for environmental violations.
  Court case pending over contract disputes with former suppliers.
  """

  @example_actor_input """
  Jan Novak|executive
  XYZ Holdings|company
  """

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Runtime Pipeline")
      |> assign(:raw_input, "")
      |> assign(:actor_input, "")
      |> assign(:subject_type, "company")
      |> assign(:processing, false)
      |> assign(:result, nil)
      |> assign(:error, nil)

    {:ok, socket}
  rescue
    e in [RuntimeError, ArgumentError, KeyError] ->
      require Logger

      Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")

      {:ok,
       socket
       |> assign(:page_title, "Runtime Pipeline")
       |> assign(:raw_input, "")
       |> assign(:actor_input, "")
       |> assign(:subject_type, "company")
       |> assign(:processing, false)
       |> assign(:result, nil)
       |> assign(:error, "Mount failed: #{inspect(e)}")}
  end

  @impl true
  def handle_event("update_input", params, socket) do
    socket =
      socket
      |> assign(:raw_input, Map.get(params, "raw_input", socket.assigns.raw_input))
      |> assign(:actor_input, Map.get(params, "actor_input", socket.assigns.actor_input))
      |> assign(:subject_type, Map.get(params, "subject_type", socket.assigns.subject_type))

    {:noreply, socket}
  end

  @impl true
  def handle_event("run_pipeline", _params, socket) do
    socket = assign(socket, :processing, true)

    raw_inputs = parse_raw_inputs(socket.assigns.raw_input)
    actors = parse_actors(socket.assigns.actor_input)

    input = %{
      raw_inputs: raw_inputs,
      actors: actors,
      case_metadata: %{
        subject_type: socket.assigns.subject_type,
        subject_id: "runtime_#{System.system_time(:second)}"
      },
      options: []
    }

    case run_pipeline_safe(input) do
      {:ok, output} ->
        {:noreply,
         socket
         |> assign(:result, output)
         |> assign(:processing, false)
         |> assign(:error, nil)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:result, nil)
         |> assign(:processing, false)
         |> assign(:error, inspect(reason))}
    end
  end

  @impl true
  def handle_event("clear", _params, socket) do
    {:noreply,
     socket
     |> assign(:raw_input, "")
     |> assign(:actor_input, "")
     |> assign(:result, nil)
     |> assign(:error, nil)}
  end

  @impl true
  def handle_event("load_example", _params, socket) do
    {:noreply,
     socket
     |> assign(:raw_input, @example_raw_input)
     |> assign(:actor_input, @example_actor_input)}
  end

  @spec run_pipeline_safe(map()) :: {:ok, map()} | {:error, term()}
  defp run_pipeline_safe(input) do
    case DecisionEngine.run_runtime_pipeline(input) do
      {:ok, output} -> {:ok, output}
      {:error, reason} -> {:error, reason}
      other -> {:error, {:unexpected_return, other}}
    end
  rescue
    e in [RuntimeError, ArgumentError, KeyError, FunctionClauseError, MatchError] ->
      {:error, e}
  end

  @spec parse_raw_inputs(String.t()) :: [map()]
  defp parse_raw_inputs(text) when is_binary(text) do
    text
    |> String.split("\n", trim: false)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(fn line -> %{type: :text, content: line} end)
  end

  defp parse_raw_inputs(_), do: []

  @spec parse_actors(String.t()) :: [map()]
  defp parse_actors(text) when is_binary(text) do
    text
    |> String.split("\n", trim: false)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.with_index()
    |> Enum.map(fn {line, idx} ->
      case String.split(line, "|", parts: 2) do
        [name, type] ->
          %{id: "a_#{idx}", name: String.trim(name), type: String.trim(type)}

        [name] ->
          %{id: "a_#{idx}", name: String.trim(name), type: "executive"}
      end
    end)
  end

  defp parse_actors(_), do: []

  @impl true
  def render(assigns) do
    ~H"""
    <.dd_layout current_tab="decisions" page_title="Runtime Pipeline">
      <div class="space-y-6">
        <div class="flex items-center justify-between">
          <div>
            <h2 class="text-lg font-semibold text-white">Decision Engine Runtime Pipeline</h2>
            <p class="text-sm text-gray-400">
              10-stage deterministic pipeline: normalize → signals → sources → anomalies → actors → score → uncertainty → hypotheses → recommend → explain
            </p>
          </div>
          <button
            phx-click="load_example"
            class="px-3 py-1.5 bg-blue-600/20 hover:bg-blue-600/30 text-blue-300 text-sm rounded-lg"
          >
            Load Example
          </button>
        </div>

        <div class="bg-white/[0.03] rounded-lg border border-white/10 p-6">
          <form phx-submit="run_pipeline" phx-change="update_input">
            <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-1">
                  Raw Inputs <span class="text-xs text-gray-500">(one per line)</span>
                </label>
                <textarea
                  name="raw_input"
                  rows="8"
                  disabled={@processing}
                  placeholder="Company XYZ reported revenue...&#10;Sources confirm hidden debts..."
                  class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm placeholder-gray-500 font-mono disabled:opacity-50"
                >{@raw_input}</textarea>
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-1">
                  Actors <span class="text-xs text-gray-500">(name|type per line)</span>
                </label>
                <textarea
                  name="actor_input"
                  rows="8"
                  disabled={@processing}
                  placeholder="Jan Novak|executive&#10;XYZ Holdings|company"
                  class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm placeholder-gray-500 font-mono disabled:opacity-50"
                >{@actor_input}</textarea>
              </div>
            </div>
            <div class="mt-4 flex items-center gap-3">
              <select
                name="subject_type"
                disabled={@processing}
                class="px-3 py-2 rounded-lg border-white/10 bg-white/5 text-white text-sm disabled:opacity-50"
              >
                <option value="company" selected={@subject_type == "company"}>Company</option>
                <option value="person" selected={@subject_type == "person"}>Person</option>
                <option value="deal" selected={@subject_type == "deal"}>Deal</option>
                <option value="asset" selected={@subject_type == "asset"}>Asset</option>
              </select>
              <button
                type="submit"
                disabled={@processing or @raw_input == ""}
                class="px-4 py-2 bg-emerald-600 hover:bg-emerald-700 text-white text-sm font-medium rounded-lg disabled:opacity-50"
              >
                {if @processing, do: "Running 10 stages...", else: "Run Pipeline"}
              </button>
              <button
                type="button"
                phx-click="clear"
                class="px-4 py-2 bg-white/5 hover:bg-white/10 text-gray-300 text-sm rounded-lg"
              >
                Clear
              </button>
            </div>
          </form>
        </div>

        <div :if={@error} class="bg-red-900/20 rounded-lg p-4 border border-red-800/50">
          <h4 class="text-sm font-semibold text-red-300 mb-2">Pipeline Error</h4>
          <pre class="text-xs text-red-200 font-mono">{@error}</pre>
        </div>

        <div :if={@result} class="space-y-6">
          <div class={verdict_banner_class(to_string(@result.recommendation.verdict))}>
            <div class="flex items-center justify-between">
              <div>
                <p class="text-xs uppercase tracking-wide opacity-75">Verdict</p>
                <p class="text-2xl font-bold">
                  {String.upcase(to_string(@result.recommendation.verdict))}
                </p>
              </div>
              <div class="text-right">
                <p class="text-xs uppercase tracking-wide opacity-75">Risk Level</p>
                <p class="text-2xl font-bold">
                  {String.upcase(to_string(@result.recommendation.risk_level))}
                </p>
              </div>
              <div class="text-right">
                <p class="text-xs uppercase tracking-wide opacity-75">Confidence</p>
                <p class="text-2xl font-bold">
                  {Float.round((@result.decision_confidence || 0.0) * 100, 1)}%
                </p>
              </div>
              <div class="text-right">
                <p class="text-xs uppercase tracking-wide opacity-75">Score</p>
                <p class="text-2xl font-bold">{@result.scorecard.overall_score}/100</p>
              </div>
            </div>
          </div>

          <div>
            <h3 class="text-sm font-semibold text-gray-300 mb-3">Signal Analysis</h3>
            <div class="grid grid-cols-2 sm:grid-cols-4 gap-3">
              <.stat_tile
                label="Signal Strength"
                value={format_pct(@result.signal_analysis.signal_strength)}
                color="emerald"
              />
              <.stat_tile
                label="Noise"
                value={format_pct(@result.signal_analysis.noise_contamination)}
                color="amber"
              />
              <.stat_tile
                label="Coherence"
                value={format_pct(@result.signal_analysis.narrative_coherence)}
                color="blue"
              />
              <.stat_tile
                label="Manipulation"
                value={format_pct(@result.signal_analysis.manipulation_probability)}
                color="red"
              />
            </div>
          </div>

          <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
            <div class="bg-white/[0.03] rounded-lg border border-white/10 p-4">
              <h4 class="text-sm font-semibold text-white mb-3">Source Reliability</h4>
              <div class="space-y-2">
                <div class="flex justify-between text-sm">
                  <span class="text-gray-400">Overall</span>
                  <span class="text-white font-medium">
                    {format_pct(@result.source_assessment.overall_reliability)}
                  </span>
                </div>
                <div class="flex justify-between text-sm">
                  <span class="text-gray-400">Sources</span>
                  <span class="text-white font-medium">
                    {map_size(@result.source_assessment.source_scores)}
                  </span>
                </div>
                <div class="flex justify-between text-sm">
                  <span class="text-gray-400">Missing Regions</span>
                  <span class="text-amber-300 font-medium">
                    {length(@result.source_assessment.missing_data_regions)}
                  </span>
                </div>
                <div class="flex justify-between text-sm">
                  <span class="text-gray-400">Anomaly Flags</span>
                  <span class="text-red-300 font-medium">
                    {length(@result.source_assessment.anomaly_flags)}
                  </span>
                </div>
              </div>
            </div>

            <div class="bg-white/[0.03] rounded-lg border border-white/10 p-4">
              <h4 class="text-sm font-semibold text-white mb-3">Anomalies</h4>
              <div class="space-y-2">
                <div class="flex justify-between text-sm">
                  <span class="text-gray-400">Aggregate Score</span>
                  <span class="text-white font-medium">
                    {format_pct(@result.anomaly_result.anomaly_score)}
                  </span>
                </div>
                <div class="flex justify-between text-sm">
                  <span class="text-gray-400">Detected</span>
                  <span class="text-white font-medium">
                    {length(@result.anomaly_result.anomalies)}
                  </span>
                </div>
                <div
                  :for={anomaly <- Enum.take(@result.anomaly_result.anomalies, 3)}
                  class="text-xs text-gray-500 italic truncate"
                >
                  [{anomaly.type}] {anomaly.description}
                </div>
              </div>
            </div>

            <div class="bg-white/[0.03] rounded-lg border border-white/10 p-4">
              <h4 class="text-sm font-semibold text-white mb-3">Uncertainty</h4>
              <div class="space-y-2">
                <div class="flex justify-between text-sm">
                  <span class="text-gray-400">Epistemic</span>
                  <span class="text-white font-medium">
                    {format_pct(@result.uncertainty.epistemic)}
                  </span>
                </div>
                <div class="flex justify-between text-sm">
                  <span class="text-gray-400">Aleatoric</span>
                  <span class="text-white font-medium">
                    {format_pct(@result.uncertainty.aleatoric)}
                  </span>
                </div>
                <div class="flex justify-between text-sm">
                  <span class="text-gray-400">Reducibility</span>
                  <span class="text-white font-medium">
                    {format_pct(Map.get(@result.uncertainty, :reducibility, 0.0))}
                  </span>
                </div>
                <div
                  :if={@result.uncertainty_classification.structured}
                  class="text-xs text-amber-300 italic mt-2"
                >
                  Structured: known gaps in {length(@result.uncertainty_classification.structured.sources)} regions
                </div>
                <div
                  :if={@result.uncertainty_classification.unstructured}
                  class="text-xs text-red-300 italic"
                >
                  Unstructured: anomaly-driven
                </div>
              </div>
            </div>
          </div>

          <div :if={@result.actor_profiles != []}>
            <h3 class="text-sm font-semibold text-gray-300 mb-3">Actor Profiles</h3>
            <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div
                :for={profile <- @result.actor_profiles}
                class="bg-white/[0.03] rounded-lg border border-white/10 p-4"
              >
                <div class="flex items-center justify-between mb-2">
                  <h4 class="text-sm font-semibold text-white">{profile.actor_name}</h4>
                  <span class="text-xs text-gray-500">{Map.get(profile, :actor_type, "")}</span>
                </div>
                <div class="grid grid-cols-2 gap-2 text-xs">
                  <div>
                    <span class="text-gray-400">Driver:</span>
                    <span class="text-white">{profile.dominant_driver}</span>
                  </div>
                  <div>
                    <span class="text-gray-400">Fear:</span>
                    <span class="text-white">{profile.fear_vector}</span>
                  </div>
                  <div>
                    <span class="text-gray-400">Compliance:</span>
                    <span class="text-white">{format_pct(profile.compliance_probability)}</span>
                  </div>
                  <div>
                    <span class="text-gray-400">Volatility:</span>
                    <span class="text-white">{format_pct(profile.volatility)}</span>
                  </div>
                </div>
              </div>
            </div>
          </div>

          <div :if={@result.risk_factors != []}>
            <h3 class="text-sm font-semibold text-gray-300 mb-3">Risk Factors</h3>
            <div class="space-y-2">
              <div
                :for={factor <- @result.risk_factors}
                class="bg-red-900/10 rounded-lg p-3 border border-red-800/30 flex items-start justify-between"
              >
                <div>
                  <p class="text-sm font-medium text-red-200">{factor.factor}</p>
                  <p class="text-xs text-gray-400">{factor.description}</p>
                </div>
                <span class="text-sm font-bold text-red-300">{format_pct(factor.severity)}</span>
              </div>
            </div>
          </div>

          <div>
            <h3 class="text-sm font-semibold text-gray-300 mb-3">Reasoning Trace (10 stages)</h3>
            <div class="bg-white/[0.03] rounded-lg border border-white/10 p-4">
              <ol class="space-y-2">
                <li
                  :for={{step, idx} <- Enum.with_index(@result.reasoning_trace, 1)}
                  class="flex items-start gap-3 text-sm"
                >
                  <span class="inline-flex items-center justify-center w-6 h-6 rounded-full bg-blue-900/40 text-blue-300 text-xs font-bold flex-shrink-0">
                    {idx}
                  </span>
                  <div class="flex-1">
                    <div class="text-gray-300 font-medium">{step.stage}</div>
                    <div class="text-xs text-gray-500">{step.summary}</div>
                  </div>
                  <span class="text-xs text-gray-500 font-mono">{step.duration_us}µs</span>
                </li>
              </ol>
              <div class="mt-3 pt-3 border-t border-white/10 flex justify-between text-xs text-gray-500">
                <span>Total pipeline duration</span>
                <span class="font-mono">{@result.telemetry.total_duration_us}µs</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </.dd_layout>
    """
  end

  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :color, :string, default: "gray"

  @spec stat_tile(map()) :: Phoenix.LiveView.Rendered.t()
  defp stat_tile(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-3 border border-white/5">
      <p class="text-xs text-gray-400">{@label}</p>
      <p class={"text-xl font-bold text-#{@color}-300"}>{@value}</p>
    </div>
    """
  end

  @spec format_pct(number() | term()) :: String.t()
  defp format_pct(value) when is_number(value), do: "#{Float.round(value * 100, 1)}%"
  defp format_pct(_), do: "—"

  @spec verdict_banner_class(String.t()) :: String.t()
  defp verdict_banner_class("proceed"),
    do: "bg-emerald-900/30 border border-emerald-600 rounded-lg p-6 text-emerald-100"

  defp verdict_banner_class("proceed_with_conditions"),
    do: "bg-amber-900/30 border border-amber-600 rounded-lg p-6 text-amber-100"

  defp verdict_banner_class("caution"), do: "bg-orange-900/30 border border-orange-600 rounded-lg p-6 text-orange-100"

  defp verdict_banner_class("halt"), do: "bg-red-900/30 border border-red-600 rounded-lg p-6 text-red-100"

  defp verdict_banner_class(_), do: "bg-gray-800 border border-gray-600 rounded-lg p-6 text-gray-100"
end
