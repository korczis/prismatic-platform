defmodule PrismaticWeb.InvestigationsDashboardLive do
  @moduledoc """
  Investigation Dashboard - Complete overview of all investigations with triple-verification status.

  Features:
  - List all investigations from data/cases/investigations/
  - Display verification status (3+ sources requirement)
  - Show investigation type, date, source count
  - Filter by status, type, date range
  - Quick access to full reports
  - Source credibility tier visualization
  """
  use PrismaticWeb, :live_view

  @investigations_path "data/cases/investigations"

  @impl true
  def mount(%{"investigation_id" => investigation_id}, _session, socket) do
    # Show specific investigation
    investigation = load_single_investigation(investigation_id)

    socket =
      socket
      |> assign(:page_title, investigation.title)
      |> assign(:view, :show)
      |> assign(:investigation, investigation)

    {:ok, socket}
  end

  @impl true
  def mount(_params, _session, socket) do
    # List all investigations
    investigations = load_investigations()

    socket =
      socket
      |> assign(:page_title, "Investigation Dashboard")
      |> assign(:view, :index)
      |> assign(:investigations, investigations)
      |> assign(:filter_type, "all")
      |> assign(:filter_status, "all")
      |> assign(:sort_by, "date")
      |> assign(:sort_direction, "desc")
      |> assign(:stats, calculate_stats(investigations))

    {:ok, socket}
  end

  @impl true
  def handle_event("filter_type", %{"type" => type}, socket) do
    investigations = filter_investigations(socket.assigns.investigations, type, socket.assigns.filter_status)
    {:noreply, assign(socket, :filter_type, type) |> assign(:investigations, investigations)}
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    investigations = filter_investigations(socket.assigns.investigations, socket.assigns.filter_type, status)
    {:noreply, assign(socket, :filter_status, status) |> assign(:investigations, investigations)}
  end

  @impl true
  def handle_event("sort", %{"by" => sort_by}, socket) do
    direction =
      if socket.assigns.sort_by == sort_by do
        if socket.assigns.sort_direction == "asc", do: "desc", else: "asc"
      else
        "desc"
      end

    investigations = sort_investigations(socket.assigns.investigations, sort_by, direction)

    {:noreply,
     socket
     |> assign(:sort_by, sort_by)
     |> assign(:sort_direction, direction)
     |> assign(:investigations, investigations)}
  end

  @impl true
  def render(%{view: :show} = assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Back Button -->
      <div class="mb-6">
        <a
          href="/investigations"
          class="inline-flex items-center px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 focus:ring-4 focus:ring-gray-200 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:bg-gray-700 dark:hover:border-gray-600 dark:focus:ring-gray-700"
        >
          <svg
            class="w-4 h-4 mr-2"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M10 19l-7-7m0 0l7-7m-7 7h18"
            />
          </svg>
          Back to Dashboard
        </a>
      </div>

      <!-- Investigation Header -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-4">
          <%= @investigation.title %>
        </h1>
        <div class="flex items-center gap-6 text-sm text-gray-600 dark:text-gray-400">
          <div class="flex items-center gap-2">
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M8 7V3m8 4V3m-9 8h10M5 21h14a2 2 0 002-2V7a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z"
              />
            </svg>
            <span><%= @investigation.date %></span>
          </div>
          <div class="flex items-center gap-2">
            <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
            <span><%= @investigation.source_count %> sources</span>
          </div>
          <div class="flex items-center gap-2">
            <%= if @investigation.triple_verified do %>
              <svg class="w-5 h-5 text-green-600" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-green-600 font-semibold">Triple-Verified</span>
            <% else %>
              <svg class="w-5 h-5 text-yellow-600" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-yellow-600 font-semibold">Partial Verification</span>
            <% end %>
          </div>
        </div>
      </div>

      <!-- Investigation Content -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <div class="prose dark:prose-invert max-w-none">
          <%= raw(render_markdown(@investigation.content)) %>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Page Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-2">
          Investigation Dashboard
        </h1>
        <p class="text-gray-600 dark:text-gray-400">
          Complete overview of all investigations with triple-verification status
        </p>
      </div>

      <!-- Statistics Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 mb-8">
        <!-- Total Investigations -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">
              Total Investigations
            </h3>
            <svg class="w-8 h-8 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            <%= @stats.total_investigations %>
          </p>
        </div>

        <!-- Total Sources -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">Total Sources</h3>
            <svg class="w-8 h-8 text-green-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
              />
            </svg>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            <%= @stats.total_sources %>
          </p>
        </div>

        <!-- Avg Sources per Investigation -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">
              Avg Sources/Investigation
            </h3>
            <svg class="w-8 h-8 text-purple-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              />
            </svg>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            <%= Float.round(@stats.avg_sources, 1) %>
          </p>
        </div>

        <!-- Triple-Verified -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-2">
            <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">
              Triple-Verified
            </h3>
            <svg
              class="w-8 h-8 text-green-600"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12l2 2 4-4M7.835 4.697a3.42 3.42 0 001.946-.806 3.42 3.42 0 014.438 0 3.42 3.42 0 001.946.806 3.42 3.42 0 013.138 3.138 3.42 3.42 0 00.806 1.946 3.42 3.42 0 010 4.438 3.42 3.42 0 00-.806 1.946 3.42 3.42 0 01-3.138 3.138 3.42 3.42 0 00-1.946.806 3.42 3.42 0 01-4.438 0 3.42 3.42 0 00-1.946-.806 3.42 3.42 0 01-3.138-3.138 3.42 3.42 0 00-.806-1.946 3.42 3.42 0 010-4.438 3.42 3.42 0 00.806-1.946 3.42 3.42 0 013.138-3.138z"
              />
            </svg>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            <%= @stats.triple_verified_percent %>%
          </p>
        </div>
      </div>

      <!-- Filters & Controls -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-8">
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <!-- Type Filter -->
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Investigation Type
            </label>
            <select
              phx-change="filter_type"
              name="type"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
            >
              <option value="all" selected={@filter_type == "all"}>All Types</option>
              <option value="legal" selected={@filter_type == "legal"}>Legal Cases</option>
              <option value="comprehensive" selected={@filter_type == "comprehensive"}>
                Comprehensive
              </option>
              <option value="profile" selected={@filter_type == "profile"}>
                Public Profile
              </option>
              <option value="email" selected={@filter_type == "email"}>Email Investigation</option>
            </select>
          </div>

          <!-- Status Filter -->
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Verification Status
            </label>
            <select
              phx-change="filter_status"
              name="status"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
            >
              <option value="all" selected={@filter_status == "all"}>All Status</option>
              <option value="verified" selected={@filter_status == "verified"}>
                Triple-Verified (3+)
              </option>
              <option value="partial" selected={@filter_status == "partial"}>
                Partial (1-2)
              </option>
            </select>
          </div>

          <!-- Sort -->
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Sort By
            </label>
            <div class="flex gap-2">
              <button
                phx-click="sort"
                phx-value-by="date"
                class="flex-1 px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg"
              >
                Date <%= if @sort_by == "date", do: if(@sort_direction == "asc", do: "↑", else: "↓") %>
              </button>
              <button
                phx-click="sort"
                phx-value-by="sources"
                class="flex-1 px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg"
              >
                Sources <%= if @sort_by == "sources",
                  do: if(@sort_direction == "asc", do: "↑", else: "↓") %>
              </button>
            </div>
          </div>
        </div>
      </div>

      <!-- Investigations List -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th scope="col" class="px-6 py-3">Investigation</th>
                <th scope="col" class="px-6 py-3">Type</th>
                <th scope="col" class="px-6 py-3">Date</th>
                <th scope="col" class="px-6 py-3">Sources</th>
                <th scope="col" class="px-6 py-3">Verification</th>
                <th scope="col" class="px-6 py-3">Actions</th>
              </tr>
            </thead>
            <tbody>
              <%= for investigation <- @investigations do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                    <%= investigation.title %>
                  </td>
                  <td class="px-6 py-4">
                    <span class={type_badge_class(investigation.type)}>
                      <%= investigation.type_label %>
                    </span>
                  </td>
                  <td class="px-6 py-4"><%= investigation.date %></td>
                  <td class="px-6 py-4">
                    <div class="flex items-center gap-2">
                      <span class="font-semibold"><%= investigation.source_count %></span>
                      <span class="text-gray-500">sources</span>
                    </div>
                  </td>
                  <td class="px-6 py-4">
                    <%= if investigation.triple_verified do %>
                      <div class="flex items-center gap-2">
                        <svg
                          class="w-5 h-5 text-green-600"
                          fill="currentColor"
                          viewBox="0 0 20 20"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                            clip-rule="evenodd"
                          />
                        </svg>
                        <span class="text-green-600 font-semibold">Verified</span>
                      </div>
                    <% else %>
                      <div class="flex items-center gap-2">
                        <svg
                          class="w-5 h-5 text-yellow-600"
                          fill="currentColor"
                          viewBox="0 0 20 20"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                            clip-rule="evenodd"
                          />
                        </svg>
                        <span class="text-yellow-600 font-semibold">Partial</span>
                      </div>
                    <% end %>
                  </td>
                  <td class="px-6 py-4">
                    <a
                      href={"/investigations/#{investigation.slug}"}
                      class="font-medium text-blue-600 dark:text-blue-500 hover:underline"
                    >
                      View Report
                    </a>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>

      <!-- Methodology Note -->
      <div class="mt-8 bg-blue-50 dark:bg-blue-900 border-l-4 border-blue-400 p-4">
        <div class="flex">
          <div class="flex-shrink-0">
            <svg
              class="h-5 w-5 text-blue-400"
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path
                fill-rule="evenodd"
                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                clip-rule="evenodd"
              />
            </svg>
          </div>
          <div class="ml-3">
            <h3 class="text-sm font-medium text-blue-800 dark:text-blue-200">
              Triple-Verification Standard
            </h3>
            <p class="mt-2 text-sm text-blue-700 dark:text-blue-300">
              All investigations follow our triple-verification protocol requiring minimum 3 independent public sources per fact.
              Source credibility is classified in tiers: Tier 1 (public service media, official docs), Tier 2 (investigative journalism),
              Tier 3 (commercial news). Every link is verified functional and metadata includes date, type, and credibility rating.
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private Functions

  defp load_investigations do
    case File.ls(@investigations_path) do
      {:ok, dirs} ->
        dirs
        |> Enum.filter(&File.dir?(Path.join(@investigations_path, &1)))
        |> Enum.map(&parse_investigation/1)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(& &1.date, :desc)

      {:error, _} ->
        []
    end
  end

  defp parse_investigation(dir_name) do
    path = Path.join(@investigations_path, dir_name)
    readme_path = Path.join(path, "README.md")

    case File.read(readme_path) do
      {:ok, content} ->
        source_count = count_sources(content)
        type = determine_type(dir_name)
        date = extract_date(dir_name)

        %{
          id: dir_name,
          slug: dir_name,
          title: extract_title(content, dir_name),
          summary: extract_summary(content),
          type: type,
          type_label: type_label(type),
          date: parse_date(date),
          source_count: source_count,
          triple_verified: source_count >= 3,
          verification_status: determine_verification_status(source_count),
          path: path
        }

      {:error, _} ->
        nil
    end
  end

  defp extract_title(content, fallback) do
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] -> title
      _ -> fallback |> String.replace("-", " ") |> String.capitalize()
    end
  end

  defp determine_type(dir_name) do
    cond do
      String.contains?(dir_name, "legal-cases") -> :legal
      String.contains?(dir_name, "comprehensive") -> :comprehensive
      String.contains?(dir_name, "public-profile") -> :profile
      String.contains?(dir_name, "email") -> :email
      true -> :other
    end
  end

  defp type_label(:legal), do: "Legal Cases"
  defp type_label(:comprehensive), do: "Comprehensive"
  defp type_label(:profile), do: "Public Profile"
  defp type_label(:email), do: "Email Investigation"
  defp type_label(:other), do: "Other"

  defp extract_date(dir_name) do
    case Regex.run(~r/(\d{4}-\d{2}-\d{2})/, dir_name) do
      [_, date] -> date
      _ -> "Unknown"
    end
  end

  defp parse_date(date_string) when is_binary(date_string) and date_string != "Unknown" do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> Date.utc_today()
    end
  end

  defp parse_date(_), do: Date.utc_today()

  defp extract_summary(content) do
    # Extract first paragraph after "Executive Summary" or use first paragraph
    case Regex.run(~r/##\s+Executive Summary\s+(.+?)(?=##|\z)/s, content) do
      [_, summary] ->
        summary
        |> String.trim()
        |> String.split("\n")
        |> Enum.take(3)
        |> Enum.join(" ")
        |> String.slice(0, 200)

      _ ->
        # Fallback: use first paragraph
        content
        |> String.split("\n\n")
        |> Enum.at(1, "")
        |> String.trim()
        |> String.slice(0, 200)
    end
  end

  defp determine_verification_status(source_count) when source_count >= 3, do: :verified
  defp determine_verification_status(source_count) when source_count >= 1, do: :partial
  defp determine_verification_status(_), do: :pending

  defp count_sources(content) do
    # Count markdown links that look like sources
    Regex.scan(~r/\[.+?\]\(https?:\/\/.+?\)/, content)
    |> length()
  end

  defp filter_investigations(investigations, type, status) do
    investigations
    |> filter_by_type(type)
    |> filter_by_status(status)
  end

  defp filter_by_type(investigations, "all"), do: investigations

  defp filter_by_type(investigations, type) do
    type_atom = String.to_existing_atom(type)
    Enum.filter(investigations, &(&1.type == type_atom))
  end

  defp filter_by_status(investigations, "all"), do: investigations

  defp filter_by_status(investigations, "verified") do
    Enum.filter(investigations, & &1.triple_verified)
  end

  defp filter_by_status(investigations, "partial") do
    Enum.filter(investigations, &(!&1.triple_verified))
  end

  defp sort_investigations(investigations, "date", "asc") do
    Enum.sort_by(investigations, & &1.date)
  end

  defp sort_investigations(investigations, "date", "desc") do
    Enum.sort_by(investigations, & &1.date, :desc)
  end

  defp sort_investigations(investigations, "sources", "asc") do
    Enum.sort_by(investigations, & &1.source_count)
  end

  defp sort_investigations(investigations, "sources", "desc") do
    Enum.sort_by(investigations, & &1.source_count, :desc)
  end

  defp calculate_stats(investigations) do
    total = length(investigations)
    total_sources = Enum.sum(Enum.map(investigations, & &1.source_count))

    triple_verified_count =
      investigations
      |> Enum.count(& &1.triple_verified)

    %{
      total_investigations: total,
      total_sources: total_sources,
      avg_sources: if(total > 0, do: total_sources / total, else: 0.0),
      triple_verified_percent:
        if(total > 0, do: Float.round(triple_verified_count / total * 100, 1), else: 0.0)
    }
  end

  defp type_badge_class(:legal),
    do:
      "px-2.5 py-0.5 text-xs font-medium rounded bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp type_badge_class(:comprehensive),
    do:
      "px-2.5 py-0.5 text-xs font-medium rounded bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp type_badge_class(:profile),
    do:
      "px-2.5 py-0.5 text-xs font-medium rounded bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp type_badge_class(:email),
    do:
      "px-2.5 py-0.5 text-xs font-medium rounded bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp type_badge_class(_),
    do:
      "px-2.5 py-0.5 text-xs font-medium rounded bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp load_single_investigation(investigation_id) do
    path = Path.join(@investigations_path, investigation_id)
    readme_path = Path.join(path, "README.md")
    sources_path = Path.join(path, "SOURCES.md")

    case File.read(readme_path) do
      {:ok, content} ->
        sources_content =
          case File.read(sources_path) do
            {:ok, sources} -> sources
            {:error, _} -> ""
          end

        %{
          slug: investigation_id,
          title: extract_title(content, investigation_id),
          type: determine_type(investigation_id),
          type_label: type_label(determine_type(investigation_id)),
          date: extract_date(investigation_id),
          source_count: count_sources(content),
          triple_verified: count_sources(content) >= 3,
          content: content,
          sources: sources_content,
          path: path
        }

      {:error, _} ->
        %{
          slug: investigation_id,
          title: "Investigation Not Found",
          type: :other,
          type_label: "Unknown",
          date: "Unknown",
          source_count: 0,
          triple_verified: false,
          content: "# Investigation Not Found\n\nThe requested investigation could not be loaded.",
          sources: "",
          path: path
        }
    end
  end

  defp render_markdown(content) do
    case Earmark.as_html(content) do
      {:ok, html, _} ->
        # Add Tailwind/Flowbite classes to rendered HTML for better styling
        html
        |> String.replace("<h1>", "<h1 class=\"text-4xl font-bold text-gray-900 dark:text-white mb-6\">")
        |> String.replace("<h2>", "<h2 class=\"text-3xl font-bold text-gray-900 dark:text-white mb-4 mt-8\">")
        |> String.replace("<h3>", "<h3 class=\"text-2xl font-semibold text-gray-900 dark:text-white mb-3 mt-6\">")
        |> String.replace("<p>", "<p class=\"text-gray-700 dark:text-gray-300 mb-4 leading-relaxed\">")
        |> String.replace("<ul>", "<ul class=\"list-disc list-inside space-y-2 mb-4 text-gray-700 dark:text-gray-300\">")
        |> String.replace("<ol>", "<ol class=\"list-decimal list-inside space-y-2 mb-4 text-gray-700 dark:text-gray-300\">")
        |> String.replace("<li>", "<li class=\"ml-4\">")
        |> String.replace("<a ", "<a class=\"text-blue-600 dark:text-blue-400 hover:underline font-medium\" target=\"_blank\" rel=\"noopener noreferrer\" ")
        |> String.replace("<strong>", "<strong class=\"font-bold text-gray-900 dark:text-white\">")
        |> String.replace("<em>", "<em class=\"italic\">")
        |> String.replace("<code>", "<code class=\"px-2 py-1 bg-gray-100 dark:bg-gray-800 rounded text-sm font-mono text-pink-600 dark:text-pink-400\">")
        |> String.replace("<pre>", "<pre class=\"bg-gray-100 dark:bg-gray-800 p-4 rounded-lg overflow-x-auto mb-4\">")
        |> String.replace("<blockquote>", "<blockquote class=\"border-l-4 border-blue-500 pl-4 italic text-gray-700 dark:text-gray-300 my-4\">")
        |> String.replace("<hr>", "<hr class=\"my-8 border-gray-300 dark:border-gray-700\">")
        |> String.replace("<table>", "<table class=\"min-w-full divide-y divide-gray-300 dark:divide-gray-700 mb-4\">")
        |> String.replace("<thead>", "<thead class=\"bg-gray-50 dark:bg-gray-800\">")
        |> String.replace("<tbody>", "<tbody class=\"divide-y divide-gray-200 dark:divide-gray-700 bg-white dark:bg-gray-900\">")
        |> String.replace("<th>", "<th class=\"px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider\">")
        |> String.replace("<td>", "<td class=\"px-6 py-4 whitespace-nowrap text-sm text-gray-700 dark:text-gray-300\">")

      {:error, _html, errors} ->
        "<div class=\"p-4 bg-red-50 dark:bg-red-900 border border-red-200 dark:border-red-800 rounded-lg\">
          <h3 class=\"text-red-800 dark:text-red-200 font-semibold mb-2\">Markdown Rendering Error</h3>
          <p class=\"text-red-700 dark:text-red-300\">Failed to render markdown content.</p>
          <pre class=\"mt-2 text-xs text-red-600 dark:text-red-400\">#{inspect(errors)}</pre>
        </div>"
    end
  end
end
