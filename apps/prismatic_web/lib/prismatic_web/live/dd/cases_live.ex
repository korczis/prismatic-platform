defmodule PrismaticWeb.DD.CasesLive do
  @moduledoc """
  Due Diligence Cases Dashboard - Simple file-based case management.

  Features:
  - List all DD cases from priv/dd_cases/
  - Create new cases with README.md, AGENTS.md, CLAUDE.md
  - View case details with Flowbite UI
  - Alpine.js for interactivity

  Route: /dd/cases
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.DD.CaseStore

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Due Diligence Cases")
      |> assign(:cases, [])
      |> assign(:loading, true)
      |> assign(:show_modal, false)
      |> assign(:search_query, "")
      |> assign(:form, to_form(%{"name" => "", "subject" => "", "subject_type" => "company", "tags" => ""}))
      |> load_cases()

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => case_id}, _uri, socket) do
    case CaseStore.get_case(case_id) do
      {:ok, case_data} ->
        socket =
          socket
          |> assign(:page_title, "DD: #{case_data.metadata.name}")
          |> assign(:view, :detail)
          |> assign(:case_data, case_data)
          |> assign(:active_tab, :readme)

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
  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :view, :list)}
  end

  @impl true
  def handle_event("show_modal", _params, socket) do
    {:noreply, assign(socket, :show_modal, true)}
  end

  @impl true
  def handle_event("hide_modal", _params, socket) do
    {:noreply, assign(socket, :show_modal, false)}
  end

  @impl true
  def handle_event(
        "create_case",
        %{"name" => name, "subject" => subject, "subject_type" => subject_type, "tags" => tags},
        socket
      ) do
    tags_list =
      tags
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    case CaseStore.create_case(%{
           name: name,
           subject: subject,
           subject_type: subject_type,
           tags: tags_list
         }) do
      {:ok, metadata} ->
        socket =
          socket
          |> put_flash(:info, "Case '#{metadata.name}' created successfully")
          |> assign(:show_modal, false)
          |> load_cases()
          |> push_navigate(to: ~p"/dd/cases/#{metadata.id}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create case: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("delete_case", %{"id" => case_id}, socket) do
    case CaseStore.delete_case(case_id) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Case deleted")
          |> load_cases()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to delete case: #{inspect(reason)}")}
    end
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
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, String.to_existing_atom(tab))}
  end

  @impl true
  def handle_event("save_file", %{"file" => file, "content" => content}, socket) do
    case_id = socket.assigns.case_data.metadata.id

    attrs =
      case file do
        "readme" -> %{readme: content}
        "agents" -> %{agents: content}
        "claude" -> %{claude: content}
        _ -> %{}
      end

    case CaseStore.update_case(case_id, attrs) do
      {:ok, _metadata} ->
        # Reload case data
        {:ok, case_data} = CaseStore.get_case(case_id)

        socket =
          socket
          |> put_flash(:info, "#{String.upcase(file)}.md saved")
          |> assign(:case_data, case_data)

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to save: #{inspect(reason)}")}
    end
  end

  defp load_cases(socket) do
    query = socket.assigns[:search_query] || ""

    cases =
      if query == "" do
        case CaseStore.list_cases() do
          {:ok, cases} ->
            cases

          {:error, reason} ->
            Logger.error("Failed to load cases: #{inspect(reason)}")
            []
        end
      else
        PrismaticDd.search_cases(query)
      end

    socket
    |> assign(:cases, cases)
    |> assign(:loading, false)
  end

  # Badge class helpers
  defp get_status_class(status) do
    case status do
      "active" ->
        "px-2 py-1 text-xs font-medium rounded bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

      "completed" ->
        "px-2 py-1 text-xs font-medium rounded bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

      "archived" ->
        "px-2 py-1 text-xs font-medium rounded bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

      _ ->
        "px-2 py-1 text-xs font-medium rounded bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp get_risk_class(risk) do
    case risk do
      "low" ->
        "px-2 py-1 text-xs font-medium rounded bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

      "medium" ->
        "px-2 py-1 text-xs font-medium rounded bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

      "high" ->
        "px-2 py-1 text-xs font-medium rounded bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

      "critical" ->
        "px-2 py-1 text-xs font-medium rounded bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

      _ ->
        "px-2 py-1 text-xs font-medium rounded bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp get_tab_content(assigns) do
    case assigns.active_tab do
      :readme -> assigns.case_data.readme
      :agents -> assigns.case_data.agents
      :claude -> assigns.case_data.claude
      _ -> ""
    end
  end

  defp format_date(nil), do: "N/A"

  defp format_date(date_str) when is_binary(date_str) do
    case DateTime.from_iso8601(date_str) do
      {:ok, dt, _} -> Calendar.strftime(dt, "%Y-%m-%d %H:%M")
      _ -> date_str
    end
  end

  defp format_date(dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M")

  @impl true
  def render(%{view: :detail} = assigns) do
    assigns =
      assigns
      |> assign(:status_class, get_status_class(assigns.case_data.metadata.status))
      |> assign(:risk_class, get_risk_class(assigns.case_data.metadata.risk_level))
      |> assign(:tab_content, get_tab_content(assigns))

    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Breadcrumb -->
      <nav class="mb-6">
        <ol class="flex items-center space-x-2 text-sm">
          <li>
            <.link navigate={~p"/dd/cases"} class="text-blue-600 hover:underline dark:text-blue-400">
              DD Cases
            </.link>
          </li>
          <li class="text-gray-500 dark:text-gray-400">/</li>
          <li class="text-gray-700 dark:text-gray-300">{@case_data.metadata.name}</li>
        </ol>
      </nav>
      
    <!-- Header -->
      <div class="mb-6 flex items-start justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            {@case_data.metadata.name}
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">
            Subject: <span class="font-medium">{@case_data.metadata.subject}</span> ({@case_data.metadata.subject_type})
          </p>
          <div class="mt-2 flex items-center gap-2">
            <span class={@status_class}>
              {@case_data.metadata.status}
            </span>
            <span class={@risk_class}>
              {@case_data.metadata.risk_level} risk
            </span>
            <%= for tag <- @case_data.metadata.tags || [] do %>
              <span class="px-2 py-1 text-xs bg-gray-200 dark:bg-gray-700 rounded text-gray-700 dark:text-gray-300">
                {tag}
              </span>
            <% end %>
          </div>
        </div>
        <div class="text-sm text-gray-500 dark:text-gray-400">
          <div>Created: {format_date(@case_data.metadata.created_at)}</div>
          <div>Updated: {format_date(@case_data.metadata.updated_at)}</div>
        </div>
      </div>
      
    <!-- Tabs -->
      <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
        <nav class="flex space-x-8">
          <button
            phx-click="switch_tab"
            phx-value-tab="readme"
            class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == :readme, do: "border-blue-500 text-blue-600 dark:text-blue-400", else: "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700"}"}
          >
            README.md
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="agents"
            class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == :agents, do: "border-blue-500 text-blue-600 dark:text-blue-400", else: "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700"}"}
          >
            AGENTS.md
          </button>
          <button
            phx-click="switch_tab"
            phx-value-tab="claude"
            class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == :claude, do: "border-blue-500 text-blue-600 dark:text-blue-400", else: "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700"}"}
          >
            CLAUDE.md
          </button>
        </nav>
      </div>
      
    <!-- Tab Content -->
      <div
        class="bg-white dark:bg-gray-800 rounded-lg shadow p-6"
        x-data={"{ editing: false, content: #{Jason.encode!(@tab_content)} }"}
      >
        <div class="flex justify-between items-center mb-4">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
            {String.upcase(to_string(@active_tab))}.md
          </h2>
          <div class="flex gap-2">
            <button
              x-show="!editing"
              x-on:click="editing = true"
              class="px-3 py-1.5 text-sm bg-blue-600 text-white rounded hover:bg-blue-700"
            >
              Edit
            </button>
            <button
              x-show="editing"
              x-on:click={"editing = false; $dispatch('save-file', { file: '#{@active_tab}', content: content })"}
              class="px-3 py-1.5 text-sm bg-green-600 text-white rounded hover:bg-green-700"
            >
              Save
            </button>
            <button
              x-show="editing"
              x-on:click={"editing = false; content = #{Jason.encode!(@tab_content)}"}
              class="px-3 py-1.5 text-sm bg-gray-600 text-white rounded hover:bg-gray-700"
            >
              Cancel
            </button>
          </div>
        </div>
        
    <!-- View Mode -->
        <div x-show="!editing" class="prose dark:prose-invert max-w-none">
          <pre class="whitespace-pre-wrap text-sm text-gray-800 dark:text-gray-200 bg-gray-50 dark:bg-gray-900 p-4 rounded-lg overflow-auto">{@tab_content}</pre>
        </div>
        
    <!-- Edit Mode -->
        <div x-show="editing" x-cloak>
          <textarea
            x-model="content"
            class="w-full h-96 font-mono text-sm border border-gray-300 dark:border-gray-600 rounded-lg p-4 bg-white dark:bg-gray-900 text-gray-900 dark:text-white focus:ring-blue-500 focus:border-blue-500"
          ></textarea>
        </div>
      </div>
      
    <!-- Hidden form for phx events -->
      <form id="save-form" phx-submit="save_file" class="hidden">
        <input type="hidden" name="file" id="save-file-name" />
        <input type="hidden" name="content" id="save-file-content" />
      </form>

      <script>
        document.addEventListener('save-file', (e) => {
          document.getElementById('save-file-name').value = e.detail.file;
          document.getElementById('save-file-content').value = e.detail.content;
          document.getElementById('save-form').requestSubmit();
        });
      </script>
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
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Due Diligence Cases
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">
            File-based case management with README.md, AGENTS.md, CLAUDE.md
          </p>
        </div>
        <button
          phx-click="show_modal"
          class="px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg shadow"
        >
          + New Case
        </button>
      </div>
      
    <!-- Stats -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Total Cases</div>
          <div class="text-2xl font-bold text-gray-900 dark:text-white">{length(@cases)}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Active</div>
          <div class="text-2xl font-bold text-green-600 dark:text-green-400">
            {Enum.count(@cases, &(to_string(&1.status) == "active"))}
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">Completed</div>
          <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
            {Enum.count(@cases, &(to_string(&1.status) == "completed"))}
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="text-sm text-gray-500 dark:text-gray-400">High Risk</div>
          <div class="text-2xl font-bold text-red-600 dark:text-red-400">
            {Enum.count(@cases, &(to_string(&1.risk_level) in ["high", "critical"]))}
          </div>
        </div>
      </div>
      
    <!-- Search -->
      <form phx-change="search_cases" phx-submit="search_cases" class="mb-6">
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
            placeholder="Search cases by name..."
            class="w-full pl-10 pr-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-400 focus:ring-blue-500 focus:border-blue-500"
          />
        </div>
      </form>
      
    <!-- Cases List -->
      <%= if @loading do %>
        <div class="flex justify-center p-12">
          <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
        </div>
      <% else %>
        <%= if Enum.empty?(@cases) do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
            <h3 class="mt-2 text-lg font-medium text-gray-900 dark:text-white">No cases yet</h3>
            <p class="mt-1 text-gray-500 dark:text-gray-400">
              Create your first due diligence case
            </p>
          </div>
        <% else %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-900">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    Case
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    Subject
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    Status
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    Risk
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    Updated
                  </th>
                  <th class="px-6 py-3 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    Actions
                  </th>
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
                      <div class="text-xs text-gray-500 dark:text-gray-400">{c.id}</div>
                    </td>
                    <td class="px-6 py-4 text-gray-900 dark:text-white">
                      {Map.get(c, :subject, "")}
                      <div class="text-xs text-gray-500 dark:text-gray-400">{Map.get(c, :subject_type, "")}</div>
                    </td>
                    <td class="px-6 py-4">
                      <span class={get_status_class(to_string(c.status))}>{c.status}</span>
                    </td>
                    <td class="px-6 py-4">
                      <span class={get_risk_class(to_string(c.risk_level))}>{c.risk_level}</span>
                    </td>
                    <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400">
                      {format_date(c.updated_at)}
                    </td>
                    <td class="px-6 py-4 text-right">
                      <button
                        phx-click="delete_case"
                        phx-value-id={c.id}
                        data-confirm="Are you sure you want to delete this case?"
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
      <% end %>
      
    <!-- Create Modal -->
      <%= if @show_modal do %>
        <div class="fixed inset-0 z-50 overflow-y-auto" x-data x-init="$el.querySelector('input[name=name]').focus()">
          <div class="flex items-center justify-center min-h-screen px-4">
            <div class="fixed inset-0 bg-black bg-opacity-50" phx-click="hide_modal"></div>

            <div class="relative bg-white dark:bg-gray-800 rounded-lg shadow-xl max-w-lg w-full">
              <div class="p-6">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                  Create New DD Case
                </h3>

                <form phx-submit="create_case" class="space-y-4">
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
                      Subject *
                    </label>
                    <input
                      type="text"
                      name="subject"
                      required
                      placeholder="e.g., REDACTED / ONE BOND Group"
                      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                    />
                  </div>

                  <div>
                    <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                      Subject Type
                    </label>
                    <select
                      name="subject_type"
                      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                    >
                      <option value="person">Person</option>
                      <option value="company">Company</option>
                      <option value="domain">Domain</option>
                      <option value="email">Email</option>
                      <option value="mixed">Mixed (Person + Companies)</option>
                    </select>
                  </div>

                  <div>
                    <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                      Tags (comma-separated)
                    </label>
                    <input
                      type="text"
                      name="tags"
                      placeholder="e.g., fintech, czech, network-analysis"
                      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                    />
                  </div>

                  <div class="flex justify-end gap-3 pt-4">
                    <button
                      type="button"
                      phx-click="hide_modal"
                      class="px-4 py-2 text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg"
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700"
                    >
                      Create Case
                    </button>
                  </div>
                </form>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end
end
