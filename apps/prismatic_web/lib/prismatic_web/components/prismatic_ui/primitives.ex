# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function components, covered by render tests
# OTEL:NO_LOGGING_OK - UI primitives
defmodule PrismaticWeb.Components.PrismaticUI.Primitives do
  @moduledoc """
  Atomic visual primitives for the Prismatic dashboard grammar.

  These are the small reusable parts that combine inside `prismatic_panel/1`
  bodies and elsewhere across the dashboard:

    * `metric_chip/1`   — small value with label / unit / optional trend
    * `status_pill/1`   — tiny status badge with optional pulse
    * `signal_meter/1`  — horizontal 0..100 confidence / progress bar
    * `doctrine_badge/1` — uppercase pill for doctrine terminology
  """
  use Phoenix.Component

  @tones [:neutral, :good, :warn, :bad, :info, :violet]
  @statuses [:online, :running, :idle, :warning, :critical, :unknown, :verified]
  @trends [:up, :down, :flat]

  # ---------------------------------------------------------------------------
  # metric_chip/1
  # ---------------------------------------------------------------------------

  attr :label, :string, required: true
  attr :value, :any, required: true, doc: "Numeric or string display value."
  attr :unit, :string, default: nil
  attr :trend, :atom, default: nil, values: [nil | @trends]
  attr :tone, :atom, default: :neutral, values: @tones
  attr :icon, :string, default: nil, doc: "Optional Heroicons name (e.g. \"hero-bolt\")."
  attr :compact, :boolean, default: false
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders a single metric chip."
  def metric_chip(assigns) do
    ~H"""
    <div
      data-prismatic-metric-chip
      data-tone={@tone}
      class={[
        "group inline-flex items-center gap-3 rounded-xl border bg-slate-950/70 backdrop-blur",
        "transition duration-150 hover:bg-slate-900/70",
        @compact && "px-3 py-2",
        !@compact && "px-4 py-3",
        tone_border(@tone),
        @class
      ]}
      {@rest}
    >
      <span
        :if={@icon}
        class={["flex h-6 w-6 items-center justify-center rounded-md bg-slate-900/80", tone_text(@tone)]}
      >
        <span class={[@icon, "h-4 w-4"]} aria-hidden="true" />
      </span>

      <div class="flex flex-col">
        <span class="text-[10px] font-mono font-medium uppercase tracking-[0.2em] text-slate-400">
          {@label}
        </span>
        <span class="flex items-baseline gap-1.5">
          <span class={["font-semibold tabular-nums leading-tight", value_size(@compact), tone_text(@tone)]}>
            {@value}
          </span>
          <span :if={@unit} class="text-xs font-medium text-slate-500">
            {@unit}
          </span>
          <span
            :if={@trend}
            class={[
              "ml-1 inline-flex items-center text-[10px] font-mono uppercase tracking-widest",
              trend_text(@trend)
            ]}
            aria-label={"trend #{@trend}"}
          >
            {trend_glyph(@trend)}
          </span>
        </span>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # status_pill/1
  # ---------------------------------------------------------------------------

  attr :label, :string, default: nil, doc: "Defaults to a humanised version of the status."
  attr :status, :atom, required: true, values: @statuses
  attr :pulse, :boolean, default: false
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders a small status pill with optional pulse dot."
  def status_pill(assigns) do
    assigns = assign_new(assigns, :resolved_label, fn -> assigns[:label] || humanise(assigns.status) end)

    ~H"""
    <span
      data-prismatic-status-pill
      data-status={@status}
      class={[
        "inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1",
        "text-[10px] font-mono font-medium uppercase tracking-[0.18em]",
        status_palette(@status),
        @class
      ]}
      {@rest}
    >
      <span class="relative inline-flex h-1.5 w-1.5">
        <span
          :if={@pulse}
          class={[
            "absolute inline-flex h-full w-full animate-ping rounded-full opacity-75",
            status_dot(@status)
          ]}
          aria-hidden="true"
        />
        <span class={["relative inline-flex h-1.5 w-1.5 rounded-full", status_dot(@status)]} />
      </span>
      {@resolved_label}
    </span>
    """
  end

  # ---------------------------------------------------------------------------
  # signal_meter/1
  # ---------------------------------------------------------------------------

  attr :label, :string, default: nil
  attr :value, :integer, required: true, doc: "Integer 0..100."
  attr :tone, :atom, default: :info, values: @tones
  attr :show_value, :boolean, default: true
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders a horizontal confidence / progress bar."
  def signal_meter(assigns) do
    clamped = clamp(assigns.value)
    assigns = assign(assigns, :clamped, clamped)

    ~H"""
    <div
      data-prismatic-signal-meter
      data-tone={@tone}
      data-value={@clamped}
      role="meter"
      aria-valuenow={@clamped}
      aria-valuemin="0"
      aria-valuemax="100"
      aria-label={@label || "signal"}
      class={["flex w-full flex-col gap-1.5", @class]}
      {@rest}
    >
      <div
        :if={@label || @show_value}
        class="flex items-center justify-between text-[10px] font-mono uppercase tracking-[0.18em]"
      >
        <span :if={@label} class="text-slate-400">{@label}</span>
        <span :if={@show_value} class={[tone_text(@tone), "tabular-nums"]}>{@clamped}%</span>
      </div>
      <div class="relative h-1.5 w-full overflow-hidden rounded-full bg-slate-800/80">
        <div
          class={["h-full rounded-full transition-[width] duration-500", meter_fill(@tone)]}
          style={"width: #{@clamped}%"}
        />
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # doctrine_badge/1
  # ---------------------------------------------------------------------------

  attr :label, :string, required: true
  attr :tone, :atom, default: :violet, values: @tones
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders an uppercase doctrine badge (e.g. 'GRAPH NATIVE')."
  def doctrine_badge(assigns) do
    ~H"""
    <span
      data-prismatic-doctrine-badge
      data-tone={@tone}
      class={[
        "inline-flex items-center gap-1.5 rounded-md border px-2 py-0.5",
        "text-[10px] font-mono font-semibold uppercase tracking-[0.22em]",
        tone_palette(@tone),
        @class
      ]}
      {@rest}
    >
      <span class={["h-1 w-1 rounded-full", tone_dot(@tone)]} aria-hidden="true" />
      {@label}
    </span>
    """
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp value_size(true), do: "text-base"
  defp value_size(false), do: "text-lg sm:text-xl"

  defp trend_glyph(:up), do: "▲"
  defp trend_glyph(:down), do: "▼"
  defp trend_glyph(:flat), do: "■"

  defp trend_text(:up), do: "text-emerald-400"
  defp trend_text(:down), do: "text-rose-400"
  defp trend_text(:flat), do: "text-slate-400"

  defp tone_text(:neutral), do: "text-slate-100"
  defp tone_text(:good), do: "text-emerald-300"
  defp tone_text(:warn), do: "text-amber-300"
  defp tone_text(:bad), do: "text-rose-300"
  defp tone_text(:info), do: "text-cyan-300"
  defp tone_text(:violet), do: "text-violet-300"

  defp tone_border(:neutral), do: "border-slate-800/80"
  defp tone_border(:good), do: "border-emerald-500/30"
  defp tone_border(:warn), do: "border-amber-500/30"
  defp tone_border(:bad), do: "border-rose-500/30"
  defp tone_border(:info), do: "border-cyan-500/30"
  defp tone_border(:violet), do: "border-violet-500/30"

  defp tone_palette(:neutral), do: "border-slate-700/80 bg-slate-900/70 text-slate-200"
  defp tone_palette(:good), do: "border-emerald-500/40 bg-emerald-500/10 text-emerald-200"
  defp tone_palette(:warn), do: "border-amber-500/40 bg-amber-500/10 text-amber-200"
  defp tone_palette(:bad), do: "border-rose-500/40 bg-rose-500/10 text-rose-200"
  defp tone_palette(:info), do: "border-cyan-500/40 bg-cyan-500/10 text-cyan-200"
  defp tone_palette(:violet), do: "border-violet-500/40 bg-violet-500/10 text-violet-200"

  defp tone_dot(:neutral), do: "bg-slate-400"
  defp tone_dot(:good), do: "bg-emerald-400"
  defp tone_dot(:warn), do: "bg-amber-400"
  defp tone_dot(:bad), do: "bg-rose-400"
  defp tone_dot(:info), do: "bg-cyan-400"
  defp tone_dot(:violet), do: "bg-violet-400"

  defp status_palette(:online), do: "border-emerald-500/40 bg-emerald-500/10 text-emerald-200"

  defp status_palette(:verified), do: "border-emerald-500/40 bg-emerald-500/10 text-emerald-200"

  defp status_palette(:running), do: "border-cyan-500/40 bg-cyan-500/10 text-cyan-200"

  defp status_palette(:idle), do: "border-slate-700/80 bg-slate-900/70 text-slate-300"

  defp status_palette(:warning), do: "border-amber-500/40 bg-amber-500/10 text-amber-200"

  defp status_palette(:critical), do: "border-rose-500/50 bg-rose-500/15 text-rose-200"

  defp status_palette(:unknown), do: "border-slate-700/80 bg-slate-900/60 text-slate-400"

  defp status_dot(:online), do: "bg-emerald-400 shadow-[0_0_6px_theme(colors.emerald.400)]"
  defp status_dot(:verified), do: "bg-emerald-400 shadow-[0_0_6px_theme(colors.emerald.400)]"
  defp status_dot(:running), do: "bg-cyan-400 shadow-[0_0_6px_theme(colors.cyan.400)]"
  defp status_dot(:idle), do: "bg-slate-400"
  defp status_dot(:warning), do: "bg-amber-400 shadow-[0_0_6px_theme(colors.amber.400)]"
  defp status_dot(:critical), do: "bg-rose-400 shadow-[0_0_6px_theme(colors.rose.400)]"
  defp status_dot(:unknown), do: "bg-slate-500"

  defp meter_fill(:neutral), do: "bg-gradient-to-r from-slate-400 to-slate-300"

  defp meter_fill(:good), do: "bg-gradient-to-r from-emerald-500 to-emerald-300"

  defp meter_fill(:warn), do: "bg-gradient-to-r from-amber-500 to-amber-300"

  defp meter_fill(:bad), do: "bg-gradient-to-r from-rose-500 to-rose-300"

  defp meter_fill(:info), do: "bg-gradient-to-r from-cyan-500 to-cyan-300"

  defp meter_fill(:violet), do: "bg-gradient-to-r from-violet-500 to-violet-300"

  defp clamp(value) when is_integer(value), do: value |> max(0) |> min(100)
  defp clamp(value) when is_float(value), do: value |> Float.round() |> trunc() |> clamp()

  defp humanise(status) do
    status
    |> Atom.to_string()
    |> String.replace("_", " ")
  end
end
