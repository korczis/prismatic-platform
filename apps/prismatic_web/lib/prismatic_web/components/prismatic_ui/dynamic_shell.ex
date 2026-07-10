# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component, covered by LiveView mount tests
defmodule PrismaticWeb.Components.PrismaticUI.DynamicShell do
  @moduledoc """
  Runtime-aware dashboard shell.

  Extends `PrismaticWeb.Components.PrismaticUI.Shell.prismatic_shell/1`
  with the live-state header strip (last-refreshed timestamp,
  auto-refresh toggle, source-health summary, active filter chips).

  Owns presentation only — all state lives in the LiveView; this
  component is a pure projection of `assigns`.
  """
  use Phoenix.Component

  alias PrismaticWeb.Components.PrismaticUI.Shell

  attr :id, :string, default: "prismatic-runtime-shell"
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :eyebrow, :string, default: "PRISMATIC · RUNTIME"
  attr :variant, :atom, default: :core, values: [:core, :ops, :graph, :simulation, :evidence]

  attr :runtime_status, :atom,
    default: :ok,
    values: [:ok, :degraded, :paused, :error, :loading]

  attr :auto_refresh?, :boolean, default: true
  attr :refresh_interval_ms, :integer, default: 5_000
  attr :last_refreshed_at, :any, default: nil, doc: "DateTime or nil."
  attr :source_health, :map, default: %{}
  attr :active_filters, :list, default: []
  attr :class, :string, default: nil

  slot :actions
  slot :inner_block, required: true

  @doc "Renders the dynamic Prismatic runtime shell."
  def dynamic_shell(assigns) do
    ~H"""
    <Shell.prismatic_shell
      id={@id}
      title={@title}
      subtitle={@subtitle}
      eyebrow={@eyebrow}
      variant={@variant}
      class={@class}
    >
      <:actions>
        <div class="flex flex-wrap items-center gap-2">
          <.status_chip status={@runtime_status} />
          <.last_refreshed_chip last_refreshed_at={@last_refreshed_at} />
          <.refresh_state_chip auto_refresh?={@auto_refresh?} interval_ms={@refresh_interval_ms} />
          {render_slot(@actions)}
        </div>
      </:actions>

      <div class="flex flex-col gap-4">
        <div
          :if={@source_health != %{} or @active_filters != []}
          class="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-slate-800/80 bg-slate-950/60 px-3 py-2"
        >
          <.source_health_strip source_health={@source_health} />
          <.filter_strip active_filters={@active_filters} />
        </div>

        {render_slot(@inner_block)}
      </div>
    </Shell.prismatic_shell>
    """
  end

  attr :status, :atom, required: true

  defp status_chip(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1",
      "text-[10px] font-mono font-medium uppercase tracking-[0.18em]",
      status_chip_class(@status)
    ]}>
      <span class={["h-1.5 w-1.5 rounded-full", status_chip_dot(@status)]} /> runtime · {humanise(@status)}
    </span>
    """
  end

  attr :last_refreshed_at, :any, required: true

  defp last_refreshed_chip(assigns) do
    ~H"""
    <span class="inline-flex items-center gap-1.5 rounded-full border border-slate-800/80 bg-slate-950/60 px-2.5 py-1 text-[10px] font-mono uppercase tracking-[0.18em] text-slate-400">
      refreshed · {format_time(@last_refreshed_at)}
    </span>
    """
  end

  attr :auto_refresh?, :boolean, required: true
  attr :interval_ms, :integer, required: true

  defp refresh_state_chip(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="toggle_auto_refresh"
      class={[
        "inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1",
        "text-[10px] font-mono uppercase tracking-[0.18em] transition",
        if(@auto_refresh?,
          do: "border-emerald-500/40 bg-emerald-500/10 text-emerald-200 hover:bg-emerald-500/15",
          else: "border-slate-700/80 bg-slate-900/60 text-slate-400 hover:bg-slate-900/80"
        )
      ]}
    >
      <span class={[
        "h-1.5 w-1.5 rounded-full",
        if(@auto_refresh?, do: "bg-emerald-400", else: "bg-slate-500")
      ]} />
      {if @auto_refresh?, do: "auto · #{div(@interval_ms, 1000)}s", else: "paused"}
    </button>
    """
  end

  attr :source_health, :map, required: true

  defp source_health_strip(assigns) do
    ~H"""
    <div
      :if={@source_health != %{}}
      class="flex flex-wrap items-center gap-2 text-[10px] font-mono uppercase tracking-[0.18em] text-slate-400"
    >
      <span class="text-slate-500">sources</span>
      <span
        :for={{source_type, stats} <- @source_health}
        class={[
          "inline-flex items-center gap-1.5 rounded-md border px-2 py-0.5",
          source_class(source_type)
        ]}
      >
        <span class={["h-1 w-1 rounded-full", source_dot(source_type)]} />
        {source_type} · {stats.real}/{stats.total}
      </span>
    </div>
    """
  end

  attr :active_filters, :list, required: true

  defp filter_strip(assigns) do
    ~H"""
    <div
      :if={@active_filters != []}
      class="flex flex-wrap items-center gap-2 text-[10px] font-mono uppercase tracking-[0.18em]"
    >
      <span class="text-slate-500">filters</span>
      <button
        :for={{key, value} <- @active_filters}
        type="button"
        phx-click="clear_filter"
        phx-value-key={key}
        class="inline-flex items-center gap-1.5 rounded-md border border-cyan-500/40 bg-cyan-500/10 px-2 py-0.5 text-cyan-200 hover:bg-cyan-500/15"
      >
        {key}={value}
        <span class="text-cyan-300/80">×</span>
      </button>
    </div>
    """
  end

  defp status_chip_class(:ok), do: "border-emerald-500/40 bg-emerald-500/10 text-emerald-200"
  defp status_chip_class(:degraded), do: "border-amber-500/40 bg-amber-500/10 text-amber-200"
  defp status_chip_class(:paused), do: "border-slate-700/80 bg-slate-900/60 text-slate-300"
  defp status_chip_class(:error), do: "border-rose-500/50 bg-rose-500/15 text-rose-200"
  defp status_chip_class(:loading), do: "border-cyan-500/40 bg-cyan-500/10 text-cyan-200"

  defp status_chip_dot(:ok), do: "bg-emerald-400 shadow-[0_0_6px_theme(colors.emerald.400)]"
  defp status_chip_dot(:degraded), do: "bg-amber-400"
  defp status_chip_dot(:paused), do: "bg-slate-500"
  defp status_chip_dot(:error), do: "bg-rose-400"
  defp status_chip_dot(:loading), do: "bg-cyan-400 animate-pulse"

  defp source_class(:runtime), do: "border-emerald-500/40 bg-emerald-500/10 text-emerald-200"
  defp source_class(:telemetry), do: "border-cyan-500/40 bg-cyan-500/10 text-cyan-200"
  defp source_class(:mcp), do: "border-indigo-500/40 bg-indigo-500/10 text-indigo-200"
  defp source_class(:agent), do: "border-violet-500/40 bg-violet-500/10 text-violet-200"
  defp source_class(:graph), do: "border-fuchsia-500/40 bg-fuchsia-500/10 text-fuchsia-200"
  defp source_class(:quality), do: "border-emerald-500/40 bg-emerald-500/10 text-emerald-200"
  defp source_class(:simulation), do: "border-rose-500/40 bg-rose-500/10 text-rose-200"
  defp source_class(:evidence), do: "border-amber-500/40 bg-amber-500/10 text-amber-200"
  defp source_class(:demo), do: "border-amber-500/40 bg-amber-500/10 text-amber-200"
  defp source_class(_), do: "border-slate-700/80 bg-slate-900/60 text-slate-300"

  defp source_dot(:runtime), do: "bg-emerald-400"
  defp source_dot(:telemetry), do: "bg-cyan-400"
  defp source_dot(:mcp), do: "bg-indigo-400"
  defp source_dot(:agent), do: "bg-violet-400"
  defp source_dot(:graph), do: "bg-fuchsia-400"
  defp source_dot(:quality), do: "bg-emerald-400"
  defp source_dot(:simulation), do: "bg-rose-400"
  defp source_dot(:evidence), do: "bg-amber-400"
  defp source_dot(:demo), do: "bg-amber-400"
  defp source_dot(_), do: "bg-slate-400"

  defp humanise(status), do: status |> Atom.to_string() |> String.replace("_", " ")

  defp format_time(nil), do: "—"

  defp format_time(%DateTime{} = dt) do
    dt
    |> DateTime.truncate(:second)
    |> Calendar.strftime("%H:%M:%S")
  end

  defp format_time(_), do: "—"
end
