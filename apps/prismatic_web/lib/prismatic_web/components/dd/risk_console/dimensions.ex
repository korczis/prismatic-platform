defmodule PrismaticWeb.Components.DD.RiskConsole.Dimensions do
  @moduledoc """
  Risk dimension cards for the M&A Risk Intelligence Console.

  Renders the Financial / Regulatory / ESG / Legal cards that sit in the
  left column of the console. Each card has:

    * A header (title + severity pill + score out of 100)
    * A horizontal score bar
    * An optional list of bullet findings underneath

  Two components:

    * `dimension_card/1` — single card; parameterized by `severity` and `score`.
    * `dimension_grid/1` — responsive grid wrapper for a list of dimensions.
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.RiskConsole.Helpers

  alias PrismaticWeb.Components.DD.RiskConsole.Target

  @doc """
  Single risk dimension card.

  ## Attributes

    * `:title` — e.g. `"Financial Exposure"`
    * `:score` — integer 0..100
    * `:severity` — `:critical | :high | :medium | :low | :info`
    * `:summary` — one-line summary under the score bar
    * `:findings` — list of strings rendered as bullet points
    * `:icon` — heroicon class

  ## Example

      <.dimension_card
        title="Financial Exposure"
        score={72}
        severity={:high}
        icon="hero-banknotes"
        summary="Leverage 4.8× EBITDA, covenant headroom < 10%"
        findings={[
          "Net debt growing 18% YoY",
          "2 bonds maturing within 18 months",
          "FX exposure unhedged (+34% of revenue in USD)"
        ]}
      />
  """
  attr :title, :string, required: true
  attr :score, :integer, required: true
  attr :severity, :atom, default: :info
  attr :summary, :string, default: nil
  attr :findings, :list, default: []
  attr :icon, :string, default: nil
  attr :class, :string, default: ""

  @spec dimension_card(map()) :: Phoenix.LiveView.Rendered.t()
  def dimension_card(assigns) do
    assigns =
      assigns
      |> assign(:clamped_score, clamp_score(assigns.score))
      |> assign(:bar_class, severity_bar_class(assigns.severity))
      |> assign(:score_class, severity_text_class(assigns.severity))

    ~H"""
    <article class={[
      "bg-gray-950 border border-white/5 rounded-lg shadow-sm p-5",
      @class
    ]}>
      <header class="flex items-center justify-between gap-3 mb-3">
        <div class="flex items-center gap-2 min-w-0">
          <span
            :if={@icon}
            class={["h-5 w-5 flex-shrink-0", @icon, @score_class]}
            aria-hidden="true"
          >
          </span>
          <h3 class="text-sm font-bold uppercase tracking-wider text-gray-100 truncate">
            {@title}
          </h3>
        </div>
        <Target.status_pill label={severity_label(@severity)} severity={@severity} />
      </header>

      <div class="mt-2 mb-3">
        <div class="flex items-baseline justify-between mb-1">
          <span class="text-xs uppercase tracking-wider text-gray-500">Score</span>
          <span class={["text-2xl font-bold tabular-nums", @score_class]}>
            {@clamped_score}<span class="text-sm text-gray-500">/100</span>
          </span>
        </div>
        <div
          class="h-2 rounded-full bg-gray-800 overflow-hidden"
          role="progressbar"
          aria-valuenow={@clamped_score}
          aria-valuemin="0"
          aria-valuemax="100"
        >
          <div
            class={["h-full transition-all duration-500 ease-out", @bar_class]}
            style={"width: #{@clamped_score}%"}
          >
          </div>
        </div>
      </div>

      <p :if={@summary} class="text-xs text-gray-400 mt-2">{@summary}</p>

      <ul :if={@findings != []} class="mt-3 space-y-1.5">
        <li
          :for={finding <- @findings}
          class="flex items-start gap-2 text-xs text-gray-300 leading-relaxed"
        >
          <span class={["mt-1 h-1.5 w-1.5 rounded-full flex-shrink-0", @bar_class]}></span>
          <span>{finding}</span>
        </li>
      </ul>
    </article>
    """
  end

  @doc """
  Responsive grid wrapper for `dimension_card/1` instances.

  ## Example

      <.dimension_grid dimensions={[
        %{title: "Financial", score: 72, severity: :high, findings: [...]},
        %{title: "Regulatory", score: 45, severity: :medium, findings: [...]},
        %{title: "ESG", score: 30, severity: :low, findings: [...]}
      ]} />
  """
  attr :dimensions, :list, default: nil
  attr :columns, :integer, default: 1
  attr :class, :string, default: ""
  slot :inner_block

  @spec dimension_grid(map()) :: Phoenix.LiveView.Rendered.t()
  def dimension_grid(assigns) do
    assigns = assign(assigns, :grid_classes, grid_columns_class(assigns.columns))

    ~H"""
    <section class={["grid gap-4", @grid_classes, @class]}>
      <%= if @dimensions do %>
        <.dimension_card
          :for={d <- @dimensions}
          title={Map.fetch!(d, :title)}
          score={Map.fetch!(d, :score)}
          severity={Map.get(d, :severity, :info)}
          summary={Map.get(d, :summary)}
          findings={Map.get(d, :findings, [])}
          icon={Map.get(d, :icon)}
        />
      <% else %>
        {render_slot(@inner_block)}
      <% end %>
    </section>
    """
  end

  # ---------------------------------------------------------------------------
  # helpers
  # ---------------------------------------------------------------------------

  @spec clamp_score(integer()) :: integer()
  defp clamp_score(score) when is_integer(score) and score < 0, do: 0
  defp clamp_score(score) when is_integer(score) and score > 100, do: 100
  defp clamp_score(score) when is_integer(score), do: score
  defp clamp_score(_), do: 0

  @spec grid_columns_class(integer()) :: String.t()
  defp grid_columns_class(1), do: "grid-cols-1"
  defp grid_columns_class(2), do: "grid-cols-1 md:grid-cols-2"
  defp grid_columns_class(3), do: "grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
  defp grid_columns_class(_), do: "grid-cols-1"
end
