defmodule PrismaticWeb.DD.EntitiesLive do
  @moduledoc """
  Due Diligence Entities Management using PrismaticDd.

  Features:
  - List all entities with filtering by type
  - Create new entities (person, company, domain, asset)
  - View entity details with relationships
  - Explore entity graph

  Route: /dd/entities
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "DD Entities")
      |> assign(:view, :list)
      |> assign(:filter_type, nil)
      |> assign(:search_query, "")
      |> assign(:sort_by, :updated_at)
      |> assign(:sort_dir, :desc)
      |> assign(:page, 1)
      |> assign(:per_page, 12)
      |> load_entities()

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => entity_id}, _uri, socket) do
    case PrismaticDd.get_entity(entity_id) do
      {:ok, entity} ->
        relationships = PrismaticDd.relationships_for(entity_id)
        exploration = PrismaticDd.explore(entity_id, depth: 2)

        # Pre-load related entities to avoid N+1 in relationship template
        related_ids =
          relationships
          |> Enum.flat_map(fn rel -> [rel.from_id, rel.to_id] end)
          |> Enum.uniq()
          |> Enum.reject(&(&1 == entity_id))

        related_entity_map =
          Enum.reduce(related_ids, %{}, fn id, acc ->
            case PrismaticDd.get_entity(id) do
              {:ok, e} -> Map.put(acc, id, e)
              _ -> acc
            end
          end)

        socket =
          socket
          |> assign(:page_title, "Entity: #{entity.name}")
          |> assign(:view, :detail)
          |> assign(:entity, entity)
          |> assign(:relationships, relationships)
          |> assign(:exploration, exploration)
          |> assign(:related_entity_map, related_entity_map)
          |> assign(:active_tab, :overview)
          |> assign(:show_rel_form, false)
          |> assign(:show_doc_form, false)
          |> assign(:show_analysis_form, false)
          |> assign(:show_identifier_form, false)
          |> assign(:show_attr_form, false)
          |> assign(:all_entities, PrismaticDd.list_entities())
          |> assign(:editing, false)
          |> assign(:edit_name, entity.name)

        {:noreply, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "Entity not found")
          |> push_navigate(to: ~p"/dd/entities")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_params(_params, _uri, %{assigns: %{live_action: :new}} = socket) do
    socket =
      socket
      |> assign(:view, :new)
      |> assign(:page_title, "New Entity")

    {:noreply, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    filter_type = parse_entity_type(params["type"])

    socket =
      socket
      |> assign(:view, :list)
      |> assign(:filter_type, filter_type)
      |> load_entities()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_type", %{"type" => type}, socket) do
    filter = if type == "", do: nil, else: String.to_existing_atom(type)

    socket =
      socket
      |> assign(:filter_type, filter)
      |> assign(:page, 1)
      |> load_entities()

    {:noreply, socket}
  end

  @impl true
  def handle_event("search_entities", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:page, 1)
      |> load_entities()

    {:noreply, socket}
  end

  @impl true
  def handle_event("sort_entities", %{"field" => field}, socket) do
    field_atom = String.to_existing_atom(field)

    dir =
      if socket.assigns.sort_by == field_atom and socket.assigns.sort_dir == :asc,
        do: :desc,
        else: :asc

    socket =
      socket
      |> assign(:sort_by, field_atom)
      |> assign(:sort_dir, dir)
      |> assign(:page, 1)
      |> load_entities()

    {:noreply, socket}
  end

  @impl true
  def handle_event("prev_page", _params, socket) do
    page = max(socket.assigns.page - 1, 1)
    {:noreply, assign(socket, :page, page)}
  end

  @impl true
  def handle_event("next_page", _params, socket) do
    total = length(socket.assigns.entities)
    total_pages = max(ceil(total / socket.assigns.per_page), 1)
    page = min(socket.assigns.page + 1, total_pages)
    {:noreply, assign(socket, :page, page)}
  end

  @impl true
  def handle_event("create_entity", params, socket) do
    type = String.to_existing_atom(params["type"])
    name = params["name"]

    identifiers =
      params["identifiers"]
      |> String.split("\n")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))
      |> Enum.map(fn line ->
        case String.split(line, ":", parts: 2) do
          [k, v] -> {String.trim(k), String.trim(v)}
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    attrs = %{
      identifiers: identifiers,
      attributes: %{},
      metadata: %{}
    }

    case PrismaticDd.create_entity(type, name, attrs) do
      {:ok, entity} ->
        socket =
          socket
          |> put_flash(:info, "Entity '#{entity.name}' created")
          |> push_navigate(to: ~p"/dd/entities/#{entity.id}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("delete_entity", %{"id" => entity_id}, socket) do
    case PrismaticDd.delete_entity(entity_id) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Entity deleted")
          |> load_entities()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("delete_entity_detail", _params, socket) do
    entity = socket.assigns.entity

    case PrismaticDd.delete_entity(entity.id) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Entity '#{entity.name}' deleted")
          |> push_navigate(to: ~p"/dd/entities")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Delete failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab_atom = String.to_existing_atom(tab)
    socket = assign(socket, :active_tab, tab_atom)

    socket =
      if tab_atom == :network do
        push_event(socket, "graph_data", entity_graph_payload(socket.assigns))
      else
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
  def handle_event("toggle_identifier_form", _params, socket) do
    {:noreply, assign(socket, :show_identifier_form, !socket.assigns.show_identifier_form)}
  end

  @impl true
  def handle_event("add_identifier", %{"key" => key, "value" => value}, socket) do
    entity_id = socket.assigns.entity.id

    case PrismaticDd.add_identifier(entity_id, key, value) do
      {:ok, updated} ->
        socket =
          socket
          |> assign(:entity, updated)
          |> assign(:show_identifier_form, false)
          |> put_flash(:info, "Identifier added")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("toggle_rel_form", _params, socket) do
    {:noreply, assign(socket, :show_rel_form, !socket.assigns.show_rel_form)}
  end

  @impl true
  def handle_event("create_relationship", params, socket) do
    entity_id = socket.assigns.entity.id
    target_id = params["target_id"]
    type = String.to_existing_atom(params["type"])

    {from_id, to_id} =
      if params["direction"] == "outgoing" do
        {entity_id, target_id}
      else
        {target_id, entity_id}
      end

    case PrismaticDd.create_relationship(from_id, to_id, type) do
      {:ok, _rel} ->
        relationships = PrismaticDd.relationships_for(entity_id)
        exploration = PrismaticDd.explore(entity_id, depth: 2)

        related_ids =
          relationships
          |> Enum.flat_map(fn rel -> [rel.from_id, rel.to_id] end)
          |> Enum.uniq()
          |> Enum.reject(&(&1 == entity_id))

        related_entity_map =
          Enum.reduce(related_ids, %{}, fn id, acc ->
            case PrismaticDd.get_entity(id) do
              {:ok, e} -> Map.put(acc, id, e)
              _ -> acc
            end
          end)

        socket =
          socket
          |> assign(:relationships, relationships)
          |> assign(:exploration, exploration)
          |> assign(:related_entity_map, related_entity_map)
          |> assign(:show_rel_form, false)
          |> put_flash(:info, "Relationship created")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("delete_relationship", %{"id" => rel_id}, socket) do
    case PrismaticDd.delete_relationship(rel_id) do
      :ok ->
        entity_id = socket.assigns.entity.id
        relationships = PrismaticDd.relationships_for(entity_id)
        exploration = PrismaticDd.explore(entity_id, depth: 2)

        related_ids =
          relationships
          |> Enum.flat_map(fn rel -> [rel.from_id, rel.to_id] end)
          |> Enum.uniq()
          |> Enum.reject(&(&1 == entity_id))

        related_entity_map =
          Enum.reduce(related_ids, %{}, fn id, acc ->
            case PrismaticDd.get_entity(id) do
              {:ok, e} -> Map.put(acc, id, e)
              _ -> acc
            end
          end)

        socket =
          socket
          |> assign(:relationships, relationships)
          |> assign(:exploration, exploration)
          |> assign(:related_entity_map, related_entity_map)
          |> put_flash(:info, "Relationship deleted")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("start_edit", _params, socket) do
    {:noreply,
     socket
     |> assign(:editing, true)
     |> assign(:edit_name, socket.assigns.entity.name)}
  end

  @impl true
  def handle_event("cancel_edit", _params, socket) do
    {:noreply, assign(socket, :editing, false)}
  end

  @impl true
  def handle_event("save_entity", %{"name" => name}, socket) do
    entity = socket.assigns.entity
    updated = %{entity | name: String.trim(name), updated_at: DateTime.utc_now()}

    case PrismaticDd.update_entity(updated) do
      {:ok, saved} ->
        socket =
          socket
          |> assign(:entity, saved)
          |> assign(:editing, false)
          |> assign(:page_title, "Entity: #{saved.name}")
          |> put_flash(:info, "Entity updated")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("remove_identifier", %{"key" => key}, socket) do
    entity = socket.assigns.entity

    updated = %{
      entity
      | identifiers: Map.delete(entity.identifiers, key),
        updated_at: DateTime.utc_now()
    }

    case PrismaticDd.update_entity(updated) do
      {:ok, saved} ->
        {:noreply, assign(socket, :entity, saved)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("toggle_attr_form", _params, socket) do
    {:noreply, assign(socket, :show_attr_form, !socket.assigns.show_attr_form)}
  end

  @impl true
  def handle_event("add_attribute", %{"key" => key, "value" => value}, socket) do
    entity = socket.assigns.entity
    updated_attrs = Map.put(entity.attributes, key, value)
    updated = %{entity | attributes: updated_attrs, updated_at: DateTime.utc_now()}

    case PrismaticDd.update_entity(updated) do
      {:ok, saved} ->
        socket =
          socket
          |> assign(:entity, saved)
          |> assign(:show_attr_form, false)
          |> put_flash(:info, "Attribute added")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("remove_attribute", %{"key" => key}, socket) do
    entity = socket.assigns.entity
    updated_attrs = Map.delete(entity.attributes, key)
    updated = %{entity | attributes: updated_attrs, updated_at: DateTime.utc_now()}

    case PrismaticDd.update_entity(updated) do
      {:ok, saved} ->
        {:noreply, socket |> assign(:entity, saved) |> put_flash(:info, "Attribute removed")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("toggle_analysis_form", _params, socket) do
    {:noreply, assign(socket, :show_analysis_form, !socket.assigns.show_analysis_form)}
  end

  @impl true
  def handle_event("add_analysis", %{"category" => category, "results" => results_json}, socket) do
    case Jason.decode(results_json) do
      {:ok, results} ->
        case PrismaticDd.add_analysis(socket.assigns.entity.id, category, results) do
          {:ok, updated_entity} ->
            socket =
              socket
              |> assign(:entity, updated_entity)
              |> assign(:show_analysis_form, false)
              |> put_flash(:info, "Analysis '#{category}' added")

            {:noreply, socket}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
        end

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Invalid JSON in results field")}
    end
  end

  @impl true
  def handle_event("toggle_doc_form", _params, socket) do
    {:noreply, assign(socket, :show_doc_form, !socket.assigns.show_doc_form)}
  end

  @impl true
  def handle_event("add_document", %{"name" => name, "type" => type, "content" => content}, socket) do
    entity_id = socket.assigns.entity.id

    case PrismaticDd.add_document(entity_id, name, type, content) do
      {:ok, updated_entity} ->
        socket =
          socket
          |> assign(:entity, updated_entity)
          |> assign(:show_doc_form, false)
          |> put_flash(:info, "Document '#{name}' attached")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("remove_document", %{"index" => index_str}, socket) do
    entity = socket.assigns.entity
    index = String.to_integer(index_str)

    updated_docs = List.delete_at(entity.documents, index)
    updated = %{entity | documents: updated_docs, updated_at: DateTime.utc_now()}

    case PrismaticDd.update_entity(updated) do
      {:ok, saved} ->
        {:noreply, socket |> assign(:entity, saved) |> put_flash(:info, "Document removed")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  defp entity_graph_payload(assigns) do
    exploration = assigns.exploration
    center = exploration.center

    center_node = %{
      id: center.id,
      name: center.name,
      type: to_string(center.type),
      identifiers: Enum.map_join(center.identifiers, ", ", fn {k, v} -> "#{k}: #{v}" end),
      url: "/dd/entities/#{center.id}"
    }

    related_nodes =
      Enum.map(exploration.related, fn %{entity: entity} ->
        %{
          id: entity.id,
          name: entity.name,
          type: to_string(entity.type),
          identifiers: Enum.map_join(entity.identifiers, ", ", fn {k, v} -> "#{k}: #{v}" end),
          url: "/dd/entities/#{entity.id}"
        }
      end)

    edges =
      Enum.map(exploration.relationships, fn rel ->
        %{
          id: rel.id,
          source: rel.from_id,
          target: rel.to_id,
          type: to_string(rel.type),
          label: PrismaticDd.Graph.Relationship.label(rel.type)
        }
      end)

    %{nodes: [center_node | related_nodes], edges: edges}
  end

  defp parse_entity_type("person"), do: :person
  defp parse_entity_type("company"), do: :company
  defp parse_entity_type("domain"), do: :domain
  defp parse_entity_type("asset"), do: :asset
  defp parse_entity_type(_), do: nil

  defp load_entities(socket) do
    entities =
      if socket.assigns.search_query == "" do
        PrismaticDd.list_entities(socket.assigns.filter_type)
      else
        PrismaticDd.search_entities(socket.assigns.search_query)
      end

    # Pre-compute relationship counts to avoid N+1 in templates
    all_rels = PrismaticDd.list_relationships()

    rel_counts =
      all_rels
      |> Enum.flat_map(fn rel -> [rel.from_id, rel.to_id] end)
      |> Enum.frequencies()

    sort_by = socket.assigns.sort_by
    sort_dir = socket.assigns.sort_dir

    entities =
      Enum.sort_by(
        entities,
        fn e ->
          case sort_by do
            :name -> String.downcase(e.name)
            :type -> to_string(e.type)
            :updated_at -> e.updated_at
            :relationships -> Map.get(rel_counts, e.id, 0)
            _ -> e.updated_at
          end
        end,
        if(sort_dir == :asc, do: :asc, else: :desc)
      )

    socket
    |> assign(:entities, entities)
    |> assign(:rel_counts, rel_counts)
  end

  # Render functions

  @impl true
  def render(%{view: :new} = assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <nav class="mb-6">
        <ol class="flex items-center space-x-2 text-sm">
          <li>
            <.link navigate={~p"/dd"} class="text-blue-600 hover:underline dark:text-blue-400">DD</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li>
            <.link navigate={~p"/dd/entities"} class="text-blue-600 hover:underline dark:text-blue-400">Entities</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li class="text-gray-700 dark:text-gray-300">New</li>
        </ol>
      </nav>

      <div class="max-w-2xl">
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white mb-6">Create New Entity</h1>

        <form phx-submit="create_entity" class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 space-y-4">
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Entity Type *
            </label>
            <select
              name="type"
              required
              class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            >
              <option value="person">👤 Person</option>
              <option value="company">🏢 Company</option>
              <option value="domain">🌐 Domain</option>
              <option value="asset">💰 Asset</option>
              <option value="document">📄 Document</option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Name *
            </label>
            <input
              type="text"
              name="name"
              required
              placeholder="e.g., REDACTED, ONE BOND Group"
              class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Identifiers (one per line, format: key: value)
            </label>
            <textarea
              name="identifiers"
              rows="4"
              placeholder="ico: 12345678&#10;email: info@example.com&#10;linkedin: username"
              class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white font-mono text-sm"
            ></textarea>
          </div>

          <div class="flex justify-end gap-3 pt-4">
            <.link
              navigate={~p"/dd/entities"}
              class="px-4 py-2 text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg"
            >
              Cancel
            </.link>
            <button type="submit" class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700">
              Create Entity
            </button>
          </div>
        </form>
      </div>
    </div>
    """
  end

  @impl true
  def render(%{view: :detail} = assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Breadcrumb -->
      <nav class="mb-6">
        <ol class="flex items-center space-x-2 text-sm">
          <li>
            <.link navigate={~p"/dd"} class="text-blue-600 hover:underline dark:text-blue-400">DD</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li>
            <.link navigate={~p"/dd/entities"} class="text-blue-600 hover:underline dark:text-blue-400">Entities</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li class="text-gray-700 dark:text-gray-300">{@entity.name}</li>
        </ol>
      </nav>
      
    <!-- Header Card -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-6">
        <div class="flex items-start justify-between">
          <div class="flex items-center gap-4">
            <span class={entity_icon_class(@entity.type) <> " text-3xl"}>{entity_icon(@entity.type)}</span>
            <div>
              <%= if @editing do %>
                <form phx-submit="save_entity" class="flex items-center gap-2">
                  <input
                    type="text"
                    name="name"
                    value={@edit_name}
                    autofocus
                    class="text-2xl font-bold rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                  />
                  <button
                    type="submit"
                    class="px-3 py-1.5 text-sm bg-green-600 text-white rounded-lg hover:bg-green-700"
                  >
                    Save
                  </button>
                  <button
                    type="button"
                    phx-click="cancel_edit"
                    class="px-3 py-1.5 text-sm text-gray-600 dark:text-gray-400 hover:text-gray-900"
                  >
                    Cancel
                  </button>
                </form>
              <% else %>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">{@entity.name}</h1>
              <% end %>
              <div class="mt-2 flex items-center gap-3 flex-wrap">
                <span class={type_badge_class(@entity.type)}>
                  {String.capitalize(to_string(@entity.type))}
                </span>
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {length(@relationships)} relationships
                </span>
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {map_size(@entity.identifiers)} identifiers
                </span>
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {length(@entity.documents)} documents
                </span>
              </div>
            </div>
          </div>
          <div class="flex items-center gap-2">
            <button
              phx-click="start_edit"
              class="px-4 py-2 text-sm text-gray-700 dark:text-gray-300 border border-gray-300 dark:border-gray-600 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700"
            >
              Edit
            </button>
            <.link
              navigate={~p"/dd/graph?entity=#{@entity.id}"}
              class="px-4 py-2 text-sm bg-cyan-600 text-white rounded-lg hover:bg-cyan-700"
            >
              Explore Graph
            </.link>
            <button
              phx-click="delete_entity_detail"
              data-confirm={"Delete entity '#{@entity.name}'? This cannot be undone."}
              class="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm font-medium text-red-600 dark:text-red-400 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg hover:bg-red-100 dark:hover:bg-red-900/40"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"
                />
              </svg>
              Delete
            </button>
          </div>
        </div>
        
    <!-- Stats Row -->
        <div class="mt-5 grid grid-cols-2 md:grid-cols-5 gap-4 pt-5 border-t border-gray-200 dark:border-gray-700">
          <div class="text-center">
            <div class="text-2xl font-bold text-gray-900 dark:text-white">{map_size(@entity.identifiers)}</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Identifiers</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-gray-900 dark:text-white">{map_size(@entity.attributes)}</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Attributes</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-gray-900 dark:text-white">{length(@relationships)}</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Relationships</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-gray-900 dark:text-white">{length(@entity.documents)}</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Documents</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-gray-900 dark:text-white">{map_size(@entity.analysis)}</div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Analyses</div>
          </div>
        </div>
      </div>
      
    <!-- Tabs -->
      <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
        <nav class="flex space-x-8">
          <button phx-click="switch_tab" phx-value-tab="overview" class={tab_class(@active_tab, :overview)}>
            Overview
          </button>
          <button phx-click="switch_tab" phx-value-tab="relationships" class={tab_class(@active_tab, :relationships)}>
            Relationships ({length(@relationships)})
          </button>
          <button phx-click="switch_tab" phx-value-tab="network" class={tab_class(@active_tab, :network)}>
            Network ({length(@exploration.related)})
          </button>
          <button phx-click="switch_tab" phx-value-tab="documents" class={tab_class(@active_tab, :documents)}>
            Documents ({length(@entity.documents)})
          </button>
        </nav>
      </div>
      
    <!-- Tab Content -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <%= case @active_tab do %>
          <% :overview -> %>
            <.entity_overview
              entity={@entity}
              relationships={@relationships}
              related_entity_map={@related_entity_map}
              show_analysis_form={@show_analysis_form}
              show_identifier_form={@show_identifier_form}
              show_attr_form={@show_attr_form}
            />
          <% :relationships -> %>
            <.entity_relationships
              relationships={@relationships}
              entity={@entity}
              related_entity_map={@related_entity_map}
              show_rel_form={@show_rel_form}
              all_entities={@all_entities}
            />
          <% :network -> %>
            <.entity_network exploration={@exploration} />
          <% :documents -> %>
            <.entity_documents entity={@entity} show_doc_form={@show_doc_form} />
        <% end %>
      </div>
    </div>
    """
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Header -->
      <div class="mb-6 flex items-center justify-between">
        <div>
          <nav class="mb-2">
            <ol class="flex items-center space-x-2 text-sm">
              <li>
                <.link navigate={~p"/dd"} class="text-blue-600 hover:underline dark:text-blue-400">DD</.link>
              </li>
              <li class="text-gray-500">/</li>
              <li class="text-gray-700 dark:text-gray-300">Entities</li>
            </ol>
          </nav>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Entities</h1>
        </div>
        <.link
          navigate={~p"/dd/entities/new"}
          class="px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg shadow"
        >
          + New Entity
        </.link>
      </div>
      
    <!-- Search -->
      <form phx-change="search_entities" phx-submit="search_entities" class="mb-6">
        <div class="relative">
          <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
            <svg class="w-5 h-5 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
              />
            </svg>
          </div>
          <input
            type="text"
            name="query"
            value={@search_query}
            phx-debounce="300"
            placeholder="Search entities by name..."
            class="w-full pl-10 pr-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-400 focus:ring-blue-500 focus:border-blue-500"
          />
        </div>
      </form>
      
    <!-- Filters -->
      <div class="mb-4 flex gap-4">
        <select
          phx-change="filter_type"
          name="type"
          class="rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white text-sm"
        >
          <option value="">All Types</option>
          <option value="person" selected={@filter_type == :person}>Person</option>
          <option value="company" selected={@filter_type == :company}>Company</option>
          <option value="domain" selected={@filter_type == :domain}>Domain</option>
          <option value="asset" selected={@filter_type == :asset}>Asset</option>
        </select>
      </div>
      
    <!-- Entities Grid -->
      <%= if Enum.empty?(@entities) do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
          <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
            />
          </svg>
          <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No entities</h3>
          <p class="mt-2 text-sm text-gray-500 dark:text-gray-400 max-w-sm mx-auto">
            Create persons, companies, or other entities to start your investigations.
          </p>
          <.link
            navigate={~p"/dd/entities/new"}
            class="mt-6 inline-flex items-center gap-2 px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700 font-medium text-sm"
          >
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
            </svg>
            Create First Entity
          </.link>
        </div>
      <% else %>
        <% total = length(@entities) %>
        <% total_pages = max(ceil(total / @per_page), 1) %>
        <% page_entities = @entities |> Enum.drop((@page - 1) * @per_page) |> Enum.take(@per_page) %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-900">
              <tr>
                <th
                  class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase cursor-pointer hover:text-gray-700 dark:hover:text-gray-200"
                  phx-click="sort_entities"
                  phx-value-field="name"
                >
                  <span class="flex items-center gap-1">
                    Entity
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
                <th
                  class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase cursor-pointer hover:text-gray-700 dark:hover:text-gray-200"
                  phx-click="sort_entities"
                  phx-value-field="type"
                >
                  <span class="flex items-center gap-1">
                    Type
                    <%= if @sort_by == :type do %>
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
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                  Identifiers
                </th>
                <th
                  class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase cursor-pointer hover:text-gray-700 dark:hover:text-gray-200"
                  phx-click="sort_entities"
                  phx-value-field="relationships"
                >
                  <span class="flex items-center gap-1">
                    Relationships
                    <%= if @sort_by == :relationships do %>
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
                  class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase cursor-pointer hover:text-gray-700 dark:hover:text-gray-200"
                  phx-click="sort_entities"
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
                <th class="px-6 py-3 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">Actions</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
              <%= for entity <- page_entities do %>
                <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                  <td class="px-6 py-4">
                    <div class="flex items-center gap-3">
                      <span class={entity_icon_class(entity.type) <> " !p-1.5 !text-sm"}>{entity_icon(entity.type)}</span>
                      <.link
                        navigate={~p"/dd/entities/#{entity.id}"}
                        class="font-medium text-blue-600 hover:underline dark:text-blue-400"
                      >
                        {entity.name}
                      </.link>
                    </div>
                  </td>
                  <td class="px-6 py-4">
                    <span class={type_badge_class(entity.type)}>
                      {String.capitalize(to_string(entity.type))}
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    <%= if map_size(entity.identifiers) > 0 do %>
                      <div class="text-xs text-gray-500 dark:text-gray-400 space-y-0.5">
                        <%= for {k, v} <- Enum.take(entity.identifiers, 2) do %>
                          <div><span class="font-medium">{k}:</span> {v}</div>
                        <% end %>
                        <%= if map_size(entity.identifiers) > 2 do %>
                          <div class="text-gray-400 dark:text-gray-500">+{map_size(entity.identifiers) - 2} more</div>
                        <% end %>
                      </div>
                    <% else %>
                      <span class="text-xs text-gray-400 dark:text-gray-500">--</span>
                    <% end %>
                  </td>
                  <td class="px-6 py-4 text-gray-900 dark:text-white">
                    {Map.get(@rel_counts, entity.id, 0)}
                  </td>
                  <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                    {format_date(entity.updated_at)}
                  </td>
                  <td class="px-6 py-4 text-right">
                    <button
                      phx-click="delete_entity"
                      phx-value-id={entity.id}
                      data-confirm="Delete this entity and all its relationships?"
                      class="text-red-600 hover:text-red-800 dark:text-red-400 text-sm"
                    >
                      Delete
                    </button>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
        <!-- Pagination -->
        <%= if total_pages > 1 do %>
          <div class="flex items-center justify-between mt-6">
            <p class="text-sm text-gray-500 dark:text-gray-400">
              Showing {(@page - 1) * @per_page + 1} to {min(@page * @per_page, total)} of {total} results
            </p>
            <div class="flex gap-2">
              <button
                phx-click="prev_page"
                disabled={@page == 1}
                class={"px-3 py-1.5 text-sm font-medium rounded-lg border #{if @page == 1, do: "border-gray-200 dark:border-gray-700 text-gray-400 dark:text-gray-600 cursor-not-allowed", else: "border-gray-300 dark:border-gray-600 text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700"}"}
              >
                Previous
              </button>
              <span class="px-3 py-1.5 text-sm text-gray-700 dark:text-gray-300">
                Page {@page} of {total_pages}
              </span>
              <button
                phx-click="next_page"
                disabled={@page == total_pages}
                class={"px-3 py-1.5 text-sm font-medium rounded-lg border #{if @page == total_pages, do: "border-gray-200 dark:border-gray-700 text-gray-400 dark:text-gray-600 cursor-not-allowed", else: "border-gray-300 dark:border-gray-600 text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700"}"}
              >
                Next
              </button>
            </div>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end

  # Sub-components

  defp entity_overview(assigns) do
    # Compute relationship breakdown for sidebar
    outgoing_rels = Enum.filter(assigns.relationships, &(&1.from_id == assigns.entity.id))
    incoming_rels = Enum.filter(assigns.relationships, &(&1.from_id != assigns.entity.id))

    assigns =
      assigns
      |> assign(:outgoing_rels, outgoing_rels)
      |> assign(:incoming_rels, incoming_rels)

    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Left Column: Main Content -->
      <div class="lg:col-span-2 space-y-6">
        <!-- Identifiers Table -->
        <div class="border border-gray-200 dark:border-gray-700 rounded-lg">
          <div class="flex items-center justify-between p-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-sm font-semibold text-gray-900 dark:text-white flex items-center gap-2">
              <svg class="w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M10 6H5a2 2 0 00-2 2v9a2 2 0 002 2h14a2 2 0 002-2V8a2 2 0 00-2-2h-5m-4 0V5a2 2 0 114 0v1m-4 0a2 2 0 104 0m-5 8a2 2 0 100-4 2 2 0 000 4zm0 0c1.306 0 2.417.835 2.83 2M9 14a3.001 3.001 0 00-2.83 2M15 11h3m-3 4h2"
                />
              </svg>
              Identifiers ({map_size(@entity.identifiers)})
            </h3>
            <button
              phx-click="toggle_identifier_form"
              class="px-3 py-1.5 text-xs font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg"
            >
              {if @show_identifier_form, do: "Cancel", else: "+ Add"}
            </button>
          </div>

          <%= if @show_identifier_form do %>
            <form
              phx-submit="add_identifier"
              class="p-4 bg-blue-50 dark:bg-blue-900/20 border-b border-blue-200 dark:border-blue-800"
            >
              <div class="grid grid-cols-1 md:grid-cols-2 gap-3">
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Key *</label>
                  <input
                    type="text"
                    name="key"
                    required
                    placeholder="e.g., ico, email, linkedin"
                    class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                  />
                </div>
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Value *</label>
                  <input
                    type="text"
                    name="value"
                    required
                    placeholder="e.g., 12345678"
                    class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                  />
                </div>
              </div>
              <div class="mt-3 flex justify-end gap-2">
                <button
                  type="button"
                  phx-click="toggle_identifier_form"
                  class="px-3 py-1.5 text-xs text-gray-600 dark:text-gray-400"
                >
                  Cancel
                </button>
                <button type="submit" class="px-3 py-1.5 text-xs bg-blue-600 text-white rounded-lg hover:bg-blue-700">
                  Save
                </button>
              </div>
            </form>
          <% end %>

          <%= if map_size(@entity.identifiers) == 0 do %>
            <div class="p-8 text-center">
              <svg
                class="mx-auto h-8 w-8 text-gray-300 dark:text-gray-600"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M10 6H5a2 2 0 00-2 2v9a2 2 0 002 2h14a2 2 0 002-2V8a2 2 0 00-2-2h-5m-4 0V5a2 2 0 114 0v1m-4 0a2 2 0 104 0"
                />
              </svg>
              <p class="mt-2 text-sm text-gray-400 dark:text-gray-500">No identifiers added yet.</p>
            </div>
          <% else %>
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-900">
                <tr>
                  <th class="px-4 py-2.5 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">Type</th>
                  <th class="px-4 py-2.5 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    Value
                  </th>
                  <th class="px-4 py-2.5 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    Action
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for {k, v} <- @entity.identifiers do %>
                  <tr class="hover:bg-gray-50 dark:hover:bg-gray-900/50">
                    <td class="px-4 py-3">
                      <span class={identifier_badge_class(k)}>
                        {k}
                      </span>
                    </td>
                    <td class="px-4 py-3 text-sm font-medium text-gray-900 dark:text-white">{v}</td>
                    <td class="px-4 py-3 text-right">
                      <button
                        phx-click="remove_identifier"
                        phx-value-key={k}
                        data-confirm={"Remove identifier '#{k}'?"}
                        class="text-gray-400 hover:text-red-600 dark:hover:text-red-400 text-xs"
                      >
                        Remove
                      </button>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          <% end %>
        </div>
        
    <!-- Attributes -->
        <div class="border border-gray-200 dark:border-gray-700 rounded-lg">
          <div class="flex items-center justify-between p-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-sm font-semibold text-gray-900 dark:text-white flex items-center gap-2">
              <svg class="w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-3 7h3m-3 4h3m-6-4h.01M9 16h.01"
                />
              </svg>
              Attributes ({map_size(@entity.attributes)})
            </h3>
            <button
              phx-click="toggle_attr_form"
              class="px-3 py-1.5 text-xs font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg"
            >
              {if @show_attr_form, do: "Cancel", else: "+ Add"}
            </button>
          </div>

          <%= if @show_attr_form do %>
            <form
              phx-submit="add_attribute"
              class="p-4 bg-blue-50 dark:bg-blue-900/20 border-b border-blue-200 dark:border-blue-800"
            >
              <div class="grid grid-cols-1 md:grid-cols-2 gap-3">
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Key *</label>
                  <input
                    type="text"
                    name="key"
                    required
                    placeholder="e.g., risk_level, industry"
                    class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                  />
                </div>
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Value *</label>
                  <input
                    type="text"
                    name="value"
                    required
                    placeholder="e.g., high, technology"
                    class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                  />
                </div>
              </div>
              <div class="mt-3 flex justify-end gap-2">
                <button
                  type="button"
                  phx-click="toggle_attr_form"
                  class="px-3 py-1.5 text-xs text-gray-600 dark:text-gray-400"
                >
                  Cancel
                </button>
                <button type="submit" class="px-3 py-1.5 text-xs bg-blue-600 text-white rounded-lg hover:bg-blue-700">
                  Save
                </button>
              </div>
            </form>
          <% end %>

          <%= if map_size(@entity.attributes) == 0 do %>
            <div class="p-8 text-center">
              <svg
                class="mx-auto h-8 w-8 text-gray-300 dark:text-gray-600"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
                />
              </svg>
              <p class="mt-2 text-sm text-gray-400 dark:text-gray-500">No attributes defined yet.</p>
            </div>
          <% else %>
            <div class="p-4 grid grid-cols-1 md:grid-cols-2 gap-3">
              <%= for {k, v} <- @entity.attributes do %>
                <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-3 border border-gray-200 dark:border-gray-700">
                  <div class="flex items-center justify-between mb-1">
                    <span class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">{k}</span>
                    <button
                      phx-click="remove_attribute"
                      phx-value-key={k}
                      data-confirm={"Remove attribute '#{k}'?"}
                      class="text-gray-400 hover:text-red-600 text-xs"
                    >
                      Remove
                    </button>
                  </div>
                  <div class="text-sm font-medium text-gray-900 dark:text-white break-words">{inspect(v)}</div>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
        
    <!-- Analysis Results -->
        <div class="border border-gray-200 dark:border-gray-700 rounded-lg">
          <div class="flex items-center justify-between p-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-sm font-semibold text-gray-900 dark:text-white flex items-center gap-2">
              <svg class="w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                />
              </svg>
              Analysis Results ({map_size(@entity.analysis)})
            </h3>
            <button
              phx-click="toggle_analysis_form"
              class="px-3 py-1.5 text-xs font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg"
            >
              {if @show_analysis_form, do: "Cancel", else: "+ Add"}
            </button>
          </div>

          <%= if @show_analysis_form do %>
            <form
              phx-submit="add_analysis"
              class="p-4 bg-blue-50 dark:bg-blue-900/20 border-b border-blue-200 dark:border-blue-800"
            >
              <div class="space-y-3">
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Category *</label>
                  <input
                    type="text"
                    name="category"
                    required
                    placeholder="e.g., risk_assessment, financial_review"
                    class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                  />
                </div>
                <div>
                  <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Results (JSON) *</label>
                  <textarea
                    name="results"
                    rows="6"
                    required
                    placeholder={"{\n  \"score\": 85,\n  \"findings\": [\"clean record\"]\n}"}
                    class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white font-mono"
                  ></textarea>
                </div>
              </div>
              <div class="mt-3 flex justify-end gap-2">
                <button
                  type="button"
                  phx-click="toggle_analysis_form"
                  class="px-3 py-1.5 text-xs text-gray-600 dark:text-gray-400"
                >
                  Cancel
                </button>
                <button type="submit" class="px-3 py-1.5 text-xs bg-blue-600 text-white rounded-lg hover:bg-blue-700">
                  Save
                </button>
              </div>
            </form>
          <% end %>

          <%= if map_size(@entity.analysis) > 0 do %>
            <div class="p-4 space-y-4">
              <%= for {category, data} <- @entity.analysis do %>
                <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
                  <div class="flex items-center gap-2 mb-3">
                    <span class="px-2 py-1 text-xs font-medium bg-cyan-100 dark:bg-cyan-900 text-cyan-800 dark:text-cyan-300 rounded">
                      {category}
                    </span>
                    <%= if is_map(data) and Map.has_key?(data, :analyzed_at) do %>
                      <span class="text-xs text-gray-400 dark:text-gray-500">{format_date(data.analyzed_at)}</span>
                    <% end %>
                  </div>
                  <pre class="text-xs text-gray-600 dark:text-gray-400 bg-gray-100 dark:bg-gray-800 rounded p-3 overflow-x-auto">{Jason.encode!(data, pretty: true)}</pre>
                </div>
              <% end %>
            </div>
          <% else %>
            <div class="p-8 text-center">
              <svg
                class="mx-auto h-8 w-8 text-gray-300 dark:text-gray-600"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                />
              </svg>
              <p class="mt-2 text-sm text-gray-400 dark:text-gray-500">No analysis results yet.</p>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Right Column: Sidebar -->
      <div class="space-y-6">
        <!-- Entity Metadata -->
        <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-5 border border-gray-200 dark:border-gray-700">
          <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-4">Entity Details</h3>
          <dl class="space-y-3">
            <div>
              <dt class="text-xs text-gray-500 dark:text-gray-400">Type</dt>
              <dd class="mt-0.5">
                <span class={type_badge_class(@entity.type)}>{String.capitalize(to_string(@entity.type))}</span>
              </dd>
            </div>
            <div>
              <dt class="text-xs text-gray-500 dark:text-gray-400">Entity ID</dt>
              <dd class="text-xs font-mono text-gray-700 dark:text-gray-300 mt-0.5 break-all">{@entity.id}</dd>
            </div>
            <div class="border-t border-gray-200 dark:border-gray-700 pt-3">
              <dt class="text-xs text-gray-500 dark:text-gray-400">Created</dt>
              <dd class="text-sm text-gray-900 dark:text-white mt-0.5">{format_date(@entity.created_at)}</dd>
            </div>
            <div>
              <dt class="text-xs text-gray-500 dark:text-gray-400">Last Updated</dt>
              <dd class="text-sm text-gray-900 dark:text-white mt-0.5">{format_date(@entity.updated_at)}</dd>
            </div>
          </dl>
        </div>
        
    <!-- Connections Summary -->
        <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-5 border border-gray-200 dark:border-gray-700">
          <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-4">Connections</h3>
          <%= if length(@relationships) > 0 do %>
            <div class="space-y-3">
              <div class="flex items-center justify-between text-sm">
                <span class="text-gray-500 dark:text-gray-400">Outgoing</span>
                <span class="font-medium text-green-600 dark:text-green-400">{length(@outgoing_rels)}</span>
              </div>
              <div class="flex items-center justify-between text-sm">
                <span class="text-gray-500 dark:text-gray-400">Incoming</span>
                <span class="font-medium text-orange-600 dark:text-orange-400">{length(@incoming_rels)}</span>
              </div>
              <div class="border-t border-gray-200 dark:border-gray-700 pt-3">
                <div class="text-xs text-gray-500 dark:text-gray-400 mb-2">Connected Entities</div>
                <div class="space-y-1.5">
                  <%= for {_id, related} <- Enum.take(@related_entity_map, 5) do %>
                    <.link
                      navigate={~p"/dd/entities/#{related.id}"}
                      class="flex items-center gap-2 p-1.5 rounded hover:bg-gray-100 dark:hover:bg-gray-800 transition-colors"
                    >
                      <span class={entity_icon_class(related.type) <> " !p-1 !text-xs"}>{entity_icon(related.type)}</span>
                      <span class="text-xs text-gray-700 dark:text-gray-300 truncate">{related.name}</span>
                    </.link>
                  <% end %>
                  <%= if map_size(@related_entity_map) > 5 do %>
                    <p class="text-xs text-gray-400 dark:text-gray-500 pl-2">
                      +{map_size(@related_entity_map) - 5} more
                    </p>
                  <% end %>
                </div>
              </div>
            </div>
          <% else %>
            <div class="text-center py-4">
              <p class="text-xs text-gray-400 dark:text-gray-500">No connections yet.</p>
            </div>
          <% end %>
        </div>
        
    <!-- Documents Summary -->
        <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-5 border border-gray-200 dark:border-gray-700">
          <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-3">Documents ({length(@entity.documents)})</h3>
          <%= if length(@entity.documents) > 0 do %>
            <div class="space-y-2">
              <%= for doc <- Enum.take(@entity.documents, 4) do %>
                <div class="flex items-center gap-2 text-sm">
                  <span class="text-gray-400">&#128196;</span>
                  <span class="text-gray-700 dark:text-gray-300 truncate">{doc.name}</span>
                  <span class={doc_type_badge_class(doc.type) <> " ml-auto flex-shrink-0"}>{doc.type}</span>
                </div>
              <% end %>
              <%= if length(@entity.documents) > 4 do %>
                <p class="text-xs text-gray-400 dark:text-gray-500">
                  +{length(@entity.documents) - 4} more
                </p>
              <% end %>
            </div>
          <% else %>
            <p class="text-xs text-gray-400 dark:text-gray-500">No documents attached.</p>
          <% end %>
        </div>
        
    <!-- Entity Metadata Map -->
        <%= if map_size(@entity.metadata) > 0 do %>
          <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-5 border border-gray-200 dark:border-gray-700">
            <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-3">Metadata</h3>
            <dl class="space-y-2">
              <%= for {key, value} <- @entity.metadata do %>
                <div>
                  <dt class="text-xs text-gray-500 dark:text-gray-400 uppercase">{key}</dt>
                  <dd class="text-sm text-gray-900 dark:text-white mt-0.5">{inspect(value)}</dd>
                </div>
              <% end %>
            </dl>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp entity_relationships(assigns) do
    filtered_entities =
      Enum.reject(assigns.all_entities, fn e -> e.id == assigns.entity.id end)

    assigns = assign(assigns, :filtered_entities, filtered_entities)

    ~H"""
    <!-- Add Relationship Button -->
    <div class="mb-4 flex items-center justify-between">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
        Relationships ({length(@relationships)})
      </h3>
      <button
        phx-click="toggle_rel_form"
        class="px-3 py-1.5 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg"
      >
        <%= if @show_rel_form do %>
          Cancel
        <% else %>
          + Add Relationship
        <% end %>
      </button>
    </div>

    <!-- Relationship Creation Form -->
    <%= if @show_rel_form do %>
      <form
        phx-submit="create_relationship"
        class="mb-6 p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg border border-blue-200 dark:border-blue-800"
      >
        <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-3">New Relationship</h4>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-3">
          <div>
            <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Direction</label>
            <select
              name="direction"
              class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            >
              <option value="outgoing">{@entity.name} → Target</option>
              <option value="incoming">Target → {@entity.name}</option>
            </select>
          </div>
          <div>
            <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Target Entity</label>
            <select
              name="target_id"
              required
              class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            >
              <option value="">Select entity...</option>
              <%= for e <- @filtered_entities do %>
                <option value={e.id}>{e.name} ({e.type})</option>
              <% end %>
            </select>
          </div>
          <div>
            <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Relationship Type</label>
            <select
              name="type"
              required
              class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            >
              <option value="owns">Owns</option>
              <option value="owned_by">Owned by</option>
              <option value="director_of">Director of</option>
              <option value="has_director">Has director</option>
              <option value="shareholder_of">Shareholder of</option>
              <option value="has_shareholder">Has shareholder</option>
              <option value="partner_with">Partner with</option>
              <option value="employee_of">Employee of</option>
              <option value="employs">Employs</option>
              <option value="related_to">Related to</option>
              <option value="invested_in">Invested in</option>
              <option value="has_investor">Has investor</option>
              <option value="founded">Founded</option>
              <option value="founded_by">Founded by</option>
              <option value="family_of">Family of</option>
              <option value="associated_with">Associated with</option>
            </select>
          </div>
        </div>
        <div class="mt-3 flex justify-end gap-2">
          <button
            type="button"
            phx-click="toggle_rel_form"
            class="px-3 py-1.5 text-sm text-gray-600 dark:text-gray-400 hover:text-gray-900 dark:hover:text-white"
          >
            Cancel
          </button>
          <button type="submit" class="px-3 py-1.5 text-sm bg-blue-600 text-white rounded-lg hover:bg-blue-700">
            Create
          </button>
        </div>
      </form>
    <% end %>

    <!-- Relationship List -->
    <%= if Enum.empty?(@relationships) do %>
      <div class="p-12 text-center">
        <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
          />
        </svg>
        <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No relationships</h3>
        <p class="mt-2 text-sm text-gray-500 dark:text-gray-400 max-w-sm mx-auto">
          This entity has no connections to other entities yet. Use the button above to create relationships.
        </p>
      </div>
    <% else %>
      <div class="space-y-3">
        <%= for rel <- @relationships do %>
          <% is_outgoing = rel.from_id == @entity.id %>
          <% other_id = if is_outgoing, do: rel.to_id, else: rel.from_id %>
          <% other = Map.get(@related_entity_map, other_id) %>
          <div class="flex items-center gap-4 p-3 bg-gray-50 dark:bg-gray-900 rounded-lg">
            <div class="flex-1">
              <div class="flex items-center gap-2">
                <%= if is_outgoing do %>
                  <span class="text-green-600 dark:text-green-400">→</span>
                  <span class="px-2 py-1 text-xs bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-300 rounded">
                    {PrismaticDd.Graph.Relationship.label(rel.type)}
                  </span>
                <% else %>
                  <span class="text-orange-600 dark:text-orange-400">←</span>
                  <span class="px-2 py-1 text-xs bg-purple-100 dark:bg-purple-900 text-purple-800 dark:text-purple-300 rounded">
                    {PrismaticDd.Graph.Relationship.label(PrismaticDd.Graph.Relationship.inverse_type(rel.type))}
                  </span>
                <% end %>
              </div>
            </div>
            <div class="flex items-center gap-3">
              <span class={entity_icon_class(other && other.type)}>{entity_icon(other && other.type)}</span>
              <%= if other do %>
                <.link
                  navigate={~p"/dd/entities/#{other.id}"}
                  class="font-medium text-gray-900 dark:text-white hover:text-blue-600"
                >
                  {other.name}
                </.link>
              <% else %>
                <span class="text-gray-500">{other_id}</span>
              <% end %>
            </div>
            <button
              phx-click="delete_relationship"
              phx-value-id={rel.id}
              data-confirm="Delete this relationship?"
              class="text-gray-400 hover:text-red-600 text-xs ml-auto"
            >
              Delete
            </button>
          </div>
        <% end %>
      </div>
    <% end %>
    """
  end

  defp entity_network(assigns) do
    graph_json = assigns.exploration |> then(&entity_graph_payload(%{exploration: &1})) |> Jason.encode!()
    assigns = assign(assigns, :graph_json, graph_json)

    ~H"""
    <%= if Enum.empty?(@exploration.related) do %>
      <div class="p-12 text-center">
        <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M3.055 11H5a2 2 0 012 2v1a2 2 0 002 2 2 2 0 012 2v2.945M8 3.935V5.5A2.5 2.5 0 0010.5 8h.5a2 2 0 012 2 2 2 0 104 0 2 2 0 012-2h1.064M15 20.488V18a2 2 0 012-2h3.064M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
          />
        </svg>
        <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No network discovered</h3>
        <p class="mt-2 text-sm text-gray-500 dark:text-gray-400 max-w-sm mx-auto">
          Build the entity network by adding relationships. The graph will visualize all connections from this entity.
        </p>
        <.link
          navigate={~p"/dd/graph"}
          class="mt-6 inline-flex items-center gap-2 px-4 py-2 bg-cyan-600 text-white rounded-lg hover:bg-cyan-700 font-medium text-sm"
        >
          <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
            />
          </svg>
          Explore in Graph
        </.link>
      </div>
    <% else %>
      <div id="entity-network-graph" phx-hook="DDEntityGraph" data-graph-data={@graph_json} phx-update="ignore">
        <div class="flex items-center gap-2 mb-3">
          <span class="text-xs font-medium text-gray-500 dark:text-gray-400">Layout:</span>
          <button
            phx-click="change_layout"
            phx-value-layout="fcose"
            class="px-2 py-1 text-xs rounded bg-blue-600 text-white hover:bg-blue-700"
          >
            Force
          </button>
          <button
            phx-click="change_layout"
            phx-value-layout="dagre"
            class="px-2 py-1 text-xs rounded bg-gray-600 text-white hover:bg-gray-700"
          >
            Hierarchy
          </button>
          <button
            phx-click="change_layout"
            phx-value-layout="cola"
            class="px-2 py-1 text-xs rounded bg-gray-600 text-white hover:bg-gray-700"
          >
            Cola
          </button>
          <button
            phx-click="change_layout"
            phx-value-layout="circle"
            class="px-2 py-1 text-xs rounded bg-gray-600 text-white hover:bg-gray-700"
          >
            Circle
          </button>
          <div class="flex-1"></div>
          <div class="flex items-center gap-3 text-xs text-gray-500 dark:text-gray-400">
            <span class="flex items-center gap-1">
              <span class="w-3 h-3 rounded-full bg-purple-500 inline-block"></span> Person
            </span>
            <span class="flex items-center gap-1">
              <span class="w-3 h-3 rounded bg-blue-500 inline-block"></span> Company
            </span>
            <span class="flex items-center gap-1">
              <span class="w-3 h-3 bg-emerald-500 inline-block" style="transform:rotate(45deg)"></span> Domain
            </span>
          </div>
        </div>
        <div data-graph-container class="w-full rounded-lg border border-gray-700 bg-gray-950" style="height: 500px;"></div>
        <details class="mt-4">
          <summary class="text-sm font-medium text-gray-500 dark:text-gray-400 cursor-pointer hover:text-gray-300">
            Entity list ({length(@exploration.related)} related)
          </summary>
          <div class="mt-2 space-y-4">
            <%= for level <- 1..2 do %>
              <% level_entities = Enum.filter(@exploration.related, &(&1.level == level)) %>
              <%= if length(level_entities) > 0 do %>
                <div>
                  <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">
                    Level {level} ({length(level_entities)} entities)
                  </h3>
                  <div class="grid grid-cols-2 md:grid-cols-3 gap-3">
                    <%= for %{entity: entity} <- level_entities do %>
                      <.link
                        navigate={~p"/dd/entities/#{entity.id}"}
                        class="flex items-center gap-2 p-2 bg-gray-50 dark:bg-gray-900 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-800"
                      >
                        <span class={entity_icon_class(entity.type)}>{entity_icon(entity.type)}</span>
                        <div class="min-w-0">
                          <div class="font-medium text-gray-900 dark:text-white truncate">{entity.name}</div>
                          <div class="text-xs text-gray-500 dark:text-gray-400">{entity.type}</div>
                        </div>
                      </.link>
                    <% end %>
                  </div>
                </div>
              <% end %>
            <% end %>
          </div>
        </details>
      </div>
    <% end %>
    """
  end

  defp entity_documents(assigns) do
    ~H"""
    <!-- Add Document Button -->
    <div class="mb-4 flex items-center justify-between">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
        Documents ({length(@entity.documents)})
      </h3>
      <button
        phx-click="toggle_doc_form"
        class="px-3 py-1.5 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg"
      >
        {if @show_doc_form, do: "Cancel", else: "+ Add Document"}
      </button>
    </div>

    <!-- Document Creation Form -->
    <%= if @show_doc_form do %>
      <form
        phx-submit="add_document"
        class="mb-6 p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg border border-blue-200 dark:border-blue-800"
      >
        <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-3">Attach Document</h4>
        <div class="space-y-3">
          <div>
            <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Document Name *</label>
            <input
              type="text"
              name="name"
              required
              placeholder="e.g., Annual Report 2025"
              class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            />
          </div>
          <div>
            <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Document Type</label>
            <select
              name="type"
              class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            >
              <option value="report">Report</option>
              <option value="evidence">Evidence</option>
              <option value="contract">Contract</option>
              <option value="correspondence">Correspondence</option>
              <option value="analysis">Analysis</option>
              <option value="other">Other</option>
            </select>
          </div>
          <div>
            <label class="block text-xs text-gray-500 dark:text-gray-400 mb-1">Content / Notes</label>
            <textarea
              name="content"
              rows="4"
              placeholder="Document content or notes..."
              class="w-full text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            ></textarea>
          </div>
        </div>
        <div class="mt-3 flex justify-end gap-2">
          <button
            type="button"
            phx-click="toggle_doc_form"
            class="px-3 py-1.5 text-sm text-gray-600 dark:text-gray-400 hover:text-gray-900 dark:hover:text-white"
          >
            Cancel
          </button>
          <button type="submit" class="px-3 py-1.5 text-sm bg-blue-600 text-white rounded-lg hover:bg-blue-700">
            Attach
          </button>
        </div>
      </form>
    <% end %>

    <!-- Document List -->
    <%= if Enum.empty?(@entity.documents) do %>
      <div class="p-12 text-center">
        <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M7 21h10a2 2 0 002-2V9.414a1 1 0 00-.293-.707l-5.414-5.414A1 1 0 0012.586 3H7a2 2 0 00-2 2v14a2 2 0 002 2z"
          />
        </svg>
        <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">No documents attached</h3>
        <p class="mt-2 text-sm text-gray-500 dark:text-gray-400 max-w-sm mx-auto">
          Attach evidence documents, reports, and files to build a comprehensive entity profile.
        </p>
      </div>
    <% else %>
      <div class="space-y-3">
        <%= for {doc, index} <- Enum.with_index(@entity.documents) do %>
          <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-900 rounded-lg">
            <div class="flex items-center gap-3">
              <span class="text-2xl">📄</span>
              <div>
                <div class="font-medium text-gray-900 dark:text-white">{doc.name}</div>
                <div class="flex items-center gap-2 mt-0.5">
                  <span class={doc_type_badge_class(doc.type)}>{doc.type}</span>
                  <span class="text-xs text-gray-400">{format_date(doc.created_at)}</span>
                </div>
              </div>
            </div>
            <button
              phx-click="remove_document"
              phx-value-index={index}
              data-confirm={"Remove document '#{doc.name}'?"}
              class="text-gray-400 hover:text-red-600 text-xs"
            >
              Delete
            </button>
          </div>
        <% end %>
      </div>
    <% end %>
    """
  end

  defp identifier_badge_class(key) do
    base = "px-2 py-0.5 text-xs font-medium rounded"
    key_lower = String.downcase(to_string(key))

    cond do
      key_lower in ~w(email e-mail mail) ->
        "#{base} bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

      key_lower in ~w(ico ic company_id business_id din) ->
        "#{base} bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

      key_lower in ~w(phone tel mobile) ->
        "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

      key_lower in ~w(linkedin twitter facebook github social) ->
        "#{base} bg-cyan-100 text-cyan-800 dark:bg-cyan-900 dark:text-cyan-300"

      key_lower in ~w(domain url website web) ->
        "#{base} bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"

      key_lower in ~w(address city country location) ->
        "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

      true ->
        "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp doc_type_badge_class(type) do
    base = "px-2 py-0.5 text-xs font-medium rounded"

    case to_string(type) do
      "report" -> "#{base} bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-300"
      "evidence" -> "#{base} bg-green-100 dark:bg-green-900 text-green-800 dark:text-green-300"
      "contract" -> "#{base} bg-purple-100 dark:bg-purple-900 text-purple-800 dark:text-purple-300"
      "correspondence" -> "#{base} bg-yellow-100 dark:bg-yellow-900 text-yellow-800 dark:text-yellow-300"
      "analysis" -> "#{base} bg-cyan-100 dark:bg-cyan-900 text-cyan-800 dark:text-cyan-300"
      _ -> "#{base} bg-gray-100 dark:bg-gray-700 text-gray-800 dark:text-gray-300"
    end
  end

  # Helpers

  defp tab_class(active, tab) do
    base = "py-4 px-1 border-b-2 font-medium text-sm"

    if active == tab do
      "#{base} border-blue-500 text-blue-600 dark:text-blue-400"
    else
      "#{base} border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700"
    end
  end

  defp entity_icon_class(type) do
    base = "p-2 rounded-lg text-lg"

    case type do
      :person -> "#{base} bg-purple-100 dark:bg-purple-900"
      :company -> "#{base} bg-blue-100 dark:bg-blue-900"
      :domain -> "#{base} bg-green-100 dark:bg-green-900"
      :asset -> "#{base} bg-yellow-100 dark:bg-yellow-900"
      _ -> "#{base} bg-gray-100 dark:bg-gray-700"
    end
  end

  defp type_badge_class(type) do
    base = "px-2 py-1 text-xs font-medium rounded"

    case type do
      :person -> "#{base} bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
      :company -> "#{base} bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      :domain -> "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      :asset -> "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      _ -> "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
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

  defp format_date(nil), do: "N/A"

  defp format_date(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  end

  defp format_date(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> format_date(dt)
      _ -> str
    end
  end

  defp format_date(_), do: "N/A"
end
