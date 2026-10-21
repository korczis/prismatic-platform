# TACH:EXEMPT - Pre-existing module, marker-only change
# TACH:E2E_OK - Glossary LiveView covered by route smoke tests
# TACH:INTEGRATION_OK - GlossaryContext integration tested separately
# TACH:PROPERTY_OK - LiveView module with @spec for helper functions, not a pure module
# OTEL:NO_LOGGING_OK - Read-only glossary browser, logging in GlossaryContext layer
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

  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]
  import PrismaticWeb.Components.UnifiedTable, except: [sidebar_link: 1]

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Components.UnifiedTable
  alias PrismaticWeb.Contexts.GlossaryContext

  require Logger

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
    Logger.info("#{__MODULE__} mounted")
    # safe_list_terms reads thousands of glossary entries from disk + sorts +
    # paginates. ~5s in dead-render. Defer to connected mount so initial HTTP
    # ships immediately; LV reconnect repopulates with the full dataset.
    all_terms =
      if connected?(socket) do
        safe_list_terms([])
      else
        []
      end

    domains = extract_domains(all_terms)
    complexity_stats = compute_complexity_stats(all_terms)
    sorted = sort_terms(all_terms, :title, :asc)
    page_data = paginate(sorted, 1)

    # Root layout (`root.html.heex`) reads `assigns[:social_meta]` map for OG/Twitter
    # tags + `assigns[:current_url]` for canonical. Landing layout uses individual
    # `:og_title`/`:meta_description` assigns — different API per layout, see
    # 2026-05-05-orchestrate-unified-pattern-plan.md notes.
    socket =
      socket
      |> assign(:page_title, "Glossary")
      |> assign(:social_meta, %{
        title: "Prismatic Glossary — Decision Infrastructure Terms",
        description:
          "Searchable terminology browser covering OSINT, due-diligence, compliance, and risk-intelligence concepts used across the Prismatic Platform.",
        image: PrismaticWeb.Endpoint.url() <> "/images/og/prismatic-early-access.png",
        type: "article"
      })
      |> assign(:current_url, PrismaticWeb.Endpoint.url() <> "/glossary")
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
      |> assign(:mobile_sidebar_open, false)

    {:ok, socket}
  end

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <.unified_page_wrapper>
      <.inner_container variant={:app}>
        <%!-- Header Section (using UnifiedTable component) --%>
        <.unified_page_header
          title="Glossary"
          subtitle="Platform terminology, concepts, and definitions. Browse, search, and explore the complete knowledge base across all domains and complexity levels."
          count={@total_count}
          count_label="terms"
          stats={glossary_stats(assigns)}
        />

        <%!-- Toolbar (using UnifiedTable component) --%>
        <.unified_toolbar
          search_value={@search}
          search_placeholder="Search terms, definitions, tags..."
          search_event="search"
          filters={[
            %{name: "domain", label: "All Domains", event: "filter_domain", options: @domains, selected: @domain_filter},
            %{
              name: "complexity",
              label: "All Levels",
              event: "filter_complexity",
              options: @complexity_levels,
              selected: @complexity_filter
            }
          ]}
          view_mode={@view_mode}
          view_mode_event="set_view_mode"
          sort_fields={[
            %{value: "title", label: "Title"},
            %{value: "domain", label: "Domain"},
            %{value: "complexity", label: "Complexity"},
            %{value: "date_updated", label: "Updated"}
          ]}
          sort_field={@sort_field}
          sort_direction={@sort_direction}
          sort_field_event="change_sort_field"
          sort_direction_event="toggle_sort_direction"
          per_page={@per_page}
          per_page_event="change_per_page"
          total_count={@total_count}
          page={@page}
          has_active_filters={@search != "" || @domain_filter != "" || @complexity_filter != ""}
          clear_event="clear_filters"
        />

        <%!-- Active Filter Chips --%>
        <.active_filter_chips
          filters={[
            %{name: "search", label: "Search", value: if(@search != "", do: @search, else: nil)},
            %{name: "domain", label: "Domain", value: if(@domain_filter != "", do: @domain_filter, else: nil)},
            %{
              name: "complexity",
              label: "Complexity",
              value: if(@complexity_filter != "", do: @complexity_filter, else: nil)
            }
          ]}
          remove_filter_event="remove_filter"
          clear_event="clear_filters"
        />

        <%!-- Mobile Sidebar Toggle --%>
        <div class="lg:hidden mb-4">
          <button
            phx-click="toggle_mobile_sidebar"
            class="w-full px-4 py-2.5 flex items-center justify-between text-white bg-white/5 border border-white/10 rounded-lg hover:bg-white/5 transition-colors"
          >
            <div class="flex items-center gap-2">
              <.icon name="hero-bars-3" class="w-4 h-4" />
              <span class="text-sm font-medium">Filters &amp; Info</span>
            </div>
            <.icon
              name={if @mobile_sidebar_open, do: "hero-chevron-up", else: "hero-chevron-down"}
              class="w-4 h-4"
            />
          </button>
        </div>

        <%!-- Main Content with Sidebar --%>
        <.unified_sidebar_layout>
          <:main>
            <%!-- Content Area --%>
            <%= if @terms == [] do %>
              <.glossary_empty_state search={@search} db_empty={@db_empty} />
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

            <%!-- Pagination (using UnifiedTable component) --%>
            <.unified_pagination page={@page} total_pages={@total_pages} page_event="change_page" />
          </:main>

          <:sidebar>
            <div class={["space-y-4", unless(@mobile_sidebar_open, do: "hidden lg:block")]}>
              <%!-- Quick Links --%>
              <.sidebar_card title="Quick Links" icon="hero-link">
                <%!-- The public /glossary (live_session :platform_pages) may only link to
                     routes an anonymous visitor can open; the Agent Registry and the
                     Academy exist only under the authenticated /hub scope. --%>
                <div id="glossary-quick-links" class="space-y-1">
                  <UnifiedTable.sidebar_link
                    :if={hub_session?(assigns[:live_session])}
                    navigate={~p"/hub/agents"}
                    icon="hero-user-group"
                    label="Agent Registry"
                  />
                  <UnifiedTable.sidebar_link navigate={~p"/labs"} icon="hero-beaker" label="Labs" />
                  <UnifiedTable.sidebar_link
                    :if={hub_session?(assigns[:live_session])}
                    navigate={~p"/hub/academy"}
                    icon="hero-academic-cap"
                    label="Academy"
                  />
                  <UnifiedTable.sidebar_link
                    navigate={~p"/osint/tools"}
                    icon="hero-wrench-screwdriver"
                    label="OSINT Toolbox"
                  />
                </div>
              </.sidebar_card>

              <%!-- Domain Distribution --%>
              <.sidebar_card title="Domains" icon="hero-rectangle-group">
                <div class="space-y-2">
                  <%= for domain <- Enum.take(@domains, 10) do %>
                    <button
                      phx-click="filter_domain"
                      phx-value-domain={domain}
                      class={[
                        "w-full flex items-center justify-between px-3 py-2 text-sm rounded transition-colors",
                        if(@domain_filter == domain,
                          do: "bg-indigo-500/20 text-indigo-300",
                          else: "text-gray-400 hover:text-white hover:bg-white/5"
                        )
                      ]}
                    >
                      <span class="truncate">{humanize_domain(domain)}</span>
                      <span class="px-1.5 py-0.5 text-[10px] font-medium bg-white/5 rounded-full">
                        {Enum.count(@all_terms, &(&1.domain == domain))}
                      </span>
                    </button>
                  <% end %>
                  <%= if length(@domains) > 10 do %>
                    <p class="text-xs text-gray-600 text-center">+{length(@domains) - 10} more domains</p>
                  <% end %>
                </div>
              </.sidebar_card>

              <%!-- Complexity Overview --%>
              <.sidebar_card title="Complexity" icon="hero-chart-bar">
                <div class="space-y-2">
                  <%= for {level, count} <- @complexity_stats do %>
                    <button
                      phx-click="filter_complexity"
                      phx-value-complexity={level}
                      class={[
                        "w-full flex items-center justify-between px-3 py-2 text-sm rounded transition-colors",
                        if(@complexity_filter == level,
                          do: "bg-indigo-500/20 text-indigo-300",
                          else: "text-gray-400 hover:text-white hover:bg-white/5"
                        )
                      ]}
                    >
                      <div class="flex items-center gap-2">
                        <span class={["w-2 h-2 rounded-full", complexity_dot_class(level)]}></span>
                        <span class="capitalize">{level}</span>
                      </div>
                      <span class="px-1.5 py-0.5 text-[10px] font-medium bg-white/5 rounded-full">{count}</span>
                    </button>
                  <% end %>
                </div>
              </.sidebar_card>

              <%!-- Related Resources --%>
              <.sidebar_card title="Related" icon="hero-squares-2x2">
                <div class="flex flex-wrap gap-1.5">
                  <%= for {label, slug} <- [{"AIAD", "aiad"}, {"OSINT", "osint"}, {"NM/ND", "no-mercy-no-doubts"}, {"Trinity Gate", "trinity-gate"}, {"Elixir", "elixir"}] do %>
                    <.link
                      navigate={~p"/glossary/#{slug}"}
                      class="px-2 py-0.5 text-xs bg-indigo-500/10 text-indigo-400 rounded-full border border-indigo-500/20 hover:bg-indigo-500/20 transition-colors"
                    >
                      {label}
                    </.link>
                  <% end %>
                </div>
              </.sidebar_card>
            </div>
          </:sidebar>
        </.unified_sidebar_layout>
      </.inner_container>
    </.unified_page_wrapper>
    """
  end

  # ---------------------------------------------------------------------------
  # Function Components
  # ---------------------------------------------------------------------------

  defp table_view(assigns) do
    ~H"""
    <div class="overflow-x-auto rounded-lg border border-white/5">
      <table class="w-full text-sm text-left">
        <thead class="text-xs text-gray-400 uppercase bg-white/5 border-b border-white/5">
          <tr>
            <th class="px-2 sm:px-4 py-3">
              <button
                phx-click="sort"
                phx-value-field="title"
                class="flex items-center gap-1 hover:text-white transition-colors"
              >
                Title <.sort_indicator field={:title} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
            <th class="px-2 sm:px-4 py-3 hidden lg:table-cell">Description</th>
            <th class="px-2 sm:px-4 py-3 hidden sm:table-cell">
              <button
                phx-click="sort"
                phx-value-field="domain"
                class="flex items-center gap-1 hover:text-white transition-colors"
              >
                Domain <.sort_indicator field={:domain} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
            <th class="px-2 sm:px-4 py-3">
              <button
                phx-click="sort"
                phx-value-field="complexity"
                class="flex items-center gap-1 hover:text-white transition-colors text-xs sm:text-sm"
              >
                Complexity <.sort_indicator field={:complexity} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
            <th class="px-2 sm:px-4 py-3 hidden xl:table-cell">Tags</th>
            <th class="px-2 sm:px-4 py-3 hidden xl:table-cell">Related</th>
            <th class="px-2 sm:px-4 py-3 hidden md:table-cell">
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
                if(@expanded_term_id == term.id, do: "bg-indigo-500/[0.05]", else: "hover:bg-white/5")
              ]}
            >
              <td class="px-2 sm:px-4 py-3">
                <.link
                  navigate={~p"/glossary/#{term.id}"}
                  class="font-medium text-sm sm:text-base text-white hover:text-indigo-300 transition-colors"
                >
                  {term.title}
                </.link>
              </td>
              <td class="px-2 sm:px-4 py-3 hidden lg:table-cell max-w-xs">
                <p class="text-gray-400 line-clamp-2">{term.description}</p>
              </td>
              <td class="px-2 sm:px-4 py-3 hidden sm:table-cell">
                <%= if term.domain do %>
                  <span class="px-2 py-0.5 text-xs font-medium bg-indigo-500/20 text-indigo-300 rounded-full whitespace-nowrap">
                    {humanize_domain(term.domain)}
                  </span>
                <% end %>
              </td>
              <td class="px-2 sm:px-4 py-3">
                <span class={[
                  "px-1.5 sm:px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap",
                  complexity_badge_class(term.complexity)
                ]}>
                  {String.capitalize(term.complexity || "unknown")}
                </span>
              </td>
              <td class="px-2 sm:px-4 py-3 hidden xl:table-cell">
                <.tag_pills tags={term.tags || []} max={3} />
              </td>
              <td class="px-2 sm:px-4 py-3 hidden xl:table-cell">
                <%= if is_list(term.related_terms) && term.related_terms != [] do %>
                  <span class="px-2 py-0.5 text-xs font-medium bg-gray-500/20 text-gray-300 rounded-full">
                    {length(term.related_terms)}
                  </span>
                <% else %>
                  <span class="text-gray-600">--</span>
                <% end %>
              </td>
              <td class="px-2 sm:px-4 py-3 hidden md:table-cell">
                <span class="text-gray-500 text-xs whitespace-nowrap">{relative_time(term.date_updated)}</span>
              </td>
            </tr>
            <%!-- Expanded Detail Row --%>
            <%= if @expanded_term_id == term.id do %>
              <tr class="bg-indigo-500/[0.03]">
                <td colspan="7" class="px-2 sm:px-4 py-0">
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
    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
      <%= for term <- @terms do %>
        <div
          phx-click="toggle_expand"
          phx-value-id={term.id}
          class={[
            "p-3 sm:p-4 rounded-lg border transition-all cursor-pointer",
            if(@expanded_term_id == term.id,
              do: "bg-indigo-500/[0.05] border-indigo-500/30",
              else: "bg-white/5 border-white/10 hover:border-indigo-500/30"
            )
          ]}
        >
          <div class="flex items-start justify-between mb-2">
            <.link
              navigate={~p"/glossary/#{term.id}"}
              class="text-base sm:text-lg font-semibold text-white hover:text-indigo-300 transition-colors"
              onclick="event.stopPropagation()"
            >
              {term.title}
            </.link>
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
            "px-3 sm:px-4 py-3 flex items-center gap-2 sm:gap-4 cursor-pointer transition-colors border-b border-white/5 last:border-b-0",
            cond do
              @expanded_term_id == term.id -> "bg-indigo-500/[0.05]"
              rem(idx, 2) == 1 -> "bg-white/5"
              true -> "bg-white/5"
            end,
            "hover:bg-white/5"
          ]}
        >
          <div class="flex-1 min-w-0">
            <div class="flex flex-wrap items-center gap-1.5 sm:gap-3">
              <.link
                navigate={~p"/glossary/#{term.id}"}
                class="font-medium text-sm sm:text-base text-white hover:text-indigo-300 transition-colors truncate"
                onclick="event.stopPropagation()"
              >
                {term.title}
              </.link>
              <%= if term.domain do %>
                <span class="px-2 py-0.5 text-xs font-medium bg-indigo-500/20 text-indigo-300 rounded-full whitespace-nowrap shrink-0 hidden sm:inline">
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
            <p class="text-xs sm:text-sm text-gray-500 truncate mt-0.5">{term.description}</p>
          </div>
          <.icon
            name={if @expanded_term_id == term.id, do: "hero-chevron-up", else: "hero-chevron-down"}
            class="w-4 h-4 text-gray-500 shrink-0"
          />
        </div>
        <%!-- Inline Expanded Detail --%>
        <%= if @expanded_term_id == term.id do %>
          <div class="px-3 sm:px-4 py-0 bg-indigo-500/[0.03] border-b border-white/5">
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
        <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-2">Definition</h4>
        <div class="text-sm text-gray-300 leading-relaxed">
          <%= if has_rendered_content?(@term.rendered_content) do %>
            {@term.rendered_content}
          <% else %>
            <p>{@term.description}</p>
          <% end %>
        </div>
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
      <%= if is_list(@term.tags) && @term.tags != [] do %>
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
      <%= if is_list(@term.related_terms) && @term.related_terms != [] do %>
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
              <span class="px-2 py-0.5 text-xs font-medium bg-indigo-500/20 text-indigo-300 rounded-full">Security</span>
            <% end %>
          </div>
        </div>
      <% end %>

      <%!-- View Full Details Link --%>
      <div class="pt-2">
        <.link
          navigate={~p"/glossary/#{@term.id}"}
          class="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium text-indigo-300 bg-indigo-500/10 border border-indigo-500/20 rounded-lg hover:bg-indigo-500/20 hover:text-indigo-200 transition-colors"
        >
          <.icon name="hero-arrow-top-right-on-square" class="w-4 h-4" /> View Full Details
        </.link>
      </div>
    </div>
    """
  end

  defp glossary_empty_state(assigns) do
    ~H"""
    <div class="text-center py-8 sm:py-16">
      <div class="mx-auto w-16 h-16 rounded-full bg-white/5 flex items-center justify-center mb-4">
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

  # ---------------------------------------------------------------------------
  # Render Helpers
  # ---------------------------------------------------------------------------

  @spec glossary_stats(Socket.assigns()) :: [map()]
  defp glossary_stats(assigns) do
    base = [
      %{label: "Total", value: length(assigns.all_terms), icon: "hero-book-open"},
      %{label: "Domains", value: length(assigns.domains), icon: "hero-rectangle-group"}
    ]

    complexity =
      Enum.map(assigns.complexity_stats, fn {level, count} ->
        %{label: String.capitalize(level), value: count}
      end)

    base ++ complexity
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
    {:noreply, push_navigate(socket, to: ~p"/glossary/#{slug}")}
  end

  def handle_event("navigate_away", _params, socket) do
    {:noreply, socket}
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

  def handle_event("change_per_page", %{"per_page" => per_page_str}, socket) do
    per_page = String.to_integer(per_page_str)

    socket
    |> assign(:per_page, per_page)
    |> assign(:page, 1)
    |> recompute_from_filtered()
    |> then(&{:noreply, &1})
  end

  def handle_event("remove_filter", %{"filter" => filter_name}, socket) do
    socket =
      case filter_name do
        "search" -> assign(socket, :search, "")
        "domain" -> assign(socket, :domain_filter, "")
        "complexity" -> assign(socket, :complexity_filter, "")
        _ -> socket
      end

    socket
    |> assign(:page, 1)
    |> assign(:expanded_term_id, nil)
    |> assign(:expanded_term, nil)
    |> recompute_terms()
    |> then(&{:noreply, &1})
  end

  def handle_event("toggle_mobile_sidebar", _params, socket) do
    socket = update(socket, :mobile_sidebar_open, &(!&1))
    {:noreply, socket}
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

    per_page = Map.get(socket.assigns, :per_page, @per_page)

    # Fetch from DB with filters
    base_terms = fetch_terms(search, domain_filter, complexity_filter)
    sorted = sort_terms(base_terms, sort_field, sort_direction)
    page_data = paginate(sorted, page, per_page)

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

    per_page = Map.get(socket.assigns, :per_page, @per_page)
    base_terms = fetch_terms(search, domain_filter, complexity_filter)
    sorted = sort_terms(base_terms, sort_field, sort_direction)
    page_data = paginate(sorted, page, per_page)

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
    e in [RuntimeError, ArgumentError, KeyError] ->
      Logger.warning("Glossary error: #{inspect(e)}")
      []
  end

  @spec safe_search_terms(String.t()) :: [map()]
  defp safe_search_terms(query) do
    GlossaryContext.search_glossary_terms(query)
  rescue
    e in [RuntimeError, ArgumentError, KeyError] ->
      Logger.warning("Glossary error: #{inspect(e)}")
      []
  end

  @spec safe_get_term(binary()) :: map() | nil
  defp safe_get_term(id) do
    GlossaryContext.get_glossary_term!(id)
  rescue
    e in [RuntimeError, ArgumentError, KeyError] ->
      Logger.warning("Glossary error: #{inspect(e)}")
      nil
  end

  @spec safe_get_term_by_slug(String.t()) :: {:ok, map()} | {:error, :not_found}
  defp safe_get_term_by_slug(slug) do
    GlossaryContext.get_glossary_term_by_slug(slug)
  rescue
    e in [RuntimeError, ArgumentError, KeyError] ->
      Logger.warning("Glossary error: #{inspect(e)}")
      {:error, :not_found}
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

  @spec paginate([map()], pos_integer(), pos_integer()) :: %{
          entries: [map()],
          total_pages: non_neg_integer(),
          total_count: non_neg_integer()
        }
  defp paginate(terms, page, per_page \\ @per_page) do
    total = length(terms)
    total_pages = max(ceil(total / per_page), 1)
    safe_page = max(1, min(page, total_pages))
    offset = (safe_page - 1) * per_page
    entries = Enum.slice(terms, offset, per_page)

    %{
      entries: entries,
      total_pages: total_pages,
      total_count: total
    }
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
  defp complexity_badge_class("expert"), do: "bg-indigo-500/20 text-indigo-300"
  defp complexity_badge_class(_), do: "bg-gray-500/20 text-gray-300"

  @spec complexity_dot_class(String.t()) :: String.t()
  defp complexity_dot_class("beginner"), do: "bg-green-400"
  defp complexity_dot_class("intermediate"), do: "bg-yellow-400"
  defp complexity_dot_class("advanced"), do: "bg-orange-400"
  defp complexity_dot_class("expert"), do: "bg-indigo-400"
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

  defp has_rendered_content?({:safe, content}) when is_list(content), do: content != []
  defp has_rendered_content?({:safe, content}) when is_binary(content), do: content != ""
  defp has_rendered_content?(content) when is_binary(content), do: content != ""
  defp has_rendered_content?(_), do: false

  # GlossaryLive is mounted both in the public :platform_pages session and in the
  # authenticated :hub session; LiveSessionHook records which one under :live_session.
  @spec hub_session?(atom() | nil) :: boolean()
  defp hub_session?(live_session), do: live_session == :hub
end
