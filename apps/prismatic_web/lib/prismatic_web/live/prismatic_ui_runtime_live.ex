# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by LiveView mount tests
# OTEL:NO_LOGGING_OK - UI surface, telemetry comes via adapters
defmodule PrismaticWeb.PrismaticUIRuntimeLive do
  @moduledoc """
  Prismatic Visual Runtime — the substrate page for the dynamic widget
  system.

  This LiveView mounts a non-blocking initial snapshot of all
  foundational widgets via `Prismatic.PrismaticUI.WidgetRegistry`,
  schedules a periodic refresh while `auto_refresh?` is on, and routes
  user interactions (refresh, inspect, select, filter, metric select)
  back into the registry.

  Each interaction is materialised as an `InteractionEvent` and pushed
  to the head of `:event_log`. Provenance is exposed verbatim on each
  panel — demo fallback is never hidden.
  """
  use PrismaticWeb, :live_view

  alias Prismatic.PrismaticUI.{InteractionEvent, WidgetContract, WidgetRegistry}

  alias PrismaticWeb.Components.PrismaticUI.{
    DynamicShell,
    InteractionLog,
    WidgetGrid,
    WidgetInspector
  }

  @default_refresh_ms 5_000
  @event_log_limit 50

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Prismatic · Runtime")
      |> assign(:filters, %{})
      |> assign(:selected_widget_id, nil)
      |> assign(:event_log, [])
      |> assign(:auto_refresh?, true)
      |> assign(:refresh_interval_ms, @default_refresh_ms)
      |> assign(:loading_widget_ids, [])
      |> assign(:error_messages, [])
      |> assign(:group_by_family, false)
      |> load_widgets()

    if connected?(socket) do
      Process.send_after(self(), :refresh_tick, @default_refresh_ms)
    end

    {:ok, socket}
  end

  @impl true
  def handle_event("refresh_widget", %{"widget-id" => id}, socket) do
    widget_id = String.to_existing_atom(id)

    socket =
      socket
      |> assign(:loading_widget_ids, [widget_id | socket.assigns.loading_widget_ids])
      |> refresh_one(widget_id)
      |> log_event(%{widget_id: widget_id, event_type: :refresh})

    {:noreply, socket}
  rescue
    ArgumentError -> {:noreply, log_error(socket, "unknown widget id: #{id}")}
  end

  def handle_event("refresh_all", _params, socket) do
    socket =
      socket
      |> load_widgets()
      |> log_event(%{widget_id: :all, event_type: :refresh_all})

    {:noreply, socket}
  end

  def handle_event("select_widget", %{"widget-id" => id}, socket) do
    widget_id = String.to_existing_atom(id)
    socket = socket |> assign(:selected_widget_id, widget_id) |> log_event(%{widget_id: widget_id, event_type: :select})
    {:noreply, socket}
  rescue
    ArgumentError -> {:noreply, log_error(socket, "unknown widget id: #{id}")}
  end

  def handle_event("inspect_widget", %{"widget-id" => id}, socket) do
    widget_id = String.to_existing_atom(id)

    socket =
      socket |> assign(:selected_widget_id, widget_id) |> log_event(%{widget_id: widget_id, event_type: :inspect})

    {:noreply, socket}
  rescue
    ArgumentError -> {:noreply, log_error(socket, "unknown widget id: #{id}")}
  end

  def handle_event("pin_widget", %{"widget-id" => id}, socket) do
    widget_id = safe_atom(id)
    {:noreply, log_event(socket, %{widget_id: widget_id || id, event_type: :pin})}
  end

  def handle_event("close_inspector", _params, socket) do
    {:noreply, assign(socket, :selected_widget_id, nil)}
  end

  def handle_event("toggle_auto_refresh", _params, socket) do
    new_state = !socket.assigns.auto_refresh?

    socket =
      socket
      |> assign(:auto_refresh?, new_state)
      |> log_event(%{
        widget_id: :runtime,
        event_type: if(new_state, do: :resume_refresh, else: :pause_refresh)
      })

    if new_state and connected?(socket) do
      Process.send_after(self(), :refresh_tick, socket.assigns.refresh_interval_ms)
    end

    {:noreply, socket}
  end

  def handle_event("set_filter", %{"key" => key, "value" => value}, socket) do
    filters = Map.put(socket.assigns.filters, parse_filter_key(key), parse_filter_value(value))

    socket =
      socket
      |> assign(:filters, filters)
      |> load_widgets()
      |> log_event(%{
        widget_id: :runtime,
        event_type: :filter,
        payload: %{key: key, value: value}
      })

    {:noreply, socket}
  end

  def handle_event("clear_filter", %{"key" => key}, socket) do
    filters = Map.delete(socket.assigns.filters, parse_filter_key(key))

    socket =
      socket
      |> assign(:filters, filters)
      |> load_widgets()

    {:noreply, socket}
  end

  def handle_event("toggle_group_by_family", _params, socket) do
    {:noreply, update(socket, :group_by_family, &(!&1))}
  end

  def handle_event("metric_select", %{"widget-id" => widget_id, "metric-key" => metric_key}, socket) do
    {:noreply,
     log_event(socket, %{
       widget_id: safe_atom(widget_id) || widget_id,
       event_type: :metric_select,
       payload: %{metric_key: metric_key}
     })}
  end

  def handle_event(_unknown, _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_tick, socket) do
    if socket.assigns.auto_refresh? do
      socket = load_widgets(socket)

      if connected?(socket) do
        Process.send_after(self(), :refresh_tick, socket.assigns.refresh_interval_ms)
      end

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # ---------------------------------------------------------------------------
  # Render
  # ---------------------------------------------------------------------------

  @impl true
  def render(assigns) do
    ~H"""
    <DynamicShell.dynamic_shell
      title="Prismatic · Runtime"
      subtitle="Live widget substrate · adapter-backed · provenance-tracked"
      eyebrow="PRISMATIC · COGNITIVE OS"
      variant={:graph}
      runtime_status={runtime_status(@error_messages, @auto_refresh?)}
      auto_refresh?={@auto_refresh?}
      refresh_interval_ms={@refresh_interval_ms}
      last_refreshed_at={@last_refreshed_at}
      source_health={@source_health}
      active_filters={Map.to_list(@filters)}
    >
      <:actions>
        <button
          type="button"
          phx-click="refresh_all"
          class="inline-flex items-center gap-1.5 rounded-full border border-cyan-500/40 bg-cyan-500/10 px-2.5 py-1 text-[10px] font-mono uppercase tracking-[0.18em] text-cyan-200 hover:bg-cyan-500/15"
        >
          refresh · all
        </button>
        <button
          type="button"
          phx-click="toggle_group_by_family"
          class="inline-flex items-center gap-1.5 rounded-full border border-slate-700/80 bg-slate-900/60 px-2.5 py-1 text-[10px] font-mono uppercase tracking-[0.18em] text-slate-300 hover:bg-slate-900/80"
        >
          {if @group_by_family, do: "grouped", else: "flat"}
        </button>
      </:actions>

      <.filter_bar filters={@filters} />

      <div
        :if={@error_messages != []}
        class="rounded-md border border-rose-500/40 bg-rose-500/10 px-3 py-2 text-xs text-rose-200"
      >
        <p class="text-[10px] font-mono uppercase tracking-[0.22em] text-rose-300">runtime errors</p>
        <ul class="mt-1 space-y-0.5">
          <li :for={msg <- @error_messages} class="font-mono text-[11px]">{msg}</li>
        </ul>
      </div>

      <div class="grid grid-cols-1 gap-6 xl:grid-cols-[1fr_22rem]">
        <WidgetGrid.widget_grid
          widgets={@widgets}
          selected_widget_id={@selected_widget_id}
          loading_widget_ids={@loading_widget_ids}
          compact={false}
          group_by_family={@group_by_family}
          columns={2}
        />

        <aside class="flex flex-col gap-4">
          <WidgetInspector.widget_inspector widget={selected_widget(@widgets, @selected_widget_id)} />
          <InteractionLog.interaction_log events={@event_log} limit={10} />
        </aside>
      </div>
    </DynamicShell.dynamic_shell>
    """
  end

  attr :filters, :map, required: true

  defp filter_bar(assigns) do
    families = Prismatic.PrismaticUI.WidgetContract.families()
    assigns = assign(assigns, :families, families)

    ~H"""
    <div class="flex flex-wrap items-center gap-2">
      <span class="text-[10px] font-mono uppercase tracking-[0.22em] text-slate-500">
        filter · family
      </span>
      <button
        :for={family <- @families}
        type="button"
        phx-click="set_filter"
        phx-value-key="family"
        phx-value-value={to_string(family)}
        class={[
          "rounded-md border px-2 py-0.5 text-[10px] font-mono uppercase tracking-[0.18em] transition",
          if(Map.get(@filters, :family) == family,
            do: "border-cyan-500/60 bg-cyan-500/15 text-cyan-100",
            else: "border-slate-700/80 bg-slate-900/60 text-slate-300 hover:bg-slate-900/80"
          )
        ]}
      >
        {family}
      </button>
      <span class="ml-3 text-[10px] font-mono uppercase tracking-[0.22em] text-slate-500">
        only
      </span>
      <button
        type="button"
        phx-click="set_filter"
        phx-value-key="demo?"
        phx-value-value="false"
        class={[
          "rounded-md border px-2 py-0.5 text-[10px] font-mono uppercase tracking-[0.18em] transition",
          if(Map.get(@filters, :demo?) == false,
            do: "border-emerald-500/60 bg-emerald-500/15 text-emerald-100",
            else: "border-slate-700/80 bg-slate-900/60 text-slate-300 hover:bg-slate-900/80"
          )
        ]}
      >
        real
      </button>
      <button
        type="button"
        phx-click="set_filter"
        phx-value-key="demo?"
        phx-value-value="true"
        class={[
          "rounded-md border px-2 py-0.5 text-[10px] font-mono uppercase tracking-[0.18em] transition",
          if(Map.get(@filters, :demo?) == true,
            do: "border-amber-500/60 bg-amber-500/15 text-amber-100",
            else: "border-slate-700/80 bg-slate-900/60 text-slate-300 hover:bg-slate-900/80"
          )
        ]}
      >
        demo
      </button>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Data helpers
  # ---------------------------------------------------------------------------

  defp load_widgets(socket) do
    widgets = WidgetRegistry.list_widgets(socket.assigns.filters)
    source_health = WidgetRegistry.source_health()

    socket
    |> assign(:widgets, widgets)
    |> assign(:source_health, source_health)
    |> assign(:last_refreshed_at, DateTime.utc_now())
    |> assign(:loading_widget_ids, [])
  end

  defp refresh_one(socket, widget_id) do
    case WidgetRegistry.refresh_widget(widget_id) do
      {:ok, %WidgetContract{} = contract} ->
        widgets =
          Enum.map(socket.assigns.widgets, fn w ->
            if w.id == widget_id, do: contract, else: w
          end)

        socket
        |> assign(:widgets, widgets)
        |> assign(:loading_widget_ids, List.delete(socket.assigns.loading_widget_ids, widget_id))
        |> assign(:last_refreshed_at, DateTime.utc_now())

      {:error, reason} ->
        log_error(socket, "refresh failed for #{widget_id}: #{inspect(reason)}")
    end
  end

  defp log_event(socket, attrs) do
    event = InteractionEvent.new(attrs)
    new_log = [event | socket.assigns.event_log] |> Enum.take(@event_log_limit)
    assign(socket, :event_log, new_log)
  end

  defp log_error(socket, message) do
    assign(socket, :error_messages, [message | socket.assigns.error_messages] |> Enum.take(5))
  end

  defp selected_widget(_widgets, nil), do: nil

  defp selected_widget(widgets, id) do
    Enum.find(widgets, &(&1.id == id))
  end

  defp runtime_status(error_messages, _auto_refresh?) when error_messages != [], do: :degraded
  defp runtime_status(_, true), do: :ok
  defp runtime_status(_, false), do: :paused

  defp parse_filter_key("family"), do: :family
  defp parse_filter_key("status"), do: :status
  defp parse_filter_key("demo?"), do: :demo?
  defp parse_filter_key("source_type"), do: :source_type
  # ZERO doctrine: never create atoms from arbitrary strings — atom table
  # exhaustion is a DoS vector. Unknown filter keys fall through to
  # `safe_atom/1` (uses `String.to_existing_atom`) and degrade to :unknown
  # rather than minting a new atom.
  defp parse_filter_key(other) when is_binary(other), do: safe_atom(other) || :unknown
  defp parse_filter_key(_), do: :unknown

  defp parse_filter_value("true"), do: true
  defp parse_filter_value("false"), do: false

  defp parse_filter_value(value) when is_binary(value) do
    case safe_atom(value) do
      nil -> value
      atom -> atom
    end
  end

  defp parse_filter_value(other), do: other

  defp safe_atom(str) when is_binary(str) do
    String.to_existing_atom(str)
  rescue
    ArgumentError -> nil
  end

  defp safe_atom(_), do: nil
end
