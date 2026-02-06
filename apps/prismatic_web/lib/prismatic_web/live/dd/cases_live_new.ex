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

  alias PrismaticDd.Case

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "DD Cases")
      |> assign(:view, :list)
      |> assign(:show_modal, false)
      |> assign(:filter_status, nil)
      |> load_cases()

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => case_id}, _uri, socket) do
    case PrismaticDd.get_case(case_id) do
      {:ok, case_data} ->
        {:ok, entities} = PrismaticDd.case_entities(case_id)
        {:ok, graph} = PrismaticDd.case_graph(case_id)
        {:ok, readme} = PrismaticDd.get_case_readme(case_id)
        {:ok, agents_md} = PrismaticDd.get_case_agents(case_id)

        socket =
          socket
          |> assign(:page_title, "Case: #{case_data.name}")
          |> assign(:view, :detail)
          |> assign(:case_data, case_data)
          |> assign(:case_entities, entities)
          |> assign(:case_graph, graph)
          |> assign(:readme, readme)
          |> assign(:agents_md, agents_md)
          |> assign(:active_tab, :overview)

        {:noreply, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "Case not found")
          |> push_navigate(to: ~p"/dd/cases")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_params(%{"action" => "new"}, _uri, socket) do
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
  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :view, :list)}
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    filter = if status == "", do: nil, else: String.to_existing_atom(status)

    socket =
      socket
      |> assign(:filter_status, filter)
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
          |> push_navigate(to: ~p"/dd/cases/#{case_data.id}")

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
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, String.to_existing_atom(tab))}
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
  def handle_event("set_risk", %{"risk" => risk}, socket) do
    case_id = socket.assigns.case_data.id
    risk_atom = String.to_existing_atom(risk)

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

  defp load_cases(socket) do
    cases = PrismaticDd.list_cases(socket.assigns.filter_status)
    assign(socket, :cases, cases)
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
            <.link navigate={~p"/dd/cases"} class="text-blue-600 hover:underline dark:text-blue-400">Cases</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li class="text-gray-700 dark:text-gray-300">New</li>
        </ol>
      </nav>

      <div class="max-w-2xl">
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white mb-6">Create New Case</h1>

        <form phx-submit="create_case" class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 space-y-4">
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Case Name *
            </label>
            <input
              type="text"
              name="name"
              required
              placeholder="e.g., REDACTED Network Analysis"
              class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Description
            </label>
            <textarea
              name="description"
              rows="3"
              placeholder="Investigation scope and objectives..."
              class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            ></textarea>
          </div>

          <div class="grid grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                Status
              </label>
              <select
                name="status"
                class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
              >
                <option value="draft">Draft</option>
                <option value="active">Active</option>
                <option value="review">Under Review</option>
                <option value="closed">Closed</option>
              </select>
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                Risk Level
              </label>
              <select
                name="risk_level"
                class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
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
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Tags (comma-separated)
            </label>
            <input
              type="text"
              name="tags"
              placeholder="fintech, czech, network-analysis"
              class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
            />
          </div>

          <div class="flex justify-end gap-3 pt-4">
            <.link
              navigate={~p"/dd/cases"}
              class="px-4 py-2 text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg"
            >
              Cancel
            </.link>
            <button type="submit" class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700">
              Create Case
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
            <.link navigate={~p"/dd/cases"} class="text-blue-600 hover:underline dark:text-blue-400">Cases</.link>
          </li>
          <li class="text-gray-500">/</li>
          <li class="text-gray-700 dark:text-gray-300">{@case_data.name}</li>
        </ol>
      </nav>
      
    <!-- Header -->
      <div class="mb-6 flex items-start justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">{@case_data.name}</h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">{@case_data.description}</p>
          <div class="mt-3 flex items-center gap-2 flex-wrap">
            <span class={case_status_badge(@case_data.status)}>{Case.status_label(@case_data.status)}</span>
            <span class={case_risk_badge(@case_data.risk_level)}>{Case.risk_label(@case_data.risk_level)} risk</span>
            <%= for tag <- @case_data.tags do %>
              <span class="px-2 py-1 text-xs bg-gray-200 dark:bg-gray-700 rounded text-gray-700 dark:text-gray-300">
                {tag}
              </span>
            <% end %>
          </div>
        </div>
        <div class="flex gap-2">
          <select
            phx-change="set_status"
            name="status"
            class="text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
          >
            <option value="draft" selected={@case_data.status == :draft}>Draft</option>
            <option value="active" selected={@case_data.status == :active}>Active</option>
            <option value="review" selected={@case_data.status == :review}>Review</option>
            <option value="closed" selected={@case_data.status == :closed}>Closed</option>
          </select>
          <select
            phx-change="set_risk"
            name="risk"
            class="text-sm rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
          >
            <option value="unknown" selected={@case_data.risk_level == :unknown}>Unknown</option>
            <option value="low" selected={@case_data.risk_level == :low}>Low</option>
            <option value="medium" selected={@case_data.risk_level == :medium}>Medium</option>
            <option value="high" selected={@case_data.risk_level == :high}>High</option>
            <option value="critical" selected={@case_data.risk_level == :critical}>Critical</option>
          </select>
        </div>
      </div>
      
    <!-- Tabs -->
      <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
        <nav class="flex space-x-8">
          <button phx-click="switch_tab" phx-value-tab="overview" class={tab_class(@active_tab, :overview)}>
            Overview
          </button>
          <button phx-click="switch_tab" phx-value-tab="entities" class={tab_class(@active_tab, :entities)}>
            Entities ({length(@case_entities)})
          </button>
          <button phx-click="switch_tab" phx-value-tab="graph" class={tab_class(@active_tab, :graph)}>
            Graph ({length(@case_graph)})
          </button>
          <button phx-click="switch_tab" phx-value-tab="readme" class={tab_class(@active_tab, :readme)}>
            README
          </button>
          <button phx-click="switch_tab" phx-value-tab="agents" class={tab_class(@active_tab, :agents)}>
            AGENTS
          </button>
        </nav>
      </div>
      
    <!-- Tab Content -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <%= case @active_tab do %>
          <% :overview -> %>
            <.overview_tab case_data={@case_data} entities={@case_entities} graph={@case_graph} />
          <% :entities -> %>
            <.entities_tab entities={@case_entities} />
          <% :graph -> %>
            <.graph_tab graph={@case_graph} entities={@case_entities} />
          <% :readme -> %>
            <.markdown_tab content={@readme} title="README.md" />
          <% :agents -> %>
            <.markdown_tab content={@agents_md} title="AGENTS.md" />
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
              <li class="text-gray-700 dark:text-gray-300">Cases</li>
            </ol>
          </nav>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Cases</h1>
        </div>
        <.link
          navigate={~p"/dd/cases/new"}
          class="px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg shadow"
        >
          + New Case
        </.link>
      </div>
      
    <!-- Filter -->
      <div class="mb-4">
        <select
          phx-change="filter_status"
          name="status"
          class="rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white text-sm"
        >
          <option value="">All Statuses</option>
          <option value="draft" selected={@filter_status == :draft}>Draft</option>
          <option value="active" selected={@filter_status == :active}>Active</option>
          <option value="review" selected={@filter_status == :review}>Review</option>
          <option value="closed" selected={@filter_status == :closed}>Closed</option>
        </select>
      </div>
      
    <!-- Cases List -->
      <%= if Enum.empty?(@cases) do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
          <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
            />
          </svg>
          <h3 class="mt-2 text-lg font-medium text-gray-900 dark:text-white">No cases</h3>
          <p class="mt-1 text-gray-500 dark:text-gray-400">Create your first investigation case</p>
        </div>
      <% else %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-900">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">Case</th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">Entities</th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">Status</th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">Risk</th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">Updated</th>
                <th class="px-6 py-3 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">Actions</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
              <%= for c <- @cases do %>
                <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                  <td class="px-6 py-4">
                    <.link
                      navigate={~p"/dd/cases/#{c.id}"}
                      class="font-medium text-blue-600 hover:underline dark:text-blue-400"
                    >
                      {c.name}
                    </.link>
                    <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                      {c.description |> String.slice(0, 50)}...
                    </div>
                  </td>
                  <td class="px-6 py-4 text-gray-900 dark:text-white">
                    {length(c.entity_ids)}
                  </td>
                  <td class="px-6 py-4">
                    <span class={case_status_badge(c.status)}>{Case.status_label(c.status)}</span>
                  </td>
                  <td class="px-6 py-4">
                    <span class={case_risk_badge(c.risk_level)}>{Case.risk_label(c.risk_level)}</span>
                  </td>
                  <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                    {format_date(c.updated_at)}
                  </td>
                  <td class="px-6 py-4 text-right">
                    <button
                      phx-click="delete_case"
                      phx-value-id={c.id}
                      data-confirm="Delete this case?"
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
      <% end %>
    </div>
    """
  end

  # Sub-components

  defp overview_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
      <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
        <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">Entities</h3>
        <div class="text-3xl font-bold text-gray-900 dark:text-white">{length(@entities)}</div>
        <div class="mt-2 text-sm text-gray-500 dark:text-gray-400">
          {Enum.count(@entities, &(&1.type == :person))} persons, {Enum.count(@entities, &(&1.type == :company))} companies
        </div>
      </div>
      <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
        <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">Relationships</h3>
        <div class="text-3xl font-bold text-gray-900 dark:text-white">{length(@graph)}</div>
        <div class="mt-2 text-sm text-gray-500 dark:text-gray-400">
          Internal connections
        </div>
      </div>
      <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
        <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">Created</h3>
        <div class="text-lg font-medium text-gray-900 dark:text-white">{format_date(@case_data.created_at)}</div>
        <div class="mt-2 text-sm text-gray-500 dark:text-gray-400">
          Updated: {format_date(@case_data.updated_at)}
        </div>
      </div>
    </div>

    <%= if @case_data.notes != "" do %>
      <div class="mt-6">
        <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">Notes</h3>
        <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4 text-gray-900 dark:text-white">
          {@case_data.notes}
        </div>
      </div>
    <% end %>
    """
  end

  defp entities_tab(assigns) do
    ~H"""
    <%= if Enum.empty?(@entities) do %>
      <div class="text-center py-8 text-gray-500 dark:text-gray-400">
        No entities in this case.
        <.link navigate={~p"/dd/entities"} class="text-blue-600 hover:underline ml-1">Add entities</.link>
      </div>
    <% else %>
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        <%= for entity <- @entities do %>
          <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4 hover:shadow-md transition-shadow">
            <div class="flex items-start justify-between">
              <div class="flex items-center gap-3">
                <span class={entity_icon_class(entity.type)}>{entity_icon(entity.type)}</span>
                <div>
                  <.link
                    navigate={~p"/dd/entities/#{entity.id}"}
                    class="font-medium text-gray-900 dark:text-white hover:text-blue-600"
                  >
                    {entity.name}
                  </.link>
                  <div class="text-sm text-gray-500 dark:text-gray-400">{entity.type}</div>
                </div>
              </div>
              <button
                phx-click="remove_entity"
                phx-value-id={entity.id}
                class="text-gray-400 hover:text-red-600"
                title="Remove from case"
              >
                ✕
              </button>
            </div>
            <%= if map_size(entity.identifiers) > 0 do %>
              <div class="mt-2 text-xs text-gray-500 dark:text-gray-400">
                <%= for {k, v} <- Enum.take(entity.identifiers, 2) do %>
                  <span class="mr-2">{k}: {v}</span>
                <% end %>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    <% end %>
    """
  end

  defp graph_tab(assigns) do
    ~H"""
    <%= if Enum.empty?(@graph) do %>
      <div class="text-center py-8 text-gray-500 dark:text-gray-400">
        No relationships between case entities.
      </div>
    <% else %>
      <div class="space-y-3">
        <%= for rel <- @graph do %>
          <% from = Enum.find(@entities, &(&1.id == rel.from_id)) %>
          <% to = Enum.find(@entities, &(&1.id == rel.to_id)) %>
          <div class="flex items-center gap-4 p-3 bg-gray-50 dark:bg-gray-900 rounded-lg">
            <div class="flex items-center gap-2">
              <span class={entity_icon_class(from && from.type)}>{entity_icon(from && from.type)}</span>
              <span class="font-medium text-gray-900 dark:text-white">{(from && from.name) || rel.from_id}</span>
            </div>
            <div class="flex-1 flex items-center gap-2">
              <div class="flex-1 border-t border-gray-300 dark:border-gray-600"></div>
              <span class="px-2 py-1 text-xs bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-300 rounded">
                {PrismaticDd.Graph.Relationship.label(rel.type)}
              </span>
              <div class="flex-1 border-t border-gray-300 dark:border-gray-600"></div>
            </div>
            <div class="flex items-center gap-2">
              <span class={entity_icon_class(to && to.type)}>{entity_icon(to && to.type)}</span>
              <span class="font-medium text-gray-900 dark:text-white">{(to && to.name) || rel.to_id}</span>
            </div>
          </div>
        <% end %>
      </div>
    <% end %>
    """
  end

  defp markdown_tab(assigns) do
    ~H"""
    <div>
      <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">{@title}</h2>
      <pre class="whitespace-pre-wrap text-sm text-gray-800 dark:text-gray-200 bg-gray-50 dark:bg-gray-900 p-4 rounded-lg overflow-auto max-h-96">{@content}</pre>
    </div>
    """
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

  defp case_status_badge(status) do
    base = "px-2 py-1 text-xs font-medium rounded"

    case status do
      :active -> "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      :draft -> "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
      :review -> "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      :closed -> "#{base} bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      _ -> "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp case_risk_badge(risk) do
    base = "px-2 py-1 text-xs font-medium rounded"

    case risk do
      :low -> "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      :medium -> "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      :high -> "#{base} bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
      :critical -> "#{base} bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      _ -> "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp entity_icon_class(type) do
    base = "p-2 rounded-lg text-lg"

    case type do
      :person -> "#{base} bg-purple-100 dark:bg-purple-900"
      :company -> "#{base} bg-blue-100 dark:bg-blue-900"
      :domain -> "#{base} bg-green-100 dark:bg-green-900"
      _ -> "#{base} bg-gray-100 dark:bg-gray-700"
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
end
