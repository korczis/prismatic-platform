# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component, covered by render tests
# OTEL:NO_LOGGING_OK - UI primitive
defmodule PrismaticWeb.Components.PrismaticUI.Panel do
  @moduledoc """
  Glass panel frame — the universal container in the Prismatic visual grammar.

  A panel is a rounded, lightly-bordered dark surface with an accent rail
  at the top, an optional header (eyebrow / title / subtitle / status) and
  optional footer. The body slot is the only required content area.

  ## States

    * `:loading` — renders a shimmering skeleton instead of the body
    * `:empty`   — renders an empty-state placeholder

  Both states fall through to the body if neither flag is set.

  ## Variants

  Same five accents as `Shell.prismatic_shell/1`: `:core`, `:ops`,
  `:graph`, `:simulation`, `:evidence`.
  """
  use Phoenix.Component

  alias PrismaticWeb.Components.PrismaticUI.Primitives

  @variants [:core, :ops, :graph, :simulation, :evidence]
  @sizes [:compact, :regular, :large]

  attr :id, :string, default: nil
  attr :title, :string, default: nil
  attr :subtitle, :string, default: nil
  attr :eyebrow, :string, default: nil
  attr :status, :atom, default: nil, doc: "Optional status pill rendered in the header."
  attr :status_label, :string, default: nil, doc: "Override label for the status pill."
  attr :variant, :atom, default: :core, values: @variants
  attr :size, :atom, default: :regular, values: @sizes
  attr :interactive, :boolean, default: false
  attr :loading, :boolean, default: false
  attr :empty, :boolean, default: false
  attr :empty_message, :string, default: "No data"
  attr :class, :string, default: nil
  attr :rest, :global

  slot :header_actions, doc: "Right-aligned controls inside the panel header."
  slot :footer
  slot :inner_block, required: true

  @doc "Renders a Prismatic glass panel."
  def prismatic_panel(assigns) do
    ~H"""
    <section
      id={@id}
      data-prismatic-panel
      data-variant={@variant}
      data-size={@size}
      class={[
        "group relative flex flex-col overflow-hidden rounded-2xl",
        "border border-slate-800/80 bg-slate-950/70 backdrop-blur",
        "shadow-[0_0_0_1px_rgba(15,23,42,0.4),0_24px_60px_-30px_rgba(8,145,178,0.4)]",
        size_padding(@size),
        @interactive &&
          "transition duration-200 hover:border-slate-700 hover:bg-slate-900/70 hover:shadow-[0_0_0_1px_rgba(34,211,238,0.25),0_30px_70px_-30px_rgba(34,211,238,0.45)]",
        @class
      ]}
      {@rest}
    >
      <div class={["absolute inset-x-4 top-0 h-px", accent_rail(@variant)]} aria-hidden="true" />

      <header
        :if={@title || @eyebrow || @subtitle || @status || @header_actions != []}
        class="mb-4 flex items-start justify-between gap-3"
      >
        <div class="flex flex-col gap-1">
          <span
            :if={@eyebrow}
            class={[
              "inline-flex items-center gap-1.5 text-[10px] font-mono font-medium uppercase tracking-[0.18em]",
              accent_text(@variant)
            ]}
          >
            <span class={["h-1 w-1 rounded-full", accent_dot(@variant)]} />
            {@eyebrow}
          </span>
          <h2 :if={@title} class={["font-semibold tracking-tight text-slate-100", title_size(@size)]}>
            {@title}
          </h2>
          <p :if={@subtitle} class="text-xs text-slate-400">{@subtitle}</p>
        </div>

        <div class="flex shrink-0 items-center gap-2">
          <Primitives.status_pill :if={@status} label={@status_label} status={@status} />
          <div :if={@header_actions != []} class="flex items-center gap-1.5">
            {render_slot(@header_actions)}
          </div>
        </div>
      </header>

      <div class="relative min-h-0 flex-1">
        <%= cond do %>
          <% @loading -> %>
            <.skeleton variant={@variant} />
          <% @empty -> %>
            <.empty_state message={@empty_message} />
          <% true -> %>
            <div class="text-sm text-slate-200">{render_slot(@inner_block)}</div>
        <% end %>
      </div>

      <footer
        :if={@footer != []}
        class="mt-4 border-t border-slate-800/60 pt-3 text-xs text-slate-500"
      >
        {render_slot(@footer)}
      </footer>
    </section>
    """
  end

  attr :variant, :atom, default: :core, values: @variants

  defp skeleton(assigns) do
    ~H"""
    <div data-prismatic-skeleton class="space-y-3" aria-busy="true">
      <div class="h-3 w-1/3 animate-pulse rounded bg-slate-800/80" />
      <div class="h-3 w-2/3 animate-pulse rounded bg-slate-800/60" />
      <div class="h-3 w-1/2 animate-pulse rounded bg-slate-800/40" />
      <div class={["mt-4 h-px w-full", accent_rail(@variant)]} aria-hidden="true" />
      <p class="text-[11px] font-mono uppercase tracking-widest text-slate-500">
        loading signal…
      </p>
    </div>
    """
  end

  attr :message, :string, required: true

  defp empty_state(assigns) do
    ~H"""
    <div
      data-prismatic-empty
      class="flex h-full min-h-[5rem] flex-col items-center justify-center gap-2 rounded-xl border border-dashed border-slate-800/80 bg-slate-950/40 px-4 py-6 text-center"
    >
      <span class="text-[10px] font-mono uppercase tracking-[0.2em] text-slate-500">
        no signal
      </span>
      <p class="text-sm text-slate-400">{@message}</p>
    </div>
    """
  end

  defp size_padding(:compact), do: "p-3 sm:p-4"
  defp size_padding(:regular), do: "p-4 sm:p-5"
  defp size_padding(:large), do: "p-5 sm:p-7"

  defp title_size(:compact), do: "text-sm"
  defp title_size(:regular), do: "text-base"
  defp title_size(:large), do: "text-lg"

  defp accent_text(:core), do: "text-cyan-300"
  defp accent_text(:ops), do: "text-emerald-300"
  defp accent_text(:graph), do: "text-violet-300"
  defp accent_text(:simulation), do: "text-amber-300"
  defp accent_text(:evidence), do: "text-sky-300"

  defp accent_dot(:core), do: "bg-cyan-400 shadow-[0_0_6px_theme(colors.cyan.400)]"
  defp accent_dot(:ops), do: "bg-emerald-400 shadow-[0_0_6px_theme(colors.emerald.400)]"
  defp accent_dot(:graph), do: "bg-violet-400 shadow-[0_0_6px_theme(colors.violet.400)]"
  defp accent_dot(:simulation), do: "bg-amber-400 shadow-[0_0_6px_theme(colors.amber.400)]"
  defp accent_dot(:evidence), do: "bg-sky-400 shadow-[0_0_6px_theme(colors.sky.400)]"

  defp accent_rail(:core), do: "bg-gradient-to-r from-transparent via-cyan-400/80 to-transparent"

  defp accent_rail(:ops), do: "bg-gradient-to-r from-transparent via-emerald-400/80 to-transparent"

  defp accent_rail(:graph), do: "bg-gradient-to-r from-transparent via-violet-400/80 to-transparent"

  defp accent_rail(:simulation), do: "bg-gradient-to-r from-transparent via-amber-400/80 to-transparent"

  defp accent_rail(:evidence), do: "bg-gradient-to-r from-transparent via-sky-400/80 to-transparent"
end
