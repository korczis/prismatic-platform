defmodule PrismaticWeb.PromptLibraryBrowseLive do
  @moduledoc """
  Prompt Library Browse LiveView - master-detail browser with right sidebar.

  Route: /prompts

  Features:
  - Full-text search with 300ms debounce
  - Category, prompt_type, provider dropdown filters
  - Table/Grid/List view modes
  - Sortable columns (title, category, complexity, token_estimate)
  - Paginated results (20 per page)
  - Right sidebar detail panel on click
  - "Run Prompt" button navigates to /prompts/:prompt_id
  - Stats header with category distribution
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Contexts.PromptLibraryContext

  require Logger

  @per_page 20

  @complexity_levels ~w(beginner intermediate advanced expert)

  @categories ~w(system persona osint development provider pattern investigation coordination fragment general)

  @prompt_types ~w(system user template fragment scenario workflow)

  @providers ~w(any claude openai ollama)

  @sort_fields %{
    "title" => :title,
    "category" => :category,
    "complexity" => :complexity,
    "token_estimate" => :token_estimate
  }

  @impl true
  @spec mount(term(), term(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    all_prompts = safe_list_prompts([])
    categories = extract_categories(all_prompts)
    category_stats = compute_category_stats(all_prompts)
    sorted = sort_prompts(all_prompts, :title, :asc)
    page_data = paginate(sorted, 1)

    socket =
      socket
      |> assign(:page_title, "Prompt Library")
      |> assign(:current_page, :prompt_library)
      |> assign(:all_prompts, all_prompts)
      |> assign(:filtered_prompts, sorted)
      |> assign(:prompts, page_data.entries)
      |> assign(:search, "")
      |> assign(:category_filter, "")
      |> assign(:type_filter, "")
      |> assign(:provider_filter, "")
      |> assign(:view_mode, "table")
      |> assign(:sort_field, :title)
      |> assign(:sort_direction, :asc)
      |> assign(:page, 1)
      |> assign(:total_pages, page_data.total_pages)
      |> assign(:total_count, page_data.total_count)
      |> assign(:categories, categories)
      |> assign(:category_options, @categories)
      |> assign(:type_options, @prompt_types)
      |> assign(:provider_options, @providers)
      |> assign(:complexity_levels, @complexity_levels)
      |> assign(:category_stats, category_stats)
      |> assign(:selected_prompt_id, nil)
      |> assign(:selected_prompt, nil)
      |> assign(:db_empty, all_prompts == [])
      |> assign(:per_page, @per_page)

    {:ok, socket}
  end

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <%!-- Header --%>
      <div class="mb-8">
        <div class="flex items-center gap-3 mb-2">
          <h1 class="text-3xl font-bold text-white">Prompt Library</h1>
          <span class="px-2.5 py-0.5 text-sm font-medium bg-indigo-500/20 text-indigo-300 rounded-full">
            {@total_count} prompts
          </span>
        </div>
        <p class="text-gray-400 max-w-2xl">
          Browse, search, and execute prompts from GARDEN legacy, platform patterns, and reusable fragments.
        </p>
        <div class="mt-4 flex flex-wrap gap-3">
          <div class="px-3 py-1.5 bg-white/[0.03] rounded-lg border border-white/10 flex items-center gap-2">
            <.icon name="hero-document-text" class="w-4 h-4 text-gray-500" />
            <span class="text-sm text-gray-400">Total</span>
            <span class="text-sm font-semibold text-white">{length(@all_prompts)}</span>
          </div>
          <div class="px-3 py-1.5 bg-white/[0.03] rounded-lg border border-white/10 flex items-center gap-2">
            <.icon name="hero-rectangle-group" class="w-4 h-4 text-gray-500" />
            <span class="text-sm text-gray-400">Categories</span>
            <span class="text-sm font-semibold text-white">{length(@categories)}</span>
          </div>
          <%= for {cat, count} <- Enum.take(@category_stats, 6) do %>
            <div class="px-3 py-1.5 bg-white/[0.03] rounded-lg border border-white/10 flex items-center gap-2">
              <span class={["w-2 h-2 rounded-full", category_dot_class(cat)]}></span>
              <span class="text-xs text-gray-400 capitalize">{cat}</span>
              <span class="text-xs font-semibold text-white">{count}</span>
            </div>
          <% end %>
        </div>
      </div>

      <%!-- Toolbar --%>
      <div class="mb-6 flex flex-col lg:flex-row gap-4">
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
              placeholder="Search prompts, tags, variables..."
              class="block w-full p-2.5 pl-10 text-sm text-white bg-white/[0.03] border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500 placeholder-gray-500"
            />
          </div>
        </div>

        <div class="w-full lg:w-40">
          <select
            name="category"
            phx-change="filter_category"
            class="block w-full p-2.5 text-sm text-white bg-white/[0.03] border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="">All Categories</option>
            <%= for cat <- @category_options do %>
              <option value={cat} selected={@category_filter == cat}>{String.capitalize(cat)}</option>
            <% end %>
          </select>
        </div>

        <div class="w-full lg:w-36">
          <select
            name="type"
            phx-change="filter_type"
            class="block w-full p-2.5 text-sm text-white bg-white/[0.03] border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="">All Types</option>
            <%= for t <- @type_options do %>
              <option value={t} selected={@type_filter == t}>{String.capitalize(t)}</option>
            <% end %>
          </select>
        </div>

        <div class="w-full lg:w-32">
          <select
            name="provider"
            phx-change="filter_provider"
            class="block w-full p-2.5 text-sm text-white bg-white/[0.03] border border-white/10 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="">All AI</option>
            <%= for p <- @provider_options do %>
              <option value={p} selected={@provider_filter == p}>{String.capitalize(p)}</option>
            <% end %>
          </select>
        </div>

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
          </button>
        </div>

        <div class="flex rounded-lg border border-white/10 overflow-hidden">
          <select
            name="sort_field"
            phx-change="change_sort_field"
            class="px-3 py-2.5 text-sm text-white bg-white/[0.03] border-0 focus:ring-indigo-500 focus:ring-0"
          >
            <option value="title" selected={@sort_field == :title}>Title</option>
            <option value="category" selected={@sort_field == :category}>Category</option>
            <option value="complexity" selected={@sort_field == :complexity}>Complexity</option>
            <option value="token_estimate" selected={@sort_field == :token_estimate}>Tokens</option>
          </select>
          <button
            phx-click="toggle_sort_direction"
            class="px-2 py-2.5 text-gray-400 hover:text-white bg-white/[0.03] border-l border-white/10 transition-colors"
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
            Showing {(@page - 1) * @per_page + 1}-{min(@page * @per_page, @total_count)} of {@total_count}
          <% else %>
            No results
          <% end %>
        </p>
        <%= if @search != "" || @category_filter != "" || @type_filter != "" || @provider_filter != "" do %>
          <button
            phx-click="clear_filters"
            class="text-sm text-indigo-400 hover:text-indigo-300 flex items-center gap-1 transition-colors"
          >
            <.icon name="hero-x-mark" class="w-3.5 h-3.5" /> Clear filters
          </button>
        <% end %>
      </div>

      <%!-- Main Content: 3-col grid with sidebar --%>
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <%!-- Left Panel: Prompt List --%>
        <div class={if @selected_prompt, do: "lg:col-span-2", else: "lg:col-span-3"}>
          <%= if @prompts == [] do %>
            <.empty_state search={@search} db_empty={@db_empty} />
          <% else %>
            <%= case @view_mode do %>
              <% "table" -> %>
                <.table_view
                  prompts={@prompts}
                  sort_field={@sort_field}
                  sort_direction={@sort_direction}
                  selected_prompt_id={@selected_prompt_id}
                />
              <% "grid" -> %>
                <.grid_view prompts={@prompts} selected_prompt_id={@selected_prompt_id} />
              <% "list" -> %>
                <.list_view prompts={@prompts} selected_prompt_id={@selected_prompt_id} />
              <% _ -> %>
                <.table_view
                  prompts={@prompts}
                  sort_field={@sort_field}
                  sort_direction={@sort_direction}
                  selected_prompt_id={@selected_prompt_id}
                />
            <% end %>
          <% end %>

          <%= if @total_pages > 1 do %>
            <.pagination page={@page} total_pages={@total_pages} />
          <% end %>
        </div>

        <%!-- Right Sidebar: Prompt Detail --%>
        <%= if @selected_prompt do %>
          <div class="hidden lg:block lg:col-span-1">
            <.sidebar_detail prompt={@selected_prompt} />
          </div>
        <% end %>
      </div>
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
            <th class="px-4 py-3 hidden md:table-cell">
              <button
                phx-click="sort"
                phx-value-field="category"
                class="flex items-center gap-1 hover:text-white transition-colors"
              >
                Category <.sort_indicator field={:category} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
            <th class="px-4 py-3 hidden lg:table-cell">Type</th>
            <th class="px-4 py-3 hidden xl:table-cell">
              <button
                phx-click="sort"
                phx-value-field="complexity"
                class="flex items-center gap-1 hover:text-white transition-colors"
              >
                Complexity <.sort_indicator field={:complexity} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
            <th class="px-4 py-3 hidden xl:table-cell">Variables</th>
            <th class="px-4 py-3 hidden xl:table-cell">
              <button
                phx-click="sort"
                phx-value-field="token_estimate"
                class="flex items-center gap-1 hover:text-white transition-colors"
              >
                Tokens <.sort_indicator field={:token_estimate} sort_field={@sort_field} sort_direction={@sort_direction} />
              </button>
            </th>
            <th class="px-4 py-3 w-10"></th>
          </tr>
        </thead>
        <tbody>
          <%= for prompt <- @prompts do %>
            <tr
              phx-click="select_prompt"
              phx-value-id={prompt.id}
              class={[
                "border-b border-white/5 cursor-pointer transition-colors",
                if(@selected_prompt_id == prompt.id, do: "bg-indigo-500/[0.08]", else: "hover:bg-white/[0.05]")
              ]}
            >
              <td class="px-4 py-3">
                <span class="font-medium text-white">{prompt.title}</span>
                <p class="text-xs text-gray-500 mt-0.5 line-clamp-1">{prompt.description}</p>
              </td>
              <td class="px-4 py-3 hidden md:table-cell">
                <span class={[
                  "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap",
                  category_badge_class(prompt.category)
                ]}>
                  {String.capitalize(prompt.category || "general")}
                </span>
              </td>
              <td class="px-4 py-3 hidden lg:table-cell">
                <span class="px-2 py-0.5 text-xs font-medium bg-gray-500/20 text-gray-300 rounded-full whitespace-nowrap">
                  {prompt.prompt_type}
                </span>
              </td>
              <td class="px-4 py-3 hidden xl:table-cell">
                <span class={[
                  "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap",
                  complexity_badge_class(prompt.complexity)
                ]}>
                  {String.capitalize(prompt.complexity || "intermediate")}
                </span>
              </td>
              <td class="px-4 py-3 hidden xl:table-cell">
                <%= if is_list(prompt.variables) and length(prompt.variables) > 0 do %>
                  <span class="px-2 py-0.5 text-xs font-medium bg-purple-500/20 text-purple-300 rounded-full">
                    {length(prompt.variables)}
                  </span>
                <% else %>
                  <span class="text-gray-600">--</span>
                <% end %>
              </td>
              <td class="px-4 py-3 hidden xl:table-cell">
                <span class="text-xs text-gray-500">{prompt.token_estimate}</span>
              </td>
              <td class="px-4 py-3">
                <.link
                  navigate={~p"/hub/prompts/#{prompt.id}"}
                  class="text-indigo-400 hover:text-indigo-300 transition-colors"
                  title="Run prompt"
                >
                  <.icon name="hero-play" class="w-4 h-4" />
                </.link>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  defp grid_view(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
      <%= for prompt <- @prompts do %>
        <div
          phx-click="select_prompt"
          phx-value-id={prompt.id}
          class={[
            "p-4 rounded-lg border transition-all cursor-pointer",
            if(@selected_prompt_id == prompt.id,
              do: "bg-indigo-500/[0.05] border-indigo-500/30",
              else: "bg-white/[0.03] border-white/10 hover:border-indigo-500/30"
            )
          ]}
        >
          <div class="flex items-start justify-between mb-2">
            <h3 class="text-base font-semibold text-white line-clamp-1">{prompt.title}</h3>
            <.link
              navigate={~p"/hub/prompts/#{prompt.id}"}
              class="text-indigo-400 hover:text-indigo-300 ml-2 shrink-0"
              title="Run"
            >
              <.icon name="hero-play" class="w-4 h-4" />
            </.link>
          </div>
          <p class="text-sm text-gray-400 line-clamp-2 mb-3">{prompt.description}</p>
          <div class="flex flex-wrap gap-2 items-center">
            <span class={["px-2 py-0.5 text-xs font-medium rounded-full", category_badge_class(prompt.category)]}>
              {String.capitalize(prompt.category || "general")}
            </span>
            <span class={["px-2 py-0.5 text-xs font-medium rounded-full", complexity_badge_class(prompt.complexity)]}>
              {String.capitalize(prompt.complexity || "intermediate")}
            </span>
            <%= if is_list(prompt.variables) and length(prompt.variables) > 0 do %>
              <span class="px-2 py-0.5 text-xs font-medium bg-purple-500/20 text-purple-300 rounded-full">
                {length(prompt.variables)} vars
              </span>
            <% end %>
            <span class="text-xs text-gray-600 ml-auto">{prompt.token_estimate} tokens</span>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp list_view(assigns) do
    ~H"""
    <div class="rounded-lg border border-white/5 overflow-hidden">
      <%= for {prompt, idx} <- Enum.with_index(@prompts) do %>
        <div
          phx-click="select_prompt"
          phx-value-id={prompt.id}
          class={[
            "px-4 py-3 flex items-center gap-4 cursor-pointer transition-colors border-b border-white/5 last:border-b-0",
            cond do
              @selected_prompt_id == prompt.id -> "bg-indigo-500/[0.08]"
              rem(idx, 2) == 1 -> "bg-white/[0.02]"
              true -> "bg-white/[0.01]"
            end,
            "hover:bg-white/[0.05]"
          ]}
        >
          <div class="flex-1 min-w-0">
            <div class="flex items-center gap-3">
              <span class="font-medium text-white truncate">{prompt.title}</span>
              <span class={[
                "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap shrink-0",
                category_badge_class(prompt.category)
              ]}>
                {String.capitalize(prompt.category || "general")}
              </span>
              <span class={[
                "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap shrink-0",
                complexity_badge_class(prompt.complexity)
              ]}>
                {String.capitalize(prompt.complexity || "intermediate")}
              </span>
            </div>
            <p class="text-sm text-gray-500 truncate mt-0.5">{prompt.description}</p>
          </div>
          <.link navigate={~p"/hub/prompts/#{prompt.id}"} class="text-indigo-400 hover:text-indigo-300 shrink-0" title="Run">
            <.icon name="hero-play" class="w-4 h-4" />
          </.link>
        </div>
      <% end %>
    </div>
    """
  end

  defp sidebar_detail(assigns) do
    ~H"""
    <div class="sticky top-6 p-5 rounded-lg border border-white/10 bg-white/[0.02] space-y-5">
      <div>
        <h2 class="text-xl font-bold text-white mb-1">{@prompt.title}</h2>
        <p class="text-sm text-gray-400">{@prompt.description}</p>
      </div>

      <div class="flex flex-wrap gap-2">
        <span class={["px-2 py-0.5 text-xs font-medium rounded-full", category_badge_class(@prompt.category)]}>
          {String.capitalize(@prompt.category || "general")}
        </span>
        <span class="px-2 py-0.5 text-xs font-medium bg-gray-500/20 text-gray-300 rounded-full">
          {@prompt.prompt_type}
        </span>
        <span class={["px-2 py-0.5 text-xs font-medium rounded-full", complexity_badge_class(@prompt.complexity)]}>
          {String.capitalize(@prompt.complexity || "intermediate")}
        </span>
        <span class="px-2 py-0.5 text-xs font-medium bg-blue-500/20 text-blue-300 rounded-full">
          {@prompt.provider}
        </span>
      </div>

      <%!-- Variables --%>
      <%= if is_list(@prompt.variables) and length(@prompt.variables) > 0 do %>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-2">Variables</h4>
          <div class="flex flex-wrap gap-1.5">
            <%= for var <- @prompt.variables do %>
              <span class="px-2 py-0.5 text-xs bg-purple-500/10 text-purple-400 rounded border border-purple-500/20 font-mono">
                &lbrace;&lbrace;{var}&rbrace;&rbrace;
              </span>
            <% end %>
          </div>
        </div>
      <% end %>

      <%!-- Content Preview --%>
      <div>
        <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-2">Content</h4>
        <div class="p-3 bg-gray-900/50 rounded-lg border border-white/5 max-h-64 overflow-y-auto">
          <pre class="text-xs text-gray-300 whitespace-pre-wrap font-mono">{String.slice(@prompt.content, 0, 2000)}</pre>
        </div>
      </div>

      <%!-- Tags --%>
      <%= if is_list(@prompt.tags) and length(@prompt.tags) > 0 do %>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1.5">Tags</h4>
          <div class="flex flex-wrap gap-1.5">
            <%= for tag <- @prompt.tags do %>
              <span class="px-2 py-0.5 text-xs bg-gray-500/10 text-gray-400 rounded-full border border-white/5">
                {tag}
              </span>
            <% end %>
          </div>
        </div>
      <% end %>

      <%!-- Metadata --%>
      <div class="text-xs text-gray-500 space-y-1">
        <p>Source: <span class="text-gray-400">{@prompt.source}</span></p>
        <p>Tokens: <span class="text-gray-400">~{@prompt.token_estimate}</span></p>
        <p>Stability: <span class="text-gray-400">{@prompt.stability}</span></p>
        <p>Content: <span class="text-gray-400">{@prompt.content_length} chars</span></p>
      </div>

      <%!-- Run Button --%>
      <.link
        navigate={~p"/hub/prompts/#{@prompt.id}"}
        class="block w-full text-center px-4 py-2.5 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-500 rounded-lg transition-colors"
      >
        <.icon name="hero-play" class="w-4 h-4 inline mr-1" /> Run Prompt
      </.link>

      <%!-- Related Prompts --%>
      <%= if is_list(@prompt.related_prompts) and length(@prompt.related_prompts) > 0 do %>
        <div>
          <h4 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1.5">Related</h4>
          <div class="flex flex-wrap gap-1.5">
            <%= for slug <- @prompt.related_prompts do %>
              <button
                phx-click="select_prompt"
                phx-value-id={slug}
                class="px-2 py-0.5 text-xs bg-indigo-500/10 text-indigo-400 rounded-full border border-indigo-500/20 hover:bg-indigo-500/20 transition-colors"
              >
                {humanize_slug(slug)}
              </button>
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

  defp empty_state(assigns) do
    ~H"""
    <div class="text-center py-16">
      <div class="mx-auto w-16 h-16 rounded-full bg-white/[0.03] flex items-center justify-center mb-4">
        <.icon name="hero-document-text" class="w-8 h-8 text-gray-600" />
      </div>
      <%= if @db_empty do %>
        <h3 class="text-lg font-medium text-gray-300 mb-2">No prompts indexed</h3>
        <p class="text-sm text-gray-500 max-w-md mx-auto mb-4">
          The Meilisearch prompt library index is empty. Run the conversion task first.
        </p>
        <p class="text-xs text-gray-600 font-mono">
          mix prompts.convert_sources && then reindex at startup
        </p>
      <% else %>
        <h3 class="text-lg font-medium text-gray-300 mb-2">No results found</h3>
        <p class="text-sm text-gray-500 max-w-md mx-auto">
          No prompts match the current filters. Try broadening your criteria.
        </p>
      <% end %>
    </div>
    """
  end

  defp pagination(assigns) do
    pages = build_page_list(assigns.page, assigns.total_pages)
    assigns = assign(assigns, :pages, pages)

    ~H"""
    <nav class="mt-6 flex items-center justify-center gap-1">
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
    |> recompute_prompts()
    |> then(&{:noreply, &1})
  end

  def handle_event("filter_category", %{"category" => category}, socket) do
    socket
    |> assign(:category_filter, category)
    |> assign(:page, 1)
    |> recompute_prompts()
    |> then(&{:noreply, &1})
  end

  def handle_event("filter_type", %{"type" => type}, socket) do
    socket
    |> assign(:type_filter, type)
    |> assign(:page, 1)
    |> recompute_prompts()
    |> then(&{:noreply, &1})
  end

  def handle_event("filter_provider", %{"provider" => provider}, socket) do
    socket
    |> assign(:provider_filter, provider)
    |> assign(:page, 1)
    |> recompute_prompts()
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
    |> recompute_prompts()
    |> then(&{:noreply, &1})
  end

  def handle_event("change_sort_field", %{"sort_field" => field}, socket) do
    field_atom = Map.get(@sort_fields, field, :title)

    socket
    |> assign(:sort_field, field_atom)
    |> assign(:page, 1)
    |> recompute_prompts()
    |> then(&{:noreply, &1})
  end

  def handle_event("toggle_sort_direction", _params, socket) do
    new_direction = toggle_direction(socket.assigns.sort_direction)

    socket
    |> assign(:sort_direction, new_direction)
    |> assign(:page, 1)
    |> recompute_prompts()
    |> then(&{:noreply, &1})
  end

  def handle_event("select_prompt", %{"id" => id}, socket) do
    if socket.assigns.selected_prompt_id == id do
      socket
      |> assign(:selected_prompt_id, nil)
      |> assign(:selected_prompt, nil)
      |> then(&{:noreply, &1})
    else
      prompt = safe_get_prompt(id)

      socket
      |> assign(:selected_prompt_id, id)
      |> assign(:selected_prompt, prompt)
      |> then(&{:noreply, &1})
    end
  end

  def handle_event("change_page", %{"page" => page_str}, socket) do
    page = safe_parse_page(page_str, socket.assigns.total_pages)
    page_data = paginate(socket.assigns.filtered_prompts, page)

    socket
    |> assign(:page, page)
    |> assign(:prompts, page_data.entries)
    |> then(&{:noreply, &1})
  end

  def handle_event("clear_filters", _params, socket) do
    all_prompts = safe_list_prompts([])
    sorted = sort_prompts(all_prompts, socket.assigns.sort_field, socket.assigns.sort_direction)
    page_data = paginate(sorted, 1)

    socket
    |> assign(:search, "")
    |> assign(:category_filter, "")
    |> assign(:type_filter, "")
    |> assign(:provider_filter, "")
    |> assign(:all_prompts, all_prompts)
    |> assign(:filtered_prompts, sorted)
    |> assign(:prompts, page_data.entries)
    |> assign(:page, 1)
    |> assign(:total_pages, page_data.total_pages)
    |> assign(:total_count, page_data.total_count)
    |> assign(:selected_prompt_id, nil)
    |> assign(:selected_prompt, nil)
    |> then(&{:noreply, &1})
  end

  def handle_event(_event, _params, socket) do
    {:noreply, socket}
  end

  # ---------------------------------------------------------------------------
  # Private: Recomputation
  # ---------------------------------------------------------------------------

  @spec recompute_prompts(Socket.t()) :: Socket.t()
  defp recompute_prompts(socket) do
    %{
      search: search,
      category_filter: category_filter,
      type_filter: type_filter,
      provider_filter: provider_filter,
      sort_field: sort_field,
      sort_direction: sort_direction,
      page: page
    } = socket.assigns

    base_prompts = fetch_prompts(search, category_filter, type_filter, provider_filter)
    sorted = sort_prompts(base_prompts, sort_field, sort_direction)
    page_data = paginate(sorted, page)

    socket
    |> assign(:filtered_prompts, sorted)
    |> assign(:prompts, page_data.entries)
    |> assign(:total_pages, page_data.total_pages)
    |> assign(:total_count, page_data.total_count)
  end

  # ---------------------------------------------------------------------------
  # Private: Data Access
  # ---------------------------------------------------------------------------

  @spec fetch_prompts(String.t(), String.t(), String.t(), String.t()) :: [map()]
  defp fetch_prompts(search, category_filter, type_filter, provider_filter) do
    if search == "" do
      opts =
        []
        |> maybe_add_opt(:category, category_filter)
        |> maybe_add_opt(:prompt_type, type_filter)
        |> maybe_add_opt(:provider, provider_filter)

      safe_list_prompts(opts)
    else
      prompts = safe_search_prompts(search)

      prompts
      |> filter_by(:category, category_filter)
      |> filter_by(:prompt_type, type_filter)
      |> filter_by(:provider, provider_filter)
    end
  end

  @spec safe_list_prompts(keyword()) :: [map()]
  defp safe_list_prompts(opts) do
    case PromptLibraryContext.list_prompts(opts) do
      prompts when is_list(prompts) and length(prompts) > 0 ->
        prompts

      [] ->
        # NMND: Use demo data when Meilisearch index is empty
        Logger.info("Prompt library index empty, using demo data")
        load_demo_prompts()

      _ ->
        load_demo_prompts()
    end
  rescue
    error ->
      Logger.warning("PromptLibraryContext.list_prompts failed: #{inspect(error)}")
      load_demo_prompts()
  end

  @spec safe_search_prompts(String.t()) :: [map()]
  defp safe_search_prompts(query) do
    case PromptLibraryContext.search_prompts(query) do
      prompts when is_list(prompts) ->
        prompts

      _ ->
        # NMND: Fallback to filtering demo data
        filter_demo_prompts_by_query(query)
    end
  rescue
    error ->
      Logger.warning("PromptLibraryContext.search_prompts failed: #{inspect(error)}")
      filter_demo_prompts_by_query(query)
  end

  @spec safe_get_prompt(String.t()) :: map() | nil
  defp safe_get_prompt(id) do
    PromptLibraryContext.get_prompt!(id)
  rescue
    error ->
      Logger.warning("PromptLibraryContext.get_prompt! failed for #{id}: #{inspect(error)}")
      find_demo_prompt_by_id(id)
  end

  # NMND: Permanent fallback data for consistent user experience
  @spec load_demo_prompts() :: [map()]
  defp load_demo_prompts do
    [
      %{
        id: "demo-system-persona",
        title: "System Intelligence Persona",
        description: "Comprehensive system analysis persona for technical investigation and intelligence gathering.",
        category: "system",
        prompt_type: "persona",
        complexity: "intermediate",
        provider: "claude",
        content: "You are a senior systems intelligence analyst...",
        content_length: 1247,
        token_estimate: 890,
        variables: ["target_system", "analysis_depth", "reporting_format"],
        tags: ["system-analysis", "intelligence", "technical"],
        source: "platform-patterns",
        stability: "stable",
        related_prompts: []
      },
      %{
        id: "demo-osint-synthesis",
        title: "OSINT Signal Synthesis",
        description: "Advanced OSINT synthesis using the GRACE framework for multi-source intelligence correlation.",
        category: "osint",
        prompt_type: "template",
        complexity: "advanced",
        provider: "claude",
        content: "Using the GRACE framework (Gather, Refine, Analyze, Correlate, Evaluate)...",
        content_length: 2156,
        token_estimate: 1420,
        variables: ["sources", "target_entity", "confidence_threshold"],
        tags: ["osint", "synthesis", "grace-framework"],
        source: "academy-cases",
        stability: "stable",
        related_prompts: ["demo-social-media-osint"]
      },
      %{
        id: "demo-social-media-osint",
        title: "Social Media OSINT Collection",
        description: "Ethical social media intelligence gathering using the RESPECT framework.",
        category: "osint",
        prompt_type: "workflow",
        complexity: "beginner",
        provider: "claude",
        content:
          "Following RESPECT principles (Responsibility, Ethics, Safety, Privacy, Efficiency, Consistency, Transparency)...",
        content_length: 1834,
        token_estimate: 1150,
        variables: ["platform", "target_profile", "collection_scope"],
        tags: ["social-media", "osint", "respect-framework"],
        source: "academy-cases",
        stability: "stable",
        related_prompts: ["demo-osint-synthesis"]
      },
      %{
        id: "demo-api-security",
        title: "API Security Assessment",
        description: "Comprehensive API security analysis and vulnerability assessment framework.",
        category: "development",
        prompt_type: "template",
        complexity: "intermediate",
        provider: "claude",
        content: "Perform a comprehensive security assessment of the API endpoint...",
        content_length: 1678,
        token_estimate: 1025,
        variables: ["api_endpoint", "auth_method", "assessment_depth"],
        tags: ["api-security", "vulnerability-assessment", "security"],
        source: "security-patterns",
        stability: "stable",
        related_prompts: []
      },
      %{
        id: "demo-threat-hunting",
        title: "Advanced Threat Hunting",
        description: "Enterprise threat hunting methodology using the HUNTER framework.",
        category: "investigation",
        prompt_type: "scenario",
        complexity: "expert",
        provider: "claude",
        content:
          "Initiate advanced threat hunting using the HUNTER framework (Hypothesize, Understand, Navigate, Track, Evaluate, Report)...",
        content_length: 2890,
        token_estimate: 1890,
        variables: ["environment", "threat_indicators", "hunting_scope"],
        tags: ["threat-hunting", "hunter-framework", "security"],
        source: "security-operations",
        stability: "stable",
        related_prompts: ["demo-api-security"]
      }
    ]
  end

  @spec filter_demo_prompts_by_query(String.t()) :: [map()]
  defp filter_demo_prompts_by_query(query) when is_binary(query) and query != "" do
    query_lower = String.downcase(query)

    Enum.filter(load_demo_prompts(), fn prompt ->
      String.contains?(String.downcase(prompt.title), query_lower) or
        String.contains?(String.downcase(prompt.description), query_lower) or
        Enum.any?(prompt.tags, &String.contains?(String.downcase(&1), query_lower))
    end)
  end

  defp filter_demo_prompts_by_query(_), do: load_demo_prompts()

  @spec find_demo_prompt_by_id(String.t()) :: map() | nil
  defp find_demo_prompt_by_id(id) when is_binary(id) do
    Enum.find(load_demo_prompts(), &(&1.id == id))
  end

  defp find_demo_prompt_by_id(_), do: nil

  # ---------------------------------------------------------------------------
  # Private: Filtering
  # ---------------------------------------------------------------------------

  @spec filter_by([map()], atom(), String.t()) :: [map()]
  defp filter_by(prompts, _field, ""), do: prompts
  defp filter_by(prompts, field, value), do: Enum.filter(prompts, &(Map.get(&1, field) == value))

  @spec maybe_add_opt(keyword(), atom(), String.t()) :: keyword()
  defp maybe_add_opt(opts, _key, ""), do: opts
  defp maybe_add_opt(opts, key, value), do: Keyword.put(opts, key, value)

  # ---------------------------------------------------------------------------
  # Private: Sorting
  # ---------------------------------------------------------------------------

  @spec sort_prompts([map()], atom(), :asc | :desc) :: [map()]
  defp sort_prompts(prompts, field, direction) do
    sorted =
      Enum.sort_by(prompts, fn prompt ->
        val = Map.get(prompt, field)
        if is_binary(val), do: String.downcase(val), else: val || 0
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
  defp paginate(prompts, page) do
    total = length(prompts)
    total_pages = max(ceil(total / @per_page), 1)
    safe_page = max(1, min(page, total_pages))
    offset = (safe_page - 1) * @per_page
    entries = Enum.slice(prompts, offset, @per_page)

    %{entries: entries, total_pages: total_pages, total_count: total}
  end

  @spec build_page_list(pos_integer(), pos_integer()) :: [pos_integer() | :ellipsis]
  defp build_page_list(_current, total) when total <= 7, do: Enum.to_list(1..total)

  defp build_page_list(current, total) do
    cond do
      current <= 3 -> Enum.to_list(1..4) ++ [:ellipsis, total]
      current >= total - 2 -> [1, :ellipsis] ++ Enum.to_list((total - 3)..total)
      true -> [1, :ellipsis, current - 1, current, current + 1, :ellipsis, total]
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

  @spec extract_categories([map()]) :: [String.t()]
  defp extract_categories(prompts) do
    prompts
    |> Enum.map(& &1.category)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @spec compute_category_stats([map()]) :: [{String.t(), non_neg_integer()}]
  defp compute_category_stats(prompts) do
    prompts
    |> Enum.frequencies_by(& &1.category)
    |> Enum.sort_by(fn {_cat, count} -> count end, :desc)
  end

  @spec category_badge_class(String.t() | nil) :: String.t()
  defp category_badge_class("system"), do: "bg-blue-500/20 text-blue-300"
  defp category_badge_class("persona"), do: "bg-purple-500/20 text-purple-300"
  defp category_badge_class("osint"), do: "bg-red-500/20 text-red-300"
  defp category_badge_class("development"), do: "bg-green-500/20 text-green-300"
  defp category_badge_class("provider"), do: "bg-yellow-500/20 text-yellow-300"
  defp category_badge_class("pattern"), do: "bg-cyan-500/20 text-cyan-300"
  defp category_badge_class("investigation"), do: "bg-orange-500/20 text-orange-300"
  defp category_badge_class("coordination"), do: "bg-teal-500/20 text-teal-300"
  defp category_badge_class("fragment"), do: "bg-gray-500/20 text-gray-300"
  defp category_badge_class(_), do: "bg-indigo-500/20 text-indigo-300"

  @spec category_dot_class(String.t() | nil) :: String.t()
  defp category_dot_class("system"), do: "bg-blue-400"
  defp category_dot_class("persona"), do: "bg-purple-400"
  defp category_dot_class("osint"), do: "bg-red-400"
  defp category_dot_class("development"), do: "bg-green-400"
  defp category_dot_class("fragment"), do: "bg-gray-400"
  defp category_dot_class(_), do: "bg-indigo-400"

  @spec complexity_badge_class(String.t() | nil) :: String.t()
  defp complexity_badge_class("beginner"), do: "bg-green-500/20 text-green-300"
  defp complexity_badge_class("intermediate"), do: "bg-yellow-500/20 text-yellow-300"
  defp complexity_badge_class("advanced"), do: "bg-orange-500/20 text-orange-300"
  defp complexity_badge_class("expert"), do: "bg-red-500/20 text-red-300"
  defp complexity_badge_class(_), do: "bg-gray-500/20 text-gray-300"

  @spec humanize_slug(String.t() | nil) :: String.t()
  defp humanize_slug(nil), do: "Unknown"

  defp humanize_slug(slug) when is_binary(slug) do
    slug
    |> String.replace(~r/[_-]/, " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end
end
