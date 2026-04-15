defmodule PrismaticWeb.Components.DD.RiskConsole.Feed do
  @moduledoc """
  "LIVE RISK FEED" column for the M&A Risk Intelligence Console.

  Renders a vertical timeline of risk events with severity tints, timestamps
  and optional source attribution. Designed to be fed from a PubSub stream
  in a LiveView (pass events as a list in `assigns.events`).

  Two components:

    * `risk_feed/1` — full panel (header + scrollable list)
    * `risk_event/1` — single entry (exposed for custom compositions)
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.RiskConsole.Helpers

  @doc """
  Full "LIVE RISK FEED" panel with a list of events.

  ## Attributes

    * `:title` — panel header, default `"LIVE RISK FEED"`
    * `:events` — list of event maps. Each map expects:
      - `:id` (string, required — used as DOM id + list key)
      - `:headline` (string, required)
      - `:severity` (severity atom, default `:info`)
      - `:timestamp` (string, already formatted for display)
      - `:source` (string, optional — e.g. `"OSINT Graph"`)
      - `:detail` (string, optional — second line)
    * `:empty_label` — string rendered when `events == []`
    * `:max_height_class` — Tailwind class controlling scroll height
      (default `"max-h-[520px]"`)

  ## Example

      <.risk_feed events={[
        %{
          id: "evt-1",
          headline: "UBO chain detected with 3 offshore hops",
          severity: :critical,
          timestamp: "14:22:08",
          source: "OSINT Graph",
          detail: "BVI → Cayman → Luxembourg → CZ"
        },
        %{
          id: "evt-2",
          headline: "Court case linked to 2nd-degree UBO",
          severity: :high,
          timestamp: "14:19:44",
          source: "Justice.cz"
        }
      ]} />
  """
  attr :title, :string, default: "LIVE RISK FEED"
  attr :events, :list, default: []
  attr :empty_label, :string, default: "No risk events in window"
  attr :max_height_class, :string, default: "max-h-[520px]"
  attr :class, :string, default: ""

  @spec risk_feed(map()) :: Phoenix.LiveView.Rendered.t()
  def risk_feed(assigns) do
    ~H"""
    <section class={[
      "bg-gray-950 border border-white/5 rounded-lg shadow-sm",
      @class
    ]}>
      <header class="flex items-center justify-between px-5 py-3 border-b border-white/5">
        <div class="flex items-center gap-2">
          <span class="relative flex h-2 w-2">
            <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-red-500 opacity-75"></span>
            <span class="relative inline-flex rounded-full h-2 w-2 bg-red-500"></span>
          </span>
          <h3 class="text-xs font-bold uppercase tracking-widest text-gray-200">
            {@title}
          </h3>
        </div>
        <span class="text-xs text-gray-500 tabular-nums">
          {length(@events)} events
        </span>
      </header>

      <ul
        id="risk-feed-list"
        class={["divide-y divide-white/5 overflow-y-auto", @max_height_class]}
      >
        <li
          :if={@events == []}
          class="px-5 py-6 text-center text-xs text-gray-500 italic"
        >
          {@empty_label}
        </li>
        <.risk_event :for={event <- @events} {event} />
      </ul>
    </section>
    """
  end

  @doc """
  Single entry in the risk feed. Exposed so LiveViews can render one-off
  events outside the grouped `risk_feed/1` panel.

  ## Example

      <.risk_event
        id="evt-1"
        headline="UBO chain detected"
        severity={:critical}
        timestamp="14:22:08"
        source="OSINT Graph"
      />
  """
  attr :id, :string, required: true
  attr :headline, :string, required: true
  attr :severity, :atom, default: :info
  attr :timestamp, :string, default: nil
  attr :source, :string, default: nil
  attr :detail, :string, default: nil
  attr :class, :string, default: ""

  @spec risk_event(map()) :: Phoenix.LiveView.Rendered.t()
  def risk_event(assigns) do
    ~H"""
    <li id={@id} class={["px-5 py-3 hover:bg-white/[0.02] transition-colors", @class]}>
      <div class="flex items-start gap-3">
        <span class={[
          "mt-1.5 h-2 w-2 rounded-full flex-shrink-0",
          severity_bar_class(@severity)
        ]}>
        </span>
        <div class="flex-1 min-w-0">
          <div class="flex items-center justify-between gap-2">
            <p class="text-sm font-semibold text-gray-100 truncate">
              {@headline}
            </p>
            <span
              :if={@timestamp}
              class="text-[10px] font-mono tabular-nums text-gray-500 flex-shrink-0"
            >
              {@timestamp}
            </span>
          </div>
          <p :if={@detail} class="text-xs text-gray-400 mt-0.5 truncate">
            {@detail}
          </p>
          <div class="flex items-center gap-2 mt-1">
            <span class={[
              "text-[10px] font-bold uppercase tracking-wider",
              severity_text_class(@severity)
            ]}>
              {severity_label(@severity)}
            </span>
            <span
              :if={@source}
              class="text-[10px] text-gray-500 truncate"
            >
              · {@source}
            </span>
          </div>
        </div>
      </div>
    </li>
    """
  end
end
