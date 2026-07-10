# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component
defmodule PrismaticWeb.Components.PrismaticUI.InteractionLog do
  @moduledoc """
  Compact ledger of recent `InteractionEvent` items.

  The runtime LiveView pushes new events to the head of its
  `:event_log` assign; this component renders the visible window
  (default: 10 most recent) with timestamps and event types.
  """
  use Phoenix.Component

  alias Prismatic.PrismaticUI.InteractionEvent
  alias PrismaticWeb.Components.PrismaticUI.Panel

  attr :events, :list, required: true
  attr :limit, :integer, default: 10
  attr :title, :string, default: "Interaction log"
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders a tailing log of interaction events."
  def interaction_log(assigns) do
    visible = Enum.take(assigns.events, assigns.limit)
    assigns = assign(assigns, :visible, visible)

    ~H"""
    <Panel.prismatic_panel
      id="prismatic-interaction-log"
      title={@title}
      subtitle="Recent runtime interactions"
      eyebrow="event log"
      variant={:graph}
      size={:compact}
      empty={@visible == []}
      empty_message="No interactions yet."
      class={@class}
    >
      <ol class="flex flex-col gap-1.5">
        <li
          :for={event <- @visible}
          class="flex items-start justify-between gap-3 rounded-md border border-slate-800/60 bg-slate-950/40 px-2.5 py-1.5"
          data-prismatic-event-id={event.id}
        >
          <div class="flex flex-col">
            <span class="text-[10px] font-mono uppercase tracking-[0.22em] text-slate-500">
              {event_label(event.event_type)}
            </span>
            <span class="text-xs text-slate-200">
              {event.widget_id}
            </span>
            <span :if={event.payload != %{}} class="font-mono text-[10px] text-slate-500">
              {inspect_payload(event.payload)}
            </span>
          </div>
          <span class="shrink-0 font-mono text-[10px] uppercase tracking-[0.18em] text-slate-500">
            {format_time(event.timestamp)}
          </span>
        </li>
      </ol>
    </Panel.prismatic_panel>
    """
  end

  defp event_label(event_type) do
    event_type
    |> Atom.to_string()
    |> String.replace("_", " ")
  end

  defp inspect_payload(payload) do
    payload
    |> inspect(limit: 5, printable_limit: 64)
    |> truncate(80)
  end

  defp format_time(%DateTime{} = dt) do
    dt
    |> DateTime.truncate(:second)
    |> Calendar.strftime("%H:%M:%S")
  end

  defp format_time(_), do: "—"

  defp truncate(str, len) when byte_size(str) <= len, do: str
  defp truncate(str, len), do: String.slice(str, 0, len - 1) <> "…"

  @doc false
  def _interaction_event_alias_silencer, do: InteractionEvent
end
