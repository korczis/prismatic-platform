defmodule PrismaticWeb.Components.DD.RiskConsole.Header do
  @moduledoc """
  Header + tagline bar for the M&A Risk Intelligence Console.

  Two components:

    * `console_header/1` — top-of-page title + subtitle + optional action slot.
    * `tagline_bar/1` — full-width stripe under the header with a posture
      phrase (e.g. "Red-Black Posture: Zero Assumptions, Zero Latency").

  Both are pure Phoenix function components, dark-theme only, Tailwind
  utility classes only (FLLM compliant).
  """

  use Phoenix.Component

  @doc """
  Console header with big title, subtitle and an optional actions slot.

  ## Examples

      <.console_header
        title="M&A Risk Intelligence Console"
        subtitle="High-Velocity Due Diligence"
      >
        <:actions>
          <button class="px-3 py-1.5 bg-red-600/20 text-red-300 rounded-lg">
            Export
          </button>
        </:actions>
      </.console_header>
  """
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :badge, :string, default: nil
  attr :class, :string, default: ""
  slot :actions

  @spec console_header(map()) :: Phoenix.LiveView.Rendered.t()
  def console_header(assigns) do
    ~H"""
    <header class={[
      "bg-gray-950 border border-white/5 rounded-lg shadow-lg p-6 mb-6",
      @class
    ]}>
      <div class="flex items-start justify-between gap-4 flex-wrap">
        <div class="flex-1 min-w-0">
          <div class="flex items-center gap-3 mb-1">
            <span
              :if={@badge}
              class="inline-flex items-center px-2 py-0.5 rounded text-[10px] font-bold uppercase tracking-widest bg-red-500/10 text-red-300 ring-1 ring-red-500/40"
            >
              {@badge}
            </span>
            <h1 class="text-2xl md:text-3xl font-bold text-white tracking-tight">
              {@title}
            </h1>
          </div>
          <p :if={@subtitle} class="text-sm text-gray-400 mt-1">{@subtitle}</p>
        </div>
        <div :if={@actions != []} class="flex items-center gap-2 flex-shrink-0">
          {render_slot(@actions)}
        </div>
      </div>
    </header>
    """
  end

  @doc """
  Tagline stripe rendered directly below the header.

  Used for the posture/motto line on the console — narrow full-width bar
  with a pulsing status dot and the motto text in a mono-ish uppercase
  treatment.

  ## Examples

      <.tagline_bar text="Red-Black Posture: Zero Assumptions, Zero Latency" />
  """
  attr :text, :string, required: true
  attr :status, :atom, values: [:live, :paused, :degraded], default: :live
  attr :class, :string, default: ""

  @spec tagline_bar(map()) :: Phoenix.LiveView.Rendered.t()
  def tagline_bar(assigns) do
    ~H"""
    <div class={[
      "flex items-center gap-3 px-4 py-2 mb-6 rounded-lg bg-red-500/5 ring-1 ring-red-500/20",
      @class
    ]}>
      <span class="relative flex h-2.5 w-2.5 flex-shrink-0">
        <span
          :if={@status == :live}
          class="animate-ping absolute inline-flex h-full w-full rounded-full bg-red-500 opacity-75"
        >
        </span>
        <span class={[
          "relative inline-flex rounded-full h-2.5 w-2.5",
          tagline_dot_class(@status)
        ]}>
        </span>
      </span>
      <p class="text-xs font-semibold uppercase tracking-widest text-red-200/90 flex-1 truncate">
        {@text}
      </p>
    </div>
    """
  end

  @spec tagline_dot_class(atom()) :: String.t()
  defp tagline_dot_class(:live), do: "bg-red-500"
  defp tagline_dot_class(:paused), do: "bg-amber-500"
  defp tagline_dot_class(:degraded), do: "bg-gray-500"
  defp tagline_dot_class(_), do: "bg-gray-500"
end
