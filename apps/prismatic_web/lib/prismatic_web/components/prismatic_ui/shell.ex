# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component, covered by render tests
# OTEL:NO_LOGGING_OK - UI primitive
defmodule PrismaticWeb.Components.PrismaticUI.Shell do
  @moduledoc """
  Top-level dark dashboard canvas for the Prismatic visual system.

  Provides the responsive page chrome (background, header band, optional
  command row, content slot). Page-specific composition belongs in the
  caller; this component only owns the canvas.

  ## Variants

  The `:variant` attribute controls the accent color of the eyebrow strip:

    * `:core`       — cyan (default platform pages)
    * `:ops`        — emerald (operations / health)
    * `:graph`      — violet (graph / topology / intelligence)
    * `:simulation` — amber (simulations / sandboxes)
    * `:evidence`   — sky (evidence / audit trails)
  """
  use Phoenix.Component

  @variants [:core, :ops, :graph, :simulation, :evidence]

  attr :id, :string, default: nil
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :eyebrow, :string, default: nil

  attr :variant, :atom,
    default: :core,
    values: @variants,
    doc: "Accent colour for the eyebrow rail and gradient."

  attr :class, :string, default: nil
  attr :rest, :global

  slot :actions, doc: "Right-aligned command/action row in the header."
  slot :inner_block, required: true

  @doc "Renders the Prismatic dashboard shell."
  def prismatic_shell(assigns) do
    ~H"""
    <div
      id={@id}
      data-prismatic-shell
      data-variant={@variant}
      class={[
        "min-h-screen bg-slate-950 text-slate-100",
        "bg-gradient-to-br from-slate-950 via-slate-950 to-black",
        "selection:bg-cyan-500/30 selection:text-cyan-100",
        @class
      ]}
      {@rest}
    >
      <div class="pointer-events-none fixed inset-0 z-0 overflow-hidden">
        <div class={[
          "absolute -top-32 left-1/2 h-[36rem] w-[36rem] -translate-x-1/2 rounded-full blur-3xl opacity-30",
          accent_glow(@variant)
        ]} />
        <div class="absolute inset-0 bg-[radial-gradient(circle_at_top,rgba(15,23,42,0)_0%,rgba(0,0,0,0.6)_60%,rgba(0,0,0,0.9)_100%)]" />
      </div>

      <div class="relative z-10 mx-auto flex w-full max-w-7xl flex-col gap-6 px-4 py-8 sm:px-6 lg:px-8">
        <header class="flex flex-col gap-4 border-b border-slate-800/70 pb-6 sm:flex-row sm:items-end sm:justify-between">
          <div class="flex flex-col gap-2">
            <span
              :if={@eyebrow}
              class={[
                "inline-flex items-center gap-2 text-[11px] font-mono font-medium uppercase tracking-[0.18em]",
                accent_text(@variant)
              ]}
            >
              <span class={["h-1.5 w-1.5 rounded-full", accent_dot(@variant)]} />
              {@eyebrow}
            </span>
            <h1 class="text-2xl font-semibold tracking-tight text-slate-50 sm:text-3xl">
              {@title}
            </h1>
            <p :if={@subtitle} class="max-w-2xl text-sm text-slate-400">
              {@subtitle}
            </p>
          </div>

          <div :if={@actions != []} class="flex flex-wrap items-center gap-2">
            {render_slot(@actions)}
          </div>
        </header>

        <main class="flex-1">
          {render_slot(@inner_block)}
        </main>
      </div>
    </div>
    """
  end

  defp accent_text(:core), do: "text-cyan-300"
  defp accent_text(:ops), do: "text-emerald-300"
  defp accent_text(:graph), do: "text-violet-300"
  defp accent_text(:simulation), do: "text-amber-300"
  defp accent_text(:evidence), do: "text-sky-300"

  defp accent_dot(:core), do: "bg-cyan-400 shadow-[0_0_8px_theme(colors.cyan.400)]"
  defp accent_dot(:ops), do: "bg-emerald-400 shadow-[0_0_8px_theme(colors.emerald.400)]"
  defp accent_dot(:graph), do: "bg-violet-400 shadow-[0_0_8px_theme(colors.violet.400)]"
  defp accent_dot(:simulation), do: "bg-amber-400 shadow-[0_0_8px_theme(colors.amber.400)]"
  defp accent_dot(:evidence), do: "bg-sky-400 shadow-[0_0_8px_theme(colors.sky.400)]"

  defp accent_glow(:core), do: "bg-cyan-500/30"
  defp accent_glow(:ops), do: "bg-emerald-500/30"
  defp accent_glow(:graph), do: "bg-violet-500/30"
  defp accent_glow(:simulation), do: "bg-amber-500/25"
  defp accent_glow(:evidence), do: "bg-sky-500/30"
end
