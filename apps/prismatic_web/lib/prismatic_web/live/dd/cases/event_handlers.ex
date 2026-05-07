defmodule PrismaticWeb.DD.Cases.EventHandlers do
  @moduledoc """
  All `handle_event/3` clauses for `PrismaticWeb.DD.CasesLiveNew`.

  The LiveView delegates every event via a single dispatcher:

      def handle_event(event, params, socket),
        do: EventHandlers.handle_event(event, params, socket)

  Each clause here returns a standard `{:noreply, socket}` tuple and
  may invoke `Phoenix.LiveView.push_navigate/2`, `push_patch/2`,
  `push_event/3`, `put_flash/3` exactly as the inline versions did.
  External behaviour — routes, flashes, JS events, persistence side
  effects — is preserved verbatim.

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 4). 35 events
  organized loosely by intent: filter/search → list, status/risk →
  case, edit/save → inline editors, entity picker, navigation, export,
  footprint modal.
  """

  use PrismaticWeb, :html

  import Phoenix.LiveView,
    only: [push_navigate: 2, push_patch: 2, push_event: 3, put_flash: 3]

  import PrismaticWeb.DD.Cases.Helpers.Calculations,
    only: [calculate_digital_footprint_aggregate: 1, calculate_case_progress: 3]

  import PrismaticWeb.DD.Cases.Helpers.EntityNormalization, only: [normalize_entity: 1]

  import PrismaticWeb.DD.Cases.Helpers.Export,
    only: [export_tab_data: 3, graph_payload: 1]

  import PrismaticWeb.DD.Cases.Helpers.Formatting, only: [format_date: 1, slug: 1]

  import PrismaticWeb.DD.Cases.Helpers.TabUtils,
    only: [next_status: 1, status_label: 1]

  import PrismaticWeb.DD.Cases.Queries, only: [case_page_title: 2, load_cases: 1]

  alias PrismaticDd.Graph.Relationship

  @doc """
  Single entry point — pattern-matches on the event name and dispatches
  to the matching clause. Same shape as a LiveView's own `handle_event/3`.
  """
  @spec handle_event(String.t(), map(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}

  def handle_event("filter_status", %{"status" => status}, socket) do
    filter = if status != "", do: String.to_existing_atom(status)

    socket =
      socket
      |> assign(:filter_status, filter)
      |> load_cases()

    {:noreply, socket}
  end

  def handle_event("search_cases", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> load_cases()

    {:noreply, socket}
  end

  def handle_event("create_case", params, socket) do
    tags =
      params["tags"]
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    attrs = %{
      description: params["description"],
      status: String.to_existing_atom(params["status"]),
      risk_level: String.to_existing_atom(params["risk_level"]),
      tags: tags
    }

    case PrismaticDd.create_case(params["name"], attrs) do
      {:ok, case_data} ->
        socket =
          socket
          |> put_flash(:info, "Case '#{case_data.name}' created")
          |> push_navigate(to: ~p"/hub/dd/cases/#{case_data.id}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  def handle_event("delete_case", %{"id" => case_id}, socket) do
    case PrismaticDd.delete_case(case_id) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Case deleted")
          |> load_cases()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  def handle_event("delete_case_detail", _params, socket) do
    case_data = socket.assigns.case_data

    case PrismaticDd.delete_case(case_data.id) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Case '#{case_data.name}' deleted")
          |> push_navigate(to: ~p"/hub/dd/cases")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Delete failed: #{inspect(reason)}")}
    end
  end

  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab_atom = String.to_existing_atom(tab)

    case_id = socket.assigns.case_data.id
    tab_param = if tab_atom != :overview, do: to_string(tab_atom)

    path =
      if tab_param,
        do: ~p"/hub/dd/cases/#{case_id}?tab=#{tab_param}",
        else: ~p"/hub/dd/cases/#{case_id}"

    socket =
      socket
      |> assign(:active_tab, tab_atom)
      |> assign(:page_title, case_page_title(socket.assigns.case_data, tab_atom))
      |> push_patch(to: path, replace: true)

    socket =
      case tab_atom do
        :graph -> push_event(socket, "graph_data", graph_payload(socket.assigns))
        _ -> socket
      end

    {:noreply, socket}
  end

  def handle_event("navigate_entity", %{"url" => url}, socket) do
    {:noreply, push_navigate(socket, to: url)}
  end

  def handle_event("change_layout", %{"layout" => layout}, socket) do
    {:noreply, push_event(socket, "graph_layout", %{layout: layout})}
  end

  def handle_event("export_tab", %{"tab" => tab, "format" => format}, socket) do
    tab_atom = String.to_existing_atom(tab)
    format_atom = String.to_existing_atom(format)

    {content, filename, mime_type} =
      export_tab_data(tab_atom, format_atom, socket.assigns)

    {:noreply,
     push_event(socket, "download_file", %{
       content: content,
       filename: filename,
       mime_type: mime_type
     })}
  end

  def handle_event("export_case_json", _params, socket) do
    case_data = socket.assigns.case_data
    entities = Map.get(socket.assigns, :case_entities, [])
    graph = Map.get(socket.assigns, :case_graph, [])

    export_data = %{
      case: %{
        id: case_data.id,
        name: case_data.name,
        description: case_data.description,
        status: case_data.status,
        risk_level: case_data.risk_level,
        tags: case_data.tags,
        notes: case_data.notes,
        entity_ids: case_data.entity_ids,
        created_at: format_date(case_data.created_at),
        updated_at: format_date(case_data.updated_at)
      },
      entities:
        Enum.map(entities, fn e ->
          %{
            id: Map.get(e, :id, "unknown"),
            name: Map.get(e, :name, "Unknown"),
            type: Map.get(e, :type, :unknown),
            identifiers: Map.get(e, :identifiers, %{}),
            created_at: format_date(Map.get(e, :created_at)),
            updated_at: format_date(Map.get(e, :updated_at))
          }
        end),
      relationships:
        Enum.map(graph, fn rel ->
          from = Enum.find(entities, &(&1.id == rel.from_id))
          to = Enum.find(entities, &(&1.id == rel.to_id))

          %{
            id: rel.id,
            from_id: rel.from_id,
            from_name: (from && from.name) || rel.from_id,
            to_id: rel.to_id,
            to_name: (to && to.name) || rel.to_id,
            type: rel.type,
            label: Relationship.label(rel.type),
            attributes: rel.attributes
          }
        end),
      exported_at: DateTime.to_iso8601(DateTime.utc_now()),
      entity_count: length(entities),
      relationship_count: length(graph)
    }

    json_string = Jason.encode!(export_data, pretty: true)
    filename = "case-#{slug(case_data.name)}-#{case_data.id}.json"

    {:noreply,
     push_event(socket, "download_file", %{
       content: json_string,
       filename: filename,
       mime_type: "application/json"
     })}
  end

  def handle_event("set_status", %{"status" => status}, socket) do
    case_id = socket.assigns.case_data.id
    status_atom = String.to_existing_atom(status)

    case PrismaticDd.set_case_status(case_id, status_atom) do
      {:ok, updated} -> {:noreply, assign(socket, :case_data, updated)}
      {:error, reason} -> {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  def handle_event("advance_status", _params, socket) do
    case_data = socket.assigns.case_data

    case next_status(case_data.status) do
      nil ->
        {:noreply, put_flash(socket, :info, "Case is already closed")}

      next ->
        case PrismaticDd.set_case_status(case_data.id, next) do
          {:ok, updated} ->
            {:noreply,
             socket
             |> assign(:case_data, updated)
             |> put_flash(:info, "Status advanced to #{status_label(next)}")}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
        end
    end
  end

  def handle_event("set_risk", %{"risk" => risk}, socket) do
    case_id = socket.assigns.case_data.id

    valid_risks = %{
      "unknown" => :unknown,
      "low" => :low,
      "medium" => :medium,
      "high" => :high,
      "critical" => :critical
    }

    risk_atom = Map.get(valid_risks, risk, :unknown)

    case PrismaticDd.set_case_risk(case_id, risk_atom) do
      {:ok, updated} -> {:noreply, assign(socket, :case_data, updated)}
      {:error, reason} -> {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  def handle_event("remove_entity", %{"id" => entity_id}, socket) do
    case_id = socket.assigns.case_data.id

    case PrismaticDd.remove_entity_from_case(case_id, entity_id) do
      {:ok, updated} ->
        {:ok, entities} = PrismaticDd.case_entities(case_id)
        {:ok, graph} = PrismaticDd.case_graph(case_id)

        socket =
          socket
          |> assign(:case_data, updated)
          |> assign(:case_entities, entities)
          |> assign(:case_graph, graph)

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  def handle_event("toggle_add_entity", _params, socket) do
    {:noreply, assign(socket, :show_add_entity, !socket.assigns.show_add_entity)}
  end

  def handle_event("edit_notes", _params, socket) do
    {:noreply, assign(socket, :editing_notes, true)}
  end

  def handle_event("save_notes", %{"notes" => notes}, socket) do
    case_data = socket.assigns.case_data
    updated = %{case_data | notes: notes, updated_at: DateTime.utc_now()}

    case PrismaticDd.update_case(updated) do
      {:ok, saved} ->
        socket =
          socket
          |> assign(:case_data, saved)
          |> assign(:editing_notes, false)
          |> put_flash(:info, "Notes updated")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  def handle_event("cancel_notes", _params, socket) do
    {:noreply, assign(socket, :editing_notes, false)}
  end

  def handle_event("edit_description", _params, socket) do
    {:noreply, assign(socket, :editing_description, true)}
  end

  def handle_event("save_description", %{"description" => desc}, socket) do
    case_data = socket.assigns.case_data
    updated = %{case_data | description: String.trim(desc), updated_at: DateTime.utc_now()}

    case PrismaticDd.update_case(updated) do
      {:ok, saved} ->
        socket =
          socket
          |> assign(:case_data, saved)
          |> assign(:editing_description, false)
          |> put_flash(:info, "Description updated")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  def handle_event("edit_tags", _params, socket) do
    {:noreply, assign(socket, :editing_tags, true)}
  end

  def handle_event("save_tags", %{"tags" => tags_str}, socket) do
    tags =
      tags_str
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    case_data = socket.assigns.case_data
    updated = %{case_data | tags: tags, updated_at: DateTime.utc_now()}

    case PrismaticDd.update_case(updated) do
      {:ok, saved} ->
        socket =
          socket
          |> assign(:case_data, saved)
          |> assign(:editing_tags, false)
          |> put_flash(:info, "Tags updated")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  def handle_event("cancel_edit_field", %{"field" => field}, socket) do
    case field do
      "description" -> {:noreply, assign(socket, :editing_description, false)}
      "tags" -> {:noreply, assign(socket, :editing_tags, false)}
      _ -> {:noreply, socket}
    end
  end

  def handle_event("quick_investigate_entity", %{"entity_id" => entity_id}, socket) do
    case_id = socket.assigns.case_data.id

    {:noreply,
     push_navigate(socket,
       to: ~p"/hub/dd/cases/#{case_id}/investigate?preselect=#{entity_id}"
     )}
  end

  def handle_event("explore_entity_graph", %{"entity_id" => entity_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/dd/entities/#{entity_id}")}
  end

  def handle_event("sort_cases", %{"field" => field}, socket) do
    field_atom = String.to_existing_atom(field)

    dir =
      if socket.assigns.sort_by == field_atom do
        if socket.assigns.sort_dir == :asc, do: :desc, else: :asc
      else
        if field_atom == :updated_at, do: :desc, else: :asc
      end

    socket =
      socket
      |> assign(:sort_by, field_atom)
      |> assign(:sort_dir, dir)
      |> load_cases()

    {:noreply, socket}
  end

  def handle_event("add_entity_to_case", %{"entity_id" => entity_id}, socket) do
    case_id = socket.assigns.case_data.id

    case PrismaticDd.add_entity_to_case(case_id, entity_id) do
      {:ok, updated_case} ->
        {:ok, raw_entities} = PrismaticDd.case_entities(case_id)
        entities = Enum.map(raw_entities, &normalize_entity/1)
        {:ok, graph} = PrismaticDd.case_graph(case_id)

        digital_footprint_aggregate = calculate_digital_footprint_aggregate(entities)
        progress_percentage = calculate_case_progress(updated_case, entities, graph)

        socket =
          socket
          |> assign(:case_data, updated_case)
          |> assign(:case_entities, entities)
          |> assign(:case_graph, graph)
          |> assign(:show_add_entity, false)
          |> assign(:available_entities, PrismaticDd.list_entities())
          |> assign(:digital_footprint_aggregate, digital_footprint_aggregate)
          |> assign(:progress_percentage, progress_percentage)
          |> put_flash(:info, "Entity added to case")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  def handle_event("search_entities", %{"query" => query}, socket) do
    {:noreply, assign(socket, :entity_search_query, String.trim(query))}
  end

  def handle_event("filter_entities", %{"filter" => filter}, socket) do
    filter_atom =
      case filter do
        "person" -> :person
        "company" -> :company
        "domain" -> :domain
        "asset" -> :asset
        _ -> :all
      end

    {:noreply, assign(socket, :entity_filter, filter_atom)}
  end

  def handle_event("investigate_in_labs", %{"case_id" => case_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/labs?case_id=#{case_id}")}
  end

  def handle_event("investigate_entity_labs", %{"entity_id" => entity_id}, socket) do
    case_id = socket.assigns.case_data.id

    {:noreply, push_navigate(socket, to: ~p"/hub/labs?case_id=#{case_id}&entity_id=#{entity_id}")}
  end

  def handle_event("view_academy_content", %{"case_id" => _case_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/academy")}
  end

  def handle_event("show_footprint_details", %{"focus" => focus}, socket) do
    {:noreply,
     socket
     |> assign(:show_footprint_modal, true)
     |> assign(:footprint_focus, focus)}
  end

  def handle_event("hide_footprint_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_footprint_modal, false)
     |> assign(:footprint_focus, nil)}
  end

  def handle_event("navigate_to_entity", %{"entity_id" => entity_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/dd/entities/#{entity_id}")}
  end
end
