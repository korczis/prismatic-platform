defmodule PrismaticWeb.Components.DecisionCoreComponents do
  @moduledoc """
  Reusable UI components for the Decision Core subsystem.

  Provides seven components for rendering decision engine outputs:
  scores, hypotheses, decisions, calibration data, and status indicators.
  All components follow Flowbite design principles with dark theme optimization.

  ## Components

  - `score_display/1` - Single score (0.0-1.0) with color-coded percentage
  - `score_grid/1` - Row of score displays in a responsive grid
  - `hypothesis_card/1` - Hypothesis with optional evaluation and selection state
  - `decision_summary/1` - Decision output with score grid, rationale, and metadata
  - `calibration_delta/1` - Predicted vs observed comparison with signed delta
  - `status_pill/1` - Decision pipeline status indicator
  - `outcome_label/1` - Outcome result indicator (success/failure/partial/inconclusive)

  ## Example Usage

      <.score_display value={0.85} label="Confidence" />
      <.score_grid scores={[%{label: "Risk", value: 0.3}, %{label: "Confidence", value: 0.9}]} />
      <.status_pill status="decided" />
      <.outcome_label label="success" />

  """

  use Phoenix.Component

  # -- Module-level color constants (StatusBadge pattern) --

  @score_colors %{
    high: %{text: "text-green-400", bg: "bg-green-500/10", border: "border-green-500/20"},
    medium: %{text: "text-yellow-400", bg: "bg-yellow-500/10", border: "border-yellow-500/20"},
    low: %{text: "text-red-400", bg: "bg-red-500/10", border: "border-red-500/20"}
  }

  @status_pill_colors %{
    "pending" => %{bg: "bg-gray-500/10", text: "text-gray-300", dot: "bg-gray-500"},
    "processing" => %{bg: "bg-blue-500/10", text: "text-blue-300", dot: "bg-blue-500"},
    "decided" => %{bg: "bg-green-500/10", text: "text-green-300", dot: "bg-green-500"},
    "outcome_recorded" => %{bg: "bg-purple-500/10", text: "text-purple-300", dot: "bg-purple-500"}
  }

  @outcome_label_colors %{
    "success" => %{bg: "bg-green-500/10", text: "text-green-300"},
    "failure" => %{bg: "bg-red-500/10", text: "text-red-300"},
    "partial" => %{bg: "bg-yellow-500/10", text: "text-yellow-300"},
    "inconclusive" => %{bg: "bg-gray-500/10", text: "text-gray-300"}
  }

  @size_classes %{
    "sm" => %{value: "text-lg", label: "text-xs", padding: "p-2"},
    "md" => %{value: "text-2xl", label: "text-xs", padding: "p-3"},
    "lg" => %{value: "text-3xl", label: "text-sm", padding: "p-4"}
  }

  @default_status_pill_color %{bg: "bg-gray-500/10", text: "text-gray-300", dot: "bg-gray-500"}
  @default_outcome_color %{bg: "bg-gray-500/10", text: "text-gray-300"}

  # -- score_display --

  @doc """
  Renders a single score value (0.0-1.0) as a color-coded percentage.

  Green for values >= 0.7, yellow for >= 0.4, red for < 0.4.

  ## Examples

      <.score_display value={0.85} label="Confidence" />
      <.score_display value={0.35} label="Risk" size="lg" />
      <.score_display value={0.5} label="Uncertainty" size="sm" class="mt-2" />
  """
  attr :value, :float, required: true, doc: "Score value between 0.0 and 1.0"
  attr :label, :string, required: true, doc: "Label text displayed below the score"
  attr :size, :string, default: "md", values: ["sm", "md", "lg"], doc: "Display size variant"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec score_display(map()) :: Phoenix.LiveView.Rendered.t()
  def score_display(assigns) do
    tier = score_tier(assigns.value)
    colors = Map.get(@score_colors, tier, @score_colors.low)
    size = Map.get(@size_classes, assigns.size, @size_classes["md"])
    percentage = format_percentage(assigns.value)

    assigns =
      assigns
      |> assign(:colors, colors)
      |> assign(:size_classes, size)
      |> assign(:percentage, percentage)
      |> assign(:container_classes, build_score_container_classes(colors, size, assigns.class))

    ~H"""
    <div class={@container_classes}>
      <div class={"font-bold font-mono #{@size_classes.value} #{@colors.text}"}>
        {@percentage}
      </div>
      <div class={"text-gray-500 #{@size_classes.label}"}>{@label}</div>
    </div>
    """
  end

  # -- score_grid --

  @doc """
  Renders a responsive grid of score displays.

  ## Examples

      <.score_grid scores={[
        %{label: "Decision", value: 0.82},
        %{label: "Confidence", value: 0.91},
        %{label: "Uncertainty", value: 0.15},
        %{label: "Risk", value: 0.28}
      ]} />

      <.score_grid scores={scores} columns={3} />
  """
  attr :scores, :list, required: true, doc: "List of %{label: string, value: float} maps"
  attr :columns, :integer, default: 4, doc: "Number of grid columns (1-6)"

  @spec score_grid(map()) :: Phoenix.LiveView.Rendered.t()
  def score_grid(assigns) do
    grid_class = grid_cols_class(assigns.columns)
    assigns = assign(assigns, :grid_class, grid_class)

    ~H"""
    <div class={"grid gap-4 #{@grid_class}"}>
      <.score_display :for={score <- @scores} value={score.value} label={score.label} />
    </div>
    """
  end

  # -- hypothesis_card --

  @doc """
  Renders a hypothesis card with optional evaluation scores and selection state.

  Displays the hypothesis ordinal, claim, reasoning summary, assumptions, and signals.
  When an evaluation is present, confidence/uncertainty/risk scores are shown.
  When selected, the card receives a green border and a SELECTED badge.

  ## Examples

      <.hypothesis_card
        hypothesis={%{ordinal: 1, claim: "Revenue growth is sustainable", reasoning_summary: "Based on 3Y trend"}}
      />

      <.hypothesis_card
        hypothesis={hypothesis}
        evaluation={evaluation}
        selected={true}
      />
  """
  attr :hypothesis, :map,
    required: true,
    doc: "Hypothesis map with :ordinal, :claim, :reasoning_summary, :assumptions, :signals"

  attr :evaluation, :map,
    default: nil,
    doc: "Optional evaluation map with :confidence_score, :uncertainty_score, :risk_score, :missing_data"

  attr :selected, :boolean, default: false, doc: "Whether this hypothesis is the selected one"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec hypothesis_card(map()) :: Phoenix.LiveView.Rendered.t()
  def hypothesis_card(assigns) do
    border_classes =
      if assigns.selected,
        do: "border-green-600 bg-green-900/20",
        else: "border-gray-600 bg-gray-900"

    container_classes =
      ["p-4 rounded-lg border", border_classes, assigns.class]
      |> Enum.reject(&(&1 == ""))
      |> Enum.join(" ")

    assumptions = Map.get(assigns.hypothesis, :assumptions) || []
    signals = Map.get(assigns.hypothesis, :signals) || []
    missing_data = if assigns.evaluation, do: Map.get(assigns.evaluation, :missing_data) || [], else: []

    assigns =
      assigns
      |> assign(:container_classes, container_classes)
      |> assign(:assumptions, assumptions)
      |> assign(:signals, signals)
      |> assign(:missing_data, missing_data)

    ~H"""
    <div class={@container_classes}>
      <div class="flex items-start justify-between">
        <div class="flex-1">
          <div class="flex items-center gap-2 mb-1">
            <span class="text-xs text-gray-500 font-mono">
              #{Map.get(@hypothesis, :ordinal, "?")}
            </span>
            <span
              :if={@selected}
              class="px-1.5 py-0.5 text-xs bg-green-600 text-white rounded font-medium"
            >
              SELECTED
            </span>
          </div>
          <p class="text-white text-sm font-medium">
            {Map.get(@hypothesis, :claim, "")}
          </p>
          <p :if={Map.get(@hypothesis, :reasoning_summary)} class="text-gray-400 text-xs mt-1">
            {Map.get(@hypothesis, :reasoning_summary)}
          </p>
        </div>

        <div :if={@evaluation} class="text-right ml-4 shrink-0">
          <div class="text-xs space-y-1">
            <div>
              Confidence:
              <span class={"font-mono #{score_text_color(Map.get(@evaluation, :confidence_score))}"}>
                {format_percentage(Map.get(@evaluation, :confidence_score))}
              </span>
            </div>
            <div>
              Uncertainty:
              <span class={"font-mono #{score_text_color_inverted(Map.get(@evaluation, :uncertainty_score))}"}>
                {format_percentage(Map.get(@evaluation, :uncertainty_score))}
              </span>
            </div>
            <div>
              Risk:
              <span class={"font-mono #{score_text_color_inverted(Map.get(@evaluation, :risk_score))}"}>
                {format_percentage(Map.get(@evaluation, :risk_score))}
              </span>
            </div>
          </div>
        </div>
      </div>

      <div :if={@assumptions != []} class="mt-2">
        <span class="text-xs text-gray-500 font-medium">Assumptions:</span>
        <ul class="mt-1 space-y-0.5">
          <li :for={assumption <- @assumptions} class="text-xs text-gray-400 flex items-start">
            <span class="text-gray-600 mr-1.5 mt-0.5 shrink-0">&bull;</span>
            <span>{assumption}</span>
          </li>
        </ul>
      </div>

      <div :if={@signals != []} class="mt-2">
        <span class="text-xs text-gray-500 font-medium">Signals:</span>
        <div class="flex flex-wrap gap-1 mt-1">
          <span
            :for={signal <- @signals}
            class="px-1.5 py-0.5 text-xs bg-blue-500/10 text-blue-300 rounded"
          >
            {signal}
          </span>
        </div>
      </div>

      <div :if={@missing_data != []} class="mt-2 text-xs text-yellow-400">
        Missing: {Enum.join(@missing_data, ", ")}
      </div>
    </div>
    """
  end

  # -- decision_summary --

  @doc """
  Renders a complete decision output card with score grid, rationale, and metadata.

  Expects a decision map with :decision_score, :confidence_score, :uncertainty_score,
  :risk_score, :selection_rationale, :engine_version, and :deterministic_fingerprint.

  ## Examples

      <.decision_summary decision={%{
        decision_score: 0.82,
        confidence_score: 0.91,
        uncertainty_score: 0.15,
        risk_score: 0.28,
        selection_rationale: "Highest confidence with acceptable risk",
        engine_version: "1.0.0",
        deterministic_fingerprint: "abc123def456"
      }} />
  """
  attr :decision, :map, required: true, doc: "Decision map with scores, rationale, engine_version, and fingerprint"

  @spec decision_summary(map()) :: Phoenix.LiveView.Rendered.t()
  def decision_summary(assigns) do
    fingerprint_display =
      case Map.get(assigns.decision, :deterministic_fingerprint) do
        nil -> "-"
        fp when is_binary(fp) and byte_size(fp) > 16 -> String.slice(fp, 0..15) <> "..."
        fp when is_binary(fp) -> fp
        _ -> "-"
      end

    assigns = assign(assigns, :fingerprint_display, fingerprint_display)

    ~H"""
    <div class="bg-gray-800 border border-gray-700 rounded-lg p-4">
      <h3 class="text-lg font-semibold text-white mb-3">Decision</h3>

      <div class="grid grid-cols-4 gap-4 mb-4">
        <.score_display
          value={Map.get(@decision, :decision_score, 0.0)}
          label="Decision Score"
        />
        <.score_display
          value={Map.get(@decision, :confidence_score, 0.0)}
          label="Confidence"
        />
        <.score_display
          value={Map.get(@decision, :uncertainty_score, 0.0)}
          label="Uncertainty"
        />
        <.score_display
          value={Map.get(@decision, :risk_score, 0.0)}
          label="Risk"
        />
      </div>

      <p :if={Map.get(@decision, :selection_rationale)} class="text-gray-300 text-sm mb-3">
        {Map.get(@decision, :selection_rationale)}
      </p>

      <div class="flex items-center gap-3 text-xs text-gray-500">
        <span :if={Map.get(@decision, :engine_version)}>
          Engine: {Map.get(@decision, :engine_version)}
        </span>
        <span class="text-gray-700">|</span>
        <span>
          Fingerprint: <span class="font-mono">{@fingerprint_display}</span>
        </span>
      </div>
    </div>
    """
  end

  # -- calibration_delta --

  @doc """
  Renders a predicted vs observed comparison with a signed delta value.

  Positive delta (green) means under-confident (outcome better than predicted).
  Negative delta (red) means over-confident (outcome worse than predicted).

  ## Examples

      <.calibration_delta predicted={0.85} observed={0.90} delta={0.05} bucket="0.8-0.9" />
      <.calibration_delta predicted={0.70} observed={0.55} delta={-0.15} />
  """
  attr :predicted, :float, required: true, doc: "Predicted confidence value (0.0-1.0)"
  attr :observed, :float, required: true, doc: "Observed success value (0.0-1.0)"
  attr :delta, :float, required: true, doc: "Calibration delta (observed - predicted)"
  attr :bucket, :string, default: nil, doc: "Optional confidence bucket label"

  @spec calibration_delta(map()) :: Phoenix.LiveView.Rendered.t()
  def calibration_delta(assigns) do
    delta_color = if assigns.delta >= 0, do: "text-green-400", else: "text-red-400"
    delta_display = format_signed_delta(assigns.delta)

    assigns =
      assigns
      |> assign(:delta_color, delta_color)
      |> assign(:delta_display, delta_display)

    ~H"""
    <div class="grid grid-cols-4 gap-4 text-sm">
      <div>
        <span class="text-xs text-gray-500">Predicted</span>
        <div class="font-mono text-green-400">{format_percentage(@predicted)}</div>
      </div>
      <div>
        <span class="text-xs text-gray-500">Observed</span>
        <div class="font-mono text-blue-400">{format_percentage(@observed)}</div>
      </div>
      <div>
        <span class="text-xs text-gray-500">Delta</span>
        <div class={"font-mono #{@delta_color}"}>{@delta_display}</div>
      </div>
      <div>
        <span class="text-xs text-gray-500">Bucket</span>
        <div class="font-mono text-gray-300">{@bucket || "-"}</div>
      </div>
    </div>
    """
  end

  # -- status_pill --

  @doc """
  Renders a decision pipeline status indicator pill.

  Status values: "pending" (gray), "processing" (blue), "decided" (green),
  "outcome_recorded" (purple).

  ## Examples

      <.status_pill status="decided" />
      <.status_pill status="processing" />
  """
  attr :status, :string, required: true, doc: "Decision status: pending, processing, decided, outcome_recorded"

  @spec status_pill(map()) :: Phoenix.LiveView.Rendered.t()
  def status_pill(assigns) do
    colors = Map.get(@status_pill_colors, assigns.status, @default_status_pill_color)

    assigns =
      assigns
      |> assign(:colors, colors)
      |> assign(:pill_classes, build_pill_classes(colors))
      |> assign(:display_label, humanize_status(assigns.status))

    ~H"""
    <span class={@pill_classes}>
      <span class={"w-2 h-2 rounded-full mr-2 #{@colors.dot}"}></span>
      {@display_label}
    </span>
    """
  end

  # -- outcome_label --

  @doc """
  Renders an outcome result indicator badge.

  Label values: "success" (green), "failure" (red), "partial" (yellow),
  "inconclusive" (gray).

  ## Examples

      <.outcome_label label="success" />
      <.outcome_label label="failure" />
      <.outcome_label label="partial" />
  """
  attr :label, :string, required: true, doc: "Outcome label: success, failure, partial, inconclusive"

  @spec outcome_label(map()) :: Phoenix.LiveView.Rendered.t()
  def outcome_label(assigns) do
    colors = Map.get(@outcome_label_colors, assigns.label, @default_outcome_color)

    assigns =
      assigns
      |> assign(:badge_classes, build_outcome_badge_classes(colors))
      |> assign(:display_text, String.capitalize(assigns.label))

    ~H"""
    <span class={@badge_classes}>
      {@display_text}
    </span>
    """
  end

  # -- Public helpers --

  @doc """
  Returns the available decision status values.
  """
  @spec available_statuses() :: [String.t()]
  def available_statuses, do: Map.keys(@status_pill_colors)

  @doc """
  Returns the available outcome label values.
  """
  @spec available_outcome_labels() :: [String.t()]
  def available_outcome_labels, do: Map.keys(@outcome_label_colors)

  # -- Private helpers --

  defp score_tier(nil), do: :low
  defp score_tier(value) when value >= 0.7, do: :high
  defp score_tier(value) when value >= 0.4, do: :medium
  defp score_tier(_), do: :low

  defp format_percentage(nil), do: "-"

  defp format_percentage(value) when is_float(value) do
    pct = value * 100.0
    :erlang.float_to_binary(pct, decimals: 1) <> "%"
  end

  defp format_percentage(value) when is_integer(value) do
    format_percentage(value / 1)
  end

  defp format_percentage(_), do: "-"

  defp format_signed_delta(nil), do: "-"

  defp format_signed_delta(delta) when is_float(delta) do
    sign = if delta >= 0, do: "+", else: ""
    pct = delta * 100.0
    sign <> :erlang.float_to_binary(pct, decimals: 1) <> "%"
  end

  defp format_signed_delta(delta) when is_integer(delta) do
    format_signed_delta(delta / 1)
  end

  defp format_signed_delta(_), do: "-"

  defp score_text_color(nil), do: "text-gray-500"
  defp score_text_color(value) when value >= 0.7, do: "text-green-400"
  defp score_text_color(value) when value >= 0.4, do: "text-yellow-400"
  defp score_text_color(_), do: "text-red-400"

  # Inverted color for metrics where lower is better (uncertainty, risk)
  defp score_text_color_inverted(nil), do: "text-gray-500"
  defp score_text_color_inverted(value) when value <= 0.3, do: "text-green-400"
  defp score_text_color_inverted(value) when value <= 0.6, do: "text-yellow-400"
  defp score_text_color_inverted(_), do: "text-red-400"

  defp build_score_container_classes(colors, size, additional) do
    [
      "text-center rounded-lg",
      colors.bg,
      colors.border,
      "border",
      size.padding,
      additional
    ]
    |> Enum.reject(&(&1 == ""))
    |> Enum.join(" ")
  end

  defp build_pill_classes(colors) do
    [
      "inline-flex items-center px-3 py-1 rounded-full text-xs font-medium",
      colors.bg,
      colors.text
    ]
    |> Enum.join(" ")
  end

  defp build_outcome_badge_classes(colors) do
    [
      "inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium",
      colors.bg,
      colors.text
    ]
    |> Enum.join(" ")
  end

  defp grid_cols_class(1), do: "grid-cols-1"
  defp grid_cols_class(2), do: "grid-cols-2"
  defp grid_cols_class(3), do: "grid-cols-3"
  defp grid_cols_class(4), do: "grid-cols-4"
  defp grid_cols_class(5), do: "grid-cols-5"
  defp grid_cols_class(6), do: "grid-cols-6"
  defp grid_cols_class(_), do: "grid-cols-4"

  defp humanize_status("pending"), do: "Pending"
  defp humanize_status("processing"), do: "Processing"
  defp humanize_status("decided"), do: "Decided"
  defp humanize_status("outcome_recorded"), do: "Outcome Recorded"
  defp humanize_status(other), do: String.capitalize(other)
end
