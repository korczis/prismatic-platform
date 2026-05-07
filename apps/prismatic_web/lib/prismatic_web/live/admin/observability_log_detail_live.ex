defmodule PrismaticWeb.Admin.ObservabilityLogDetailLive do
  @moduledoc """
  Single observability event detail view.

    * Canonical fields (timestamp / level / module / function / line)
    * Full metadata JSON
    * Stacktrace if present
    * Correlated event timelines:
      - same `request_id`
      - same `trace_id`
      - same `fingerprint`
    * Autoheal classification panel with remediation hint
    * Raw JSON (copy-friendly)

  Mounted at `/admin/observability/logs/:id`.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Observability.AutohealBridge
  alias Prismatic.Observability.LogEvent
  alias Prismatic.Observability.Queries

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    repo = Prismatic.Repo

    case Queries.get(repo, id) do
      %LogEvent{} = event ->
        # Each `Queries.*` call passes the repo as the FIRST arg
        # explicitly. `Queries` defines `correlated_by_request/3`
        # with `repo \\ Prismatic.Repo`; calling arity-2
        # (`correlated_by_request(request_id, 50)`) routes the
        # request_id binary into the repo slot and `50` into the
        # `is_binary(request_id)` guard, raising FunctionClauseError.
        related_request =
          if event.request_id, do: Queries.correlated_by_request(repo, event.request_id, 50), else: []

        related_trace =
          if event.trace_id, do: Queries.correlated_by_trace(repo, event.trace_id, 50), else: []

        cluster =
          if event.fingerprint do
            Queries.fingerprint_cluster(repo, event.fingerprint, 10)
          else
            %{count: 0, sample: []}
          end

        autoheal =
          if event.fingerprint, do: AutohealBridge.inspect_fingerprint(repo, event.fingerprint)

        {:ok,
         socket
         |> assign(:event, event)
         |> assign(:related_request, related_request)
         |> assign(:related_trace, related_trace)
         |> assign(:cluster, cluster)
         |> assign(:autoheal, autoheal)
         |> assign(:page_title, "Event #{String.slice(id, 0, 8)}…")}

      nil ->
        {:ok,
         socket
         |> put_flash(:error, "Event not found.")
         |> push_navigate(to: "/admin/observability/logs")}
    end
  end

  defp pretty_json(value) do
    Jason.encode!(value, pretty: true)
  rescue
    _ -> inspect(value, pretty: true, limit: :infinity)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-gray-100">
      <div class="max-w-screen-2xl mx-auto px-4 py-4 space-y-4">
        <header class="flex items-center justify-between">
          <div>
            <a href="/admin/observability/logs" class="text-sm text-cyan-400 hover:underline">← Back to logs</a>
            <h1 class="text-xl font-semibold mt-1">{@event.message}</h1>
            <p class="text-xs text-gray-400">
              {DateTime.to_iso8601(@event.timestamp)} · <span class="uppercase">{@event.level}</span>
              · {@event.subsystem || @event.app || "-"} ·
              fp={@event.fingerprint}
            </p>
          </div>
          <%= if @event.autoheal_candidate do %>
            <span class="px-3 py-1 rounded-md bg-amber-700 text-amber-50 text-sm">
              autoheal candidate · severity {@event.severity_score}/100
            </span>
          <% end %>
        </header>

        <section class="bg-gray-900 rounded-lg border border-gray-800 p-4">
          <h2 class="text-sm font-semibold text-gray-300 mb-2">Canonical fields</h2>
          <dl class="grid grid-cols-2 md:grid-cols-4 gap-2 text-xs font-mono">
            <%= for {label, value} <- canonical_pairs(@event) do %>
              <div>
                <dt class="text-gray-500">{label}</dt>
                <dd class="text-gray-100 break-all">{value || "—"}</dd>
              </div>
            <% end %>
          </dl>
        </section>

        <%= if @autoheal do %>
          <section class="bg-amber-950/40 rounded-lg border border-amber-700/40 p-4">
            <h2 class="text-sm font-semibold text-amber-200 mb-2">Autoheal analysis</h2>
            <p class="text-sm text-amber-100 mb-2">{@autoheal.remediation_hint.summary}</p>
            <ul class="text-xs text-amber-100 list-disc ml-5 space-y-1">
              <li>classification: <span class="font-mono">{@autoheal.classification}</span></li>
              <li>
                recurring: <span class="font-mono">{@autoheal.recurring}</span>
                ({@autoheal.how_often} occurrences since {DateTime.to_iso8601(@autoheal.since_when || @event.timestamp)})
              </li>
              <li>worsening: <span class="font-mono">{@autoheal.worsening}</span></li>
              <%= if @autoheal.remediation_hint.actions != [] do %>
                <li>
                  suggested actions:
                  <ul class="list-disc ml-5 mt-1">
                    <%= for a <- @autoheal.remediation_hint.actions do %>
                      <li>{a}</li>
                    <% end %>
                  </ul>
                </li>
              <% end %>
              <%= if @autoheal.remediation_hint.files != [] do %>
                <li>
                  likely files: <span class="font-mono break-all">{Enum.join(@autoheal.remediation_hint.files, ", ")}</span>
                </li>
              <% end %>
            </ul>
          </section>
        <% end %>

        <section class="bg-gray-900 rounded-lg border border-gray-800 p-4">
          <h2 class="text-sm font-semibold text-gray-300 mb-2">Metadata</h2>
          <pre class="text-xs font-mono bg-gray-950 rounded p-3 overflow-x-auto"><%= pretty_json(@event.metadata || %{}) %></pre>
        </section>

        <section class="bg-gray-900 rounded-lg border border-gray-800 p-4">
          <h2 class="text-sm font-semibold text-gray-300 mb-2">Raw JSON</h2>
          <pre class="text-xs font-mono bg-gray-950 rounded p-3 overflow-x-auto"><%= pretty_json(LogEvent.to_map(@event)) %></pre>
        </section>

        <%= if @cluster.count > 1 do %>
          <section class="bg-gray-900 rounded-lg border border-gray-800 p-4">
            <h2 class="text-sm font-semibold text-gray-300 mb-2">
              Fingerprint cluster — {@cluster.count} occurrences
            </h2>
            <ul class="text-xs font-mono space-y-1 max-h-64 overflow-y-auto">
              <%= for ev <- @cluster.sample do %>
                <li class="text-gray-300">
                  {DateTime.to_iso8601(ev.timestamp)} · <span class="uppercase">{ev.level}</span>
                  · {ev.subsystem || "-"} ·
                  <a class="text-cyan-400 hover:underline" href={"/admin/observability/logs/#{ev.id}"}>
                    {String.slice(ev.message || "", 0, 80)}
                  </a>
                </li>
              <% end %>
            </ul>
          </section>
        <% end %>

        <%= if @related_request != [] do %>
          <section class="bg-gray-900 rounded-lg border border-gray-800 p-4">
            <h2 class="text-sm font-semibold text-gray-300 mb-2">
              Same request — {length(@related_request)} events
            </h2>
            <ul class="text-xs font-mono space-y-1 max-h-64 overflow-y-auto">
              <%= for ev <- @related_request do %>
                <li class={"text-gray-300 " <> if(ev.id == @event.id, do: "bg-cyan-900/40 -mx-2 px-2", else: "")}>
                  {DateTime.to_iso8601(ev.timestamp)} · <span class="uppercase">{ev.level}</span>
                  ·
                  <a class="text-cyan-400 hover:underline" href={"/admin/observability/logs/#{ev.id}"}>
                    {String.slice(ev.message || "", 0, 80)}
                  </a>
                </li>
              <% end %>
            </ul>
          </section>
        <% end %>

        <%= if @related_trace != [] do %>
          <section class="bg-gray-900 rounded-lg border border-gray-800 p-4">
            <h2 class="text-sm font-semibold text-gray-300 mb-2">
              Same trace — {length(@related_trace)} events
            </h2>
            <ul class="text-xs font-mono space-y-1 max-h-64 overflow-y-auto">
              <%= for ev <- @related_trace do %>
                <li class="text-gray-300">
                  {DateTime.to_iso8601(ev.timestamp)} · <span class="uppercase">{ev.level}</span>
                  ·
                  <a class="text-cyan-400 hover:underline" href={"/admin/observability/logs/#{ev.id}"}>
                    {String.slice(ev.message || "", 0, 80)}
                  </a>
                </li>
              <% end %>
            </ul>
          </section>
        <% end %>
      </div>
    </div>
    """
  end

  defp canonical_pairs(%LogEvent{} = e) do
    [
      {"timestamp", e.timestamp && DateTime.to_iso8601(e.timestamp)},
      {"level", e.level},
      {"event_type", e.event_type},
      {"kind", e.kind},
      {"app", e.app},
      {"subsystem", e.subsystem},
      {"module", e.module},
      {"function", e.function},
      {"line", e.line},
      {"node", e.node},
      {"hostname", e.hostname},
      {"pid", e.pid},
      {"request_id", e.request_id},
      {"trace_id", e.trace_id},
      {"span_id", e.span_id},
      {"session_id", e.session_id},
      {"user_id", e.user_id},
      {"case_id", e.case_id},
      {"entity_id", e.entity_id},
      {"liveview", e.liveview},
      {"route", e.route},
      {"method", e.method},
      {"status", e.status},
      {"duration_ms", e.duration_ms},
      {"fingerprint", e.fingerprint},
      {"severity", e.severity_score},
      {"autoheal_candidate", e.autoheal_candidate}
    ]
  end
end
