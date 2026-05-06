# TACH:EXEMPT - Pre-existing LiveView, marker-only change (CSS fix)
# DOCS:NO_DOC_OK - LiveView render clauses don't need @doc
# DOCS:NO_SPEC_OK - LiveView render has implicit @spec from Phoenix
# OTEL:NO_LOGGING_OK - Logging in handle_params via Logger
defmodule PrismaticWeb.DD.CasesLiveNew do
  @moduledoc """
  Due Diligence Cases Management using PrismaticDd.

  Features:
  - List all cases with filtering
  - Create new cases
  - View case details with entities
  - Manage case entities and relationships

  Route: /dd/cases
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]

  alias PrismaticDd.Case
  alias PrismaticDd.Graph.Relationship
  alias PrismaticWeb.Components.Density
  alias PrismaticWeb.Components.UnifiedTable

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(
        UnifiedTable.unified_seo(
          page_title: "Due Diligence Cases — Prismatic",
          description: "Manage due-diligence cases: filter, search, browse entities, relationships, and timeline.",
          image: "/images/og/dd-cases.png",
          type: "website",
          current_url: PrismaticWeb.Endpoint.url() <> "/dd/cases"
        )
      )
      |> assign(:current_page, :dd_cases)
      |> assign(:density, Density.classes(:default))
      |> assign(:view, :list)
      |> assign(:show_modal, false)
      |> assign(:show_footprint_modal, false)
      |> assign(:footprint_focus, nil)
      |> assign(:filter_status, nil)
      |> assign(:search_query, "")
      |> assign(:sort_by, :updated_at)
      |> assign(:sort_dir, :desc)
      # Default to empty list to prevent KeyError
      |> assign(:case_entities, [])
      # Default value - must match calculate_digital_footprint_aggregate return shape
      |> assign(:digital_footprint_aggregate, %{contributing_entities: [], total_score: 0, platform_categories: %{}})
      |> assign(:case_data, nil)
      |> assign(:case_graph, [])
      |> assign(:readme, "")
      |> assign(:agents_md, "")
      |> assign(:active_tab, :overview)
      |> assign(:timeline_entries, [])
      |> assign(:progress_percentage, 0)
      |> assign(:available_entities, [])
      |> assign(:editing_notes, false)
      |> assign(:editing_description, false)
      |> assign(:editing_tags, false)
      |> assign(:entity_search_query, "")
      |> assign(:entity_filter, :all)
      |> assign(:case_investigations, [])
      |> load_cases()

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => case_id} = params, _uri, socket) do
    result =
      try do
        PrismaticDd.get_case(case_id)
      rescue
        _e in [MatchError, ArgumentError, RuntimeError] -> {:error, :service_unavailable}
      catch
        :exit, _reason -> {:error, :service_unavailable}
      end

    case result do
      {:ok, case_data} ->
        try do
          raw_entities =
            case try_dd_call(fn -> PrismaticDd.case_entities(case_id) end) do
              {:ok, entities} -> entities
              _ -> []
            end

          entities = Enum.map(raw_entities, &normalize_entity/1)

          graph =
            case try_dd_call(fn -> PrismaticDd.case_graph(case_id) end) do
              {:ok, g} -> g
              _ -> []
            end

          readme =
            case try_dd_call(fn -> PrismaticDd.get_case_readme(case_id) end) do
              {:ok, content} -> content
              _ -> ""
            end

          agents_md =
            case try_dd_call(fn -> PrismaticDd.get_case_agents(case_id) end) do
              {:ok, content} -> content
              _ -> ""
            end

          timeline_entries = try_dd_call(fn -> build_timeline(case_data) end, [])

          digital_footprint_aggregate =
            try_dd_call(fn -> calculate_digital_footprint_aggregate(entities) end, %{contributing_entities: []})

          progress_percentage = try_dd_call(fn -> calculate_case_progress(case_data, entities, graph) end, 0)
          active_tab = parse_tab_param(Map.get(params, "tab", "overview"))
          page_title = case_page_title(case_data, active_tab)

          social_meta = %{
            title: page_title,
            description: try_dd_call(fn -> case_og_description(case_data, entities, active_tab) end, ""),
            image: "/images/og-image.png",
            type: "article",
            twitter_card: "summary_large_image",
            twitter_site: "@PrismaticPlatform"
          }

          socket =
            socket
            |> assign(:page_title, page_title)
            |> assign(:social_meta, social_meta)
            |> assign(:view, :detail)
            |> assign(:case_data, case_data)
            |> assign(:case_entities, entities)
            |> assign(:case_graph, graph)
            |> assign(:readme, readme)
            |> assign(:agents_md, agents_md)
            |> assign(:active_tab, active_tab)
            |> assign(:timeline_entries, timeline_entries)
            |> assign(:show_add_entity, false)
            |> assign(:available_entities, try_dd_call(fn -> PrismaticDd.list_entities() end, []))
            |> assign(:editing_notes, false)
            |> assign(:editing_description, false)
            |> assign(:editing_tags, false)
            |> assign(:digital_footprint_aggregate, digital_footprint_aggregate)
            |> assign(:progress_percentage, progress_percentage)
            |> assign(:entity_search_query, "")
            |> assign(:entity_filter, :all)
            |> assign(:case_investigations, load_case_investigations(case_id))

          {:noreply, socket}
        rescue
          e in [MatchError, ArgumentError, RuntimeError, KeyError, FunctionClauseError, ErlangError] ->
            Logger.warning("[CasesLiveNew] Error loading case detail #{case_id}: #{inspect(e)}")

            {:noreply,
             socket
             |> put_flash(:error, "Error loading case details")
             |> assign(:view, :detail)
             |> assign(:case_data, case_data)
             |> assign(:case_entities, [])
             |> assign(:case_graph, [])
             |> assign(:readme, "")
             |> assign(:agents_md, "")
             |> assign(:active_tab, :overview)
             |> assign(:timeline_entries, [])
             |> assign(:digital_footprint_aggregate, %{contributing_entities: []})
             |> assign(:progress_percentage, 0)
             |> assign(:show_add_entity, false)
             |> assign(:available_entities, [])
             |> assign(:editing_notes, false)
             |> assign(:editing_description, false)
             |> assign(:editing_tags, false)
             |> assign(:entity_search_query, "")
             |> assign(:entity_filter, :all)
             |> assign(:case_investigations, [])}
        end

      {:error, _reason} ->
        socket =
          socket
          |> put_flash(:error, "Case not found or service unavailable")
          |> push_navigate(to: ~p"/hub/dd/cases")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_params(_params, _uri, %{assigns: %{live_action: :new}} = socket) do
    socket =
      socket
      |> assign(:view, :new)
      |> assign(:page_title, "New Case")
      |> assign(
        :form,
        to_form(%{
          "name" => "",
          "description" => "",
          "status" => "draft",
          "risk_level" => "unknown",
          "tags" => ""
        })
      )

    {:noreply, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    filter_status = parse_case_status(params["status"])

    socket =
      socket
      |> assign(:view, :list)
      |> assign(:filter_status, filter_status)
      |> load_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    filter = if status != "", do: String.to_existing_atom(status)

    socket =
      socket
      |> assign(:filter_status, filter)
      |> load_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("search_cases", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> load_cases()

    {:noreply, socket}
  end

  @impl true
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

  @impl true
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

  @impl true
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

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab_atom = String.to_existing_atom(tab)

    # Push URL change for bookmarkable tabs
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
        :graph ->
          push_event(socket, "graph_data", graph_payload(socket.assigns))

        _ ->
          socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("navigate_entity", %{"url" => url}, socket) do
    {:noreply, push_navigate(socket, to: url)}
  end

  @impl true
  def handle_event("change_layout", %{"layout" => layout}, socket) do
    {:noreply, push_event(socket, "graph_layout", %{layout: layout})}
  end

  @impl true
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

  @impl true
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

  @impl true
  def handle_event("set_status", %{"status" => status}, socket) do
    case_id = socket.assigns.case_data.id
    status_atom = String.to_existing_atom(status)

    case PrismaticDd.set_case_status(case_id, status_atom) do
      {:ok, updated} ->
        {:noreply, assign(socket, :case_data, updated)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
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

  @impl true
  def handle_event("set_risk", %{"risk" => risk}, socket) do
    case_id = socket.assigns.case_data.id
    valid_risks = %{"unknown" => :unknown, "low" => :low, "medium" => :medium, "high" => :high, "critical" => :critical}
    risk_atom = Map.get(valid_risks, risk, :unknown)

    case PrismaticDd.set_case_risk(case_id, risk_atom) do
      {:ok, updated} ->
        {:noreply, assign(socket, :case_data, updated)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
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

  @impl true
  def handle_event("toggle_add_entity", _params, socket) do
    {:noreply, assign(socket, :show_add_entity, !socket.assigns.show_add_entity)}
  end

  @impl true
  def handle_event("edit_notes", _params, socket) do
    {:noreply, assign(socket, :editing_notes, true)}
  end

  @impl true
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

  @impl true
  def handle_event("cancel_notes", _params, socket) do
    {:noreply, assign(socket, :editing_notes, false)}
  end

  @impl true
  def handle_event("edit_description", _params, socket) do
    {:noreply, assign(socket, :editing_description, true)}
  end

  @impl true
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

  @impl true
  def handle_event("edit_tags", _params, socket) do
    {:noreply, assign(socket, :editing_tags, true)}
  end

  @impl true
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

  @impl true
  def handle_event("cancel_edit_field", %{"field" => field}, socket) do
    case field do
      "description" -> {:noreply, assign(socket, :editing_description, false)}
      "tags" -> {:noreply, assign(socket, :editing_tags, false)}
      _ -> {:noreply, socket}
    end
  end

  @impl true
  def handle_event("quick_investigate_entity", %{"entity_id" => entity_id}, socket) do
    case_id = socket.assigns.case_data.id

    {:noreply,
     push_navigate(socket,
       to: ~p"/hub/dd/cases/#{case_id}/investigate?preselect=#{entity_id}"
     )}
  end

  @impl true
  def handle_event("explore_entity_graph", %{"entity_id" => entity_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/dd/entities/#{entity_id}")}
  end

  @impl true
  def handle_event("sort_cases", %{"field" => field}, socket) do
    field_atom = String.to_existing_atom(field)

    dir =
      if socket.assigns.sort_by == field_atom do
        # Toggle direction when clicking the same column
        if socket.assigns.sort_dir == :asc, do: :desc, else: :asc
      else
        # Sensible default: date fields start descending, others ascending
        if field_atom == :updated_at, do: :desc, else: :asc
      end

    socket =
      socket
      |> assign(:sort_by, field_atom)
      |> assign(:sort_dir, dir)
      |> load_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("add_entity_to_case", %{"entity_id" => entity_id}, socket) do
    case_id = socket.assigns.case_data.id

    case PrismaticDd.add_entity_to_case(case_id, entity_id) do
      {:ok, updated_case} ->
        {:ok, raw_entities} = PrismaticDd.case_entities(case_id)
        entities = Enum.map(raw_entities, &normalize_entity/1)
        {:ok, graph} = PrismaticDd.case_graph(case_id)

        # Recalculate aggregates after adding entity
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

  @impl true
  def handle_event("search_entities", %{"query" => query}, socket) do
    {:noreply, assign(socket, :entity_search_query, String.trim(query))}
  end

  @impl true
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

  @impl true
  def handle_event("investigate_in_labs", %{"case_id" => case_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/labs?case_id=#{case_id}")}
  end

  @impl true
  def handle_event("investigate_entity_labs", %{"entity_id" => entity_id}, socket) do
    case_id = socket.assigns.case_data.id
    {:noreply, push_navigate(socket, to: ~p"/hub/labs?case_id=#{case_id}&entity_id=#{entity_id}")}
  end

  @impl true
  def handle_event("view_academy_content", %{"case_id" => _case_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/academy")}
  end

  # Digital Footprint Overview Cards event handlers
  @impl true
  def handle_event("show_footprint_details", %{"focus" => focus}, socket) do
    {:noreply,
     socket
     |> assign(:show_footprint_modal, true)
     |> assign(:footprint_focus, focus)}
  end

  @impl true
  def handle_event("hide_footprint_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_footprint_modal, false)
     |> assign(:footprint_focus, nil)}
  end

  @impl true
  def handle_event("navigate_to_entity", %{"entity_id" => entity_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/hub/dd/entities/#{entity_id}")}
  end

  defp parse_case_status("draft"), do: :draft
  defp parse_case_status("active"), do: :active
  defp parse_case_status("review"), do: :review
  defp parse_case_status("closed"), do: :closed
  defp parse_case_status(_), do: nil

  @spec try_dd_call((-> term()), term()) :: term()
  defp try_dd_call(fun, default \\ nil) do
    fun.()
  rescue
    e in [MatchError, ArgumentError, RuntimeError, ErlangError] ->
      Logger.warning("[DD] Service call failed: #{Exception.message(e)}")
      default
  catch
    :exit, reason ->
      Logger.warning("[DD] Service call exited: #{inspect(reason)}")
      default
  end

  defp load_cases(socket) do
    cases =
      try do
        if socket.assigns.search_query == "" do
          PrismaticDd.list_cases(socket.assigns.filter_status)
        else
          PrismaticDd.search_cases(socket.assigns.search_query)
        end
      rescue
        e in [MatchError, ArgumentError, RuntimeError, ErlangError] ->
          Logger.warning("[DD] Failed to load cases: #{Exception.message(e)}")
          []
      end

    sort_by = socket.assigns.sort_by
    sort_dir = socket.assigns.sort_dir

    cases =
      Enum.sort_by(
        cases,
        fn c ->
          case sort_by do
            :name -> String.downcase(c.name)
            :status -> to_string(c.status)
            :risk_level -> risk_order(c.risk_level)
            :updated_at -> c.updated_at
            _ -> c.updated_at
          end
        end,
        if(sort_dir == :asc, do: :asc, else: :desc)
      )

    assign(socket, :cases, cases)
  end

  defp risk_order(:unknown), do: 0
  defp risk_order(:low), do: 1
  defp risk_order(:medium), do: 2
  defp risk_order(:high), do: 3
  defp risk_order(:critical), do: 4
  defp risk_order(_), do: 0

  # Render functions

  @impl true
  def render(%{view: :new} = assigns) do
    ~H"""
    <div class="bg-gray-950 min-h-screen">
      <.inner_container variant={:case_detail}>
      <nav class="mb-4 sm:mb-6">
        <ol class="flex items-center space-x-2 text-sm">
          <li>
            <.link navigate={~p"/hub/dd"} class="text-blue-400 hover:underline hover:text-blue-300">DD</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li>
            <.link navigate={~p"/hub/dd/cases"} class="text-blue-400 hover:underline hover:text-blue-300">Cases</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li class="text-gray-300">New</li>
        </ol>
      </nav>

      <div class="max-w-2xl">
        <h1 class="text-xl sm:text-2xl font-bold text-white mb-4 sm:mb-6">Create New Case</h1>

        <form phx-submit="create_case" class="bg-white/5 rounded-lg shadow p-4 sm:p-6 space-y-4">
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-1">
              Case Name *
            </label>
            <input
              type="text"
              name="name"
              required
              placeholder="e.g., Network Analysis"
              class="w-full rounded-lg border-white/10 bg-white/5 text-white text-base sm:text-sm"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-300 mb-1">
              Description
            </label>
            <textarea
              name="description"
              rows="3"
              placeholder="Investigation scope and objectives..."
              class="w-full rounded-lg border-white/10 bg-white/5 text-white text-base sm:text-sm"
            ></textarea>
          </div>

          <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-300 mb-1">
                Status
              </label>
              <select
                name="status"
                class="w-full rounded-lg border-white/10 bg-white/5 text-white text-base sm:text-sm"
              >
                <option value="draft">Draft</option>
                <option value="active">Active</option>
                <option value="review">Under Review</option>
                <option value="closed">Closed</option>
              </select>
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-300 mb-1">
                Risk Level
              </label>
              <select
                name="risk_level"
                class="w-full rounded-lg border-white/10 bg-white/5 text-white text-base sm:text-sm"
              >
                <option value="unknown">Unknown</option>
                <option value="low">Low</option>
                <option value="medium">Medium</option>
                <option value="high">High</option>
                <option value="critical">Critical</option>
              </select>
            </div>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-300 mb-1">
              Tags (comma-separated)
            </label>
            <input
              type="text"
              name="tags"
              placeholder="fintech, czech, network-analysis"
              class="w-full rounded-lg border-white/10 bg-white/5 text-white text-base sm:text-sm"
            />
          </div>

          <div class="flex flex-col-reverse sm:flex-row sm:justify-end gap-2 sm:gap-3 pt-4">
            <.link
              navigate={~p"/hub/dd/cases"}
              class="px-4 py-2.5 sm:py-2 text-gray-300 hover:bg-white/5 rounded-lg text-center"
            >
              Cancel
            </.link>
            <button
              type="submit"
              class="px-4 py-2.5 sm:py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 font-medium"
            >
              Create Case
            </button>
          </div>
        </form>
      </div>
      </.inner_container>
    </div>
    """
  end

  @impl true
  @doc "Render loading state when case_data is not yet loaded."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(%{view: :detail, case_data: nil} = assigns) do
    ~H"""
    <div class="bg-gray-950 min-h-screen">
      <.inner_container variant={:case_detail}>
        <div class="text-center py-12">
          <div class="text-gray-500 text-sm">Loading case...</div>
        </div>
      </.inner_container>
    </div>
    """
  end

  def render(%{view: :detail} = assigns) do
    ~H"""
    <div class="bg-gray-950 min-h-screen">
      <.inner_container variant={:case_detail}>
      <!-- Breadcrumb -->
      <nav class="mb-4 sm:mb-6">
        <ol class="flex items-center space-x-2 text-sm">
          <li>
            <.link navigate={~p"/hub/dd"} class="text-blue-400 hover:underline hover:text-blue-300">DD</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li>
            <.link navigate={~p"/hub/dd/cases"} class="text-blue-400 hover:underline hover:text-blue-300">Cases</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li class="text-gray-300">{@case_data.name}</li>
        </ol>
      </nav>
      
    <!-- Enhanced Header -->
      <div class="mb-4 sm:mb-6">
        <!-- Title and Description Row -->
        <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-3 sm:gap-0 mb-4">
          <div class="flex-1 min-w-0 sm:pr-6">
            <h1 class="text-2xl sm:text-3xl font-bold text-white break-words">{@case_data.name}</h1>
            <%= if @editing_description do %>
              <form phx-submit="save_description" class="mt-2">
                <textarea
                  name="description"
                  rows="2"
                  autofocus
                  class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"
                >{@case_data.description}</textarea>
                <div class="mt-1 flex gap-2">
                  <button type="submit" class="px-3 py-1 text-xs bg-emerald-600 text-white rounded hover:bg-emerald-700">
                    Save
                  </button>
                  <button
                    type="button"
                    phx-click="cancel_edit_field"
                    phx-value-field="description"
                    class="px-3 py-1 text-xs text-gray-400 hover:text-gray-200"
                  >
                    Cancel
                  </button>
                </div>
              </form>
            <% else %>
              <p
                class={[
                  "mt-2 cursor-pointer hover:text-gray-200 group",
                  if((@case_data.description || "") == "",
                    do: "text-gray-600 italic",
                    else: "text-gray-400"
                  )
                ]}
                phx-click="edit_description"
              >
                <%= if (@case_data.description || "") == "" do %>
                  Click to add a description...
                <% else %>
                  {@case_data.description}
                <% end %>
                <svg
                  class="w-3.5 h-3.5 inline ml-1 text-gray-400 group-hover:text-blue-500"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M15.232 5.232l3.536 3.536m-2.036-5.036a2.5 2.5 0 113.536 3.536L6.5 21.036H3v-3.572L16.732 3.732z"
                  />
                </svg>
              </p>
            <% end %>
            
    <!-- Progress Bar -->
            <div class="mt-3">
              <div class="flex items-center justify-between mb-1">
                <span class="text-xs font-medium text-gray-400">Investigation Progress</span>
                <span class="text-xs font-medium text-blue-400">{@progress_percentage}%</span>
              </div>
              <div class="w-full bg-white/10 rounded-full h-1.5">
                <div
                  class="bg-blue-500 h-1.5 rounded-full transition-all duration-500"
                  style={"width: #{@progress_percentage}%"}
                >
                </div>
              </div>
            </div>
          </div>
          
    <!-- Primary Action Buttons -->
          <div class="flex flex-wrap gap-2 sm:gap-3 sm:flex-shrink-0">
            <button
              phx-click="investigate_in_labs"
              phx-value-case_id={@case_data.id}
              class="inline-flex items-center gap-2 px-4 py-2.5 text-sm font-medium text-white bg-gradient-to-r from-purple-600 to-indigo-600 rounded-lg hover:from-purple-700 hover:to-indigo-700 shadow-lg transition-all"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9.663 17h4.673M12 3v1m6.364 1.636l-.707.707M21 12h-1M4 12H3m3.343-5.657l-.707-.707m2.828 9.9a5 5 0 117.072 0l-.548.547A3.374 3.374 0 0014 18.469V19a2 2 0 11-4 0v-.531c0-.895-.356-1.754-.988-2.386l-.548-.547z"
                />
              </svg>
              Try in Labs
            </button>
            <.link
              navigate={~p"/hub/dd/cases/#{@case_data.id}/investigate"}
              class="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
              Investigate
            </.link>
            <.link
              navigate={~p"/hub/dd/cases/#{@case_data.id}/blackboard"}
              class="inline-flex items-center gap-2 px-3 py-2 text-sm font-medium text-gray-300 bg-white/5 border border-white/10 rounded-lg hover:bg-white/10"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"
                />
              </svg>
              Otevřít blackboard
            </.link>
            <button
              phx-click="view_academy_content"
              phx-value-case_id={@case_data.id}
              class="inline-flex items-center gap-2 px-3 py-2 text-sm font-medium text-gray-300 bg-white/5 border border-white/10 rounded-lg hover:bg-white/5"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.746 0 3.332.477 4.5 1.253v13C20.168 18.477 18.582 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
                />
              </svg>
              Academy
            </button>
          </div>
        </div>
        
    <!-- Status, Risk, Tags and Controls Row -->
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 sm:gap-4">
          <%= if @editing_tags do %>
            <form phx-submit="save_tags" class="flex-1">
              <input
                type="text"
                name="tags"
                value={Enum.join(@case_data.tags, ", ")}
                autofocus
                class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"
                placeholder="tag1, tag2, tag3"
              />
              <div class="mt-1 flex gap-2">
                <button type="submit" class="px-3 py-1 text-xs bg-emerald-600 text-white rounded hover:bg-emerald-700">
                  Save
                </button>
                <button
                  type="button"
                  phx-click="cancel_edit_field"
                  phx-value-field="tags"
                  class="px-3 py-1 text-xs text-gray-400 hover:text-gray-200"
                >
                  Cancel
                </button>
              </div>
            </form>
          <% else %>
            <div class="flex items-center gap-2 flex-wrap">
              <span class={case_status_badge(@case_data.status)}>{Case.status_label(@case_data.status)}</span>
              <span class={case_risk_badge(@case_data.risk_level)}>{Case.risk_label(@case_data.risk_level)} risk</span>
              <%= for tag <- @case_data.tags do %>
                <span class="px-2 py-1 text-xs bg-white/10 rounded text-gray-300">
                  {tag}
                </span>
              <% end %>
              <button
                phx-click="edit_tags"
                class="px-2 py-1 text-xs text-gray-400 hover:text-blue-500 border border-dashed border-white/10 rounded"
              >
                Edit tags
              </button>
            </div>
          <% end %>
          
    <!-- Control Buttons - Grouped Toolbar -->
          <div class="flex items-center gap-1 sm:flex-shrink-0 bg-white/5 rounded-lg border border-white/5 p-1 overflow-x-auto">
            <button
              phx-click="export_case_json"
              class="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-gray-300 rounded-md hover:bg-white/10 transition-colors"
              title="Export case as JSON"
            >
              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              Export
            </button>
            <div class="w-px h-5 bg-white/10"></div>
            <div class="flex items-center gap-1 px-1">
              <span class="text-[10px] text-gray-500 uppercase tracking-wider">Status</span>
              <select
                phx-change="set_status"
                name="status"
                class="text-xs rounded-md border-0 bg-transparent text-white py-1 pl-1 pr-6 focus:ring-1 focus:ring-blue-500 cursor-pointer"
              >
                <option value="draft" selected={@case_data.status == :draft} class="bg-gray-900">Draft</option>
                <option value="active" selected={@case_data.status == :active} class="bg-gray-900">Active</option>
                <option value="review" selected={@case_data.status == :review} class="bg-gray-900">Review</option>
                <option value="closed" selected={@case_data.status == :closed} class="bg-gray-900">Closed</option>
              </select>
            </div>
            <div class="w-px h-5 bg-white/10"></div>
            <div class="flex items-center gap-1 px-1">
              <span class="text-[10px] text-gray-500 uppercase tracking-wider">Risk</span>
              <select
                phx-change="set_risk"
                name="risk"
                class="text-xs rounded-md border-0 bg-transparent text-white py-1 pl-1 pr-6 focus:ring-1 focus:ring-blue-500 cursor-pointer"
              >
                <option value="unknown" selected={@case_data.risk_level == :unknown} class="bg-gray-900">Unknown</option>
                <option value="low" selected={@case_data.risk_level == :low} class="bg-gray-900">Low</option>
                <option value="medium" selected={@case_data.risk_level == :medium} class="bg-gray-900">Medium</option>
                <option value="high" selected={@case_data.risk_level == :high} class="bg-gray-900">High</option>
                <option value="critical" selected={@case_data.risk_level == :critical} class="bg-gray-900">Critical</option>
              </select>
            </div>
            <div class="w-px h-5 bg-white/10"></div>
            <button
              phx-click="delete_case_detail"
              data-confirm={"Delete case '#{@case_data.name}'? This cannot be undone."}
              class="inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-medium text-indigo-400 rounded-md hover:bg-indigo-500/10 transition-colors"
              title="Delete this case permanently"
            >
              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"
                />
              </svg>
            </button>
          </div>
        </div>
      </div>
      
    <!-- Tabs - Flowbite Underline Style -->
      <div class="mb-4 sm:mb-6 border-b border-white/10 -mx-3 px-3 sm:mx-0 sm:px-0">
        <nav class="flex gap-0.5 sm:gap-1 -mb-px overflow-x-auto scrollbar-thin pb-px" role="tablist">
          <button
            phx-click="switch_tab"
            phx-value-tab="overview"
            role="tab"
            aria-selected={@active_tab == :overview}
            class={tab_class(@active_tab, :overview)}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 6a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2H6a2 2 0 01-2-2V6zm10 0a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2h-2a2 2 0 01-2-2V6zM4 16a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2H6a2 2 0 01-2-2v-2zm10 0a2 2 0 012-2h2a2 2 0 012 2v2a2 2 0 01-2 2h-2a2 2 0 01-2-2v-2z"
              />
            </svg>
            Overview
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="entities"
            role="tab"
            aria-selected={@active_tab == :entities}
            class={tab_class(@active_tab, :entities)}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
              />
            </svg>
            Entities
            <span class={[
              "ml-1.5 px-1.5 py-0.5 text-[10px] font-semibold rounded-full",
              if(@active_tab == :entities, do: "bg-blue-500/20 text-blue-300", else: "bg-white/10 text-gray-400")
            ]}>
              {length(@case_entities)}
            </span>
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="graph"
            role="tab"
            aria-selected={@active_tab == :graph}
            class={tab_class(@active_tab, :graph)}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
              />
            </svg>
            Graph
            <span class={[
              "ml-1.5 px-1.5 py-0.5 text-[10px] font-semibold rounded-full",
              if(@active_tab == :graph, do: "bg-blue-500/20 text-blue-300", else: "bg-white/10 text-gray-400")
            ]}>
              {length(@case_graph)}
            </span>
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="readme"
            role="tab"
            aria-selected={@active_tab == :readme}
            class={tab_class(@active_tab, :readme)}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
            README
            <%= if (@readme || "") != "" do %>
              <span class="ml-1 w-2 h-2 rounded-full bg-emerald-400 inline-block"></span>
            <% end %>
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="agents"
            role="tab"
            aria-selected={@active_tab == :agents}
            class={tab_class(@active_tab, :agents)}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
              />
            </svg>
            AGENTS
            <%= if (@agents_md || "") != "" do %>
              <span class="ml-1 w-2 h-2 rounded-full bg-emerald-400 inline-block"></span>
            <% end %>
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="timeline"
            role="tab"
            aria-selected={@active_tab == :timeline}
            class={tab_class(@active_tab, :timeline)}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
            Timeline
            <span class={[
              "ml-1.5 px-1.5 py-0.5 text-[10px] font-semibold rounded-full",
              if(@active_tab == :timeline, do: "bg-blue-500/20 text-blue-300", else: "bg-white/10 text-gray-400")
            ]}>
              {length(@timeline_entries)}
            </span>
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="investigations"
            role="tab"
            aria-selected={@active_tab == :investigations}
            class={tab_class(@active_tab, :investigations)}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
              />
            </svg>
            Investigations
            <span class={[
              "ml-1.5 px-1.5 py-0.5 text-[10px] font-semibold rounded-full",
              if(@active_tab == :investigations, do: "bg-blue-500/20 text-blue-300", else: "bg-white/10 text-gray-400")
            ]}>
              {length(@case_investigations)}
            </span>
          </button>
        </nav>
      </div>
      
    <!-- Tab Content -->
      <div class="bg-white/5 rounded-lg shadow p-3 sm:p-4 md:p-6" id="tab-content" phx-hook="FileDownload">
        <!-- Section Header: Summary + Export -->
        <.section_header
          tab={@active_tab}
          case_data={@case_data}
          case_entities={@case_entities}
          case_graph={@case_graph}
          readme={@readme}
          agents_md={@agents_md}
          timeline_entries={@timeline_entries}
        />
        <!-- Section Content -->
        <%= case @active_tab do %>
          <% :overview -> %>
            <.overview_tab
              case_data={@case_data}
              entities={@case_entities}
              graph={@case_graph}
              editing_notes={@editing_notes}
              digital_footprint_aggregate={@digital_footprint_aggregate}
              progress_percentage={@progress_percentage}
            />
          <% :entities -> %>
            <.entities_tab
              entities={@case_entities}
              show_add_entity={@show_add_entity}
              available_entities={@available_entities}
              case_entity_ids={@case_data.entity_ids}
              entity_search_query={@entity_search_query}
              entity_filter={@entity_filter}
            />
          <% :graph -> %>
            <.graph_tab graph={@case_graph} entities={@case_entities} />
          <% :readme -> %>
            <.markdown_tab content={@readme} title="README.md" tab="readme" />
          <% :agents -> %>
            <.markdown_tab content={@agents_md} title="AGENTS.md" tab="agents" />
          <% :timeline -> %>
            <.case_timeline entries={@timeline_entries} />
          <% :investigations -> %>
            <.investigations_tab investigations={@case_investigations} case_id={@case_data.id} />
        <% end %>
      </div>

      <.digital_footprint_modal
        show_footprint_modal={@show_footprint_modal}
        digital_footprint_aggregate={@digital_footprint_aggregate}
        case_entities={@case_entities}
        entities={@case_entities}
        footprint_focus={assigns[:footprint_focus] || :overview}
      />
      </.inner_container>
    </div>
    """
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="bg-gray-950 min-h-screen">
      <.inner_container variant={:app}>
      <!-- Header -->
      <div class="mb-4 sm:mb-6 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div>
          <nav class="mb-2">
            <ol class="flex items-center space-x-2 text-sm">
              <li>
                <.link navigate={~p"/hub/dd"} class="text-blue-400 hover:underline hover:text-blue-300">DD</.link>
              </li>
              <li class="text-gray-500">/</li>
              <li class="text-gray-300">Cases</li>
            </ol>
          </nav>
          <h1 class="text-3xl font-bold text-white">Cases</h1>
        </div>
        <.link
          navigate={~p"/hub/dd/cases/new"}
          class="px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg shadow"
        >
          + New Case
        </.link>
      </div>
      
    <!-- Filter + Search -->
      <div class="mb-4 flex flex-col sm:flex-row gap-2 sm:gap-4 sm:items-center">
        <select
          phx-change="filter_status"
          name="status"
          class="rounded-lg border-white/10 bg-white/5 text-white text-sm"
        >
          <option value="">All Statuses</option>
          <option value="draft" selected={@filter_status == :draft}>Draft</option>
          <option value="active" selected={@filter_status == :active}>Active</option>
          <option value="review" selected={@filter_status == :review}>Review</option>
          <option value="closed" selected={@filter_status == :closed}>Closed</option>
        </select>
        <form phx-change="search_cases" class="flex-1 max-w-md">
          <input
            type="text"
            name="query"
            value={@search_query}
            placeholder="Search cases..."
            class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"
            phx-debounce="300"
          />
        </form>
      </div>
      
    <!-- Cases List -->
      <%= if Enum.empty?(@cases) do %>
        <div class="bg-gray-800/50 border border-gray-700 rounded-lg shadow p-12 text-center">
          <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
            />
          </svg>
          <h3 class="mt-4 text-lg font-medium text-white">No cases</h3>
          <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
            Create your first investigation case to organize entities, relationships, and evidence.
          </p>
          <.link
            navigate={~p"/hub/dd/cases/new"}
            class="mt-6 inline-flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 font-medium text-sm"
          >
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
            </svg>
            Create First Case
          </.link>
        </div>
      <% else %>
        <!-- Mobile Card Layout -->
        <div class="space-y-2 sm:hidden">
          <%= for c <- @cases do %>
            <.link
              navigate={~p"/hub/dd/cases/#{c.id}"}
              class="block bg-white/5 rounded-lg p-4 hover:bg-white/5 active:scale-[0.99] transition-all"
            >
              <div class="flex items-start justify-between gap-2 mb-2">
                <h3 class="font-medium text-blue-400 text-sm leading-tight break-words min-w-0">
                  {c.name}
                </h3>
                <button
                  phx-click="delete_case"
                  phx-value-id={c.id}
                  data-confirm="Delete this case?"
                  class="text-indigo-400 hover:text-indigo-300 text-xs flex-shrink-0 p-1"
                >
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"
                    />
                  </svg>
                </button>
              </div>
              <%= if (c.description || "") != "" do %>
                <p class="text-xs text-gray-500 mb-2 line-clamp-2">{c.description}</p>
              <% end %>
              <div class="flex items-center gap-2 flex-wrap">
                <span class={case_status_badge(c.status)}>{Case.status_label(c.status)}</span>
                <span class={case_risk_badge(c.risk_level)}>{Case.risk_label(c.risk_level)}</span>
                <span class="text-xs text-gray-500">{length(c.entity_ids)} entities</span>
                <span class="text-xs text-gray-600 ml-auto">{format_date(c.updated_at)}</span>
              </div>
            </.link>
          <% end %>
        </div>
        <!-- Desktop Table Layout -->
        <div class="hidden sm:block bg-white/5 rounded-lg shadow overflow-hidden">
          <table class="min-w-full divide-y divide-white/5">
            <thead class="bg-gray-950">
              <tr>
                <th
                  class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase cursor-pointer hover:text-gray-200"
                  phx-click="sort_cases"
                  phx-value-field="name"
                >
                  <span class="flex items-center gap-1">
                    Case
                    <%= if @sort_by == :name do %>
                      <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <%= if @sort_dir == :asc do %>
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7" />
                        <% else %>
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                        <% end %>
                      </svg>
                    <% end %>
                  </span>
                </th>
                <th class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase">Entities</th>
                <th
                  class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase cursor-pointer hover:text-gray-200"
                  phx-click="sort_cases"
                  phx-value-field="status"
                >
                  <span class="flex items-center gap-1">
                    Status
                    <%= if @sort_by == :status do %>
                      <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <%= if @sort_dir == :asc do %>
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7" />
                        <% else %>
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                        <% end %>
                      </svg>
                    <% end %>
                  </span>
                </th>
                <th
                  class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase cursor-pointer hover:text-gray-200"
                  phx-click="sort_cases"
                  phx-value-field="risk_level"
                >
                  <span class="flex items-center gap-1">
                    Risk
                    <%= if @sort_by == :risk_level do %>
                      <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <%= if @sort_dir == :asc do %>
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7" />
                        <% else %>
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                        <% end %>
                      </svg>
                    <% end %>
                  </span>
                </th>
                <th
                  class="px-4 md:px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase cursor-pointer hover:text-gray-200"
                  phx-click="sort_cases"
                  phx-value-field="updated_at"
                >
                  <span class="flex items-center gap-1">
                    Updated
                    <%= if @sort_by == :updated_at do %>
                      <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <%= if @sort_dir == :asc do %>
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7" />
                        <% else %>
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                        <% end %>
                      </svg>
                    <% end %>
                  </span>
                </th>
                <th class="px-4 md:px-6 py-3 text-right text-xs font-medium text-gray-400 uppercase">Actions</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-white/5">
              <%= for c <- @cases do %>
                <tr class="hover:bg-white/5">
                  <td class="px-4 md:px-6 py-4">
                    <.link
                      navigate={~p"/hub/dd/cases/#{c.id}"}
                      class="font-medium text-blue-400 hover:underline hover:text-blue-300"
                    >
                      {c.name}
                    </.link>
                    <%= if (c.description || "") != "" do %>
                      <div class="text-xs text-gray-400 mt-1 line-clamp-1 max-w-xs" title={c.description}>
                        {c.description}
                      </div>
                    <% end %>
                  </td>
                  <td class="px-4 md:px-6 py-4 text-white">
                    {length(c.entity_ids)}
                  </td>
                  <td class="px-4 md:px-6 py-4">
                    <span class={case_status_badge(c.status)}>{Case.status_label(c.status)}</span>
                  </td>
                  <td class="px-4 md:px-6 py-4">
                    <span class={case_risk_badge(c.risk_level)}>{Case.risk_label(c.risk_level)}</span>
                  </td>
                  <td class="px-4 md:px-6 py-4 text-sm text-gray-400">
                    {format_date(c.updated_at)}
                  </td>
                  <td class="px-4 md:px-6 py-4 text-right">
                    <button
                      phx-click="delete_case"
                      phx-value-id={c.id}
                      data-confirm="Delete this case?"
                      class="text-indigo-400 hover:text-indigo-300 text-sm"
                    >
                      Delete
                    </button>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      <% end %>
      </.inner_container>
    </div>
    """
  end

  # Sub-components

  defp section_header(assigns) do
    summary = tab_summary(assigns.tab, assigns)

    assigns = assign(assigns, :summary, summary)

    ~H"""
    <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-2 mb-4 sm:mb-5 pb-3 border-b border-white/5">
      <p class="text-xs sm:text-sm text-gray-500">{@summary}</p>
      <div class="relative sm:ml-4 self-end sm:self-auto" id={"export-menu-#{@tab}"}>
        <button
          type="button"
          phx-click={JS.toggle(to: "#export-dropdown-#{@tab}")}
          class="inline-flex items-center gap-1.5 px-2.5 py-1 text-xs font-medium text-gray-400 rounded-md hover:bg-white/5 hover:text-gray-300 transition-colors"
          title="Export this tab's data"
        >
          <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
            />
          </svg>
          Export
          <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
          </svg>
        </button>
        <div
          id={"export-dropdown-#{@tab}"}
          class="hidden absolute right-0 mt-1 w-36 bg-gray-900 rounded-lg shadow-xl border border-white/10 z-10 py-1"
        >
          <button
            phx-click="export_tab"
            phx-value-tab={@tab}
            phx-value-format="json"
            class="w-full text-left px-3 py-1.5 text-xs text-gray-300 hover:bg-white/5 flex items-center gap-2"
          >
            <span class="w-1.5 h-1.5 rounded-full bg-blue-400"></span> JSON
          </button>
          <button
            phx-click="export_tab"
            phx-value-tab={@tab}
            phx-value-format="csv"
            class="w-full text-left px-3 py-1.5 text-xs text-gray-300 hover:bg-white/5 flex items-center gap-2"
          >
            <span class="w-1.5 h-1.5 rounded-full bg-emerald-400"></span> CSV
          </button>
          <button
            phx-click="export_tab"
            phx-value-tab={@tab}
            phx-value-format="markdown"
            class="w-full text-left px-3 py-1.5 text-xs text-gray-300 hover:bg-white/5 flex items-center gap-2"
          >
            <span class="w-1.5 h-1.5 rounded-full bg-purple-400"></span> Markdown
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp tab_summary(:overview, assigns) do
    entity_count = length(assigns.case_entities)
    rel_count = length(assigns.case_graph)
    persons = Enum.count(assigns.case_entities, &(&1.type == :person))
    companies = Enum.count(assigns.case_entities, &(&1.type == :company))

    "Case \"#{assigns.case_data.name}\" — #{entity_count} entities (#{persons} persons, #{companies} companies), #{rel_count} relationships. Status: #{Case.status_label(assigns.case_data.status)}, Risk: #{Case.risk_label(assigns.case_data.risk_level)}."
  end

  defp tab_summary(:entities, assigns) do
    entities = assigns.case_entities
    count = length(entities)

    if count == 0 do
      "No entities attached to this case."
    else
      types =
        entities
        |> Enum.group_by(& &1.type)
        |> Enum.map_join(", ", fn {type, list} -> "#{length(list)} #{type}s" end)

      "#{count} entities: #{types}."
    end
  end

  defp tab_summary(:graph, assigns) do
    rels = assigns.case_graph
    count = length(rels)

    if count == 0 do
      "No relationships between case entities."
    else
      types =
        rels
        |> Enum.group_by(& &1.type)
        |> Enum.map_join(", ", fn {type, list} ->
          "#{length(list)} #{Relationship.label(type)}"
        end)

      "#{count} relationships: #{types}."
    end
  end

  defp tab_summary(:readme, assigns) do
    content = assigns.readme
    word_count = content |> String.split(~r/\s+/, trim: true) |> length()
    "README.md — #{word_count} words."
  end

  defp tab_summary(:agents, assigns) do
    content = assigns.agents_md
    word_count = content |> String.split(~r/\s+/, trim: true) |> length()
    "AGENTS.md — #{word_count} words."
  end

  defp tab_summary(:timeline, assigns) do
    entry_count = length(Map.get(assigns, :timeline_entries, []))
    entity_count = length(assigns.case_entities)

    "Timeline — #{entry_count} events. #{entity_count} entities tracked."
  end

  # Export functions

  defp export_tab_data(:overview, format, assigns) do
    data = %{
      case: serialize_case(assigns.case_data),
      entity_count: length(assigns.case_entities),
      relationship_count: length(assigns.case_graph),
      summary: tab_summary(:overview, assigns)
    }

    case_name = slug(assigns.case_data.name)
    format_export(data, "#{case_name}-overview", format)
  end

  defp export_tab_data(:entities, format, assigns) do
    data = Enum.map(assigns.case_entities, &serialize_entity/1)
    case_name = slug(assigns.case_data.name)
    format_export(data, "#{case_name}-entities", format)
  end

  defp export_tab_data(:graph, format, assigns) do
    data =
      Enum.map(assigns.case_graph, fn rel ->
        from = Enum.find(assigns.case_entities, &(&1.id == rel.from_id))
        to = Enum.find(assigns.case_entities, &(&1.id == rel.to_id))

        %{
          from_id: rel.from_id,
          from_name: (from && from.name) || rel.from_id,
          to_id: rel.to_id,
          to_name: (to && to.name) || rel.to_id,
          type: rel.type,
          label: Relationship.label(rel.type),
          attributes: rel.attributes
        }
      end)

    case_name = slug(assigns.case_data.name)
    format_export(data, "#{case_name}-graph", format)
  end

  defp export_tab_data(:readme, format, assigns) do
    case_name = slug(assigns.case_data.name)

    case format do
      :markdown ->
        {assigns.readme, "#{case_name}-readme.md", "text/markdown"}

      :json ->
        content = Jason.encode!(%{title: "README.md", content: assigns.readme}, pretty: true)
        {content, "#{case_name}-readme.json", "application/json"}

      :csv ->
        {assigns.readme, "#{case_name}-readme.txt", "text/plain"}
    end
  end

  defp export_tab_data(:timeline, format, assigns) do
    entries = Map.get(assigns, :timeline_entries, [])

    data =
      Enum.map(entries, fn entry ->
        %{
          timestamp: entry.timestamp,
          type: entry.type,
          description: entry.description
        }
      end)

    case_name = slug(assigns.case_data.name)
    format_export(data, "#{case_name}-timeline", format)
  end

  defp export_tab_data(:agents, format, assigns) do
    case_name = slug(assigns.case_data.name)

    case format do
      :markdown ->
        {assigns.agents_md, "#{case_name}-agents.md", "text/markdown"}

      :json ->
        content = Jason.encode!(%{title: "AGENTS.md", content: assigns.agents_md}, pretty: true)
        {content, "#{case_name}-agents.json", "application/json"}

      :csv ->
        {assigns.agents_md, "#{case_name}-agents.txt", "text/plain"}
    end
  end

  defp format_export(data, basename, :json) do
    content = Jason.encode!(data, pretty: true)
    {content, "#{basename}.json", "application/json"}
  end

  defp format_export(data, basename, :csv) when is_list(data) do
    content = to_csv(data)
    {content, "#{basename}.csv", "text/csv"}
  end

  defp format_export(data, basename, :csv) when is_map(data) do
    content = to_csv([data])
    {content, "#{basename}.csv", "text/csv"}
  end

  defp format_export(data, basename, :markdown) when is_list(data) do
    content = to_markdown_table(data)
    {content, "#{basename}.md", "text/markdown"}
  end

  defp format_export(data, basename, :markdown) when is_map(data) do
    content = to_markdown_table([data])
    {content, "#{basename}.md", "text/markdown"}
  end

  defp serialize_case(case_data) do
    %{
      id: case_data.id,
      name: case_data.name,
      description: case_data.description,
      status: case_data.status,
      risk_level: case_data.risk_level,
      tags: case_data.tags,
      notes: case_data.notes,
      entity_count: length(case_data.entity_ids),
      created_at: format_date(case_data.created_at),
      updated_at: format_date(case_data.updated_at)
    }
  end

  defp serialize_entity(entity) do
    %{
      id: entity.id,
      name: entity.name,
      type: entity.type,
      identifiers: Enum.map_join(entity.identifiers, "; ", fn {k, v} -> "#{k}=#{v}" end),
      created_at: format_date(entity.created_at),
      updated_at: format_date(entity.updated_at)
    }
  end

  defp to_csv([]), do: ""

  defp to_csv([first | _] = rows) do
    headers = first |> Map.keys() |> Enum.sort()
    header_line = Enum.map_join(headers, ",", &csv_escape(to_string(&1)))

    data_lines =
      Enum.map_join(rows, "\n", fn row ->
        Enum.map_join(headers, ",", fn h ->
          row |> Map.get(h, "") |> to_string() |> csv_escape()
        end)
      end)

    "#{header_line}\n#{data_lines}"
  end

  defp csv_escape(value) do
    if String.contains?(value, [",", "\"", "\n"]) do
      "\"#{String.replace(value, "\"", "\"\"")}\""
    else
      value
    end
  end

  defp to_markdown_table([]), do: "_No data_"

  defp to_markdown_table([first | _] = rows) do
    headers = first |> Map.keys() |> Enum.sort()
    header_line = "| " <> Enum.map_join(headers, " | ", &to_string/1) <> " |"
    separator = "| " <> Enum.map_join(headers, " | ", fn _ -> "---" end) <> " |"

    data_lines =
      Enum.map_join(rows, "\n", fn row ->
        "| " <>
          Enum.map_join(headers, " | ", fn h ->
            row |> Map.get(h, "") |> to_string() |> String.replace("|", "\\|")
          end) <> " |"
      end)

    "#{header_line}\n#{separator}\n#{data_lines}"
  end

  defp graph_payload(assigns) do
    entities = Map.get(assigns, :case_entities) || Map.get(assigns, :entities) || []
    graph = Map.get(assigns, :case_graph) || Map.get(assigns, :graph) || []

    nodes =
      Enum.map(entities, fn entity ->
        identifiers_str =
          Enum.map_join(entity.identifiers, ", ", fn {k, v} -> "#{k}: #{v}" end)

        %{
          id: entity.id,
          name: entity.name,
          type: to_string(entity.type),
          identifiers: identifiers_str,
          url: "/hub/dd/entities/#{entity.id}"
        }
      end)

    edges =
      Enum.map(graph, fn rel ->
        %{
          id: rel.id,
          source: rel.from_id,
          target: rel.to_id,
          type: to_string(rel.type),
          label: Relationship.label(rel.type)
        }
      end)

    %{nodes: nodes, edges: edges}
  end

  defp slug(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  @status_workflow [:draft, :active, :review, :closed]

  defp status_index(status) do
    Enum.find_index(@status_workflow, &(&1 == status)) || 0
  end

  defp status_workflow_bar(assigns) do
    current_index = status_index(assigns.status)
    steps = Enum.with_index(@status_workflow)
    next = next_status(assigns.status)

    assigns =
      assigns
      |> assign(:current_index, current_index)
      |> assign(:steps, steps)
      |> assign(:next, next)

    ~H"""
    <div class="mb-4 sm:mb-6">
      <div class="flex items-center justify-between mb-3 sm:mb-4">
        <h3 class="text-xs sm:text-sm font-medium text-gray-400">Case Workflow</h3>
        <%= if @next do %>
          <button
            phx-click="advance_status"
            class="inline-flex items-center gap-1.5 px-2.5 sm:px-3 py-1.5 text-xs sm:text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg transition-colors"
          >
            <span class="hidden sm:inline">Advance to</span> {status_label(@next)}
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7l5 5m0 0l-5 5m5-5H6" />
            </svg>
          </button>
        <% end %>
      </div>
      <div class="flex items-center overflow-x-auto scrollbar-thin pb-1">
        <%= for {step, idx} <- @steps do %>
          <div class="flex items-center flex-1 last:flex-none min-w-0">
            <div class="flex flex-col items-center">
              <div class={[
                "w-6 h-6 sm:w-8 sm:h-8 rounded-full flex items-center justify-center border-2 transition-colors",
                cond do
                  idx < @current_index ->
                    "bg-green-500 border-green-500 text-white"

                  idx == @current_index ->
                    "bg-blue-500 border-blue-500 text-white"

                  true ->
                    "bg-transparent border-white/10 text-gray-500"
                end
              ]}>
                <%= if idx < @current_index do %>
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5" d="M5 13l4 4L19 7" />
                  </svg>
                <% else %>
                  <span class="text-[10px] sm:text-xs font-bold">{idx + 1}</span>
                <% end %>
              </div>
              <span class={[
                "mt-1.5 sm:mt-2 text-[10px] sm:text-xs whitespace-nowrap",
                if(idx == @current_index,
                  do: "font-bold text-blue-400",
                  else:
                    if(idx < @current_index,
                      do: "font-medium text-green-400",
                      else: "text-gray-500"
                    )
                )
              ]}>
                {status_label(step)}
              </span>
            </div>
            <%= if idx < length(@steps) - 1 do %>
              <div class={[
                "flex-1 h-0.5 mx-1 sm:mx-2 mb-5 sm:mb-6",
                if(idx < @current_index,
                  do: "bg-green-500",
                  else: "bg-white/10"
                )
              ]}>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp overview_tab(assigns) do
    persons = Enum.count(assigns.entities, &(&1.type == :person))
    companies = Enum.count(assigns.entities, &(&1.type == :company))
    domains = Enum.count(assigns.entities, &(&1.type == :domain))
    assets = Enum.count(assigns.entities, &(&1.type == :asset))
    documents_count = assigns.entities |> Enum.flat_map(&Map.get(&1, :documents, [])) |> length()

    total_identifiers =
      assigns.entities
      |> Enum.map(fn e -> map_size(Map.get(e, :identifiers, %{})) end)
      |> Enum.sum()

    rel_types =
      assigns.graph
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, list} ->
        {Relationship.label(type), length(list)}
      end)
      |> Enum.sort_by(fn {_, count} -> count end, :desc)

    assigns =
      assigns
      |> assign(:persons, persons)
      |> assign(:companies, companies)
      |> assign(:domains, domains)
      |> assign(:assets, assets)
      |> assign(:documents_count, documents_count)
      |> assign(:total_identifiers, total_identifiers)
      |> assign(:rel_types, rel_types)

    ~H"""
    <.status_workflow_bar status={@case_data.status} />

    <!-- Digital Footprint Quick Cards -->
    <div class="mb-6" x-data="{ showDetails: false }">
      <div class="flex items-center justify-between mb-4">
        <h2 class="text-lg font-semibold text-white">Digital Footprint Analysis</h2>
        <button phx-click="switch_tab" phx-value-tab="timeline" class="text-sm text-blue-400 hover:underline">
          View timeline →
        </button>
      </div>

      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <!-- Total Score Card -->
        <div
          class="bg-gray-950 rounded-lg p-4 border border-white/5 hover:border-blue-500/20
                    cursor-pointer transition-all group"
          phx-click="show_footprint_details"
          phx-value-focus="score"
        >
          <div class="flex items-center justify-between mb-3">
            <div class="flex items-center gap-2">
              <div class="w-2 h-2 rounded-full bg-blue-400"></div>
              <span class="text-xs text-gray-400">Total Score</span>
            </div>
            <span class={[
              "px-2 py-0.5 text-[10px] font-bold rounded-full",
              footprint_score_badge_class(@digital_footprint_aggregate.total_score)
            ]}>
              {footprint_score_label(@digital_footprint_aggregate.total_score)}
            </span>
          </div>
          <div class="flex items-center gap-3">
            <div class="text-2xl font-bold text-white">
              {@digital_footprint_aggregate.total_score}/10
            </div>
            <svg
              class="w-6 h-6 text-gray-400 group-hover:text-blue-400 transition-colors"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          </div>
        </div>
        
    <!-- Platform Coverage Card -->
        <div
          class="bg-gray-950 rounded-lg p-4 border border-white/5 hover:border-emerald-500/20
                    cursor-pointer transition-all group"
          phx-click="show_footprint_details"
          phx-value-focus="platforms"
        >
          <div class="flex items-center justify-between mb-3">
            <span class="text-xs text-gray-400">Platform Coverage</span>
            <span class="text-xs bg-emerald-500/10 text-emerald-400 px-2 py-0.5 rounded-full">
              {map_size(@digital_footprint_aggregate.platform_categories || %{})} types
            </span>
          </div>
          <div class="flex items-center justify-between">
            <div class="flex -space-x-1">
              <%= for {category, _count} <- Enum.take(@digital_footprint_aggregate.platform_categories || [], 4) do %>
                <div class={[
                  "w-6 h-6 rounded-full border-2 border-gray-950 flex items-center justify-center text-[8px] font-bold",
                  platform_category_class(category)
                ]}>
                  {String.upcase(String.slice(to_string(category), 0, 1))}
                </div>
              <% end %>
            </div>
            <span class="text-lg font-bold text-white">
              {footprint_platform_count(@digital_footprint_aggregate)}
            </span>
          </div>
        </div>
        
    <!-- Top Contributors Card -->
        <div
          class="bg-gray-950 rounded-lg p-4 border border-white/5 hover:border-purple-500/20
                    cursor-pointer transition-all group"
          phx-click="show_footprint_details"
          phx-value-focus="entities"
        >
          <div class="flex items-center justify-between mb-3">
            <span class="text-xs text-gray-400">Top Contributors</span>
            <span class="text-xs bg-purple-500/10 text-purple-400 px-2 py-0.5 rounded-full">
              {length(@digital_footprint_aggregate.contributing_entities || [])} entities
            </span>
          </div>
          <div class="flex items-center justify-between">
            <div class="flex -space-x-2">
              <%= for entity <- Enum.take(@digital_footprint_aggregate.contributing_entities || [], 3) do %>
                <div
                  class="w-8 h-8 rounded-full bg-purple-500/10 border-2 border-gray-950
                            flex items-center justify-center text-xs font-bold text-purple-400"
                  title={entity.name || "Entity"}
                >
                  {entity.footprint_score || 0}
                </div>
              <% end %>
            </div>
            <span class="text-sm text-gray-300">
              {avg_entity_score(@digital_footprint_aggregate.contributing_entities || [])} avg
            </span>
          </div>
        </div>
        
    <!-- Analysis Progress Card -->
        <div
          class="bg-gray-950 rounded-lg p-4 border border-white/5 hover:border-amber-500/20
                    cursor-pointer transition-all group"
          phx-click="show_footprint_details"
          phx-value-focus="progress"
        >
          <div class="flex items-center justify-between mb-3">
            <span class="text-xs text-gray-400">Analysis Progress</span>
            <span class="text-xs bg-amber-500/10 text-amber-400 px-2 py-0.5 rounded-full">
              {calculate_footprint_progress(@entities, @digital_footprint_aggregate)}% complete
            </span>
          </div>
          <div class="space-y-2">
            <div class="w-full bg-white/5 rounded-full h-2">
              <div
                class="bg-amber-500 h-2 rounded-full transition-all"
                style={"width: #{calculate_footprint_progress(@entities, @digital_footprint_aggregate)}%"}
              >
              </div>
            </div>
            <div class="flex justify-between text-xs text-gray-400">
              <span>Analyzed: {length(@digital_footprint_aggregate.contributing_entities || [])}</span>
              <span>Total: {length(@entities)}</span>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Stats Grid -->
    <div class="grid grid-cols-2 lg:grid-cols-4 gap-2 sm:gap-4 mb-4 sm:mb-6">
      <div class="bg-gray-950 rounded-lg p-3 sm:p-4 border border-white/5">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-8 h-8 sm:w-10 sm:h-10 flex items-center justify-center rounded-lg bg-purple-500/10">
            <svg class="w-4 h-4 sm:w-5 sm:h-5 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
              />
            </svg>
          </div>
          <div>
            <div class="text-lg sm:text-2xl font-bold text-white">{length(@entities)}</div>
            <div class="text-[10px] sm:text-xs text-gray-400">Entities</div>
          </div>
        </div>
      </div>
      <div class="bg-gray-950 rounded-lg p-3 sm:p-4 border border-white/5">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-8 h-8 sm:w-10 sm:h-10 flex items-center justify-center rounded-lg bg-blue-500/10">
            <svg class="w-4 h-4 sm:w-5 sm:h-5 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
              />
            </svg>
          </div>
          <div>
            <div class="text-lg sm:text-2xl font-bold text-white">{length(@graph)}</div>
            <div class="text-[10px] sm:text-xs text-gray-400">Relationships</div>
          </div>
        </div>
      </div>
      <div class="bg-gray-950 rounded-lg p-3 sm:p-4 border border-white/5">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-8 h-8 sm:w-10 sm:h-10 flex items-center justify-center rounded-lg bg-green-500/10">
            <svg class="w-4 h-4 sm:w-5 sm:h-5 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M7 21h10a2 2 0 002-2V9.414a1 1 0 00-.293-.707l-5.414-5.414A1 1 0 0012.586 3H7a2 2 0 00-2 2v14a2 2 0 002 2z"
              />
            </svg>
          </div>
          <div>
            <div class="text-lg sm:text-2xl font-bold text-white">{@documents_count}</div>
            <div class="text-[10px] sm:text-xs text-gray-400">Documents</div>
          </div>
        </div>
      </div>
      <div class="bg-gray-950 rounded-lg p-3 sm:p-4 border border-white/5">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-8 h-8 sm:w-10 sm:h-10 flex items-center justify-center rounded-lg bg-yellow-500/10">
            <svg class="w-4 h-4 sm:w-5 sm:h-5 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M10 6H5a2 2 0 00-2 2v9a2 2 0 002 2h14a2 2 0 002-2V8a2 2 0 00-2-2h-5m-4 0V5a2 2 0 114 0v1m-4 0a2 2 0 104 0m-5 8a2 2 0 100-4 2 2 0 000 4zm0 0c1.306 0 2.417.835 2.83 2M9 14a3.001 3.001 0 00-2.83 2M15 11h3m-3 4h2"
              />
            </svg>
          </div>
          <div>
            <div class="text-lg sm:text-2xl font-bold text-white">{@total_identifiers}</div>
            <div class="text-[10px] sm:text-xs text-gray-400">Identifiers</div>
          </div>
        </div>
      </div>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 sm:gap-6">
      <!-- Left Column: Main Content -->
      <div class="lg:col-span-2 space-y-4 sm:space-y-6">
        <!-- Entity Breakdown -->
        <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
          <h3 class="text-sm font-semibold text-white mb-4">Entity Breakdown</h3>
          <%= if @entities != [] do %>
            <div class="space-y-3">
              <%= if @persons > 0 do %>
                <div class="flex items-center justify-between">
                  <div class="flex items-center gap-2">
                    <span class="p-1.5 rounded bg-purple-500/10 text-sm">&#128100;</span>
                    <span class="text-sm text-gray-300">Persons</span>
                  </div>
                  <div class="flex items-center gap-3">
                    <div class="w-16 sm:w-32 bg-white/10 rounded-full h-2">
                      <div
                        class="bg-purple-500 h-2 rounded-full"
                        style={"width: #{if @entities != [], do: round(@persons / length(@entities) * 100), else: 0}%"}
                      >
                      </div>
                    </div>
                    <span class="text-sm font-medium text-white w-8 text-right">{@persons}</span>
                  </div>
                </div>
              <% end %>
              <%= if @companies > 0 do %>
                <div class="flex items-center justify-between">
                  <div class="flex items-center gap-2">
                    <span class="p-1.5 rounded bg-blue-500/10 text-sm">&#127970;</span>
                    <span class="text-sm text-gray-300">Companies</span>
                  </div>
                  <div class="flex items-center gap-3">
                    <div class="w-16 sm:w-32 bg-white/10 rounded-full h-2">
                      <div
                        class="bg-blue-500 h-2 rounded-full"
                        style={"width: #{if @entities != [], do: round(@companies / length(@entities) * 100), else: 0}%"}
                      >
                      </div>
                    </div>
                    <span class="text-sm font-medium text-white w-8 text-right">{@companies}</span>
                  </div>
                </div>
              <% end %>
              <%= if @domains > 0 do %>
                <div class="flex items-center justify-between">
                  <div class="flex items-center gap-2">
                    <span class="p-1.5 rounded bg-green-500/10 text-sm">&#127760;</span>
                    <span class="text-sm text-gray-300">Domains</span>
                  </div>
                  <div class="flex items-center gap-3">
                    <div class="w-16 sm:w-32 bg-white/10 rounded-full h-2">
                      <div
                        class="bg-green-500 h-2 rounded-full"
                        style={"width: #{if @entities != [], do: round(@domains / length(@entities) * 100), else: 0}%"}
                      >
                      </div>
                    </div>
                    <span class="text-sm font-medium text-white w-8 text-right">{@domains}</span>
                  </div>
                </div>
              <% end %>
              <%= if @assets > 0 do %>
                <div class="flex items-center justify-between">
                  <div class="flex items-center gap-2">
                    <span class="p-1.5 rounded bg-yellow-500/10 text-sm">&#128176;</span>
                    <span class="text-sm text-gray-300">Assets</span>
                  </div>
                  <div class="flex items-center gap-3">
                    <div class="w-16 sm:w-32 bg-white/10 rounded-full h-2">
                      <div
                        class="bg-yellow-500 h-2 rounded-full"
                        style={"width: #{if @entities != [], do: round(@assets / length(@entities) * 100), else: 0}%"}
                      >
                      </div>
                    </div>
                    <span class="text-sm font-medium text-white w-8 text-right">{@assets}</span>
                  </div>
                </div>
              <% end %>
            </div>
          <% else %>
            <div class="text-center py-6">
              <p class="text-sm text-gray-500">No entities in this case yet.</p>
              <.link
                navigate={~p"/hub/dd/entities"}
                class="mt-2 inline-block text-sm text-blue-400 hover:underline"
              >
                Add entities to get started
              </.link>
            </div>
          <% end %>
        </div>
        
    <!-- Top Entities Preview -->
        <%= if @entities != [] do %>
          <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
            <div class="flex items-center justify-between mb-3 sm:mb-4">
              <h3 class="text-sm font-semibold text-white">Entities</h3>
              <button
                phx-click="switch_tab"
                phx-value-tab="entities"
                class="text-xs text-blue-400 hover:underline"
              >
                View all ({length(@entities)})
              </button>
            </div>
            <div class="space-y-1 sm:space-y-2">
              <%= for entity <- Enum.take(@entities, 6) do %>
                <div
                  class="relative flex items-center justify-between p-2 sm:p-3 rounded-lg hover:bg-white/5 active:bg-white/5 transition-colors group"
                  x-data="{ showQuickView: false }"
                  x-on:mouseenter="showQuickView = true"
                  x-on:mouseleave="showQuickView = false"
                >
                  <.link
                    navigate={~p"/hub/dd/entities/#{entity.id}"}
                    class="flex items-center gap-3 min-w-0 flex-1"
                  >
                    <span class={entity_icon_class(entity.type) <> " !p-1.5 !text-sm flex-shrink-0"}>
                      {entity_icon(entity.type)}
                    </span>
                    <div class="min-w-0">
                      <div class="text-sm font-medium text-white truncate">{entity.name}</div>
                      <div class="text-xs text-gray-500 flex items-center gap-2">
                        <span>{String.capitalize(to_string(entity.type))}</span>
                        <%= if risk = get_in(entity.analysis, ["risk_assessment", "results", "overall_risk"]) do %>
                          <span class={[
                            "px-1 py-0 text-[9px] font-semibold rounded",
                            entity_risk_class(risk)
                          ]}>
                            {risk}
                          </span>
                        <% end %>
                      </div>
                    </div>
                  </.link>
                  <div class="flex items-center gap-1 sm:gap-1.5 flex-shrink-0">
                    <!-- Social links from entity identifiers (hidden on small mobile) -->
                    <%= for {k, v} <- Enum.take(Enum.filter(entity.identifiers, fn {_k, v} -> identifier_is_url?(v) end), 3) do %>
                      <a
                        href={v}
                        target="_blank"
                        rel="noopener"
                        class="p-1 rounded hover:bg-white/10 transition-colors"
                        title={identifier_display_key(k)}
                      >
                        <span class={[
                          "flex items-center justify-center w-5 h-5 rounded text-[8px] font-bold",
                          social_icon_class(k)
                        ]}>
                          {social_icon_letter(k)}
                        </span>
                      </a>
                    <% end %>
                    <span class="px-2 py-0.5 text-xs bg-white/10 rounded text-gray-400">
                      {map_size(entity.identifiers)} IDs
                    </span>
                    <button
                      phx-click="quick_investigate_entity"
                      phx-value-entity_id={entity.id}
                      class="p-1.5 rounded text-gray-500 hover:text-indigo-400 hover:bg-indigo-500/10 sm:opacity-0 sm:group-hover:opacity-100 transition-opacity"
                      title="Investigate"
                    >
                      <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                        />
                      </svg>
                    </button>
                    <.link
                      navigate={~p"/hub/dd/entities/#{entity.id}"}
                      class="p-1.5 rounded text-gray-500 hover:text-blue-400 hover:bg-blue-500/10"
                    >
                      <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
                      </svg>
                    </.link>
                  </div>
                  
    <!-- Quick Preview Popover -->
                  <div
                    x-show="showQuickView"
                    x-transition:enter="transition ease-out duration-200"
                    x-transition:enter-start="opacity-0 transform scale-95"
                    x-transition:enter-end="opacity-100 transform scale-100"
                    x-transition:leave="transition ease-in duration-200"
                    x-transition:leave-start="opacity-100 transform scale-100"
                    x-transition:leave-end="opacity-0 transform scale-95"
                    class="absolute z-50 top-full mt-2 left-0 right-0 bg-gray-800 border border-gray-700 rounded-lg shadow-xl p-4"
                    x-cloak
                  >
                    <div class="space-y-3">
                      <!-- Entity Header -->
                      <div class="flex items-center gap-3">
                        <span class={entity_icon_class(entity.type) <> " !p-2 !text-base"}>
                          {entity_icon(entity.type)}
                        </span>
                        <div class="min-w-0 flex-1">
                          <h4 class="text-white font-medium truncate">{entity.name}</h4>
                          <p class="text-gray-400 text-sm">{String.capitalize(to_string(entity.type))}</p>
                        </div>
                        <%= if footprint = calculate_digital_footprint_aggregate(entity) do %>
                          <div class="text-right">
                            <div class="text-lg font-bold text-blue-400">{footprint.total_score}</div>
                            <div class="text-xs text-gray-500">Footprint</div>
                          </div>
                        <% end %>
                      </div>
                      
    <!-- Platform Badges (Top 6) -->
                      <%= if footprint = calculate_digital_footprint_aggregate(entity) do %>
                        <div class="flex flex-wrap gap-1">
                          <%= for {platform, confidence} <- Enum.take(footprint.platform_categories, 6) do %>
                            <a
                              href={platform_url(platform, entity)}
                              target="_blank"
                              rel="noopener"
                              class="inline-flex items-center px-2 py-1 text-xs rounded bg-blue-500/20 text-blue-300 hover:bg-blue-500/30 transition-colors"
                            >
                              {platform_display_name(platform)}
                              <span class="ml-1 text-[10px] opacity-75">({confidence}%)</span>
                            </a>
                          <% end %>
                          <%= if map_size(footprint.platform_categories) > 6 do %>
                            <span class="inline-flex items-center px-2 py-1 text-xs rounded bg-gray-600 text-gray-300">
                              +{map_size(footprint.platform_categories) - 6} more
                            </span>
                          <% end %>
                        </div>
                      <% end %>
                      
    <!-- Navigation Prompt -->
                      <div class="flex items-center justify-between pt-2 border-t border-gray-700">
                        <p class="text-xs text-gray-400">Click to view full details</p>
                        <div class="flex items-center text-xs text-blue-400">
                          <span>View details</span>
                          <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
                          </svg>
                        </div>
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Relationship Types -->
        <%= if @rel_types != [] do %>
          <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
            <div class="flex items-center justify-between mb-3 sm:mb-4">
              <h3 class="text-sm font-semibold text-white">Relationship Types</h3>
              <button
                phx-click="switch_tab"
                phx-value-tab="graph"
                class="text-xs text-blue-400 hover:underline"
              >
                View graph
              </button>
            </div>
            <div class="flex flex-wrap gap-1.5 sm:gap-2">
              <%= for {label, count} <- @rel_types do %>
                <span class="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm bg-blue-500/10 text-blue-300 rounded-lg border border-blue-500/20">
                  {label}
                  <span class="px-1.5 py-0.5 text-xs font-medium bg-blue-500/10 rounded">{count}</span>
                </span>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Notes -->
        <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
          <div class="flex items-center justify-between mb-3">
            <h3 class="text-sm font-semibold text-white">Investigation Notes</h3>
            <%= if not @editing_notes do %>
              <button phx-click="edit_notes" class="text-xs text-blue-400 hover:underline hover:text-blue-300">Edit</button>
            <% end %>
          </div>
          <%= if @editing_notes do %>
            <form phx-submit="save_notes">
              <textarea
                name="notes"
                rows="6"
                class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"
              >{@case_data.notes}</textarea>
              <div class="mt-2 flex justify-end gap-2">
                <button type="button" phx-click="cancel_notes" class="px-3 py-1.5 text-sm text-gray-400">
                  Cancel
                </button>
                <button type="submit" class="px-3 py-1.5 text-sm bg-blue-600 text-white rounded-lg hover:bg-blue-700">
                  Save Notes
                </button>
              </div>
            </form>
          <% else %>
            <%= if @case_data.notes != "" do %>
              <div class="prose prose-invert prose-sm max-w-none
                          prose-headings:text-white prose-p:text-gray-300 prose-a:text-blue-400
                          prose-strong:text-white prose-code:text-emerald-400
                          prose-li:text-gray-300 prose-blockquote:border-blue-500 prose-blockquote:text-gray-400">
                {render_markdown_safe(@case_data.notes)}
              </div>
            <% else %>
              <div class="text-center py-6">
                <svg
                  class="mx-auto h-8 w-8 text-gray-500"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z"
                  />
                </svg>
                <p class="mt-2 text-sm text-gray-500">
                  No notes yet. Click Edit to add investigation notes.
                </p>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
      
    <!-- Right Column: Sidebar (sticky) -->
      <div class="space-y-4 sm:space-y-6 lg:sticky lg:top-6 lg:self-start">
        <!-- Case Info Card -->
        <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
          <h3 class="text-sm font-semibold text-white mb-3 sm:mb-4">Case Information</h3>
          <dl class="space-y-3">
            <div class="flex items-center justify-between">
              <dt class="text-xs text-gray-400">Status</dt>
              <dd>
                <span class={case_status_badge(@case_data.status)}>{PrismaticDd.Case.status_label(@case_data.status)}</span>
              </dd>
            </div>
            <div class="flex items-center justify-between">
              <dt class="text-xs text-gray-400">Risk Level</dt>
              <dd>
                <span class={case_risk_badge(@case_data.risk_level)}>
                  {PrismaticDd.Case.risk_label(@case_data.risk_level)} risk
                </span>
              </dd>
            </div>
            <div class="border-t border-white/5 pt-3">
              <dt class="text-xs text-gray-400 mb-1">Case ID</dt>
              <dd class="text-xs font-mono text-gray-300 break-all">{@case_data.id}</dd>
            </div>
            <div>
              <dt class="text-xs text-gray-400 mb-1">Created</dt>
              <dd class="text-sm text-white" title={format_date(@case_data.created_at)}>
                {relative_time(@case_data.created_at)}
                <span class="text-[10px] text-gray-500 ml-1">({format_date(@case_data.created_at)})</span>
              </dd>
            </div>
            <div>
              <dt class="text-xs text-gray-400 mb-1">Last Updated</dt>
              <dd class="text-sm text-white" title={format_date(@case_data.updated_at)}>
                {relative_time(@case_data.updated_at)}
                <span class="text-[10px] text-gray-500 ml-1">({format_date(@case_data.updated_at)})</span>
              </dd>
            </div>
          </dl>
        </div>
        
    <!-- Tags -->
        <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
          <h3 class="text-sm font-semibold text-white mb-3">Tags</h3>
          <%= if @case_data.tags != [] do %>
            <div class="flex flex-wrap gap-2">
              <%= for tag <- @case_data.tags do %>
                <span class="px-2.5 py-1 text-xs font-medium bg-white/10 text-gray-300 rounded-lg">
                  {tag}
                </span>
              <% end %>
            </div>
          <% else %>
            <p class="text-xs text-gray-500">No tags assigned.</p>
          <% end %>
        </div>
        
    <!-- Enhanced Digital Footprint -->
        <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
          <div class="flex items-center justify-between mb-3 sm:mb-4">
            <div class="flex items-center gap-2">
              <svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 12a9 9 0 01-9 9m9-9a9 9 0 00-9-9m9 9H3m9 9a9 9 0 01-9-9m9 9c1.657 0 3-4.03 3-9s-1.343-9-3-9m0 18c-1.657 0-3-4.03-3-9s1.343-9 3-9m-9 9a9 9 0 019-9"
                />
              </svg>
              <h3 class="text-sm font-semibold text-white">Digital Footprint</h3>
            </div>
            <%= if @digital_footprint_aggregate.total_score > 0 do %>
              <span class={[
                "px-2 py-0.5 text-[10px] font-bold rounded-full",
                footprint_score_badge_class(@digital_footprint_aggregate.total_score)
              ]}>
                {footprint_score_label(@digital_footprint_aggregate.total_score)}
              </span>
            <% end %>
          </div>

          <%= if @digital_footprint_aggregate.total_score > 0 do %>
            <!-- Central Score Gauge -->
            <div class="flex items-center gap-4 mb-4 p-3 bg-white/5 rounded-lg border border-white/5">
              <div class="relative flex-shrink-0">
                <svg width="56" height="56" viewBox="0 0 56 56" class="transform -rotate-90">
                  <circle cx="28" cy="28" r="24" fill="none" stroke="currentColor" stroke-width="4" class="text-white/5" />
                  <circle
                    cx="28"
                    cy="28"
                    r="24"
                    fill="none"
                    stroke-width="4"
                    stroke-linecap="round"
                    class={footprint_gauge_stroke_class(@digital_footprint_aggregate.total_score)}
                    stroke-dasharray={footprint_gauge_dasharray(@digital_footprint_aggregate.total_score, 10)}
                  />
                </svg>
                <div class="absolute inset-0 flex items-center justify-center">
                  <span class={[
                    "text-base font-bold",
                    footprint_gauge_text_class(@digital_footprint_aggregate.total_score)
                  ]}>
                    {@digital_footprint_aggregate.total_score}
                  </span>
                </div>
              </div>
              <div class="flex-1 min-w-0">
                <div class="text-xs font-medium text-gray-300 mb-1">Aggregate Score</div>
                <div class="w-full bg-white/5 rounded-full h-1">
                  <div
                    class={[
                      "h-1 rounded-full transition-all",
                      footprint_bar_class(@digital_footprint_aggregate.total_score)
                    ]}
                    style={"width: #{min(@digital_footprint_aggregate.total_score * 10, 100)}%"}
                  >
                  </div>
                </div>
                <div class="flex items-center justify-between mt-1.5">
                  <span class="text-[10px] text-gray-500">
                    {length(@digital_footprint_aggregate.contributing_entities)} entities
                  </span>
                  <span class="text-[10px] text-gray-500">
                    {footprint_platform_count(@digital_footprint_aggregate)} platforms
                  </span>
                </div>
              </div>
            </div>
            
    <!-- Platform Category Breakdown -->
            <%= if map_size(@digital_footprint_aggregate.platform_categories) > 0 do %>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 mb-3">
                <%= for {category, count} <- Enum.sort_by(@digital_footprint_aggregate.platform_categories, fn {_, c} -> c end, :desc) do %>
                  <div class="flex items-center gap-2 p-1.5 rounded bg-white/5">
                    <div class={["w-1.5 h-1.5 rounded-full flex-shrink-0", platform_category_dot_class(category)]}></div>
                    <span class="text-[10px] text-gray-400 truncate capitalize">{category}</span>
                    <span class="text-[10px] font-medium text-gray-300 ml-auto">{count}</span>
                  </div>
                <% end %>
              </div>
            <% end %>
            
    <!-- Per-Entity Footprint Scores -->
            <div class="space-y-1.5">
              <div class="text-[10px] font-medium text-gray-500 uppercase tracking-wider mb-2">Entity Breakdown</div>
              <%= for entity <- Enum.take(@digital_footprint_aggregate.contributing_entities, 6) do %>
                <div class="flex items-center gap-2 p-2 bg-white/5 rounded-lg border border-white/5 hover:border-white/10 transition-colors">
                  <span class={entity_icon_class(entity.type) <> " !p-1 !text-xs flex-shrink-0"}>
                    {entity_icon(entity.type)}
                  </span>
                  <div class="min-w-0 flex-1">
                    <div class="text-xs font-medium text-white truncate">{entity.name}</div>
                    <%= if Map.get(entity, :platforms, []) != [] do %>
                      <div class="flex flex-wrap gap-0.5 mt-0.5">
                        <%= for platform <- Enum.take(entity.platforms, 4) do %>
                          <span class={[
                            "inline-flex items-center justify-center w-4 h-4 rounded text-[7px] font-bold",
                            social_icon_class(platform)
                          ]}>
                            {String.upcase(String.slice(to_string(platform), 0, 1))}
                          </span>
                        <% end %>
                        <%= if length(Map.get(entity, :platforms, [])) > 4 do %>
                          <span class="text-[7px] text-gray-500">+{length(entity.platforms) - 4}</span>
                        <% end %>
                      </div>
                    <% end %>
                  </div>
                  <div class="flex items-center gap-1.5 flex-shrink-0">
                    <!-- Mini ring gauge -->
                    <div class="relative">
                      <svg width="24" height="24" viewBox="0 0 24 24" class="transform -rotate-90">
                        <circle
                          cx="12"
                          cy="12"
                          r="9"
                          fill="none"
                          stroke="currentColor"
                          stroke-width="2"
                          class="text-white/5"
                        />
                        <circle
                          cx="12"
                          cy="12"
                          r="9"
                          fill="none"
                          stroke-width="2"
                          stroke-linecap="round"
                          class={footprint_gauge_stroke_class(entity.footprint_score)}
                          stroke-dasharray={footprint_gauge_dasharray(entity.footprint_score, 10)}
                        />
                      </svg>
                      <div class="absolute inset-0 flex items-center justify-center">
                        <span class={["text-[8px] font-bold", footprint_gauge_text_class(entity.footprint_score)]}>
                          {entity.footprint_score}
                        </span>
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
              <%= if length(@digital_footprint_aggregate.contributing_entities) > 6 do %>
                <div class="text-[10px] text-gray-500 text-center pt-1">
                  +{length(@digital_footprint_aggregate.contributing_entities) - 6} more entities
                </div>
              <% end %>
            </div>
          <% else %>
            <!-- Case-Level Digital Footprint (from metadata) -->
            <%= if is_map(@case_data.metadata) && is_map(Map.get(@case_data.metadata, "digital_footprint")) do %>
              <% footprint_map = @case_data.metadata["digital_footprint"] %>
              <% platform_count = map_size(footprint_map) %>
              <!-- Platform count summary -->
              <div class="flex items-center gap-3 mb-3 p-2.5 bg-blue-500/5 border border-blue-500/10 rounded-lg">
                <div class="flex items-center justify-center w-8 h-8 rounded-full bg-blue-500/10">
                  <span class="text-sm font-bold text-blue-400">{platform_count}</span>
                </div>
                <div>
                  <div class="text-xs font-medium text-blue-300">Platforms Found</div>
                  <div class="text-[10px] text-blue-400/60">Across social and professional networks</div>
                </div>
              </div>
              
    <!-- Platform grid -->
              <div class="space-y-1.5">
                <%= for {platform, url} <- Enum.sort_by(footprint_map, fn {k, _} -> k end) do %>
                  <a
                    href={url}
                    target="_blank"
                    rel="noopener noreferrer"
                    class="flex items-center gap-2.5 px-3 py-2 rounded-lg bg-white/5 border border-white/5 hover:border-white/10 hover:bg-white/5 transition-all group"
                  >
                    <span class={[
                      "flex items-center justify-center w-7 h-7 rounded-md text-xs font-bold flex-shrink-0",
                      social_icon_class(platform)
                    ]}>
                      {social_icon_letter(platform)}
                    </span>
                    <div class="flex-1 min-w-0">
                      <div class="text-xs font-medium text-white group-hover:text-blue-400 capitalize">{platform}</div>
                      <div class="text-[10px] text-gray-500 truncate">{url}</div>
                    </div>
                    <div class="flex items-center gap-1 flex-shrink-0">
                      <span class="w-1.5 h-1.5 rounded-full bg-green-500/60"></span>
                      <svg
                        class="w-3 h-3 text-gray-500 group-hover:text-blue-400 transition-colors"
                        fill="none"
                        stroke="currentColor"
                        viewBox="0 0 24 24"
                      >
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14"
                        />
                      </svg>
                    </div>
                  </a>
                <% end %>
              </div>
            <% else %>
              <div class="text-center py-6">
                <div class="mx-auto w-12 h-12 rounded-full bg-white/5 flex items-center justify-center mb-3">
                  <svg class="w-6 h-6 text-gray-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="1.5"
                      d="M21 12a9 9 0 01-9 9m9-9a9 9 0 00-9-9m9 9H3m9 9a9 9 0 01-9-9m9 9c1.657 0 3-4.03 3-9s-1.343-9-3-9m0 18c-1.657 0-3-4.03-3-9s1.343-9 3-9m-9 9a9 9 0 019-9"
                    />
                  </svg>
                </div>
                <p class="text-xs text-gray-500 mb-1">No digital footprint data</p>
                <p class="text-[10px] text-gray-500">Run entity analysis to generate footprint scores</p>
              </div>
            <% end %>
          <% end %>
        </div>
        
    <!-- Investigation Intelligence -->
        <%= if is_map(@case_data.metadata) && map_size(@case_data.metadata) > 0 do %>
          <div class="bg-gray-950 rounded-lg border border-white/5 overflow-hidden">
            <!-- Subject Header -->
            <%= if @case_data.metadata["subject"] do %>
              <div class="px-5 py-4 bg-gradient-to-r from-indigo-600/10 to-blue-600/10 border-b border-white/5">
                <div class="flex items-center gap-3">
                  <div class={"flex-shrink-0 w-9 h-9 flex items-center justify-center rounded-lg #{metadata_subject_bg(@case_data.metadata["subject_type"])}"}>
                    <span class="text-lg">{metadata_subject_icon(@case_data.metadata["subject_type"])}</span>
                  </div>
                  <div class="min-w-0 flex-1">
                    <div class="text-sm font-semibold text-white truncate">{@case_data.metadata["subject"]}</div>
                    <div class="text-[10px] text-gray-400 uppercase tracking-wider">
                      {metadata_subject_label(@case_data.metadata["subject_type"])} Investigation
                    </div>
                  </div>
                </div>
              </div>
            <% end %>

            <div class="p-5 space-y-4">
              <!-- Confidence Gauge -->
              <%= if @case_data.metadata["confidence"] do %>
                <% confidence_pct = Float.round((@case_data.metadata["confidence"] || 0) * 100, 0) %>
                <div>
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-xs font-medium text-gray-400">Confidence Level</span>
                    <span class={["text-sm font-bold", confidence_color_class(confidence_pct)]}>{confidence_pct}%</span>
                  </div>
                  <div class="w-full bg-white/5 rounded-full h-2">
                    <div
                      class={["h-2 rounded-full transition-all duration-700", confidence_bar_class(confidence_pct)]}
                      style={"width: #{confidence_pct}%"}
                    >
                    </div>
                  </div>
                  <div class="flex items-center justify-between mt-1">
                    <span class="text-[10px] text-gray-500">Low</span>
                    <span class={["text-[10px] font-medium", confidence_color_class(confidence_pct)]}>
                      {confidence_label(confidence_pct)}
                    </span>
                    <span class="text-[10px] text-gray-500">High</span>
                  </div>
                </div>
              <% end %>
              
    <!-- Key Metrics Grid -->
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
                <%= if @case_data.metadata["findings_count"] do %>
                  <div class="p-3 bg-white/5 rounded-lg border border-white/5 hover:border-blue-500/20 transition-colors group">
                    <div class="text-xl font-bold text-white group-hover:text-blue-400 transition-colors">
                      {@case_data.metadata["findings_count"]}
                    </div>
                    <div class="text-[10px] text-gray-400 uppercase tracking-wider mt-0.5">Findings</div>
                  </div>
                <% end %>
                <%= if @case_data.metadata["agents_deployed"] do %>
                  <div class="p-3 bg-white/5 rounded-lg border border-white/5 hover:border-purple-500/20 transition-colors group">
                    <div class="text-xl font-bold text-white group-hover:text-purple-400 transition-colors">
                      {@case_data.metadata["agents_deployed"]}
                    </div>
                    <div class="text-[10px] text-gray-400 uppercase tracking-wider mt-0.5">Agents</div>
                  </div>
                <% end %>
                <%= if @case_data.metadata["entities_count"] do %>
                  <div class="p-3 bg-white/5 rounded-lg border border-white/5 hover:border-emerald-500/20 transition-colors group">
                    <div class="text-xl font-bold text-white group-hover:text-emerald-400 transition-colors">
                      {@case_data.metadata["entities_count"]}
                    </div>
                    <div class="text-[10px] text-gray-400 uppercase tracking-wider mt-0.5">Entities</div>
                  </div>
                <% end %>
                <%= if @case_data.metadata["relationships_count"] do %>
                  <div class="p-3 bg-white/5 rounded-lg border border-white/5 hover:border-yellow-500/20 transition-colors group">
                    <div class="text-xl font-bold text-white group-hover:text-yellow-400 transition-colors">
                      {@case_data.metadata["relationships_count"]}
                    </div>
                    <div class="text-[10px] text-gray-400 uppercase tracking-wider mt-0.5">Relations</div>
                  </div>
                <% end %>
              </div>
              
    <!-- Investigation Depth -->
              <%= if @case_data.metadata["investigation_level"] || @case_data.metadata["execution_waves"] do %>
                <div class="flex items-center gap-3">
                  <%= if @case_data.metadata["investigation_level"] do %>
                    <div class="flex-1 p-2.5 bg-white/5 rounded-lg border border-white/5">
                      <div class="flex items-center gap-2">
                        <div class="flex items-center justify-center w-7 h-7 rounded-md bg-blue-500/10">
                          <span class="text-xs font-bold text-blue-400">L{@case_data.metadata["investigation_level"]}</span>
                        </div>
                        <div>
                          <div class="text-xs font-medium text-white">
                            Level {metadata_investigation_depth_label(@case_data.metadata["investigation_level"])}
                          </div>
                          <div class="text-[10px] text-gray-500">Investigation Depth</div>
                        </div>
                      </div>
                    </div>
                  <% end %>
                  <%= if @case_data.metadata["execution_waves"] do %>
                    <div class="flex-1 p-2.5 bg-white/5 rounded-lg border border-white/5">
                      <div class="flex items-center gap-2">
                        <div class="flex items-center justify-center w-7 h-7 rounded-md bg-purple-500/10">
                          <span class="text-xs font-bold text-purple-400">{@case_data.metadata["execution_waves"]}</span>
                        </div>
                        <div>
                          <div class="text-xs font-medium text-white">{@case_data.metadata["execution_waves"]} Waves</div>
                          <div class="text-[10px] text-gray-500">Execution Rounds</div>
                        </div>
                      </div>
                    </div>
                  <% end %>
                </div>
              <% end %>
              
    <!-- OSINT Sources -->
              <%= if is_list(@case_data.metadata["osint_sources_used"]) && @case_data.metadata["osint_sources_used"] != [] do %>
                <div>
                  <div class="flex items-center justify-between mb-2">
                    <span class="text-[10px] font-medium text-gray-500 uppercase tracking-wider">OSINT Sources</span>
                    <span class="px-1.5 py-0.5 text-[10px] font-medium bg-blue-500/10 text-blue-400 rounded-full">
                      {length(@case_data.metadata["osint_sources_used"])}
                    </span>
                  </div>
                  <div class="flex flex-wrap gap-1.5">
                    <%= for source <- @case_data.metadata["osint_sources_used"] do %>
                      <span class={[
                        "inline-flex items-center gap-1 px-2 py-1 text-[10px] font-medium rounded-md border transition-colors cursor-default",
                        osint_source_class(source)
                      ]}>
                        <span class={"w-1.5 h-1.5 rounded-full flex-shrink-0 " <> osint_source_dot(source)}></span>
                        {format_osint_source(source)}
                      </span>
                    <% end %>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Entity Identifiers & Links -->
        <%= if @entities != [] do %>
          <div class="bg-gray-950 rounded-lg border border-white/5 overflow-hidden">
            <div class="px-4 py-3 border-b border-white/5">
              <div class="flex items-center gap-2">
                <svg class="w-4 h-4 text-emerald-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
                  />
                </svg>
                <span class="text-xs font-semibold text-white">References & Links</span>
              </div>
            </div>
            <div class="p-3 space-y-1.5">
              <%= for entity <- Enum.take(@entities, 5) do %>
                <%= for {key, value} <- Enum.take(Enum.sort_by(entity.identifiers, fn {k, _} -> k end), 5) do %>
                  <%= if identifier_is_url?(value) do %>
                    <a
                      href={value}
                      target="_blank"
                      rel="noopener noreferrer"
                      class="flex items-center gap-2 px-2.5 py-1.5 rounded-md hover:bg-white/5 transition-colors group"
                    >
                      <span class={[
                        "flex items-center justify-center w-5 h-5 rounded text-[9px] font-bold flex-shrink-0",
                        identifier_icon_class(key)
                      ]}>
                        {identifier_icon_letter(key)}
                      </span>
                      <div class="flex-1 min-w-0">
                        <div class="text-[11px] text-gray-300 group-hover:text-blue-400 truncate">{entity.name}</div>
                        <div class="text-[10px] text-gray-600 truncate">{identifier_display_key(key)}</div>
                      </div>
                      <svg
                        class="w-3 h-3 text-gray-600 group-hover:text-blue-400 flex-shrink-0"
                        fill="none"
                        stroke="currentColor"
                        viewBox="0 0 24 24"
                      >
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14"
                        />
                      </svg>
                    </a>
                  <% else %>
                    <div class="flex items-center gap-2 px-2.5 py-1.5 rounded-md">
                      <span class={[
                        "flex items-center justify-center w-5 h-5 rounded text-[9px] font-bold flex-shrink-0",
                        identifier_icon_class(key)
                      ]}>
                        {identifier_icon_letter(key)}
                      </span>
                      <div class="flex-1 min-w-0">
                        <div class="text-[11px] text-gray-300 truncate">{value}</div>
                        <div class="text-[10px] text-gray-600">{identifier_display_key(key)} / {entity.name}</div>
                      </div>
                    </div>
                  <% end %>
                <% end %>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Quick Actions -->
        <div class="bg-gray-950 rounded-lg border border-white/5 overflow-hidden">
          <div class="px-4 py-3 border-b border-white/5">
            <div class="flex items-center gap-2">
              <svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
              </svg>
              <span class="text-xs font-semibold text-white">Quick Actions</span>
            </div>
          </div>
          <div class="p-2 space-y-0.5">
            <.link
              navigate={~p"/hub/dd/cases/#{@case_data.id}/investigate"}
              class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md bg-indigo-600/5 text-indigo-400 hover:bg-indigo-600/10 transition-colors font-medium"
            >
              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
              Run OSINT Investigation
            </.link>
            <button
              phx-click="switch_tab"
              phx-value-tab="entities"
              class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
            >
              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"
                />
              </svg>
              Entities ({length(@entities)})
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="graph"
              class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
            >
              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
                />
              </svg>
              Graph ({length(@graph)})
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="readme"
              class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
            >
              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              Report
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="timeline"
              class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
            >
              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              Timeline
            </button>
            <button
              phx-click="export_case_json"
              class="w-full flex items-center gap-2.5 px-3 py-2 text-xs text-left rounded-md hover:bg-white/5 text-gray-400 hover:text-gray-200 transition-colors"
            >
              <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              Export JSON
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp entities_tab(assigns) do
    # Filter and search entities
    filtered_entities = filter_and_search_entities(assigns.entities, assigns.entity_filter, assigns.entity_search_query)
    assigns = assign(assigns, :filtered_entities, filtered_entities)

    ~H"""
    <!-- Search and Filter Controls -->
    <div class="mb-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3 sm:gap-4">
      <div class="flex flex-col sm:flex-row sm:items-center gap-2 sm:gap-4 flex-1">
        <!-- Search Input -->
        <form phx-change="search_entities" class="flex-1 sm:max-w-md">
          <div class="relative">
            <svg
              class="absolute left-3 top-1/2 transform -translate-y-1/2 w-4 h-4 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
              />
            </svg>
            <input
              type="text"
              name="query"
              value={@entity_search_query}
              placeholder="Search entities by name..."
              class="w-full pl-10 pr-4 py-2 text-base sm:text-sm rounded-lg border-white/10 bg-white/5 text-white placeholder-gray-400"
              phx-debounce="300"
            />
          </div>
        </form>
        
    <!-- Filter Dropdown -->
        <div class="flex items-center gap-2 sm:gap-4">
          <div class="relative">
            <select
              phx-change="filter_entities"
              name="filter"
              class="text-base sm:text-sm rounded-lg border-white/10 bg-white/5 text-white pr-8 appearance-none"
            >
              <option value="all" selected={@entity_filter == :all}>All Types</option>
              <option value="person" selected={@entity_filter == :person}>Persons</option>
              <option value="company" selected={@entity_filter == :company}>Companies</option>
              <option value="domain" selected={@entity_filter == :domain}>Domains</option>
              <option value="asset" selected={@entity_filter == :asset}>Assets</option>
            </select>
          </div>
          
    <!-- Results Count -->
          <div class="text-xs sm:text-sm text-gray-400 whitespace-nowrap">
            {length(@filtered_entities)} of {length(@entities)}
          </div>
        </div>
      </div>
      
    <!-- Add Entity Button -->
      <button
        phx-click="toggle_add_entity"
        class="inline-flex items-center justify-center gap-2 px-4 py-2.5 sm:py-2 text-sm bg-blue-600 text-white rounded-lg hover:bg-blue-700 w-full sm:w-auto"
      >
        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
        </svg>
        Add Entity
      </button>
    </div>
    <%= if @show_add_entity do %>
      <div class="mb-4 p-4 bg-blue-500/10 rounded-lg border border-blue-500/20">
        <h4 class="text-sm font-medium text-white mb-3">Add Entity to Case</h4>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-3 max-h-60 overflow-y-auto">
          <%= for entity <- @available_entities, entity.id not in @case_entity_ids do %>
            <button
              phx-click="add_entity_to_case"
              phx-value-entity_id={entity.id}
              class="flex items-center gap-2 p-2 text-left rounded-lg border border-white/5 hover:bg-blue-900/40 transition-colors"
            >
              <span class={entity_icon_class(entity.type)}>{entity_icon(entity.type)}</span>
              <div>
                <div class="text-sm font-medium text-white">{entity.name}</div>
                <div class="text-xs text-gray-400">{entity.type}</div>
              </div>
            </button>
          <% end %>
        </div>
      </div>
    <% end %>
    <%= if Enum.empty?(@filtered_entities) do %>
      <%= if Enum.empty?(@entities) do %>
        <div class="p-12 text-center">
          <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
            />
          </svg>
          <h3 class="mt-4 text-lg font-medium text-white">No entities in this case</h3>
          <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
            Add persons, companies, or other entities to this investigation to start building a relationship graph.
          </p>
          <.link
            navigate={~p"/hub/dd/entities"}
            class="mt-6 inline-flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 font-medium text-sm"
          >
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
            </svg>
            Add Entities
          </.link>
        </div>
      <% else %>
        <div class="p-8 text-center">
          <svg class="mx-auto h-10 w-10 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
            />
          </svg>
          <h3 class="mt-3 text-lg font-medium text-white">No entities match your search</h3>
          <p class="mt-1 text-sm text-gray-400">
            Try adjusting your search terms or filter selection.
          </p>
        </div>
      <% end %>
    <% else %>
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-3 sm:gap-4">
        <%= for entity <- @filtered_entities do %>
          <div class="border border-white/5 rounded-lg p-3 sm:p-4 hover:border-white/10 active:border-white/10 transition-all">
            <!-- Entity Header -->
            <div class="flex items-start justify-between mb-3">
              <div class="flex items-center gap-3">
                <span class={entity_icon_class(entity.type)}>{entity_icon(entity.type)}</span>
                <div>
                  <.link
                    navigate={~p"/hub/dd/entities/#{entity.id}"}
                    class="font-medium text-white hover:text-blue-400"
                  >
                    {entity.name}
                  </.link>
                  <div class="text-xs text-gray-500">{String.capitalize(to_string(entity.type))}</div>
                </div>
              </div>
              <div class="flex items-center gap-1.5">
                <%= if entity.analysis["risk_assessment"] do %>
                  <% risk = get_in(entity.analysis, ["risk_assessment", "results", "overall_risk"]) %>
                  <%= if risk do %>
                    <span class={[
                      "px-2 py-0.5 text-[10px] font-semibold rounded border",
                      entity_risk_class(risk)
                    ]}>
                      {risk}
                    </span>
                  <% end %>
                <% end %>
                <button
                  phx-click="remove_entity"
                  phx-value-id={entity.id}
                  class="p-1 text-gray-500 hover:text-indigo-400 rounded hover:bg-indigo-500/10"
                  title="Remove from case"
                >
                  <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                  </svg>
                </button>
              </div>
            </div>
            
    <!-- Key Identifiers -->
            <%= if map_size(entity.identifiers) > 0 do %>
              <div class="space-y-1.5 mb-3">
                <%= for {k, v} <- entity.identifiers, identifier_is_url?(v) do %>
                  <a
                    href={v}
                    target="_blank"
                    rel="noopener"
                    class="flex items-center gap-2 text-xs text-gray-400 hover:text-blue-400 group"
                  >
                    <span class={[
                      "flex items-center justify-center w-5 h-5 rounded text-[9px] font-bold flex-shrink-0",
                      social_icon_class(k)
                    ]}>
                      {social_icon_letter(k)}
                    </span>
                    <span class="truncate group-hover:text-blue-400">{identifier_display_key(k)}</span>
                    <svg
                      class="w-3 h-3 flex-shrink-0 opacity-0 group-hover:opacity-100"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14"
                      />
                    </svg>
                  </a>
                <% end %>
                <!-- Non-URL identifiers -->
                <div class="flex flex-wrap gap-1.5 mt-1">
                  <%= for {k, v} <- Enum.take(Enum.reject(entity.identifiers, fn {_k, v} -> identifier_is_url?(v) end), 4) do %>
                    <span class="px-1.5 py-0.5 text-[10px] bg-white/5 rounded text-gray-400" title={"#{k}: #{v}"}>
                      {identifier_display_key(k)}: <span class="text-gray-300">{String.slice(to_string(v), 0, 30)}</span>
                    </span>
                  <% end %>
                </div>
              </div>
            <% end %>
            
    <!-- Analysis Summary -->
            <%= if entity.analysis != %{} && map_size(entity.analysis) > 0 do %>
              <div class="flex flex-wrap gap-1.5 mb-3">
                <%= if entity.analysis["identity_verification"] do %>
                  <% verification = get_in(entity.analysis, ["identity_verification", "results", "verification_status"]) %>
                  <%= if verification do %>
                    <span class="px-1.5 py-0.5 text-[10px] rounded bg-green-500/10 text-green-400">
                      ID: {verification}
                    </span>
                  <% end %>
                <% end %>
                <%= if entity.analysis["digital_footprint"] do %>
                  <% score = get_in(entity.analysis, ["digital_footprint", "results", "footprint_score"]) %>
                  <%= if score do %>
                    <span class="px-1.5 py-0.5 text-[10px] rounded bg-purple-500/10 text-purple-400">
                      Footprint: {score}/10
                    </span>
                  <% end %>
                <% end %>
                <%= if entity.analysis["nabla_compliance"] do %>
                  <% trinity = get_in(entity.analysis, ["nabla_compliance", "results", "trinity_gate"]) %>
                  <%= if trinity do %>
                    <span class={[
                      "px-1.5 py-0.5 text-[10px] rounded",
                      if(trinity == "PASS",
                        do: "bg-emerald-500/10 text-emerald-400",
                        else: "bg-indigo-500/10 text-indigo-400"
                      )
                    ]}>
                      Trinity: {trinity}
                    </span>
                  <% end %>
                <% end %>
              </div>
            <% end %>
            
    <!-- Stats & Actions Row -->
            <div class="flex items-center justify-between pt-2 border-t border-white/5">
              <div class="flex items-center gap-3 text-[10px] text-gray-500">
                <span>{map_size(entity.identifiers)} IDs</span>
                <span>{length(entity.documents)} docs</span>
                <span>{map_size(entity.analysis)} analyses</span>
              </div>
              <div class="flex items-center gap-1">
                <.link
                  navigate={~p"/hub/dd/entities/#{entity.id}"}
                  class="px-2 py-1 text-[10px] text-blue-400 hover:bg-blue-500/10 rounded"
                >
                  Details
                </.link>
                <button
                  phx-click="investigate_entity_labs"
                  phx-value-entity_id={entity.id}
                  class="px-2 py-1 text-[10px] text-purple-400 hover:bg-purple-500/10 rounded"
                  title="Try in Labs"
                >
                  Labs
                </button>
                <button
                  phx-click="quick_investigate_entity"
                  phx-value-entity_id={entity.id}
                  class="px-2 py-1 text-[10px] text-indigo-400 hover:bg-indigo-500/10 rounded"
                >
                  Investigate
                </button>
              </div>
            </div>
          </div>
        <% end %>
      </div>
    <% end %>
    """
  end

  defp graph_tab(assigns) do
    graph_json =
      assigns
      |> graph_payload()
      |> Jason.encode!()

    assigns = assign(assigns, :graph_json, graph_json)

    ~H"""
    <%= if Enum.empty?(@graph) do %>
      <div class="p-12 text-center">
        <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
          />
        </svg>
        <h3 class="mt-4 text-lg font-medium text-white">No relationships mapped</h3>
        <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
          Create relationships between entities in this case to visualize the network graph. Add entities first, then link them together.
        </p>
      </div>
    <% else %>
      <div id="dd-entity-graph" phx-hook="DDEntityGraph" data-graph-data={@graph_json} phx-update="ignore">
        <!-- Layout controls -->
        <div class="flex flex-col sm:flex-row sm:items-center gap-2 mb-3">
          <div class="flex items-center gap-1.5 sm:gap-2 overflow-x-auto scrollbar-thin">
            <span class="text-xs font-medium text-gray-400 whitespace-nowrap">Layout:</span>
            <button
              phx-click="change_layout"
              phx-value-layout="fcose"
              class="px-2 py-1.5 sm:py-1 text-xs rounded bg-blue-600 text-white hover:bg-blue-700 whitespace-nowrap"
            >
              Force
            </button>
            <button
              phx-click="change_layout"
              phx-value-layout="dagre"
              class="px-2 py-1.5 sm:py-1 text-xs rounded bg-white/10 text-gray-300 hover:bg-white/[0.15] whitespace-nowrap"
            >
              Hierarchy
            </button>
            <button
              phx-click="change_layout"
              phx-value-layout="cola"
              class="px-2 py-1.5 sm:py-1 text-xs rounded bg-white/10 text-gray-300 hover:bg-white/[0.15] whitespace-nowrap"
            >
              Cola
            </button>
            <button
              phx-click="change_layout"
              phx-value-layout="circle"
              class="px-2 py-1.5 sm:py-1 text-xs rounded bg-white/10 text-gray-300 hover:bg-white/[0.15] whitespace-nowrap"
            >
              Circle
            </button>
          </div>
          <div class="flex-1"></div>
          <div class="flex items-center gap-2 sm:gap-3 text-[10px] sm:text-xs text-gray-400">
            <span class="flex items-center gap-1">
              <span class="w-2.5 h-2.5 sm:w-3 sm:h-3 rounded-full bg-purple-500 inline-block"></span> Person
            </span>
            <span class="flex items-center gap-1">
              <span class="w-2.5 h-2.5 sm:w-3 sm:h-3 rounded bg-blue-500 inline-block"></span> Company
            </span>
            <span class="flex items-center gap-1">
              <span class="w-2.5 h-2.5 sm:w-3 sm:h-3 rotate-45 bg-emerald-500 inline-block"></span> Domain
            </span>
          </div>
        </div>
        <!-- Graph container -->
        <div
          data-graph-container
          class="w-full rounded-lg border border-white/10 bg-gray-950 h-64 sm:h-80 md:h-96 lg:h-[500px] min-h-[300px]"
        >
        </div>
        <!-- Relationship list (fallback/detail) -->
        <details class="mt-4">
          <summary class="text-sm font-medium text-gray-400 cursor-pointer hover:text-gray-300">
            Relationship list ({length(@graph)})
          </summary>
          <div class="mt-2 space-y-2">
            <%= for rel <- @graph do %>
              <% from = Enum.find(@entities, &(&1.id == rel.from_id)) %>
              <% to = Enum.find(@entities, &(&1.id == rel.to_id)) %>
              <div class="flex items-center gap-3 p-2 text-sm bg-gray-950 rounded">
                <span class="font-medium text-white">{(from && from.name) || rel.from_id}</span>
                <span class="px-2 py-0.5 text-xs bg-blue-500/10 text-blue-300 rounded">
                  {PrismaticDd.Graph.Relationship.label(rel.type)}
                </span>
                <span class="font-medium text-white">{(to && to.name) || rel.to_id}</span>
              </div>
            <% end %>
          </div>
        </details>
      </div>
    <% end %>
    """
  end

  defp markdown_tab(assigns) do
    earmark_opts = %Earmark.Options{
      code_class_prefix: "language-",
      smartypants: true,
      gfm_tables: true,
      footnotes: true,
      sub_sup: true,
      pure_links: true
    }

    rendered =
      case Earmark.as_html(assigns.content || "", earmark_opts) do
        {:ok, html, _warnings} ->
          html

        {:error, _html, _errors} ->
          escaped_content =
            assigns.content ||
              ""
              |> Phoenix.HTML.html_escape()
              |> Phoenix.HTML.safe_to_string()

          "<pre>#{escaped_content}</pre>"
      end

    word_count = assigns.content |> Kernel.||("") |> String.split(~r/\s+/, trim: true) |> length()
    assigns = assigns |> assign(:rendered_html, rendered) |> assign(:word_count, word_count)

    ~H"""
    <div>
      <div class="flex items-center justify-between mb-3 sm:mb-4">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-7 h-7 sm:w-8 sm:h-8 flex items-center justify-center rounded-lg bg-blue-500/10">
            <svg class="w-3.5 h-3.5 sm:w-4 sm:h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
          </div>
          <div>
            <h2 class="text-base sm:text-lg font-semibold text-white">{@title}</h2>
            <p class="text-[10px] sm:text-xs text-gray-500">{@word_count} words</p>
          </div>
        </div>
      </div>
      <%= if @rendered_html != "" do %>
        <div
          id={"dd-markdown-#{@tab}"}
          phx-hook="DDMarkdownContent"
          phx-update="ignore"
          class="prose prose-invert prose-sm sm:prose-base max-w-none prose-markdown
                    prose-headings:text-white prose-headings:font-semibold prose-headings:tracking-tight
                    prose-h1:text-xl prose-h1:sm:text-2xl prose-h1:border-b prose-h1:border-white/10 prose-h1:pb-2 prose-h1:sm:pb-3 prose-h1:mb-4 prose-h1:sm:mb-6
                    prose-h2:text-lg prose-h2:sm:text-xl prose-h2:mt-6 prose-h2:sm:mt-8 prose-h2:mb-3 prose-h2:sm:mb-4 prose-h2:border-b prose-h2:border-white/5 prose-h2:pb-2
                    prose-h3:text-base prose-h3:sm:text-lg prose-h3:mt-4 prose-h3:sm:mt-6 prose-h3:mb-2 prose-h3:sm:mb-3
                    prose-p:text-gray-300 prose-p:leading-relaxed
                    prose-a:text-blue-400 prose-a:no-underline hover:prose-a:underline hover:prose-a:text-blue-300
                    prose-strong:text-white prose-strong:font-semibold
                    prose-code:text-emerald-400 prose-code:bg-emerald-500/10 prose-code:px-1.5 prose-code:py-0.5 prose-code:rounded prose-code:text-sm prose-code:font-normal prose-code:before:content-none prose-code:after:content-none
                    prose-pre:bg-gray-950 prose-pre:border prose-pre:border-white/10 prose-pre:rounded-lg prose-pre:relative prose-pre:group
                    prose-table:border-collapse prose-table:w-full prose-table:rounded-lg prose-table:overflow-hidden
                    prose-thead:bg-white/5
                    prose-th:border prose-th:border-white/10 prose-th:px-2 prose-th:sm:px-4 prose-th:py-2 prose-th:sm:py-3 prose-th:text-left prose-th:text-white prose-th:font-semibold prose-th:text-xs prose-th:sm:text-sm
                    prose-td:border prose-td:border-white/10 prose-td:px-2 prose-td:sm:px-4 prose-td:py-2 prose-td:sm:py-3 prose-td:text-gray-300 prose-td:text-xs prose-td:sm:text-sm
                    prose-li:text-gray-300 prose-li:marker:text-gray-500
                    prose-ul:space-y-1 prose-ol:space-y-1
                    prose-blockquote:border-l-4 prose-blockquote:border-blue-500/50 prose-blockquote:text-gray-400
                    prose-blockquote:bg-blue-500/5 prose-blockquote:rounded-r-lg prose-blockquote:py-1 prose-blockquote:italic
                    prose-hr:border-white/10 prose-hr:my-8
                    prose-img:rounded-lg prose-img:shadow-lg"
        >
          {raw(@rendered_html)}
        </div>
      <% else %>
        <div class="text-center py-16">
          <svg class="mx-auto h-12 w-12 text-gray-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="1.5"
              d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
            />
          </svg>
          <h3 class="mt-4 text-sm font-medium text-gray-400">No content yet</h3>
          <p class="mt-1 text-xs text-gray-500">This file is empty or has not been created for this case.</p>
        </div>
      <% end %>
    </div>
    """
  end

  defp case_timeline(assigns) do
    ~H"""
    <%= if Enum.empty?(@entries) do %>
      <div class="p-12 text-center">
        <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
          />
        </svg>
        <h3 class="mt-4 text-lg font-medium text-white">No timeline events</h3>
        <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
          Timeline events will appear as the case evolves.
        </p>
      </div>
    <% else %>
      <ol class="relative border-l border-white/5 ml-2 sm:ml-3">
        <%= for entry <- @entries do %>
          <li class="mb-6 sm:mb-8 ml-4 sm:ml-6">
            <span class={[
              "absolute flex items-center justify-center w-5 h-5 sm:w-6 sm:h-6 rounded-full -left-2.5 sm:-left-3 ring-4 ring-gray-950",
              timeline_dot_class(entry.type)
            ]}>
              <svg class="w-2.5 h-2.5 sm:w-3 sm:h-3 text-white" fill="currentColor" viewBox="0 0 20 20">
                <path d={timeline_icon_path(entry.type)} />
              </svg>
            </span>
            <div class="p-3 sm:p-4 bg-gray-950 rounded-lg border border-white/5">
              <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between mb-1 gap-0.5">
                <span class="text-xs sm:text-sm font-medium text-white">
                  {entry.label}
                </span>
                <time class="text-[10px] sm:text-xs font-normal text-gray-400">
                  {entry.timestamp}
                </time>
              </div>
              <p class="text-xs sm:text-sm text-gray-400">{entry.description}</p>
            </div>
          </li>
        <% end %>
      </ol>
    <% end %>
    """
  end

  # Digital Footprint Modal - extracted from case_timeline to avoid missing assigns crash.
  # This component requires @show_footprint_modal, @digital_footprint_aggregate,
  # @case_entities, @entities, @footprint_focus which are only available in the parent.
  defp digital_footprint_modal(assigns) do
    ~H"""
    <%= if @show_footprint_modal do %>
      <div
        class="fixed inset-0 z-50 overflow-y-auto"
        x-data="{}"
        x-on:keydown.escape="$el.querySelector('[phx-click=hide_footprint_modal]').click()"
      >
        <div class="flex items-center justify-center min-h-screen px-4">
          <div class="fixed inset-0 bg-black bg-opacity-50" phx-click="hide_footprint_modal"></div>

          <div class="relative bg-gray-900 rounded-xl shadow-xl max-w-4xl w-full max-h-[90vh] overflow-hidden">
            <!-- Modal Header -->
            <div class="border-b border-gray-700 p-6">
              <div class="flex items-center justify-between">
                <h2 class="text-xl font-semibold text-white">Digital Footprint Analysis</h2>
                <button phx-click="hide_footprint_modal" class="text-gray-400 hover:text-white">
                  <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                  </svg>
                </button>
              </div>
            </div>
            
    <!-- Modal Content -->
            <div class="p-6 overflow-y-auto max-h-[70vh]">
              <%= case @footprint_focus do %>
                <% "score" -> %>
                  <div class="space-y-6">
                    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
                      <!-- Score Breakdown -->
                      <div class="bg-gray-950 rounded-lg p-4">
                        <h3 class="text-lg font-medium text-white mb-4">Score Analysis</h3>
                        <div class="space-y-3">
                          <div class="flex items-center justify-between">
                            <span class="text-gray-400">Total Score</span>
                            <span class="text-white font-bold">{@digital_footprint_aggregate.total_score}/10</span>
                          </div>
                          <div class="flex items-center justify-between">
                            <span class="text-gray-400">Quality Rating</span>
                            <span class={[
                              "px-2 py-1 text-xs font-bold rounded",
                              footprint_score_badge_class(@digital_footprint_aggregate.total_score)
                            ]}>
                              {footprint_score_label(@digital_footprint_aggregate.total_score)}
                            </span>
                          </div>
                          <div class="flex items-center justify-between">
                            <span class="text-gray-400">Contributing Entities</span>
                            <span class="text-white">
                              {length(@digital_footprint_aggregate.contributing_entities || [])}
                            </span>
                          </div>
                        </div>
                      </div>
                      
    <!-- Score Visualization -->
                      <div class="bg-gray-950 rounded-lg p-4">
                        <h3 class="text-lg font-medium text-white mb-4">Score Distribution</h3>
                        <div class="space-y-3">
                          <%= for entity <- Enum.take(@digital_footprint_aggregate.contributing_entities || [], 5) do %>
                            <div class="flex items-center justify-between">
                              <span class="text-gray-400 text-sm">{entity.name || "Unknown Entity"}</span>
                              <div class="flex items-center gap-2">
                                <div class="w-16 bg-gray-700 rounded-full h-2">
                                  <div
                                    class={[
                                      "h-2 rounded-full transition-all",
                                      footprint_bar_class(entity.footprint_score || 0)
                                    ]}
                                    style={"width: #{min((entity.footprint_score || 0) * 10, 100)}%"}
                                  >
                                  </div>
                                </div>
                                <span class="text-white text-sm font-medium">{entity.footprint_score || 0}</span>
                              </div>
                            </div>
                          <% end %>
                        </div>
                      </div>
                    </div>
                  </div>
                <% "platforms" -> %>
                  <div class="space-y-6">
                    <h3 class="text-lg font-medium text-white">Platform Coverage Details</h3>
                    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
                      <%= for {category, count} <- @digital_footprint_aggregate.platform_categories || [] do %>
                        <div class="bg-gray-950 rounded-lg p-4">
                          <div class="flex items-center gap-2 mb-2">
                            <div class={["w-4 h-4 rounded-full", platform_category_class(category)]}></div>
                            <span class="text-white font-medium capitalize">{to_string(category)}</span>
                          </div>
                          <div class="text-gray-400 text-sm">{count} platforms</div>
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% "entities" -> %>
                  <div class="space-y-6">
                    <h3 class="text-lg font-medium text-white">Entity Breakdown</h3>
                    <div class="space-y-3">
                      <%= for entity <- @digital_footprint_aggregate.contributing_entities || [] do %>
                        <div class="bg-gray-950 rounded-lg p-4">
                          <div class="flex items-center justify-between mb-2">
                            <span class="text-white font-medium">{entity.name || "Unknown Entity"}</span>
                            <span class="text-gray-400 text-sm">Score: {entity.footprint_score || 0}/10</span>
                          </div>
                          <div class="flex flex-wrap gap-1">
                            <%= for platform <- (entity.platforms || []) do %>
                              <span class={["text-xs px-2 py-1 rounded", "bg-gray-700 text-gray-200"]}>
                                {to_string(platform)}
                              </span>
                            <% end %>
                          </div>
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% "progress" -> %>
                  <div class="space-y-6">
                    <h3 class="text-lg font-medium text-white">Analysis Progress</h3>
                    <div class="bg-gray-950 rounded-lg p-6">
                      <div class="space-y-4">
                        <div class="flex justify-between items-center">
                          <span class="text-gray-400">Entities Analyzed</span>
                          <span class="text-white font-bold">
                            {length(@digital_footprint_aggregate.contributing_entities || [])}/{length(@case_entities)}
                          </span>
                        </div>
                        <div class="w-full bg-gray-700 rounded-full h-3">
                          <div
                            class="bg-amber-500 h-3 rounded-full transition-all"
                            style={"width: #{calculate_footprint_progress(@entities, @digital_footprint_aggregate)}%"}
                          >
                          </div>
                        </div>
                        <div class="text-center text-gray-400 text-sm">
                          {calculate_footprint_progress(@entities, @digital_footprint_aggregate)}% Complete
                        </div>
                      </div>
                    </div>
                  </div>
                <% _ -> %>
                  <div class="text-center text-gray-400">
                    <p>Select a focus area to view detailed analysis.</p>
                  </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    <% end %>
    """
  end

  @spec build_timeline(Case.t()) :: [map()]
  defp build_timeline(case_data) do
    created_entry = %{
      type: :created,
      label: "Case created",
      description: "Case \"#{case_data.name}\" was created.",
      timestamp: format_date(case_data.created_at),
      sort_key: case_data.created_at
    }

    entity_entries =
      Enum.map(case_data.entity_ids, fn entity_id ->
        {entity_name, entity_type} =
          case PrismaticDd.get_entity(entity_id) do
            {:ok, entity} -> {entity.name, entity.type}
            _ -> {entity_id, :unknown}
          end

        %{
          type: :entity_added,
          label: "Entity added",
          description: "#{entity_name} (#{entity_type})",
          timestamp: format_date(case_data.updated_at),
          sort_key: case_data.updated_at
        }
      end)

    notes_entry =
      if case_data.notes == "" do
        []
      else
        preview =
          case_data.notes
          |> String.slice(0, 120)
          |> then(fn s ->
            if String.length(case_data.notes) > 120, do: s <> "...", else: s
          end)

        [
          %{
            type: :note,
            label: "Note added",
            description: preview,
            timestamp: format_date(case_data.updated_at),
            sort_key: case_data.updated_at
          }
        ]
      end

    status_entry = %{
      type: :status,
      label: "Current status",
      description: "#{Case.status_label(case_data.status)} | Risk: #{Case.risk_label(case_data.risk_level)}",
      timestamp: format_date(case_data.updated_at),
      sort_key: case_data.updated_at
    }

    [created_entry | entity_entries ++ notes_entry ++ [status_entry]]
  end

  @spec timeline_dot_class(atom()) :: String.t()
  defp timeline_dot_class(type) do
    case type do
      :created -> "bg-green-500"
      :entity_added -> "bg-blue-500"
      :note -> "bg-yellow-500"
      :status -> "bg-purple-500"
      _ -> "bg-gray-500"
    end
  end

  @spec timeline_icon_path(atom()) :: String.t()
  defp timeline_icon_path(type) do
    case type do
      :created ->
        "M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"

      :entity_added ->
        "M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z"

      :note ->
        "M18 5v8a2 2 0 01-2 2h-5l-5 4v-4H4a2 2 0 01-2-2V5a2 2 0 012-2h12a2 2 0 012 2z"

      :status ->
        "M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"

      _ ->
        "M10 18a8 8 0 100-16 8 8 0 000 16z"
    end
  end

  # Helpers

  defp tab_class(active, tab) do
    base =
      "inline-flex items-center gap-1.5 sm:gap-2 px-2.5 sm:px-4 py-2.5 sm:py-3 border-b-2 text-xs sm:text-sm font-medium whitespace-nowrap transition-all duration-200"

    if active == tab do
      "#{base} border-blue-500 text-blue-400 bg-blue-500/5"
    else
      "#{base} border-transparent text-gray-400 hover:text-gray-200 hover:border-gray-500 hover:bg-white/5"
    end
  end

  defp case_status_badge(status) do
    base = "px-2.5 py-1 text-xs font-semibold rounded-full"

    case status do
      :active -> "#{base} bg-green-500/10 text-green-400 border border-green-500/20"
      :draft -> "#{base} bg-white/5 text-gray-400 border border-white/10"
      :review -> "#{base} bg-yellow-500/10 text-yellow-400 border border-yellow-500/20"
      :closed -> "#{base} bg-blue-500/10 text-blue-400 border border-blue-500/20"
      _ -> "#{base} bg-white/5 text-gray-400 border border-white/10"
    end
  end

  defp case_risk_badge(risk) do
    base = "px-2.5 py-1 text-xs font-semibold rounded-full"

    case risk do
      :low -> "#{base} bg-green-500/10 text-green-400 border border-green-500/20"
      :medium -> "#{base} bg-yellow-500/10 text-yellow-400 border border-yellow-500/20"
      :high -> "#{base} bg-orange-500/10 text-orange-400 border border-orange-500/20"
      :critical -> "#{base} bg-indigo-500/10 text-indigo-400 border border-indigo-500/20"
      _ -> "#{base} bg-white/5 text-gray-400 border border-white/10"
    end
  end

  defp entity_icon_class(type) do
    base = "p-2 rounded-lg text-lg"

    case type do
      :person -> "#{base} bg-purple-500/10"
      :company -> "#{base} bg-blue-500/10"
      :domain -> "#{base} bg-green-500/10"
      _ -> "#{base} bg-white/5"
    end
  end

  defp entity_icon(type) do
    case type do
      :person -> "👤"
      :company -> "🏢"
      :domain -> "🌐"
      :asset -> "💰"
      _ -> "📄"
    end
  end

  defp next_status(:draft), do: :active
  defp next_status(:active), do: :review
  defp next_status(:review), do: :closed
  defp next_status(_), do: nil

  defp status_label(status), do: Case.status_label(status)

  # Metadata display helpers

  defp metadata_subject_icon(type) do
    case to_string(type) do
      "person" -> "👤"
      "company" -> "🏢"
      "domain" -> "🌐"
      "network" -> "🕸️"
      _ -> "🔍"
    end
  end

  defp metadata_subject_bg(type) do
    case to_string(type) do
      "person" -> "bg-purple-500/10"
      "company" -> "bg-blue-500/10"
      "domain" -> "bg-emerald-500/10"
      "network" -> "bg-yellow-500/10"
      _ -> "bg-white/10"
    end
  end

  defp metadata_subject_label(nil), do: "General"

  defp metadata_subject_label(type) do
    type |> to_string() |> String.capitalize()
  end

  defp confidence_color_class(pct) when pct >= 90, do: "text-emerald-400"
  defp confidence_color_class(pct) when pct >= 70, do: "text-blue-400"
  defp confidence_color_class(pct) when pct >= 50, do: "text-yellow-400"
  defp confidence_color_class(pct) when pct >= 30, do: "text-orange-400"
  defp confidence_color_class(_), do: "text-indigo-400"

  defp confidence_bar_class(pct) when pct >= 90, do: "bg-emerald-500"
  defp confidence_bar_class(pct) when pct >= 70, do: "bg-blue-500"
  defp confidence_bar_class(pct) when pct >= 50, do: "bg-yellow-500"
  defp confidence_bar_class(pct) when pct >= 30, do: "bg-orange-500"
  defp confidence_bar_class(_), do: "bg-indigo-500"

  defp confidence_label(pct) when pct >= 90, do: "Verified"
  defp confidence_label(pct) when pct >= 70, do: "Strong"
  defp confidence_label(pct) when pct >= 50, do: "Moderate"
  defp confidence_label(pct) when pct >= 30, do: "Limited"
  defp confidence_label(_), do: "Uncertain"

  defp metadata_investigation_depth_label(level) when is_number(level) and level >= 8, do: "Deep"
  defp metadata_investigation_depth_label(level) when is_number(level) and level >= 5, do: "Standard"
  defp metadata_investigation_depth_label(level) when is_number(level) and level >= 3, do: "Surface"
  defp metadata_investigation_depth_label(_), do: "Initial"

  defp osint_source_class(source) do
    case classify_osint_source(source) do
      :code -> "bg-emerald-500/5 text-emerald-400 border-emerald-500/10"
      :social -> "bg-blue-500/5 text-blue-400 border-blue-500/10"
      :professional -> "bg-indigo-500/5 text-indigo-400 border-indigo-500/10"
      :registry -> "bg-yellow-500/5 text-yellow-400 border-yellow-500/10"
      :web -> "bg-purple-500/5 text-purple-400 border-purple-500/10"
      _ -> "bg-white/5 text-gray-400 border-white/10"
    end
  end

  defp osint_source_dot(source) do
    case classify_osint_source(source) do
      :code -> "bg-emerald-400"
      :social -> "bg-blue-400"
      :professional -> "bg-indigo-400"
      :registry -> "bg-yellow-400"
      :web -> "bg-purple-400"
      _ -> "bg-gray-400"
    end
  end

  defp classify_osint_source(source) do
    s = String.downcase(to_string(source))

    cond do
      String.contains?(s, ["github", "gitlab", "npm", "kaggle", "bitbucket"]) -> :code
      String.contains?(s, ["twitter", "facebook", "instagram", "keybase"]) -> :social
      String.contains?(s, ["linkedin", "xing"]) -> :professional
      String.contains?(s, ["ico", "registry", "clay", "check"]) -> :registry
      String.contains?(s, ["web", "search", "medium", "blog"]) -> :web
      true -> :other
    end
  end

  defp format_osint_source(source) do
    source
    |> to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp render_markdown(nil), do: ""
  defp render_markdown(""), do: ""

  defp render_markdown(content) do
    opts = %Earmark.Options{
      code_class_prefix: "language-",
      smartypants: true,
      gfm_tables: true,
      breaks: false,
      footnotes: true,
      sub_sup: true
    }

    case Earmark.as_html(content, opts) do
      {:ok, html, _warnings} ->
        html

      {:error, _html, _errors} ->
        escaped_content =
          content
          |> Phoenix.HTML.html_escape()
          |> Phoenix.HTML.safe_to_string()

        "<pre>#{escaped_content}</pre>"
    end
  end

  # CRITICAL SECURITY FIX: XSS-safe markdown rendering
  # Sanitizes HTML output to prevent stored XSS attacks
  defp render_markdown_safe(nil), do: Phoenix.HTML.raw("")
  defp render_markdown_safe(""), do: Phoenix.HTML.raw("")

  defp render_markdown_safe(content) do
    html = render_markdown(content)

    # Strip dangerous HTML tags to prevent XSS via stored markdown.
    # Allow safe formatting tags only; remove script, iframe, style, etc.
    safe_html =
      html
      |> String.replace(~r/<script[^>]*>.*?<\/script>/is, "")
      |> String.replace(~r/<iframe[^>]*>.*?<\/iframe>/is, "")
      |> String.replace(~r/<style[^>]*>.*?<\/style>/is, "")
      |> String.replace(~r/<link[^>]*\/?>/is, "")
      |> String.replace(~r/\bon\w+\s*=/i, "data-blocked=")

    Phoenix.HTML.raw(safe_html)
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.error("Markdown rendering failed: #{Exception.message(e)}")
      content |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string() |> Phoenix.HTML.raw()
  end

  @valid_tabs ~w(overview entities graph readme agents timeline investigations)a

  defp parse_tab_param(tab_str) when is_binary(tab_str) do
    tab_atom = String.to_existing_atom(tab_str)
    if tab_atom in @valid_tabs, do: tab_atom, else: :overview
  rescue
    ArgumentError -> :overview
  end

  defp case_page_title(case_data, :overview), do: "#{case_data.name} - Due Diligence"
  defp case_page_title(case_data, :entities), do: "Entities - #{case_data.name} - DD"
  defp case_page_title(case_data, :graph), do: "Relationship Graph - #{case_data.name} - DD"
  defp case_page_title(case_data, :readme), do: "README - #{case_data.name} - DD"
  defp case_page_title(case_data, :agents), do: "AGENTS - #{case_data.name} - DD"
  defp case_page_title(case_data, :timeline), do: "Timeline - #{case_data.name} - DD"
  defp case_page_title(case_data, _), do: "#{case_data.name} - Due Diligence"

  defp case_og_description(case_data, entities, _tab) do
    entity_count = length(entities)
    persons = Enum.count(entities, &(&1.type == :person))
    companies = Enum.count(entities, &(&1.type == :company))
    status = Case.status_label(case_data.status)
    risk = Case.risk_label(case_data.risk_level)

    "Due Diligence: #{case_data.name}. #{entity_count} entities (#{persons} persons, #{companies} companies). Status: #{status}, Risk: #{risk}."
  end

  defp format_date(nil), do: "N/A"

  defp format_date(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  end

  defp format_date(date_string) when is_binary(date_string) do
    case DateTime.from_iso8601(date_string) do
      {:ok, dt, _offset} -> Calendar.strftime(dt, "%Y-%m-%d %H:%M")
      _ -> date_string
    end
  end

  defp format_date(_other), do: "N/A"

  defp social_icon_class(platform) do
    case String.downcase(to_string(platform)) do
      "github" -> "bg-gray-700 text-white"
      "gitlab" -> "bg-orange-500/20 text-orange-400"
      "linkedin" -> "bg-blue-600/20 text-blue-400"
      "medium" -> "bg-green-600/20 text-green-400"
      "twitter" -> "bg-sky-500/20 text-sky-400"
      "keybase" -> "bg-orange-400/20 text-orange-300"
      "kaggle" -> "bg-cyan-500/20 text-cyan-400"
      "npm" -> "bg-indigo-500/20 text-indigo-400"
      _ -> "bg-white/10 text-gray-400"
    end
  end

  defp social_icon_letter(platform) do
    case String.downcase(to_string(platform)) do
      "github" -> "GH"
      "gitlab" -> "GL"
      "linkedin" -> "LI"
      "medium" -> "M"
      "twitter" -> "X"
      "keybase" -> "KB"
      "kaggle" -> "KG"
      "npm" -> "npm"
      other -> String.upcase(String.slice(other, 0, 2))
    end
  end

  defp identifier_is_url?(value) when is_binary(value) do
    String.starts_with?(value, "http://") or String.starts_with?(value, "https://")
  end

  defp identifier_is_url?(_), do: false

  defp identifier_icon_class(key) do
    case String.downcase(to_string(key)) do
      k when k in ["linkedin", "linkedin_url"] -> "bg-blue-600/20 text-blue-400"
      k when k in ["github", "github_url"] -> "bg-gray-700 text-white"
      k when k in ["twitter", "twitter_url", "x"] -> "bg-sky-500/20 text-sky-400"
      k when k in ["email", "email_address"] -> "bg-emerald-500/20 text-emerald-400"
      k when k in ["phone", "phone_number", "tel"] -> "bg-green-500/20 text-green-400"
      k when k in ["ico", "company_id", "registration"] -> "bg-yellow-500/20 text-yellow-400"
      k when k in ["website", "web", "url", "homepage"] -> "bg-purple-500/20 text-purple-400"
      k when k in ["medium", "blog"] -> "bg-teal-500/20 text-teal-400"
      _ -> "bg-white/10 text-gray-400"
    end
  end

  defp identifier_icon_letter(key) do
    case String.downcase(to_string(key)) do
      k when k in ["linkedin", "linkedin_url"] -> "LI"
      k when k in ["github", "github_url"] -> "GH"
      k when k in ["twitter", "twitter_url", "x"] -> "X"
      k when k in ["email", "email_address"] -> "@"
      k when k in ["phone", "phone_number", "tel"] -> "T"
      k when k in ["ico", "company_id", "registration"] -> "ID"
      k when k in ["website", "web", "url", "homepage"] -> "W"
      k when k in ["medium", "blog"] -> "M"
      other -> String.upcase(String.slice(to_string(other), 0, 2))
    end
  end

  defp identifier_display_key(key) do
    key
    |> to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp entity_risk_class(risk) do
    case to_string(risk) do
      "LOW" -> "bg-green-500/10 text-green-400 border-green-500/20"
      "MEDIUM" -> "bg-yellow-500/10 text-yellow-400 border-yellow-500/20"
      "HIGH" -> "bg-orange-500/10 text-orange-400 border-orange-500/20"
      "CRITICAL" -> "bg-indigo-500/10 text-indigo-400 border-indigo-500/20"
      "NEGLIGIBLE" -> "bg-emerald-500/10 text-emerald-400 border-emerald-500/20"
      "INFORMATIONAL" -> "bg-blue-500/10 text-blue-400 border-blue-500/20"
      _ -> "bg-gray-500/10 text-gray-400 border-gray-500/20"
    end
  end

  # Enhancement helper functions

  @spec calculate_digital_footprint_aggregate(list() | map()) :: map()
  defp calculate_digital_footprint_aggregate(%{} = entity) do
    calculate_digital_footprint_aggregate([entity])
  end

  defp calculate_digital_footprint_aggregate(entities) when is_list(entities) do
    contributing_entities =
      entities
      |> Enum.map(fn entity ->
        analysis = Map.get(entity, :analysis, %{})

        score =
          case get_in(analysis, ["digital_footprint", "results", "footprint_score"]) do
            score when is_number(score) ->
              score

            score_str when is_binary(score_str) ->
              case Integer.parse(score_str) do
                {score, _} -> score
                :error -> 0
              end

            _ ->
              0
          end

        platforms = extract_entity_platforms(entity)

        %{
          id: Map.get(entity, :id, "unknown"),
          name: Map.get(entity, :name, "Unknown"),
          type: Map.get(entity, :type, :unknown),
          footprint_score: score,
          platforms: platforms
        }
      end)
      |> Enum.filter(&(&1.footprint_score > 0))
      |> Enum.sort_by(& &1.footprint_score, :desc)

    total_score =
      if contributing_entities == [] do
        0
      else
        contributing_entities
        |> Enum.map(& &1.footprint_score)
        |> Enum.sum()
        |> div(length(contributing_entities))
        |> max(1)
        |> min(10)
      end

    platform_categories = build_platform_categories(contributing_entities)

    %{
      total_score: total_score,
      contributing_entities: contributing_entities,
      platform_categories: platform_categories
    }
  end

  defp extract_entity_platforms(entity) do
    identifiers = Map.get(entity, :identifiers, %{})
    analysis = Map.get(entity, :analysis, %{})

    # Extract platform names from identifiers that are URLs
    url_platforms =
      identifiers
      |> Enum.filter(fn {_k, v} ->
        is_binary(v) and (String.starts_with?(v, "http://") or String.starts_with?(v, "https://"))
      end)
      |> Enum.map(fn {k, _v} -> to_string(k) end)

    # Extract from digital footprint analysis if available
    analysis_platforms =
      case get_in(analysis, ["digital_footprint", "results", "platforms_found"]) do
        platforms when is_list(platforms) -> platforms
        _ -> []
      end

    Enum.uniq(url_platforms ++ analysis_platforms)
  end

  defp build_platform_categories(contributing_entities) do
    all_platforms = Enum.flat_map(contributing_entities, &Map.get(&1, :platforms, []))

    all_platforms
    |> Enum.map(&classify_platform/1)
    |> Enum.frequencies()
  end

  defp classify_platform(platform) do
    case String.downcase(to_string(platform)) do
      p when p in ~w(github gitlab bitbucket npm) -> "code"
      p when p in ~w(linkedin xing) -> "professional"
      p when p in ~w(twitter facebook instagram tiktok) -> "social"
      p when p in ~w(medium substack blog wordpress) -> "content"
      p when p in ~w(keybase signal telegram whatsapp) -> "communication"
      _ -> "other"
    end
  end

  @spec calculate_case_progress(Case.t(), list(), list()) :: integer()
  defp calculate_case_progress(case_data, entities, graph) do
    progress_factors = [
      # Basic case setup (20%)
      {case_data.description != "", 5},
      {case_data.tags != [], 5},
      {case_data.notes != "", 5},
      {case_data.status != :draft, 5},

      # Entity and relationship data (40%)
      {entities != [], 10},
      {length(entities) >= 3, 10},
      {graph != [], 10},
      {length(graph) >= 3, 10},

      # Analysis completion (30%)
      {entities_have_analysis(entities), 15},
      {entities_have_digital_footprint(entities), 15},

      # Investigation depth (10%)
      {case_data.status == :review or case_data.status == :closed, 5},
      {is_map(case_data.metadata) and map_size(case_data.metadata) > 0, 5}
    ]

    progress_factors
    |> Enum.filter(fn {condition, _} -> condition end)
    |> Enum.map(fn {_, score} -> score end)
    |> Enum.sum()
    |> min(100)
  end

  @spec entities_have_analysis(list()) :: boolean()
  defp entities_have_analysis(entities) do
    analyzed_count =
      Enum.count(entities, fn e ->
        analysis = Map.get(e, :analysis, %{})
        is_map(analysis) and map_size(analysis) > 0
      end)

    analyzed_count >= div(length(entities), 2)
  end

  @spec entities_have_digital_footprint(list()) :: boolean()
  defp entities_have_digital_footprint(entities) do
    footprint_count =
      Enum.count(entities, fn e ->
        analysis = Map.get(e, :analysis, %{})
        get_in(analysis, ["digital_footprint", "results", "footprint_score"]) != nil
      end)

    footprint_count >= div(length(entities), 2)
  end

  @spec filter_and_search_entities(list(), atom(), String.t()) :: list()
  defp filter_and_search_entities(entities, filter, search_query) do
    entities
    |> filter_entities_by_type(filter)
    |> search_entities_by_name(search_query)
  end

  @spec filter_entities_by_type(list(), atom()) :: list()
  defp filter_entities_by_type(entities, :all), do: entities

  defp filter_entities_by_type(entities, filter_type) do
    Enum.filter(entities, &(Map.get(&1, :type) == filter_type))
  end

  @spec search_entities_by_name(list(), String.t()) :: list()
  defp search_entities_by_name(entities, ""), do: entities

  defp search_entities_by_name(entities, search_query) do
    search_lower = String.downcase(search_query)

    Enum.filter(entities, fn entity ->
      (Map.get(entity, :name, "") || "")
      |> to_string()
      |> String.downcase()
      |> String.contains?(search_lower)
    end)
  end

  # Digital footprint visualization helpers

  defp footprint_score_label(score) when score >= 8, do: "Excellent"
  defp footprint_score_label(score) when score >= 6, do: "Strong"
  defp footprint_score_label(score) when score >= 4, do: "Moderate"
  defp footprint_score_label(score) when score >= 2, do: "Minimal"
  defp footprint_score_label(_), do: "Low"

  defp footprint_score_badge_class(score) when score >= 8, do: "bg-emerald-500/10 text-emerald-400"
  defp footprint_score_badge_class(score) when score >= 6, do: "bg-blue-500/10 text-blue-400"
  defp footprint_score_badge_class(score) when score >= 4, do: "bg-yellow-500/10 text-yellow-400"
  defp footprint_score_badge_class(score) when score >= 2, do: "bg-orange-500/10 text-orange-400"
  defp footprint_score_badge_class(_), do: "bg-indigo-500/10 text-indigo-400"

  defp footprint_gauge_stroke_class(score) when score >= 8, do: "text-emerald-500"
  defp footprint_gauge_stroke_class(score) when score >= 6, do: "text-blue-500"
  defp footprint_gauge_stroke_class(score) when score >= 4, do: "text-yellow-500"
  defp footprint_gauge_stroke_class(score) when score >= 2, do: "text-orange-500"
  defp footprint_gauge_stroke_class(_), do: "text-indigo-500"

  defp footprint_gauge_text_class(score) when score >= 8, do: "text-emerald-400"
  defp footprint_gauge_text_class(score) when score >= 6, do: "text-blue-400"
  defp footprint_gauge_text_class(score) when score >= 4, do: "text-yellow-400"
  defp footprint_gauge_text_class(score) when score >= 2, do: "text-orange-400"
  defp footprint_gauge_text_class(_), do: "text-indigo-400"

  defp footprint_bar_class(score) when score >= 8, do: "bg-emerald-500"
  defp footprint_bar_class(score) when score >= 6, do: "bg-blue-500"
  defp footprint_bar_class(score) when score >= 4, do: "bg-yellow-500"
  defp footprint_bar_class(score) when score >= 2, do: "bg-orange-500"
  defp footprint_bar_class(_), do: "bg-indigo-500"

  defp footprint_gauge_dasharray(score, max_score) do
    circumference = 2 * :math.pi() * 24
    filled = circumference * min(score / max_score, 1)
    "#{Float.round(filled, 1)} #{Float.round(circumference, 1)}"
  end

  defp footprint_platform_count(%{contributing_entities: entities}) do
    entities
    |> Enum.flat_map(&Map.get(&1, :platforms, []))
    |> Enum.uniq()
    |> length()
  end

  defp platform_category_dot_class(category) do
    case to_string(category) do
      "social" -> "bg-blue-400"
      "professional" -> "bg-indigo-400"
      "code" -> "bg-green-400"
      "content" -> "bg-purple-400"
      "communication" -> "bg-yellow-400"
      _ -> "bg-gray-400"
    end
  end

  defp relative_time(nil), do: "N/A"

  defp relative_time(%DateTime{} = dt) do
    now = DateTime.utc_now()
    diff_seconds = DateTime.diff(now, dt)

    cond do
      diff_seconds < 60 -> "just now"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      diff_seconds < 604_800 -> "#{div(diff_seconds, 86_400)}d ago"
      diff_seconds < 2_592_000 -> "#{div(diff_seconds, 604_800)}w ago"
      true -> format_date(dt)
    end
  end

  # Entity normalization - ensures all required fields exist with safe defaults.
  # Handles both proper Entity structs and plain maps from any deserialization path.
  @spec normalize_entity(map()) :: map()
  defp normalize_entity(entity) when is_map(entity) do
    entity
    |> Map.put_new(:id, Map.get(entity, "id", "unknown"))
    |> Map.put_new(:name, Map.get(entity, "name", "Unknown"))
    |> Map.put_new(:type, Map.get(entity, "type", :unknown))
    |> Map.put_new(:identifiers, Map.get(entity, "identifiers", %{}))
    |> Map.put_new(:documents, Map.get(entity, "documents", []))
    |> Map.put_new(:analysis, Map.get(entity, "analysis", %{}))
    |> Map.put_new(:attributes, Map.get(entity, "attributes", %{}))
    |> Map.put_new(:metadata, Map.get(entity, "metadata", %{}))
    |> Map.put_new(:created_at, Map.get(entity, "created_at"))
    |> Map.put_new(:updated_at, Map.get(entity, "updated_at"))
    |> normalize_entity_type()
    |> ensure_map_field(:identifiers)
    |> ensure_list_field(:documents)
    |> ensure_map_field(:analysis)
    |> ensure_map_field(:attributes)
    |> ensure_map_field(:metadata)
  end

  defp normalize_entity(_other),
    do: %{
      id: "unknown",
      name: "Unknown",
      type: :unknown,
      identifiers: %{},
      documents: [],
      analysis: %{},
      attributes: %{},
      metadata: %{},
      created_at: nil,
      updated_at: nil
    }

  @known_entity_types ~w(person company domain asset unknown)a
  defp normalize_entity_type(entity) do
    type = Map.get(entity, :type, :unknown)

    normalized =
      case type do
        t when is_atom(t) -> t
        t when is_binary(t) -> safe_to_entity_atom(t)
        _ -> :unknown
      end

    Map.put(entity, :type, normalized)
  end

  defp safe_to_entity_atom(type_string) do
    atom = String.to_existing_atom(type_string)
    if atom in @known_entity_types, do: atom, else: :unknown
  rescue
    ArgumentError -> :unknown
  end

  defp ensure_map_field(entity, field) do
    case Map.get(entity, field) do
      val when is_map(val) -> entity
      _ -> Map.put(entity, field, %{})
    end
  end

  defp ensure_list_field(entity, field) do
    case Map.get(entity, field) do
      val when is_list(val) -> entity
      _ -> Map.put(entity, field, [])
    end
  end

  # Helper functions for Digital Footprint Overview Cards

  defp calculate_footprint_progress(entities, footprint_aggregate) do
    analyzed_count = length(footprint_aggregate.contributing_entities || [])
    total_count = length(entities)
    if total_count > 0, do: round(analyzed_count / total_count * 100), else: 0
  end

  defp platform_category_class(category) do
    case to_string(category) do
      "social" -> "bg-blue-500 text-white"
      "professional" -> "bg-indigo-500 text-white"
      "code" -> "bg-gray-600 text-white"
      "content" -> "bg-purple-500 text-white"
      "communication" -> "bg-green-500 text-white"
      _ -> "bg-gray-500 text-white"
    end
  end

  defp avg_entity_score([]), do: 0.0

  defp avg_entity_score(entities) do
    total_score = entities |> Enum.map(&(&1.footprint_score || 0)) |> Enum.sum()
    Float.round(total_score / length(entities), 1)
  end

  defp platform_display_name(platform) when is_binary(platform) do
    platform
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp platform_display_name(platform) when is_atom(platform) do
    platform |> to_string() |> platform_display_name()
  end

  defp platform_display_name(_platform), do: "Unknown"

  defp platform_url(platform, _entity) when is_binary(platform) do
    case String.downcase(platform) do
      "linkedin" -> "https://linkedin.com"
      "twitter" -> "https://twitter.com"
      "facebook" -> "https://facebook.com"
      "github" -> "https://github.com"
      "instagram" -> "https://instagram.com"
      _ -> "#"
    end
  end

  defp platform_url(platform, entity) when is_atom(platform) do
    platform |> to_string() |> platform_url(entity)
  end

  defp platform_url(_platform, _entity), do: "#"

  # -- Investigations Tab --

  @spec load_case_investigations(String.t()) :: [map()]
  defp load_case_investigations(case_id) do
    PrismaticDd.Persistence.list_investigations_for_case(case_id)
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.warning("[CasesLiveNew] Failed to load investigations: #{inspect(e)}")
      []
  end

  defp investigations_tab(assigns) do
    ~H"""
    <div class="space-y-4">
      <%= if @investigations == [] do %>
        <div class="text-center py-12">
          <svg class="w-12 h-12 mx-auto text-gray-600 mb-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
            />
          </svg>
          <p class="text-gray-400 text-sm mb-3">No investigations yet</p>
          <.link
            navigate={~p"/hub/dd/cases/#{@case_id}/investigate"}
            class="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium bg-indigo-600 text-white rounded-lg hover:bg-indigo-500 transition-colors"
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
              />
            </svg>
            Run Investigation
          </.link>
        </div>
      <% else %>
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-semibold text-white">
            {length(@investigations)} Investigation(s) — Persisted Results
          </h3>
          <.link
            navigate={~p"/hub/dd/cases/#{@case_id}/investigate"}
            class="px-3 py-1.5 text-xs font-medium bg-indigo-600 text-white rounded-lg hover:bg-indigo-500"
          >
            + New Investigation
          </.link>
        </div>

        <%= for investigation <- @investigations do %>
          <div class="bg-gray-800/50 rounded-lg border border-white/10 p-4 space-y-3">
            <!-- Investigation Header -->
            <div class="flex items-center justify-between">
              <div class="flex items-center gap-3">
                <span class={[
                  "px-2 py-0.5 text-xs font-medium rounded",
                  investigation_status_class(investigation.status)
                ]}>
                  {investigation.status}
                </span>
                <span class="text-white font-medium">{investigation.target_display_name}</span>
                <span class="text-gray-500 text-xs">({investigation.target_type})</span>
              </div>
              <span class="text-gray-500 text-xs">
                {format_investigation_time(investigation.completed_at || investigation.inserted_at)}
              </span>
            </div>
            
    <!-- Investigation Stats -->
            <div class="grid grid-cols-2 sm:grid-cols-4 gap-3">
              <div>
                <div class="text-lg font-bold text-white">{investigation.total_findings}</div>
                <div class="text-xs text-gray-500">Findings</div>
              </div>
              <div>
                <div class="text-lg font-bold text-white">{investigation.sources_queried}</div>
                <div class="text-xs text-gray-500">Sources Queried</div>
              </div>
              <div>
                <div class="text-lg font-bold text-white">{length(investigation.successful_sources)}</div>
                <div class="text-xs text-gray-500">Successful</div>
              </div>
              <div>
                <div class="text-lg font-bold text-white">
                  {if investigation.duration_ms, do: "#{div(investigation.duration_ms, 1000)}s", else: "-"}
                </div>
                <div class="text-xs text-gray-500">Duration</div>
              </div>
            </div>
            
    <!-- Findings List -->
            <%= if investigation.findings != [] do %>
              <div class="mt-3 pt-3 border-t border-white/5">
                <h4 class="text-sm font-medium text-gray-300 mb-2">Findings</h4>
                <div class="space-y-1.5 max-h-64 overflow-y-auto">
                  <%= for finding <- investigation.findings do %>
                    <div class="flex items-start gap-2 p-2 bg-gray-900/50 rounded text-sm">
                      <span class={[
                        "mt-0.5 px-1.5 py-0.5 text-[10px] font-bold rounded",
                        finding_risk_class(finding.risk_level)
                      ]}>
                        {finding.risk_level}
                      </span>
                      <div class="flex-1 min-w-0">
                        <div class="text-white text-sm truncate">{finding.title}</div>
                        <%= if finding.snippet do %>
                          <div class="text-gray-500 text-xs truncate">{finding.snippet}</div>
                        <% end %>
                      </div>
                      <span class="text-gray-600 text-xs whitespace-nowrap">{finding.category}</span>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end

  @spec investigation_status_class(String.t()) :: String.t()
  defp investigation_status_class("completed"), do: "bg-green-500/20 text-green-400"
  defp investigation_status_class("running"), do: "bg-blue-500/20 text-blue-400"
  defp investigation_status_class("failed"), do: "bg-indigo-500/20 text-indigo-400"
  defp investigation_status_class(_), do: "bg-gray-500/20 text-gray-400"

  @spec finding_risk_class(String.t()) :: String.t()
  defp finding_risk_class("critical"), do: "bg-indigo-600 text-white"
  defp finding_risk_class("high"), do: "bg-orange-500/20 text-orange-400"
  defp finding_risk_class("medium"), do: "bg-yellow-500/20 text-yellow-400"
  defp finding_risk_class("low"), do: "bg-green-500/20 text-green-400"
  defp finding_risk_class(_), do: "bg-gray-500/20 text-gray-400"

  @spec format_investigation_time(DateTime.t() | nil) :: String.t()
  defp format_investigation_time(nil), do: "-"

  defp format_investigation_time(dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  end
end
