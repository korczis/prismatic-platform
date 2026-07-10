# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component
defmodule PrismaticWeb.Components.PrismaticUI.ProvenanceFooter do
  @moduledoc """
  Small footer strip surfacing where a widget's payload came from.

  Renders one of:

    * `REAL`, `TELEMETRY`, `MCP`, `GRAPH`, `AGENT`, `QUALITY`,
      `SIMULATION`, `EVIDENCE`, `RUNTIME` for live sources
    * `DEMO FALLBACK` for any contract whose provenance has `demo? = true`

  Plus confidence (0..1) and the generated-at timestamp.
  """
  use Phoenix.Component

  alias Prismatic.PrismaticUI.Provenance

  attr :provenance, :any, default: nil, doc: "Provenance struct or nil."
  attr :compact, :boolean, default: false
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders a provenance footer."
  def provenance_footer(assigns) do
    ~H"""
    <div
      data-prismatic-provenance-footer
      data-demo={demo_attr(@provenance)}
      class={[
        "flex flex-wrap items-center justify-between gap-2 border-t pt-2 text-[10px] font-mono uppercase tracking-[0.18em]",
        footer_border(@provenance),
        @class
      ]}
      {@rest}
    >
      <div class="flex items-center gap-2">
        <span class={[
          "inline-flex items-center gap-1 rounded-md border px-1.5 py-0.5",
          label_class(@provenance)
        ]}>
          <span class={["h-1 w-1 rounded-full", label_dot(@provenance)]} />
          {ui_label(@provenance)}
        </span>
        <span :if={@provenance && @provenance.source_label} class="text-slate-500">
          {truncate(@provenance.source_label, 48)}
        </span>
      </div>

      <div class="flex items-center gap-3 text-slate-500">
        <span :if={@provenance}>
          conf · {confidence_pct(@provenance.confidence)}%
        </span>
        <span :if={@provenance && @provenance.generated_at}>
          {format_time(@provenance.generated_at)}
        </span>
      </div>
    </div>
    """
  end

  defp ui_label(nil), do: "UNKNOWN"
  defp ui_label(%Provenance{} = prov), do: Provenance.ui_label(prov)

  defp demo_attr(nil), do: "true"
  defp demo_attr(%Provenance{demo?: demo}), do: to_string(demo)

  defp footer_border(nil), do: "border-slate-800/60"

  defp footer_border(%Provenance{demo?: true}), do: "border-amber-500/30"
  defp footer_border(_), do: "border-slate-800/60"

  defp label_class(nil), do: "border-slate-700/80 bg-slate-900/60 text-slate-400"

  defp label_class(%Provenance{demo?: true}), do: "border-amber-500/40 bg-amber-500/15 text-amber-200"

  defp label_class(%Provenance{source_type: type}) do
    case type do
      :runtime -> "border-emerald-500/40 bg-emerald-500/10 text-emerald-200"
      :telemetry -> "border-cyan-500/40 bg-cyan-500/10 text-cyan-200"
      :mcp -> "border-indigo-500/40 bg-indigo-500/10 text-indigo-200"
      :agent -> "border-violet-500/40 bg-violet-500/10 text-violet-200"
      :graph -> "border-fuchsia-500/40 bg-fuchsia-500/10 text-fuchsia-200"
      :quality -> "border-emerald-500/40 bg-emerald-500/10 text-emerald-200"
      :simulation -> "border-rose-500/40 bg-rose-500/10 text-rose-200"
      :evidence -> "border-amber-500/40 bg-amber-500/10 text-amber-200"
      _ -> "border-slate-700/80 bg-slate-900/60 text-slate-400"
    end
  end

  defp label_dot(nil), do: "bg-slate-500"
  defp label_dot(%Provenance{demo?: true}), do: "bg-amber-400"

  defp label_dot(%Provenance{source_type: type}) do
    case type do
      :runtime -> "bg-emerald-400"
      :telemetry -> "bg-cyan-400"
      :mcp -> "bg-indigo-400"
      :agent -> "bg-violet-400"
      :graph -> "bg-fuchsia-400"
      :quality -> "bg-emerald-400"
      :simulation -> "bg-rose-400"
      :evidence -> "bg-amber-400"
      _ -> "bg-slate-400"
    end
  end

  defp confidence_pct(nil), do: "0"
  defp confidence_pct(value) when is_number(value), do: trunc(value * 100)

  defp format_time(%DateTime{} = dt) do
    dt
    |> DateTime.truncate(:second)
    |> Calendar.strftime("%H:%M:%S")
  end

  defp format_time(_), do: "—"

  defp truncate(str, len) when byte_size(str) <= len, do: str

  defp truncate(str, len) do
    String.slice(str, 0, len - 1) <> "…"
  end
end
