defmodule PrismaticWeb.Components.DD.ConfidenceLens.Alert do
  @moduledoc """
  Warning pills and alert strips used to flag unverified inputs.

  Maps to the "SELECTIVE DATA ⚠" / "UNVERIFIED SOURCE ⚠" tags in the
  "CONFIDENCE IS NOT TRUTH" infographic.

  Two components:

    * `alert_pill/1` — single triangular-warning pill with a label
    * `alert_strip/1` — row of pills, responsive
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.ConfidenceLens.Helpers

  @doc """
  Single warning pill with a triangular warning icon on the left and an
  uppercase label on the right.

  ## Attributes

    * `:label` — uppercase caption (e.g. `"UNVERIFIED SOURCE"`)
    * `:severity` — `:aligned | :warning | :critical` (default `:warning`)
    * `:detail` — small text shown after the label (e.g. `"82%"`)
    * `:icon` — heroicon class name for the leading glyph
      (default `"hero-exclamation-triangle"`)
    * `:class` — extra classes
  """
  attr :label, :string, required: true
  attr :severity, :atom, default: :warning
  attr :detail, :string, default: nil
  attr :icon, :string, default: "hero-exclamation-triangle"
  attr :class, :string, default: ""

  @spec alert_pill(map()) :: Phoenix.LiveView.Rendered.t()
  def alert_pill(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center gap-2 px-3 py-1.5 rounded-md text-[10px] font-bold uppercase tracking-[0.18em]",
      severity_pill_class(@severity),
      @class
    ]}>
      <span class={["h-3.5 w-3.5 flex-shrink-0", @icon]} aria-hidden="true"></span>
      <span>{@label}</span>
      <span :if={@detail} class="tabular-nums opacity-80">· {@detail}</span>
    </span>
    """
  end

  @doc """
  Horizontal strip rendering a list of `alert_pill/1` instances with
  wrap behavior.

  ## Example

      <.alert_strip alerts={[
        %{label: "SELECTIVE DATA", severity: :warning},
        %{label: "UNVERIFIED SOURCE", severity: :critical, detail: "82%"}
      ]} />
  """
  attr :alerts, :list, default: nil
  attr :class, :string, default: ""
  slot :inner_block

  @spec alert_strip(map()) :: Phoenix.LiveView.Rendered.t()
  def alert_strip(assigns) do
    ~H"""
    <div class={["flex flex-wrap items-center justify-center gap-2", @class]}>
      <%= if @alerts do %>
        <.alert_pill
          :for={a <- @alerts}
          label={Map.fetch!(a, :label)}
          severity={Map.get(a, :severity, :warning)}
          detail={Map.get(a, :detail)}
          icon={Map.get(a, :icon, "hero-exclamation-triangle")}
        />
      <% else %>
        {render_slot(@inner_block)}
      <% end %>
    </div>
    """
  end
end
