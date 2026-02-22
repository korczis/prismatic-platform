defmodule PrismaticWeb.GlossaryLive do
  @moduledoc """
  Glossary LiveView - Professional glossary browser with search, filtering,
  sorting, pagination, and multiple view modes.

  Route: /glossary

  Features:
  - Full-text search with 300ms debounce
  - Domain and complexity level filtering
  - Three view modes: Table (default), Grid, List
  - Sortable columns (title, domain, complexity, updated_at)
  - Paginated results (20 per page)
  - Inline term expansion on click
  - Stats header with complexity distribution
  - Dark theme with Flowbite-style components
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Contexts.GlossaryContext

  @per_page 20

  @complexity_levels ~w(beginner intermediate advanced expert)

  @sort_fields %{
    "title" => :title,
    "domain" => :domain,
    "complexity" => :complexity,
    "date_updated" => :date_updated
  }

  @impl true
  @spec handle_params(map(), String.t(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_params(%{"term_id" => term_id}, _uri, socket) do
    term = safe_get_term_by_slug(term_id)

    case term do
      {:ok, found} ->
        {:noreply, socket |> assign(:expanded_term_id, found.id) |> assign(:expanded_term, found)}

      {:error, :not_found} ->
        term_by_id = safe_get_term(term_id)

        if term_by_id do
          {:noreply, socket |> assign(:expanded_term_id, term_by_id.id) |> assign(:expanded_term, term_by_id)}
        else
          {:noreply, socket}
        end
    end
  end

  def handle_params(_params, _uri, socket), do: {:noreply, socket}

  @impl true
  @spec mount(term(), term(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    all_terms = safe_list_terms([])
    domains = extract_domains(all_terms)
    complexity_stats = compute_complexity_stats(all_terms)
    sorted = sort_terms(all_terms, :title, :asc)
    page_data = paginate(sorted, 1)

    socket =
      socket
      |> assign(:page_title, "Glossary")
      |> assign(:current_page, :glossary)
      |> assign(:all_terms, all_terms)
      |> assign(:filtered_terms, sorted)
      |> assign(:terms, page_data.entries)
      |> assign(:search, "")
      |> assign(:domain_filter, "")
      |> assign(:complexity_filter, "")
      |> assign(:view_mode, "table")
      |> assign(:sort_field, :title)
      |> assign(:sort_direction, :asc)
      |> assign(:page, 1)
      |> assign(:total_pages, page_data.total_pages)
      |> assign(:total_count, page_data.total_count)
      |> assign(:domains, domains)
      |> assign(:complexity_levels, @complexity_levels)
      |> assign(:complexity_stats, complexity_stats)
      |> assign(:expanded_term_id, nil)
      |> assign(:expanded_term, nil)
      |> assign(:db_empty, all_terms == [])
      |> assign(:per_page, @per_page)

    {:ok, socket}
  end

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <%!-- Header Section --%>
      <div class="mb-8">
        <div class="flex items-center gap-3 mb-2">
          <h1 class="text-3xl font-bold text-white">Glossary</h1>
          <span class="px-2.5 py-0.5 text-sm font-medium bg-indigo-500/20 text-indigo-300 rounded-full">
            {@total_count} terms
          </span>
        </div>
        <p class="text-gray-400 max-w-2xl">
          Platform terminology, concepts, and definitions. Browse, search, and explore the complete knowledge base across all domains and complexity levels.
        </p>
        <%!-- Stats Row --%>
        <div class="mt-4 flex flex-wrap gap-3">
          <div class="px-3 py-1.5 bg-white/[0.03] rounded-lg border border-white/10 flex items-center gap-2">
            <.icon name="hero-book-open" class="w-4 h-4 text-gray-500" />
            <span class="text-sm text-gray-400">Total</span>
            <span class="text-sm font-semibold text-white">{length(@all_terms)}</span>
          </div>
          <div class="px-3 py-1.5 bg-white/[0.03] rounded-lg border border-white/10 flex items-center gap-2">
            <.icon name="hero-rectangle-group" class="w-4 h-4 text-gray-500" />
            <span class="text-sm text-gray-400">Domains</span>
            <span class="text-sm font-semibold text-white">{length(@domains)}</span>
          </div>
          <%= for {level, count} <- @complexity_stats do %>
            <div class="px-3 py-1.5 bg-white/[0.03] rounded-lg border border-white/10 flex items-center gap-2">
              <span class={["w-2 h-2 rounded-full", complexity_dot_class(level)]}></span>
              <span class="text-xs text-gray-400 capitalize">{level}</span>
              <span class="text-xs font-semibold text-white">{count}</span>
            </div>
          <% end %>
        </div>
      </div>

      <%!-- Toolbar --%>
      <div class="mb-6 flex flex-col lg:flex-row gap-4">
        <%!-- Search --%>
        <div class="flex-1 min-w-0">
          <div class="relative">
            <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
              <.icon name="hero-magnifying-glass" class="w-4 h-4 text-gray-500" />
            </div>
            <input
              type="text"
              name="search"
              value={@search}
              phx-keyup="search"
              phx-debounce="300"
              placeholder="Search terms, definitions, tags..."
              class="block w-full p-2.5 pl-10 text-sm text-white bg-white/[0.03] border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500 placeholder-gray-500"
            />
          </div>
        </div>

        <%!-- Domain Filter --%>
        <div class="w-full lg:w-48">
          <select
            name="domain"
            phx-change="filter_domain"
            class="block w-full p-2.5 text-sm text-white bg-white/[0.03] border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="">All Domains</option>
            <%= for domain <- @domains do %>
              <option value={domain} selected={@domain_filter == domain}>{humanize_domain(domain)}</option>
            <% end %>
          </select>
        </div>

        <%!-- Complexity Filter --%>
        <div class="w-full lg:w-48">
          <select
            name="complexity"
            phx-change="filter_complexity"
            class="block w-full p-2.5 text-sm text-white bg-white/[0.03] border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="">All Levels</option>
            <%= for level <- @complexity_levels do %>
              <option value={level} selected={@complexity_filter == level}>{String.capitalize(level)}</option>
            <% end %>
          </select>
        </div>

        <%!-- View Mode Toggle --%>
        <div class="flex rounded-lg border border-white/10 overflow-hidden">
          <button
            phx-click="set_view_mode"
            phx-value-mode="table"
            class={[
              "px-3 py-2.5 text-sm flex items-center gap-1.5 transition-colors",
              if(@view_mode == "table",
                do: "bg-indigo-500/20 text-indigo-300",
                else: "bg-white/[0.03] text-gray-400 hover:text-white"
              )
            ]}
          >
            <.icon name="hero-table-cells" class="w-4 h-4" />
            <span class="hidden sm:inline">Table</span>
          </button>
          <button
            phx-click="set_view_mode"
            phx-value-mode="grid"
            class={[
              "px-3 py-2.5 text-sm flex items-center gap-1.5 transition-colors border-x border-white/10",
              if(@view_mode == "grid",
                do: "bg-indigo-500/20 text-indigo-300",
                else: "bg-white/[0.03] text-gray-400 hover:text-white"
              )
            ]}
          >
            <.icon name="hero-squares-2x2" class="w-4 h-4" />
            <span class="hidden sm:inline">Grid</span>
          </button>
          <button
            phx-click="set_view_mode"
            phx-value-mode="list"
            class={[
              "px-3 py-2.5 text-sm flex items-center gap-1.5 transition-colors",
              if(@view_mode == "list",
                do: "bg-indigo-500/20 text-indigo-300",
                else: "bg-white/[0.03] text-gray-400 hover:text-white"
              )
            ]}
          >
            <.icon name="hero-bars-3" class="w-4 h-4" />
            <span class="hidden sm:inline">List</span>
          </button>
        </div>

        <%!-- Sort Controls --%>
        <div class="flex rounded-lg border border-white/10 overflow-hidden">
          <select
            name="sort_field"
            phx-change="change_sort_field"
            class="px-3 py-2.5 text-sm text-white bg-white/[0.03] border-0 focus:ring-indigo-500 focus:ring-0"
          >
            <option value="title" selected={@sort_field == :title}>Title</option>
            <option value="domain" selected={@sort_field == :domain}>Domain</option>
            <option value="complexity" selected={@sort_field == :complexity}>Complexity</option>
            <option value="date_updated" selected={@sort_field == :date_updated}>Updated</option>
          </select>
          <button
            phx-click="toggle_sort_direction"
            class="px-2 py-2.5 text-gray-400 hover:text-white bg-white/[0.03] border-l border-white/10 transition-colors"
            title={if @sort_direction == :asc, do: "Ascending", else: "Descending"}
          >
            <%= if @sort_direction == :asc do %>
              <.icon name="hero-bars-arrow-up" class="w-4 h-4" />
            <% else %>
              <.icon name="hero-bars-arrow-down" class="w-4 h-4" />
            <% end %>
          </button>
        </div>
      </div>

      <%!-- Results Info --%>
      <div class="mb-4 flex items-center justify-between">
        <p class="text-sm text-gray-500">
          <%= if @total_count > 0 do %>
            Showing {(@page - 1) * @per_page + 1}-{min(@page * @per_page, @total_count)} of {@total_count} results
          <% else %>
            No results
          <% end %>
        </p>
        <%= if @search != "" || @domain_filter != "" || @complexity_filter != "" do %>
          <button
            phx-click="clear_filters"
            class="text-sm text-indigo-400 hover:text-indigo-300 flex items-center gap-1 transition-colors"
          >
            <.icon name="hero-x-mark" class="w-3.5 h-3.5" /> Clear filters
          </button>
        <% end %>
      </div>

      <%!-- Content Area --%>
      <%= if @terms == [] do %>
        <.empty_state search={@search} db_empty={@db_empty} />
      <% else %>
        <%= case @view_mode do %>
          <% "table" -> %>
            <.table_view
              terms={@terms}
              sort_field={@sort_field}
              sort_direction={@sort_direction}
              expanded_term_id={@expanded_term_id}
              expanded_term={@expanded_term}
            />
          <% "grid" -> %>
            <.grid_view
              terms={@terms}
              expanded_term_id={@expanded_term_id}
              expanded_term={@expanded_term}
            />
          <% "list" -> %>
            <.list_view
              terms={@terms}
              expanded_term_id={@expanded_term_id}
              expanded_term={@expanded_term}
            />
          <% _ -> %>
            <.table_view
              terms={@terms}
              sort_field={@sort_field}
              sort_direction={@sort_direction}
              expanded_term_id={@expanded_term_id}
              expanded_term={@expanded_term}
            />
        <% end %>
      <% end %>

      <%!-- Pagination --%>
      <%= if @total_pages > 1 do %>
        <.pagination page={@page} total_pages={@total_pages} />
      <% end %>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Function Components
  # ---------------------------------------------------------------------------

  defp table_view(assigns) do
    ~H"""
    <div class="overflow-x-auto rounded-lg border border-white/5">
      <table class="w-full text-sm text-left">
        <thead class="text-xs text-gray-400 uppercase bg-white/[0.03] border-b border-white/5">
          <tr>
            <th class="px-4 py-3">
              <button
                phx-click="sort"
                phx-value-field="title"
                class="flex items-center gap-1 hover:text-white transition-colors"
              >
                Title <.sort_indicator field={:title} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
            <th class="px-4 py-3 hidden lg:table-cell">Description</th>
            <th class="px-4 py-3">
              <button
                phx-click="sort"
                phx-value-field="domain"
                class="flex items-center gap-1 hover:text-white transition-colors"
              >
                Domain <.sort_indicator field={:domain} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
            <th class="px-4 py-3">
              <button
                phx-click="sort"
                phx-value-field="complexity"
                class="flex items-center gap-1 hover:text-white transition-colors"
              >
                Complexity <.sort_indicator field={:complexity} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
            <th class="px-4 py-3 hidden xl:table-cell">Tags</th>
            <th class="px-4 py-3 hidden xl:table-cell">Related</th>
            <th class="px-4 py-3 hidden md:table-cell">
              <button
                phx-click="sort"
                phx-value-field="date_updated"
                class="flex items-center gap-1 hover:text-white transition-colors"
              >
                Updated <.sort_indicator field={:date_updated} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
          </tr>
        </thead>
        <tbody>
          <%= for term <- @terms do %>
            <tr
              phx-click="toggle_expand"
              phx-value-id={term.id}
              class={[
                "border-b border-white/5 cursor-pointer transition-colors",
                if(@expanded_term_id == term.id, do: "bg-indigo-500/[0.05]", else: "hover:bg-white/[0.05]")
              ]}
            >
              <td class="px-4 py-3">
                <span class="font-medium text-white">{term.title}</span>
              </td>
              <td class="px-4 py-3 hidden lg:table-cell max-w-xs">
                <p class="text-gray-400 line-clamp-2">{term.description}</p>
              </td>
              <td class="px-4 py-3">
                <%= if term.domain do %>
                  <span class="px-2 py-0.5 text-xs font-medium bg-indigo-500/20 text-indigo-300 rounded-full whitespace-nowrap">
                    {humanize_domain(term.domain)}
                  </span>
                <% end %>
              </td>
              <td class="px-4 py-3">
                <span class={[
                  "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap",
                  complexity_badge_class(term.complexity)
                ]}>
                  {String.capitalize(term.complexity || "unknown")}
                </span>
              </td>
              <td class="px-4 py-3 hidden xl:table-cell">
                <.tag_pills tags={term.tags || []} max={3} />
              </td>
              <td class="px-4 py-3 hidden xl:table-cell">
                <%= if is_list(term.related_terms) and length(term.related_terms) > 0 do %>
                  <span class="px-2 py-0.5 text-xs font-medium bg-gray-500/20 text-gray-300 rounded-full">
                    {length(term.related_terms)}
                  </span>
                <% else %>
                  <span class="text-gray-600">--</span>
                <% end %>
              </td>
              <td class="px-4 py-3 hidden md:table-cell">
                <span class="text-gray-500 text-xs whitespace-nowrap">{relative_time(term.date_updated)}</span>
              </td>
            </tr>
            <%!-- Expanded Detail Row --%>
            <%= if @expanded_term_id == term.id do %>
              <tr class="bg-indigo-500/[0.03]">
                <td colspan="7" class="px-4 py-0">
                  <.term_detail term={@expanded_term || term} />
                </td>
              </tr>
            <% end %>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  defp grid_view(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
      <%= for term <- @terms do %>
        <div
          phx-click="toggle_expand"
          phx-value-id={term.id}
          class={[
            "p-4 rounded-lg border transition-all cursor-pointer",
            if(@expanded_term_id == term.id,
              do: "bg-indigo-500/[0.05] border-indigo-500/30",
              else: "bg-white/[0.03] border-white/10 hover:border-indigo-500/30"
            )
          ]}
        >
          <div class="flex items-start justify-between mb-2">
            <h3 class="text-lg font-semibold text-white">{term.title}</h3>
            <span class={[
              "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap ml-2 shrink-0",
              complexity_badge_class(term.complexity)
            ]}>
              {String.capitalize(term.complexity || "unknown")}
            </span>
          </div>
          <p class="text-sm text-gray-400 line-clamp-3 mb-3">{term.description}</p>
          <div class="flex flex-wrap gap-2 items-center">
            <%= if term.domain do %>
              <span class="px-2 py-0.5 text-xs font-medium bg-indigo-500/20 text-indigo-300 rounded-full">
                {humanize_domain(term.domain)}
              </span>
            <% end %>
            <.tag_pills tags={term.tags || []} max={3} />
          </div>
          <%!-- Inline Expanded Detail --%>
          <%= if @expanded_term_id == term.id do %>
            <div class="mt-4 pt-4 border-t border-white/10">
              <.term_detail term={@expanded_term || term} />
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp list_view(assigns) do
    ~H"""
    <div class="rounded-lg border border-white/5 overflow-hidden">
      <%= for {term, idx} <- Enum.with_index(@terms) do %>
        <div
          phx-click="toggle_expand"
          phx-value-id={term.id}
          class={[
            "px-4 py-3 flex items-center gap-4 cursor-pointer transition-colors border-b border-white/5 last:border-b-0",
            cond do
              @expanded_term_id == term.id -> "bg-indigo-500/[0.05]"
              rem(idx, 2) == 1 -> "bg-white/[0.02]"
              true -> "bg-white/[0.01]"
            end,
            "hover:bg-white/[0.05]"
          ]}
        >
          <div class="flex-1 min-w-0">
            <div class="flex items-center gap-3">
              <span class="font-medium text-white truncate">{term.title}</span>
              <%= if term.domain do %>
                <span class="px-2 py-0.5 text-xs font-medium bg-indigo-500/20 text-indigo-300 rounded-full whitespace-nowrap shrink-0">
                  {humanize_domain(term.domain)}
                </span>
              <% end %>
              <span class={[
                "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap shrink-0",
                complexity_badge_class(term.complexity)
              ]}>
                {String.capitalize(term.complexity || "unknown")}
              </span>
            </div>
            <p class="text-sm text-gray-500 truncate mt-0.5">{term.description}</p>
          </div>
          <.icon
            name={if @expanded_term_id == term.id, do: "hero-chevron-up", else: "hero-chevron-down"}
            class="w-4 h-4 text-gray-500 shrink-0"
          />
        </div>
        <%!-- Inline Expanded Detail --%>
        <%= if @expanded_term_id == term.id do %>
          <div class="px-4 py-0 bg-indigo-500/[0.03] border-b border-white/5">
            <.term_detail term={@expanded_term || term} />
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end

  defp term_detail(assigns) do
    ~H"""
    <div class="py-4 space-y-4">
      <%!-- Full Definition --%>
      <div>
        <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1">Definition</h4>
        <p class="text-sm text-gray-300 leading-relaxed">{@term.description}</p>
      </div>

      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <%!-- Domain --%>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1">Domain</h4>
          <%= if @term.domain do %>
            <span class="px-2 py-0.5 text-xs font-medium bg-indigo-500/20 text-indigo-300 rounded-full">
              {humanize_domain(@term.domain)}
            </span>
          <% else %>
            <span class="text-gray-600 text-sm">Not specified</span>
          <% end %>
        </div>

        <%!-- Complexity --%>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1">Complexity</h4>
          <span class={["px-2 py-0.5 text-xs font-medium rounded-full", complexity_badge_class(@term.complexity)]}>
            {String.capitalize(@term.complexity || "unknown")}
          </span>
        </div>

        <%!-- Category & Stability --%>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1">Category</h4>
          <div class="flex gap-2">
            <%= if @term.category do %>
              <span class="px-2 py-0.5 text-xs font-medium bg-blue-500/20 text-blue-300 rounded-full">
                {humanize_domain(@term.category)}
              </span>
            <% end %>
            <%= if @term.stability do %>
              <span class="px-2 py-0.5 text-xs font-medium bg-emerald-500/20 text-emerald-300 rounded-full">
                {String.capitalize(to_string(@term.stability))}
              </span>
            <% end %>
          </div>
        </div>

        <%!-- Timestamps --%>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1">Timestamps</h4>
          <div class="text-xs text-gray-500 space-y-0.5">
            <p>Created: {display_date(@term.date_created)}</p>
            <p>Updated: {display_date(@term.date_updated)}</p>
          </div>
        </div>
      </div>

      <%!-- Tags --%>
      <%= if is_list(@term.tags) and length(@term.tags) > 0 do %>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1.5">Tags</h4>
          <div class="flex flex-wrap gap-1.5">
            <%= for tag <- @term.tags do %>
              <span class="px-2 py-0.5 text-xs bg-gray-500/10 text-gray-400 rounded-full border border-white/5">
                {tag}
              </span>
            <% end %>
          </div>
        </div>
      <% end %>

      <%!-- Related Terms --%>
      <%= if is_list(@term.related_terms) and length(@term.related_terms) > 0 do %>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1.5">Related Terms</h4>
          <div class="flex flex-wrap gap-1.5">
            <%= for slug <- @term.related_terms do %>
              <button
                phx-click="navigate_to_term"
                phx-value-slug={slug}
                class="px-2 py-0.5 text-xs bg-indigo-500/10 text-indigo-400 rounded-full border border-indigo-500/20 hover:bg-indigo-500/20 transition-colors"
              >
                {humanize_domain(slug)}
              </button>
            <% end %>
          </div>
        </div>
      <% end %>

      <%!-- Content Stats --%>
      <%= if @term.content_length > 0 do %>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1.5">Content</h4>
          <div class="flex flex-wrap gap-x-4 gap-y-1 text-xs text-gray-500">
            <span>Length: <span class="text-gray-400">{@term.content_length} chars</span></span>
            <%= if @term.beam_related do %>
              <span class="px-2 py-0.5 text-xs font-medium bg-purple-500/20 text-purple-300 rounded-full">BEAM</span>
            <% end %>
            <%= if @term.security_relevant do %>
              <span class="px-2 py-0.5 text-xs font-medium bg-red-500/20 text-red-300 rounded-full">Security</span>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp sort_indicator(assigns) do
    ~H"""
    <%= if @field == @sort_field do %>
      <%= if @sort_direction == :asc do %>
        <.icon name="hero-chevron-up" class="w-3 h-3 text-indigo-400" />
      <% else %>
        <.icon name="hero-chevron-down" class="w-3 h-3 text-indigo-400" />
      <% end %>
    <% else %>
      <.icon name="hero-chevron-up-down" class="w-3 h-3 text-gray-600" />
    <% end %>
    """
  end

  defp tag_pills(assigns) do
    max = assigns.max
    tags = assigns.tags
    visible = Enum.take(tags, max)
    remaining = length(tags) - max

    assigns =
      assigns
      |> assign(:visible, visible)
      |> assign(:remaining, remaining)

    ~H"""
    <div class="flex flex-wrap gap-1">
      <%= for tag <- @visible do %>
        <span class="px-1.5 py-0.5 text-xs bg-gray-500/10 text-gray-500 rounded">
          {tag}
        </span>
      <% end %>
      <%= if @remaining > 0 do %>
        <span class="px-1.5 py-0.5 text-xs text-gray-600">
          +{@remaining} more
        </span>
      <% end %>
    </div>
    """
  end

  defp empty_state(assigns) do
    ~H"""
    <div class="text-center py-16">
      <div class="mx-auto w-16 h-16 rounded-full bg-white/[0.03] flex items-center justify-center mb-4">
        <.icon name="hero-book-open" class="w-8 h-8 text-gray-600" />
      </div>
      <%= if @db_empty do %>
        <h3 class="text-lg font-medium text-gray-300 mb-2">No glossary terms indexed</h3>
        <p class="text-sm text-gray-500 max-w-md mx-auto mb-4">
          The Meilisearch glossary index is empty. Terms are auto-indexed from promo site at startup.
        </p>
        <p class="text-xs text-gray-600 font-mono">
          Run: Prismatic.Glossary.GlossaryIndexer.load_all_terms(force_reload: true)
        </p>
      <% else %>
        <h3 class="text-lg font-medium text-gray-300 mb-2">No results found</h3>
        <p class="text-sm text-gray-500 max-w-md mx-auto">
          <%= if @search != "" do %>
            No terms match "<span class="text-gray-400">{@search}</span>". Try a different search or adjust your filters.
          <% else %>
            No terms match the current filters. Try broadening your criteria.
          <% end %>
        </p>
      <% end %>
    </div>
    """
  end

  defp pagination(assigns) do
    # Build page list with ellipsis
    pages = build_page_list(assigns.page, assigns.total_pages)
    assigns = assign(assigns, :pages, pages)

    ~H"""
    <nav class="mt-6 flex items-center justify-center gap-1">
      <%!-- Previous --%>
      <button
        phx-click="change_page"
        phx-value-page={@page - 1}
        disabled={@page <= 1}
        class={[
          "px-3 py-2 text-sm rounded-lg transition-colors",
          if(@page <= 1,
            do: "text-gray-700 cursor-not-allowed",
            else: "text-gray-400 hover:text-white hover:bg-white/[0.05]"
          )
        ]}
      >
        Previous
      </button>

      <%!-- Page Numbers --%>
      <%= for page_item <- @pages do %>
        <%= case page_item do %>
          <% :ellipsis -> %>
            <span class="px-2 py-2 text-gray-600 text-sm">...</span>
          <% num -> %>
            <button
              phx-click="change_page"
              phx-value-page={num}
              class={[
                "px-3 py-2 text-sm rounded-lg transition-colors",
                if(num == @page,
                  do: "bg-indigo-500/20 text-indigo-300 font-medium",
                  else: "text-gray-400 hover:text-white hover:bg-white/[0.05]"
                )
              ]}
            >
              {num}
            </button>
        <% end %>
      <% end %>

      <%!-- Next --%>
      <button
        phx-click="change_page"
        phx-value-page={@page + 1}
        disabled={@page >= @total_pages}
        class={[
          "px-3 py-2 text-sm rounded-lg transition-colors",
          if(@page >= @total_pages,
            do: "text-gray-700 cursor-not-allowed",
            else: "text-gray-400 hover:text-white hover:bg-white/[0.05]"
          )
        ]}
      >
        Next
      </button>
    </nav>
    """
  end

  # ---------------------------------------------------------------------------
  # Event Handlers
  # ---------------------------------------------------------------------------

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_event("search", %{"value" => search_text}, socket) do
    socket
    |> assign(:search, search_text)
    |> assign(:page, 1)
    |> assign(:expanded_term_id, nil)
    |> assign(:expanded_term, nil)
    |> recompute_terms()
    |> then(&{:noreply, &1})
  end

  def handle_event("filter_domain", %{"domain" => domain}, socket) do
    socket
    |> assign(:domain_filter, domain)
    |> assign(:page, 1)
    |> assign(:expanded_term_id, nil)
    |> assign(:expanded_term, nil)
    |> recompute_terms()
    |> then(&{:noreply, &1})
  end

  def handle_event("filter_complexity", %{"complexity" => complexity}, socket) do
    socket
    |> assign(:complexity_filter, complexity)
    |> assign(:page, 1)
    |> assign(:expanded_term_id, nil)
    |> assign(:expanded_term, nil)
    |> recompute_terms()
    |> then(&{:noreply, &1})
  end

  def handle_event("set_view_mode", %{"mode" => mode}, socket) when mode in ~w(table grid list) do
    {:noreply, assign(socket, :view_mode, mode)}
  end

  def handle_event("sort", %{"field" => field}, socket) do
    field_atom = Map.get(@sort_fields, field, :title)

    {new_field, new_direction} =
      if socket.assigns.sort_field == field_atom do
        {field_atom, toggle_direction(socket.assigns.sort_direction)}
      else
        {field_atom, :asc}
      end

    socket
    |> assign(:sort_field, new_field)
    |> assign(:sort_direction, new_direction)
    |> assign(:page, 1)
    |> recompute_from_filtered()
    |> then(&{:noreply, &1})
  end

  def handle_event("change_sort_field", %{"sort_field" => field}, socket) do
    field_atom = Map.get(@sort_fields, field, :title)

    socket
    |> assign(:sort_field, field_atom)
    |> assign(:page, 1)
    |> recompute_from_filtered()
    |> then(&{:noreply, &1})
  end

  def handle_event("toggle_sort_direction", _params, socket) do
    new_direction = toggle_direction(socket.assigns.sort_direction)

    socket
    |> assign(:sort_direction, new_direction)
    |> assign(:page, 1)
    |> recompute_from_filtered()
    |> then(&{:noreply, &1})
  end

  def handle_event("toggle_expand", %{"id" => id}, socket) do
    if socket.assigns.expanded_term_id == id do
      socket
      |> assign(:expanded_term_id, nil)
      |> assign(:expanded_term, nil)
      |> then(&{:noreply, &1})
    else
      term = safe_get_term(id)

      socket
      |> assign(:expanded_term_id, id)
      |> assign(:expanded_term, term)
      |> then(&{:noreply, &1})
    end
  end

  def handle_event("navigate_to_term", %{"slug" => slug}, socket) do
    case safe_get_term_by_slug(slug) do
      {:ok, term} ->
        # Find the term in the current filtered list, or search for it
        all_terms = safe_list_terms([])
        sorted = sort_terms(all_terms, socket.assigns.sort_field, socket.assigns.sort_direction)

        # Find the page containing this term
        term_index = Enum.find_index(sorted, &(&1.id == term.id))

        {new_page, new_terms} =
          if term_index do
            page = div(term_index, @per_page) + 1
            page_data = paginate(sorted, page)
            {page, page_data}
          else
            page_data = paginate(sorted, 1)
            {1, page_data}
          end

        socket
        |> assign(:search, "")
        |> assign(:domain_filter, "")
        |> assign(:complexity_filter, "")
        |> assign(:all_terms, all_terms)
        |> assign(:filtered_terms, sorted)
        |> assign(:terms, new_terms.entries)
        |> assign(:page, new_page)
        |> assign(:total_pages, new_terms.total_pages)
        |> assign(:total_count, new_terms.total_count)
        |> assign(:expanded_term_id, term.id)
        |> assign(:expanded_term, term)
        |> then(&{:noreply, &1})

      {:error, :not_found} ->
        {:noreply, socket}
    end
  end

  def handle_event("change_page", %{"page" => page_str}, socket) do
    page = safe_parse_page(page_str, socket.assigns.total_pages)
    page_data = paginate(socket.assigns.filtered_terms, page)

    socket
    |> assign(:page, page)
    |> assign(:terms, page_data.entries)
    |> assign(:expanded_term_id, nil)
    |> assign(:expanded_term, nil)
    |> then(&{:noreply, &1})
  end

  def handle_event("clear_filters", _params, socket) do
    all_terms = safe_list_terms([])
    sorted = sort_terms(all_terms, socket.assigns.sort_field, socket.assigns.sort_direction)
    page_data = paginate(sorted, 1)

    socket
    |> assign(:search, "")
    |> assign(:domain_filter, "")
    |> assign(:complexity_filter, "")
    |> assign(:all_terms, all_terms)
    |> assign(:filtered_terms, sorted)
    |> assign(:terms, page_data.entries)
    |> assign(:page, 1)
    |> assign(:total_pages, page_data.total_pages)
    |> assign(:total_count, page_data.total_count)
    |> assign(:expanded_term_id, nil)
    |> assign(:expanded_term, nil)
    |> then(&{:noreply, &1})
  end

  # Catch-all for unhandled events
  def handle_event(_event, _params, socket) do
    {:noreply, socket}
  end

  # ---------------------------------------------------------------------------
  # Private: Recomputation
  # ---------------------------------------------------------------------------

  @spec recompute_terms(Socket.t()) :: Socket.t()
  defp recompute_terms(socket) do
    %{
      search: search,
      domain_filter: domain_filter,
      complexity_filter: complexity_filter,
      sort_field: sort_field,
      sort_direction: sort_direction,
      page: page
    } = socket.assigns

    # Fetch from DB with filters
    base_terms = fetch_terms(search, domain_filter, complexity_filter)
    sorted = sort_terms(base_terms, sort_field, sort_direction)
    page_data = paginate(sorted, page)

    socket
    |> assign(:filtered_terms, sorted)
    |> assign(:terms, page_data.entries)
    |> assign(:total_pages, page_data.total_pages)
    |> assign(:total_count, page_data.total_count)
  end

  @spec recompute_from_filtered(Socket.t()) :: Socket.t()
  defp recompute_from_filtered(socket) do
    %{
      search: search,
      domain_filter: domain_filter,
      complexity_filter: complexity_filter,
      sort_field: sort_field,
      sort_direction: sort_direction,
      page: page
    } = socket.assigns

    base_terms = fetch_terms(search, domain_filter, complexity_filter)
    sorted = sort_terms(base_terms, sort_field, sort_direction)
    page_data = paginate(sorted, page)

    socket
    |> assign(:filtered_terms, sorted)
    |> assign(:terms, page_data.entries)
    |> assign(:total_pages, page_data.total_pages)
    |> assign(:total_count, page_data.total_count)
  end

  # ---------------------------------------------------------------------------
  # Private: Data Access (safe wrappers)
  # ---------------------------------------------------------------------------

  @spec fetch_terms(String.t(), String.t(), String.t()) :: [map()]
  defp fetch_terms(search, domain_filter, complexity_filter) do
    if search == "" do
      opts =
        []
        |> maybe_add_opt(:domain, domain_filter)
        |> maybe_add_opt(:complexity, complexity_filter)

      safe_list_terms(opts)
    else
      terms = safe_search_terms(search)
      terms |> filter_by_domain(domain_filter) |> filter_by_complexity(complexity_filter)
    end
  end

  @spec safe_list_terms(keyword()) :: [map()]
  defp safe_list_terms(opts) do
    GlossaryContext.list_glossary_terms(opts)
  rescue
    _ -> []
  end

  @spec safe_search_terms(String.t()) :: [map()]
  defp safe_search_terms(query) do
    GlossaryContext.search_glossary_terms(query)
  rescue
    _ -> []
  end

  @spec safe_get_term(binary()) :: map() | nil
  defp safe_get_term(id) do
    GlossaryContext.get_glossary_term!(id)
  rescue
    _ -> nil
  end

  @spec safe_get_term_by_slug(String.t()) :: {:ok, map()} | {:error, :not_found}
  defp safe_get_term_by_slug(slug) do
    GlossaryContext.get_glossary_term_by_slug(slug)
  rescue
    _ -> {:error, :not_found}
  end

  # ---------------------------------------------------------------------------
  # Private: Filtering
  # ---------------------------------------------------------------------------

  @spec filter_by_domain([map()], String.t()) :: [map()]
  defp filter_by_domain(terms, ""), do: terms
  defp filter_by_domain(terms, domain), do: Enum.filter(terms, &(&1.domain == domain))

  @spec filter_by_complexity([map()], String.t()) :: [map()]
  defp filter_by_complexity(terms, ""), do: terms

  defp filter_by_complexity(terms, level), do: Enum.filter(terms, &(&1.complexity == level))

  @spec maybe_add_opt(keyword(), atom(), String.t()) :: keyword()
  defp maybe_add_opt(opts, _key, ""), do: opts
  defp maybe_add_opt(opts, key, value), do: Keyword.put(opts, key, value)

  # ---------------------------------------------------------------------------
  # Private: Sorting
  # ---------------------------------------------------------------------------

  @spec sort_terms([map()], atom(), :asc | :desc) :: [map()]
  defp sort_terms(terms, field, direction) do
    sorted =
      Enum.sort_by(terms, fn term ->
        val = Map.get(term, field)
        if is_binary(val), do: String.downcase(val), else: val
      end)

    if direction == :desc, do: Enum.reverse(sorted), else: sorted
  end

  @spec toggle_direction(:asc | :desc) :: :asc | :desc
  defp toggle_direction(:asc), do: :desc
  defp toggle_direction(:desc), do: :asc

  # ---------------------------------------------------------------------------
  # Private: Pagination
  # ---------------------------------------------------------------------------

  @spec paginate([map()], pos_integer()) :: %{
          entries: [map()],
          total_pages: non_neg_integer(),
          total_count: non_neg_integer()
        }
  defp paginate(terms, page) do
    total = length(terms)
    total_pages = max(ceil(total / @per_page), 1)
    safe_page = max(1, min(page, total_pages))
    offset = (safe_page - 1) * @per_page
    entries = Enum.slice(terms, offset, @per_page)

    %{
      entries: entries,
      total_pages: total_pages,
      total_count: total
    }
  end

  @spec build_page_list(pos_integer(), pos_integer()) :: [pos_integer() | :ellipsis]
  defp build_page_list(_current, total) when total <= 7 do
    Enum.to_list(1..total)
  end

  defp build_page_list(current, total) do
    cond do
      current <= 3 ->
        Enum.to_list(1..4) ++ [:ellipsis, total]

      current >= total - 2 ->
        [1, :ellipsis] ++ Enum.to_list((total - 3)..total)

      true ->
        [1, :ellipsis, current - 1, current, current + 1, :ellipsis, total]
    end
  end

  @spec safe_parse_page(String.t(), pos_integer()) :: pos_integer()
  defp safe_parse_page(page_str, total_pages) do
    case Integer.parse(page_str) do
      {page, _} -> max(1, min(page, total_pages))
      :error -> 1
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Helpers
  # ---------------------------------------------------------------------------

  @spec extract_domains([map()]) :: [String.t()]
  defp extract_domains(terms) do
    terms
    |> Enum.map(& &1.domain)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @spec compute_complexity_stats([map()]) :: [{String.t(), non_neg_integer()}]
  defp compute_complexity_stats(terms) do
    counts = Enum.frequencies_by(terms, & &1.complexity)

    @complexity_levels
    |> Enum.map(fn level -> {level, Map.get(counts, level, 0)} end)
    |> Enum.reject(fn {_level, count} -> count == 0 end)
  end

  @spec humanize_domain(String.t() | atom() | nil) :: String.t()
  defp humanize_domain(nil), do: "Unknown"

  defp humanize_domain(domain) when is_atom(domain), do: humanize_domain(Atom.to_string(domain))

  defp humanize_domain(domain) when is_binary(domain) do
    domain
    |> String.replace(~r/[_-]/, " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  @spec complexity_badge_class(String.t() | nil) :: String.t()
  defp complexity_badge_class("beginner"), do: "bg-green-500/20 text-green-300"
  defp complexity_badge_class("intermediate"), do: "bg-yellow-500/20 text-yellow-300"
  defp complexity_badge_class("advanced"), do: "bg-orange-500/20 text-orange-300"
  defp complexity_badge_class("expert"), do: "bg-red-500/20 text-red-300"
  defp complexity_badge_class(_), do: "bg-gray-500/20 text-gray-300"

  @spec complexity_dot_class(String.t()) :: String.t()
  defp complexity_dot_class("beginner"), do: "bg-green-400"
  defp complexity_dot_class("intermediate"), do: "bg-yellow-400"
  defp complexity_dot_class("advanced"), do: "bg-orange-400"
  defp complexity_dot_class("expert"), do: "bg-red-400"
  defp complexity_dot_class(_), do: "bg-gray-400"

  @spec relative_time(DateTime.t() | NaiveDateTime.t() | String.t() | nil) :: String.t()
  defp relative_time(nil), do: "--"
  defp relative_time(""), do: "--"

  defp relative_time(datetime) when is_binary(datetime) do
    case Date.from_iso8601(datetime) do
      {:ok, date} ->
        today = Date.utc_today()
        diff_days = Date.diff(today, date)

        cond do
          diff_days == 0 -> "today"
          diff_days == 1 -> "yesterday"
          diff_days < 30 -> "#{diff_days}d ago"
          true -> datetime
        end

      _ ->
        datetime
    end
  end

  defp relative_time(datetime) do
    now = DateTime.utc_now()

    utc_datetime =
      case datetime do
        %DateTime{} -> datetime
        %NaiveDateTime{} -> DateTime.from_naive!(datetime, "Etc/UTC")
      end

    diff_seconds = DateTime.diff(now, utc_datetime, :second)

    cond do
      diff_seconds < 60 -> "just now"
      diff_seconds < 3_600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3_600)}h ago"
      diff_seconds < 2_592_000 -> "#{div(diff_seconds, 86_400)}d ago"
      true -> Calendar.strftime(utc_datetime, "%b %d, %Y")
    end
  end

  @spec display_date(String.t() | nil) :: String.t()
  defp display_date(nil), do: "--"
  defp display_date(""), do: "--"
  defp display_date(date) when is_binary(date), do: date
  defp display_date(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M UTC")
  defp display_date(%NaiveDateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M UTC")
end
