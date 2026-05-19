# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component
defmodule PrismaticWeb.Components.PrismaticUI.WidgetInspector do
  @moduledoc """
  Detail drawer for a single selected widget.

  Shows the full `WidgetContract` (id/key/family/type/capabilities),
  provenance, last params, current payload digest, and any errors.
  Closes itself via a `close_inspector` LiveView event.
  """
  use Phoenix.Component

  alias Prismatic.PrismaticUI.WidgetContract
  alias PrismaticWeb.Components.PrismaticUI.{Panel, ProvenanceFooter}

  attr :widget, :any, default: nil, doc: "WidgetContract or nil."
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders the widget inspector panel."
  def widget_inspector(assigns) do
    ~H"""
    <Panel.prismatic_panel
      :if={@widget}
      id="prismatic-widget-inspector"
      title={"Inspector · #{@widget.title}"}
      subtitle={@widget.key}
      eyebrow="widget inspector"
      variant={:simulation}
      size={:regular}
      class={@class}
    >
      <:header_actions>
        <button
          type="button"
          phx-click="close_inspector"
          class="rounded-md border border-slate-700/80 bg-slate-900/60 px-2 py-0.5 text-[10px] font-mono uppercase tracking-[0.18em] text-slate-300 hover:bg-slate-900/80"
        >
          close
        </button>
      </:header_actions>

      <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <.kv label="id" value={inspect(@widget.id)} />
        <.kv label="family" value={to_string(@widget.family)} />
        <.kv label="type" value={to_string(@widget.type)} />
        <.kv label="status" value={to_string(@widget.status)} />
        <.kv label="variant" value={inspect(@widget.variant)} />
        <.kv label="confidence" value={confidence_label(@widget.confidence)} />
        <.kv label="refresh_interval_ms" value={inspect(@widget.refresh_interval_ms)} />
        <.kv label="last_updated_at" value={format_time(@widget.last_updated_at)} />
      </div>

      <div class="mt-3 flex flex-wrap items-center gap-1.5">
        <span class="text-[10px] font-mono uppercase tracking-[0.22em] text-slate-500">capabilities</span>
        <span
          :for={cap <- @widget.capabilities}
          class="inline-flex items-center gap-1 rounded-md border border-cyan-500/40 bg-cyan-500/10 px-1.5 py-0.5 text-[10px] font-mono uppercase tracking-[0.18em] text-cyan-200"
        >
          {cap}
        </span>
        <span :if={@widget.capabilities == []} class="text-[10px] font-mono uppercase tracking-[0.18em] text-slate-500">
          none declared
        </span>
      </div>

      <div :if={@widget.params != %{}} class="mt-3">
        <p class="text-[10px] font-mono uppercase tracking-[0.22em] text-slate-500">params</p>
        <pre class="mt-1 max-h-32 overflow-auto whitespace-pre-wrap break-words rounded-md border border-slate-800/60 bg-slate-950/60 p-2 font-mono text-[11px] text-slate-300">{inspect(@widget.params, pretty: true, limit: 5)}</pre>
      </div>

      <div
        :if={@widget.error || @widget.errors != []}
        class="mt-3 rounded-md border border-rose-500/40 bg-rose-500/10 px-3 py-2 text-xs text-rose-200"
      >
        <p class="text-[10px] font-mono uppercase tracking-[0.22em] text-rose-300">errors</p>
        <pre class="mt-1 whitespace-pre-wrap break-words font-mono text-[11px]">{inspect(@widget.error || @widget.errors, limit: 5)}</pre>
      </div>

      <div class="mt-3">
        <p class="text-[10px] font-mono uppercase tracking-[0.22em] text-slate-500">payload digest</p>
        <pre class="mt-1 max-h-40 overflow-auto whitespace-pre-wrap break-words rounded-md border border-slate-800/60 bg-slate-950/60 p-2 font-mono text-[11px] text-slate-300">{inspect_payload(@widget.payload)}</pre>
      </div>

      <:footer>
        <ProvenanceFooter.provenance_footer provenance={@widget.provenance} />
      </:footer>
    </Panel.prismatic_panel>

    <div
      :if={is_nil(@widget)}
      class="rounded-xl border border-dashed border-slate-800/80 bg-slate-950/40 px-4 py-6 text-center text-[11px] font-mono uppercase tracking-[0.22em] text-slate-500"
    >
      no widget selected
    </div>
    """
  end

  attr :label, :string, required: true
  attr :value, :string, required: true

  defp kv(assigns) do
    ~H"""
    <div class="flex flex-col gap-0.5">
      <span class="text-[10px] font-mono uppercase tracking-[0.22em] text-slate-500">{@label}</span>
      <span class="font-mono text-xs text-slate-200">{@value}</span>
    </div>
    """
  end

  defp confidence_label(nil), do: "—"

  defp confidence_label(value) when is_number(value), do: "#{trunc(value * 100)}%"

  defp format_time(nil), do: "—"

  defp format_time(%DateTime{} = dt) do
    dt
    |> DateTime.truncate(:second)
    |> Calendar.strftime("%H:%M:%S")
  end

  defp format_time(_), do: "—"

  defp inspect_payload(nil), do: "nil"

  defp inspect_payload(payload) do
    payload
    |> inspect(pretty: true, limit: 10, printable_limit: 256)
  end

  @doc false
  def _silence_unused_alias, do: WidgetContract
end
