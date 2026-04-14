# FLLM:EXEMPT - Dynamic width percentages require inline style= (no Tailwind compile-time equivalent)
defmodule PrismaticWeb.Components.DD.NbsReport.Scoring do
  @moduledoc """
  NBS report scoring components: dimension bars, stats bar, and verdict footer.

  These components display quantitative DD assessment data - risk scores,
  statistics, and final verdicts.
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.NbsReport.Helpers

  # ---------------------------------------------------------------------------
  # nbs_dimension_scores
  # ---------------------------------------------------------------------------

  @doc """
  Horizontal bar chart showing the 4 DD scoring dimensions.

  Each dimension shows a progress bar with score value. Colors shift
  from green (low risk) through yellow to red (high risk).

  ## Attributes

  - `dimensions` - List of `%{label: String.t(), score: integer(), weight: float()}`
  - `title` - Section title (default: "RISK DIMENSIONS")

  ## Examples

      <.nbs_dimension_scores dimensions={[
        %{label: "Legal / Compliance", score: 25, weight: 0.30}
      ]} />
  """
  attr :dimensions, :list, required: true
  attr :title, :string, default: "RISK DIMENSIONS"

  @spec nbs_dimension_scores(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_dimension_scores(assigns) do
    ~H"""
    <div class="mb-6">
      <.section_header title={@title} />
      <div class="space-y-3 rounded-lg border border-gray-800 bg-gray-900 p-4">
        <div :for={dim <- @dimensions} class="group">
          <div class="mb-1 flex items-center justify-between">
            <span class="text-xs font-semibold uppercase tracking-wider text-gray-400">
              {dim.label}
            </span>
            <div class="flex items-center gap-2">
              <span class="text-xs text-gray-600">w:{Float.round(dim.weight * 100, 0)}%</span>
              <span class={[
                "text-sm font-bold",
                score_color_class(dim.score)
              ]}>
                {dim.score}
              </span>
            </div>
          </div>
          <div class="h-2 w-full overflow-hidden rounded-full bg-gray-800">
            <div
              class={[
                "h-full rounded-full transition-all duration-700",
                score_bar_class(dim.score)
              ]}
              role="progressbar"
              aria-valuenow={dim.score}
              aria-valuemin="0"
              aria-valuemax="100"
              aria-label={"#{dim.label}: #{dim.score}/100"}
              style={"width: #{dim.score}%"}
            >
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # nbs_stats_bar
  # ---------------------------------------------------------------------------

  @doc """
  Bottom statistics bar showing key metrics in a horizontal layout.

  ## Attributes

  - `stats` - List of `%{label: String.t(), value: String.t()}`

  ## Examples

      <.nbs_stats_bar stats={[%{label: "Evidence", value: "47"}]} />
  """
  attr :stats, :list, required: true

  @spec nbs_stats_bar(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_stats_bar(assigns) do
    ~H"""
    <div class="mb-4 grid grid-cols-2 gap-3 sm:grid-cols-4">
      <div
        :for={stat <- @stats}
        class="rounded-lg border border-gray-800 bg-gray-900 px-4 py-3 text-center"
      >
        <p class="text-2xl font-black text-white">{stat.value}</p>
        <p class="text-xs font-semibold uppercase tracking-widest text-gray-500">{stat.label}</p>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # nbs_verdict_footer
  # ---------------------------------------------------------------------------

  @doc """
  Footer bar displaying the final verdict and tagline.

  ## Attributes

  - `verdict` - One of `:proceed`, `:proceed_with_conditions`, `:caution`, `:halt`
  - `tagline` - Optional custom tagline (defaults to verdict-specific message)

  ## Examples

      <.nbs_verdict_footer verdict={:halt} tagline="WALK AWAY NOW" />
  """
  attr :verdict, :atom, required: true
  attr :tagline, :string, default: nil

  @spec nbs_verdict_footer(map()) :: Phoenix.LiveView.Rendered.t()
  def nbs_verdict_footer(assigns) do
    assigns =
      assigns
      |> assign(:verdict_config, verdict_config(assigns.verdict))
      |> assign(:display_tagline, assigns.tagline || default_tagline(assigns.verdict))

    ~H"""
    <div class={[
      "rounded-lg border-2 p-4 text-center",
      @verdict_config.border,
      @verdict_config.bg
    ]}>
      <div class="flex items-center justify-center gap-3">
        <span class={["text-sm font-black uppercase tracking-widest", @verdict_config.text]}>
          {@verdict_config.label}
        </span>
        <span class="text-gray-600">|</span>
        <span class="text-xs font-semibold uppercase tracking-widest text-gray-400">
          {@display_tagline}
        </span>
      </div>
    </div>
    """
  end
end
