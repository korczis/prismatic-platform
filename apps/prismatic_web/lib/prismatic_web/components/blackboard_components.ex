defmodule PrismaticWeb.Components.BlackboardComponents do
  @moduledoc """
  Reusable UI primitives for the Blackboard subsystem.

  All components follow the platform's Tailwind+Flowbite dark-mode convention
  (`bg-gray-950`/`text-white`/`border-white/5`). No inline styles, no custom CSS.

  Components:
    - `entry_card/1` — single Entry summary
    - `board_health_badge/1` — colored badge by health score / status
    - `provenance_badge/1` — agent/human/system pill
    - `confidence_meter/1` — float-to-bar visualization
    - `timeline_event/1` — append-only event row
    - `conflict_panel/1` — side-by-side conflict view
    - `entry_type_badge/1` — colored chip per entry type
    - `empty_state/1` — graceful no-data state
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  alias Prismatic.Blackboard.{Board, Entry, Event, Snapshot}

  attr :entry, Entry, required: true
  attr :class, :string, default: ""

  def entry_card(assigns) do
    ~H"""
    <article class={[
      "p-4 rounded-lg border border-white/5 bg-gray-900/60 hover:bg-gray-900/90 transition-colors",
      @class
    ]}>
      <header class="flex items-start justify-between gap-3 mb-2">
        <div class="flex items-center gap-2 min-w-0">
          <.entry_type_badge type={@entry.type} />
          <span class={status_classes(@entry.status)}>{Atom.to_string(@entry.status)}</span>
        </div>
        <.confidence_meter :if={is_float(@entry.confidence)} value={@entry.confidence} />
      </header>

      <p class="text-sm text-gray-200 mb-2 line-clamp-3">
        {entry_summary(@entry)}
      </p>

      <footer class="flex flex-wrap items-center gap-2 text-xs text-gray-400">
        <.provenance_badge provenance={@entry.provenance} />
        <time datetime={DateTime.to_iso8601(@entry.inserted_at)}>
          {Calendar.strftime(@entry.inserted_at, "%Y-%m-%d %H:%M")}
        </time>
      </footer>
    </article>
    """
  end

  attr :type, :atom, required: true

  def entry_type_badge(assigns) do
    ~H"""
    <span class={[
      "px-2 py-0.5 rounded-full text-xs font-medium",
      type_chip_classes(@type)
    ]}>
      {Atom.to_string(@type)}
    </span>
    """
  end

  attr :board, Board, required: true
  attr :snapshot, Snapshot, default: nil

  def board_health_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center gap-1 px-2.5 py-0.5 text-xs font-medium rounded-full",
      health_classes(@snapshot && @snapshot.health_score, @board.status)
    ]}>
      <span class="w-2 h-2 rounded-full bg-current"></span>
      <span>{health_label(@snapshot && @snapshot.health_score, @board.status)}</span>
    </span>
    """
  end

  attr :provenance, :map, required: true

  def provenance_badge(assigns) do
    kind = fetch_provenance(assigns.provenance, :actor_kind)
    agent_id = fetch_provenance(assigns.provenance, :agent_id)
    label = agent_id || kind || "system"
    color = provenance_color(kind)

    assigns = assigns |> assign(:label, label) |> assign(:color, color)

    ~H"""
    <span class={["inline-flex items-center gap-1 px-2 py-0.5 text-[11px] rounded-md font-medium", @color]}>
      <.icon name="hero-user-circle" class="w-3 h-3" />
      <span class="truncate max-w-[12ch]">{@label}</span>
    </span>
    """
  end

  defp fetch_provenance(provenance, atom_key) do
    Map.get(provenance, Atom.to_string(atom_key)) || Map.get(provenance, atom_key)
  end

  defp provenance_color(kind) when kind in ["agent", :agent], do: "bg-emerald-500/20 text-emerald-300"
  defp provenance_color(kind) when kind in ["human", :human], do: "bg-sky-500/20 text-sky-300"
  defp provenance_color(_), do: "bg-gray-500/20 text-gray-300"

  attr :value, :float, required: true

  def confidence_meter(assigns) do
    pct = trunc(min(max(assigns.value, 0.0), 1.0) * 100)

    color =
      cond do
        pct >= 80 -> "bg-emerald-500"
        pct >= 50 -> "bg-amber-500"
        true -> "bg-rose-500"
      end

    assigns = assign(assigns, :pct, pct) |> assign(:color, color)

    ~H"""
    <div class="flex items-center gap-1 text-[11px] text-gray-300" title={"Confidence #{@pct}%"}>
      <div class="w-12 h-1.5 bg-white/5 rounded-full overflow-hidden">
        <div class={["h-full", @color]} style={"width: #{@pct}%"}></div>
      </div>
      <span class="tabular-nums">{@pct}%</span>
    </div>
    """
  end

  attr :event, Event, required: true

  def timeline_event(assigns) do
    ~H"""
    <li class="relative pl-8 pb-4 border-l border-white/5">
      <span class={[
        "absolute -left-1.5 top-1 w-3 h-3 rounded-full",
        event_dot_color(@event.type)
      ]}>
      </span>

      <div class="flex items-start justify-between gap-3">
        <div class="min-w-0">
          <p class="text-sm text-white">
            <span class="font-medium">{format_event_type(@event.type)}</span>
            <span class="text-gray-400">— sequence #{@event.sequence}</span>
          </p>
          <p
            :if={Map.get(@event.payload, "entry_type") || Map.get(@event.payload, :entry_type)}
            class="text-xs text-gray-400 mt-0.5"
          >
            {Map.get(@event.payload, "entry_type") || Map.get(@event.payload, :entry_type)}
          </p>
        </div>
        <time
          class="text-xs text-gray-500 whitespace-nowrap"
          datetime={DateTime.to_iso8601(@event.inserted_at)}
        >
          {Calendar.strftime(@event.inserted_at, "%H:%M:%S")}
        </time>
      </div>
    </li>
    """
  end

  attr :conflict, Entry, required: true
  attr :related_entries, :list, default: []

  def conflict_panel(assigns) do
    ~H"""
    <article class="p-4 rounded-lg border border-rose-500/30 bg-rose-500/5 space-y-3">
      <header class="flex items-center justify-between gap-3">
        <div class="flex items-center gap-2">
          <.icon name="hero-exclamation-triangle" class="w-5 h-5 text-rose-400" />
          <h3 class="text-sm font-medium text-white">
            Conflict — {Map.get(@conflict.body, "kind") || "unknown"}
          </h3>
        </div>
        <span class={status_classes(@conflict.status)}>{Atom.to_string(@conflict.status)}</span>
      </header>

      <p class="text-sm text-gray-300">{Map.get(@conflict.body, "reason") || "No reason recorded."}</p>

      <div :if={@related_entries != []} class="space-y-2">
        <p class="text-xs uppercase tracking-wide text-gray-500">Involved entries</p>
        <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
          <.entry_card :for={e <- @related_entries} entry={e} class="bg-gray-900/40" />
        </div>
      </div>

      <p
        :if={Map.get(@conflict.body, "suggested_resolution")}
        class="text-xs text-gray-400 italic"
      >
        Suggested: {Map.get(@conflict.body, "suggested_resolution")}
      </p>
    </article>
    """
  end

  attr :title, :string, required: true
  attr :description, :string, default: nil
  attr :icon, :string, default: "hero-square-3-stack-3d"

  slot :action

  def empty_state(assigns) do
    ~H"""
    <div class="text-center p-8 rounded-lg border border-dashed border-white/5 bg-gray-900/40">
      <.icon name={@icon} class="w-10 h-10 mx-auto text-gray-600 mb-3" />
      <h3 class="text-sm font-medium text-white">{@title}</h3>
      <p :if={@description} class="text-xs text-gray-400 mt-1 max-w-md mx-auto">{@description}</p>
      <div :if={@action != []} class="mt-4">
        {render_slot(@action)}
      </div>
    </div>
    """
  end

  # --------------------------------------------------------------------------
  # internal helpers
  # --------------------------------------------------------------------------

  defp entry_summary(%Entry{type: :claim, body: body}) do
    Map.get(body, "statement") || Map.get(body, :statement) || "(no statement)"
  end

  defp entry_summary(%Entry{type: :evidence, body: body}) do
    Map.get(body, "summary") || Map.get(body, :summary) || "(no summary)"
  end

  defp entry_summary(%Entry{type: :hypothesis, body: body}) do
    Map.get(body, "statement") || Map.get(body, :statement) || "(no statement)"
  end

  defp entry_summary(%Entry{type: :task, body: body}) do
    Map.get(body, "title") || Map.get(body, :title) || "(no title)"
  end

  defp entry_summary(%Entry{type: :decision, body: body}) do
    Map.get(body, "verdict") || Map.get(body, :verdict) || "(no verdict)"
  end

  defp entry_summary(%Entry{type: :conflict, body: body}) do
    Map.get(body, "reason") || Map.get(body, :reason) || "(no reason)"
  end

  defp entry_summary(%Entry{type: :artifact, body: body}) do
    Map.get(body, "ref") || Map.get(body, :ref) || "(no ref)"
  end

  defp entry_summary(%Entry{type: :human_note, body: body}) do
    Map.get(body, "text") || Map.get(body, :text) || "(empty note)"
  end

  defp entry_summary(%Entry{body: body}) do
    Map.get(body, "summary") || Map.get(body, "text") ||
      Map.get(body, "kind") || "(no summary)"
  end

  defp status_classes(:open), do: "px-1.5 py-0.5 rounded text-[11px] bg-blue-500/20 text-blue-300"
  defp status_classes(:resolved), do: "px-1.5 py-0.5 rounded text-[11px] bg-emerald-500/20 text-emerald-300"
  defp status_classes(:superseded), do: "px-1.5 py-0.5 rounded text-[11px] bg-gray-500/20 text-gray-300"
  defp status_classes(:rejected), do: "px-1.5 py-0.5 rounded text-[11px] bg-rose-500/20 text-rose-300"
  defp status_classes(_), do: "px-1.5 py-0.5 rounded text-[11px] bg-gray-500/20 text-gray-300"

  defp type_chip_classes(:claim), do: "bg-indigo-500/20 text-indigo-300"
  defp type_chip_classes(:evidence), do: "bg-cyan-500/20 text-cyan-300"
  defp type_chip_classes(:hypothesis), do: "bg-purple-500/20 text-purple-300"
  defp type_chip_classes(:task), do: "bg-amber-500/20 text-amber-300"
  defp type_chip_classes(:decision), do: "bg-emerald-500/20 text-emerald-300"
  defp type_chip_classes(:conflict), do: "bg-rose-500/20 text-rose-300"
  defp type_chip_classes(:signal), do: "bg-sky-500/20 text-sky-300"
  defp type_chip_classes(:observation), do: "bg-teal-500/20 text-teal-300"
  defp type_chip_classes(:artifact), do: "bg-fuchsia-500/20 text-fuchsia-300"
  defp type_chip_classes(:human_note), do: "bg-yellow-500/20 text-yellow-300"
  defp type_chip_classes(_), do: "bg-gray-500/20 text-gray-300"

  defp event_dot_color(:board_created), do: "bg-indigo-500"
  defp event_dot_color(:entry_appended), do: "bg-cyan-500"
  defp event_dot_color(:entry_updated), do: "bg-amber-500"
  defp event_dot_color(:entry_resolved), do: "bg-emerald-500"
  defp event_dot_color(:conflict_detected), do: "bg-rose-500"
  defp event_dot_color(:conflict_resolved), do: "bg-teal-500"
  defp event_dot_color(:board_attached_to_case), do: "bg-purple-500"
  defp event_dot_color(:board_archived), do: "bg-gray-500"
  defp event_dot_color(:snapshot_created), do: "bg-sky-500"
  defp event_dot_color(_), do: "bg-gray-500"

  defp format_event_type(type) when is_atom(type) do
    type
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp health_classes(_score, :archived), do: "bg-gray-500/20 text-gray-400"
  defp health_classes(score, _) when is_float(score) and score >= 0.7, do: "bg-emerald-500/20 text-emerald-300"
  defp health_classes(score, _) when is_float(score) and score >= 0.4, do: "bg-amber-500/20 text-amber-300"
  defp health_classes(score, _) when is_float(score), do: "bg-rose-500/20 text-rose-300"
  defp health_classes(_, _), do: "bg-blue-500/20 text-blue-300"

  defp health_label(_, :archived), do: "Archived"
  defp health_label(score, _) when is_float(score) and score >= 0.7, do: "Healthy"
  defp health_label(score, _) when is_float(score) and score >= 0.4, do: "Degraded"
  defp health_label(score, _) when is_float(score), do: "Critical"
  defp health_label(_, _), do: "Open"
end
