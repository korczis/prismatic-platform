defmodule PrismaticWeb.AcademyComponents do
  @moduledoc """
  Academy-specific LiveView components with unified design system.

  These components ensure consistent UI/UX across all Academy interfaces,
  following platform design standards while providing rich interactivity
  and information density.

  ## Design Principles

  - **Consistent with Platform**: Uses same design tokens as agent registry
  - **Information Dense**: Maximum information with minimal cognitive load
  - **Highly Interactive**: Alpine.js integration for smooth interactions
  - **Interconnected**: Built-in cross-referencing and navigation
  - **Accessible**: Full accessibility compliance
  """

  use Phoenix.Component
  use PrismaticWeb, :verified_routes

  import PrismaticWeb.CoreComponents

  alias Phoenix.LiveView.JS

  attr :topics, :list, required: true
  attr :search_query, :string, default: ""
  attr :selected_filters, :map, default: %{}
  attr :pagination, :map, default: %{}
  attr :view_mode, :string, default: "grid"
  attr :interconnections, :boolean, default: true

  def topic_grid(assigns) do
    ~H"""
    <div class="academy-topic-grid" data-view-mode={@view_mode}>
      <!-- Grid View -->
      <%= if @view_mode == "grid" do %>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          <%= for topic <- @topics do %>
            <.topic_card
              topic={topic}
              search_query={@search_query}
              interconnections={@interconnections}
            />
          <% end %>
        </div>
      <% end %>
      
    <!-- List View -->
      <%= if @view_mode == "list" do %>
        <div class="space-y-4">
          <%= for topic <- @topics do %>
            <.topic_list_item
              topic={topic}
              search_query={@search_query}
              interconnections={@interconnections}
            />
          <% end %>
        </div>
      <% end %>
      
    <!-- Table View -->
      <%= if @view_mode == "table" do %>
        <.topic_table
          topics={@topics}
          search_query={@search_query}
        />
      <% end %>
    </div>
    """
  end

  attr :topic, :map, required: true
  attr :search_query, :string, default: ""
  attr :interconnections, :boolean, default: true

  defp topic_card(assigns) do
    ~H"""
    <div
      class="bg-white/[0.03] rounded-lg shadow hover:shadow-lg transition-all duration-300 flex flex-col group hover:bg-white/[0.05]"
      x-data="{ showInterconnections: false }"
      @mouseenter="showInterconnections = true"
      @mouseleave="showInterconnections = false"
    >
      <!-- Header with Difficulty and Category -->
      <div class="p-6 flex-1">
        <div class="flex items-center justify-between mb-3">
          <div class="flex items-center gap-2">
            <.difficulty_badge difficulty={@topic.difficulty} />
            <.category_badge category={@topic.category} />
          </div>
          <.estimated_duration duration={@topic.estimated_duration} />
        </div>
        
    <!-- Title with Search Highlighting -->
        <h3 class="text-lg font-semibold text-white mb-2 group-hover:text-blue-300 transition-colors">
          <.highlight_search text={@topic.title} query={@search_query} />
        </h3>
        
    <!-- Description -->
        <p class="text-sm text-gray-400 mb-4 line-clamp-3">
          <.highlight_search text={@topic.description} query={@search_query} />
        </p>
        
    <!-- Learning Objectives Preview -->
        <%= if Map.has_key?(@topic, :learning_objectives) && length(@topic.learning_objectives) > 0 do %>
          <div class="mb-4">
            <h4 class="text-xs font-medium text-gray-400 uppercase tracking-wider mb-2">
              Learning Objectives
            </h4>
            <ul class="text-sm text-gray-300 space-y-1">
              <%= for objective <- Enum.take(@topic.learning_objectives, 2) do %>
                <li class="flex items-start gap-2">
                  <div class="w-1.5 h-1.5 bg-blue-400 rounded-full mt-2 flex-shrink-0"></div>
                  <span class="line-clamp-1">{objective}</span>
                </li>
              <% end %>
              <%= if length(@topic.learning_objectives) > 2 do %>
                <li class="text-xs text-gray-500">
                  +{length(@topic.learning_objectives) - 2} more objectives
                </li>
              <% end %>
            </ul>
          </div>
        <% end %>
        
    <!-- Tags -->
        <div class="flex flex-wrap gap-1.5 mb-4">
          <%= for tag <- Enum.take(@topic.tags || [], 4) do %>
            <span class="px-2 py-0.5 text-xs rounded-full bg-blue-500/10 text-blue-300 hover:bg-blue-500/20 transition-colors cursor-pointer">
              {tag}
            </span>
          <% end %>
          <%= if length(@topic.tags || []) > 4 do %>
            <span class="px-2 py-0.5 text-xs rounded-full bg-gray-500/10 text-gray-400">
              +{length(@topic.tags) - 4}
            </span>
          <% end %>
        </div>
        
    <!-- Interconnections Preview -->
        <%= if @interconnections && Map.has_key?(@topic, :interconnections) do %>
          <div
            class="transition-all duration-300 overflow-hidden"
            x-show="showInterconnections"
            x-transition:enter="transition ease-out duration-200"
            x-transition:enter-start="opacity-0 max-h-0"
            x-transition:enter-end="opacity-100 max-h-32"
            x-transition:leave="transition ease-in duration-150"
            x-transition:leave-start="opacity-100 max-h-32"
            x-transition:leave-end="opacity-0 max-h-0"
          >
            <.interconnections_preview interconnections={@topic.interconnections} />
          </div>
        <% end %>
      </div>
      
    <!-- Action Footer -->
      <div class="px-6 pb-6">
        <div class="flex items-center gap-3">
          <.link
            navigate={~p"/academy/topics/#{@topic.slug}"}
            class="flex-1 inline-flex items-center justify-center gap-2 px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 transition-colors"
          >
            <.icon name="hero-play" class="w-4 h-4" /> Start Learning
          </.link>

          <button
            class="p-2 text-gray-400 hover:text-white hover:bg-white/[0.05] rounded-lg transition-colors"
            title="Bookmark topic"
          >
            <.icon name="hero-bookmark" class="w-4 h-4" />
          </button>

          <button
            class="p-2 text-gray-400 hover:text-white hover:bg-white/[0.05] rounded-lg transition-colors"
            title="Share topic"
          >
            <.icon name="hero-share" class="w-4 h-4" />
          </button>
        </div>
        
    <!-- Progress Bar (if user has started) -->
        <%= if assigns[:user_progress] && @user_progress[@topic.slug] do %>
          <div class="mt-3">
            <.progress_bar
              progress={@user_progress[@topic.slug]}
              size="sm"
              color="blue"
            />
            <div class="flex items-center justify-between mt-1">
              <span class="text-xs text-gray-400">Progress</span>
              <span class="text-xs text-gray-300">
                {round(@user_progress[@topic.slug] * 100)}%
              </span>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  attr :topic, :map, required: true
  attr :search_query, :string, default: ""
  attr :interconnections, :boolean, default: true

  defp topic_list_item(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg p-4 flex items-center gap-4 hover:bg-white/[0.05] transition-all duration-300 group">
      <div class="flex-1 min-w-0">
        <div class="flex items-center gap-2 mb-1">
          <.difficulty_badge difficulty={@topic.difficulty} />
          <.category_badge category={@topic.category} />
        </div>
        <h3 class="text-base font-semibold text-white group-hover:text-blue-300 transition-colors truncate">
          <.highlight_search text={@topic.title} query={@search_query} />
        </h3>
        <p class="text-sm text-gray-400 line-clamp-1 mt-0.5">
          <.highlight_search text={@topic.description} query={@search_query} />
        </p>
      </div>
      <div class="flex items-center gap-3 flex-shrink-0">
        <.estimated_duration duration={@topic.estimated_duration} />
        <.link
          navigate={~p"/academy/topics/#{@topic.slug}"}
          class="inline-flex items-center gap-1 px-3 py-1.5 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 transition-colors"
        >
          <.icon name="hero-play" class="w-3.5 h-3.5" /> Start
        </.link>
      </div>
    </div>
    """
  end

  attr :topics, :list, required: true
  attr :search_query, :string, default: ""

  defp topic_table(assigns) do
    ~H"""
    <div class="overflow-x-auto">
      <table class="w-full text-sm text-left text-gray-300">
        <thead class="text-xs text-gray-400 uppercase bg-white/[0.03] border-b border-white/[0.05]">
          <tr>
            <th scope="col" class="px-6 py-3">Topic</th>
            <th scope="col" class="px-6 py-3">Category</th>
            <th scope="col" class="px-6 py-3">Difficulty</th>
            <th scope="col" class="px-6 py-3">Duration</th>
            <th scope="col" class="px-6 py-3"></th>
          </tr>
        </thead>
        <tbody>
          <%= for topic <- @topics do %>
            <tr class="border-b border-white/[0.05] hover:bg-white/[0.03] transition-colors">
              <td class="px-6 py-4 font-medium text-white">
                <.highlight_search text={topic.title} query={@search_query} />
              </td>
              <td class="px-6 py-4">
                <.category_badge category={topic.category} />
              </td>
              <td class="px-6 py-4">
                <.difficulty_badge difficulty={topic.difficulty} />
              </td>
              <td class="px-6 py-4">
                <.estimated_duration duration={topic.estimated_duration} />
              </td>
              <td class="px-6 py-4">
                <.link
                  navigate={~p"/academy/topics/#{topic.slug}"}
                  class="inline-flex items-center gap-1 px-3 py-1.5 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 transition-colors"
                >
                  <.icon name="hero-play" class="w-3.5 h-3.5" /> Start
                </.link>
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  attr :difficulty, :atom, required: true

  defp difficulty_badge(assigns) do
    ~H"""
    <span class={[
      "px-2 py-0.5 text-xs font-medium rounded",
      case @difficulty do
        :beginner -> "bg-green-500/10 text-green-300 border border-green-500/20"
        :intermediate -> "bg-yellow-500/10 text-yellow-300 border border-yellow-500/20"
        :advanced -> "bg-red-500/10 text-red-300 border border-red-500/20"
        _ -> "bg-gray-500/10 text-gray-300 border border-gray-500/20"
      end
    ]}>
      {String.capitalize(to_string(@difficulty))}
    </span>
    """
  end

  attr :category, :atom, required: true

  defp category_badge(assigns) do
    ~H"""
    <span class={[
      "px-2 py-0.5 text-xs font-medium rounded",
      case @category do
        :osint -> "bg-purple-500/10 text-purple-300 border border-purple-500/20"
        :security -> "bg-red-500/10 text-red-300 border border-red-500/20"
        :engineering -> "bg-blue-500/10 text-blue-300 border border-blue-500/20"
        :ai -> "bg-indigo-500/10 text-indigo-300 border border-indigo-500/20"
        :compliance -> "bg-green-500/10 text-green-300 border border-green-500/20"
        :formal_methods -> "bg-orange-500/10 text-orange-300 border border-orange-500/20"
        _ -> "bg-gray-500/10 text-gray-300 border border-gray-500/20"
      end
    ]}>
      {format_category(@category)}
    </span>
    """
  end

  attr :duration, :integer, required: true

  defp estimated_duration(assigns) do
    ~H"""
    <div class="flex items-center gap-1.5 text-sm text-gray-400">
      <.icon name="hero-clock" class="w-4 h-4" />
      <span>{@duration} min</span>
    </div>
    """
  end

  attr :text, :string, required: true
  attr :query, :string, default: ""

  defp highlight_search(assigns) do
    ~H"""
    <%= if @query != "" do %>
      {Phoenix.HTML.raw(
        String.replace(@text, ~r/(#{Regex.escape(@query)})/i, "<mark class=\"bg-yellow-400/30 text-yellow-200\">\\1</mark>")
      )}
    <% else %>
      {@text}
    <% end %>
    """
  end

  attr :interconnections, :map, required: true

  defp interconnections_preview(assigns) do
    ~H"""
    <div class="mt-3 p-3 bg-white/[0.02] rounded-lg border border-white/[0.05]">
      <h5 class="text-xs font-medium text-gray-300 mb-2 flex items-center gap-2">
        <.icon name="hero-link" class="w-3 h-3" /> Connected Learning
      </h5>

      <div class="space-y-2">
        <%= if labs = Map.get(@interconnections, :labs) do %>
          <.interconnection_group
            type="labs"
            items={Enum.take(labs, 2)}
            icon="hero-beaker"
            color="blue"
            label="Labs"
          />
        <% end %>

        <%= if glossary = Map.get(@interconnections, :glossary) do %>
          <.interconnection_group
            type="glossary"
            items={Enum.take(glossary, 2)}
            icon="hero-book-open"
            color="green"
            label="Concepts"
          />
        <% end %>

        <%= if related = Map.get(@interconnections, :related_topics) do %>
          <.interconnection_group
            type="topics"
            items={Enum.take(related, 1)}
            icon="hero-arrow-top-right-on-square"
            color="purple"
            label="Related"
          />
        <% end %>
      </div>
    </div>
    """
  end

  attr :type, :string, required: true
  attr :items, :list, required: true
  attr :icon, :string, required: true
  attr :color, :string, required: true
  attr :label, :string, required: true

  defp interconnection_group(assigns) do
    ~H"""
    <%= if length(@items) > 0 do %>
      <div class="flex items-center gap-2">
        <.icon name={@icon} class={"w-3 h-3 text-#{@color}-400"} />
        <span class="text-xs text-gray-300">{@label}:</span>
        <div class="flex flex-wrap gap-1">
          <%= for item <- @items do %>
            <button class={[
              "text-xs px-1.5 py-0.5 rounded hover:underline transition-colors",
              "text-#{@color}-300 hover:text-#{@color}-200"
            ]}>
              {format_item_name(item)}
            </button>
          <% end %>
          <%= if length(@items) > 2 do %>
            <span class="text-xs text-gray-500">+more</span>
          <% end %>
        </div>
      </div>
    <% end %>
    """
  end

  attr :progress, :float, required: true
  attr :size, :string, default: "md"
  attr :color, :string, default: "blue"

  defp progress_bar(assigns) do
    ~H"""
    <div class={[
      "w-full bg-white/[0.08] rounded-full overflow-hidden",
      case @size do
        "sm" -> "h-1.5"
        "md" -> "h-2"
        "lg" -> "h-3"
      end
    ]}>
      <div
        class={[
          "h-full rounded-full transition-all duration-500 ease-out",
          case @color do
            "blue" -> "bg-blue-500"
            "green" -> "bg-green-500"
            "yellow" -> "bg-yellow-500"
            "red" -> "bg-red-500"
          end
        ]}
        style={"width: #{(@progress * 100)}%"}
      >
      </div>
    </div>
    """
  end

  attr :search_query, :string, default: ""
  attr :filters, :map, default: %{}
  attr :filter_options, :map, required: true
  attr :filters_expanded, :boolean, default: false
  attr :sort_by, :any, default: nil
  attr :view_mode, :string, default: "grid"

  def academy_filters(assigns) do
    ~H"""
    <div class="academy-filters mb-6" x-data="topicFilter()" x-init="filters = $wire.get('filters')">
      <!-- Search Bar -->
      <div class="flex flex-col lg:flex-row lg:items-center justify-between gap-4 mb-4">
        <div class="flex-1 max-w-md">
          <form phx-change="search" phx-submit="search">
            <div class="relative">
              <input
                type="text"
                name="search[query]"
                x-model="filters.search"
                placeholder="Search topics, tags, or content..."
                class="w-full pl-10 pr-4 py-2.5 bg-white/[0.05] border border-gray-700 rounded-lg text-white placeholder-gray-400 focus:ring-2 focus:ring-blue-500 focus:border-transparent transition-colors"
              />
              <div class="absolute inset-y-0 left-0 flex items-center pl-3">
                <.icon name="hero-magnifying-glass" class="h-4 w-4 text-gray-400" />
              </div>
              <%= if @search_query != "" do %>
                <button
                  type="button"
                  phx-click="clear_search"
                  class="absolute inset-y-0 right-0 flex items-center pr-3 text-gray-400 hover:text-white"
                >
                  <.icon name="hero-x-mark" class="h-4 w-4" />
                </button>
              <% end %>
            </div>
          </form>
        </div>
        
    <!-- Filter Toggle and View Controls -->
        <div class="flex items-center gap-3">
          <button
            phx-click="toggle_filters"
            class={[
              "flex items-center gap-2 px-3 py-2 rounded-lg transition-colors",
              if(@filters_expanded,
                do: "bg-blue-600 text-white",
                else: "bg-white/[0.05] text-gray-300 hover:text-white hover:bg-white/[0.08]"
              )
            ]}
          >
            <.icon name="hero-funnel" class="w-4 h-4" /> Filters
            <%= if has_active_filters?(@filters) do %>
              <span class="ml-1 px-1.5 py-0.5 text-xs bg-white/20 rounded-full">
                {count_active_filters(@filters)}
              </span>
            <% end %>
          </button>
          
    <!-- View Mode Toggle -->
          <div class="flex items-center bg-white/[0.05] rounded-lg p-1">
            <%= for {mode, icon} <- [{"grid", "hero-squares-2x2"}, {"list", "hero-list-bullet"}, {"table", "hero-table-cells"}] do %>
              <button
                phx-click="change_view_mode"
                phx-value-mode={mode}
                class={[
                  "p-1.5 rounded transition-colors",
                  if(assigns[:view_mode] == mode,
                    do: "bg-blue-600 text-white",
                    else: "text-gray-400 hover:text-white hover:bg-white/[0.05]"
                  )
                ]}
                title={String.capitalize(mode) <> " view"}
              >
                <.icon name={icon} class="w-4 h-4" />
              </button>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Expanded Filters -->
      <%= if @filters_expanded do %>
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4 p-4 bg-white/[0.02] rounded-lg border border-white/[0.05] fade-in-up">
          <!-- Category Filter -->
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">Category</label>
            <select
              phx-change="filter_category"
              name="category"
              x-model="filters.category"
              class="w-full appearance-none bg-white/[0.05] border border-gray-700 rounded-lg px-3 py-2 text-white text-sm focus:ring-2 focus:ring-blue-500"
            >
              <option value="all">All categories</option>
              <%= for category <- @filter_options.categories || [] do %>
                <option value={category} selected={@filters.category == category}>
                  {format_category(category)}
                </option>
              <% end %>
            </select>
          </div>
          
    <!-- Difficulty Filter -->
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">Difficulty</label>
            <select
              phx-change="filter_difficulty"
              name="difficulty"
              x-model="filters.difficulty"
              class="w-full appearance-none bg-white/[0.05] border border-gray-700 rounded-lg px-3 py-2 text-white text-sm focus:ring-2 focus:ring-blue-500"
            >
              <option value="all">All levels</option>
              <%= for difficulty <- @filter_options.difficulties || [] do %>
                <option value={difficulty} selected={@filters.difficulty == difficulty}>
                  {String.capitalize(to_string(difficulty))}
                </option>
              <% end %>
            </select>
          </div>
          
    <!-- Duration Filter -->
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">Duration</label>
            <select
              phx-change="filter_duration"
              name="duration_range"
              x-model="filters.duration"
              class="w-full appearance-none bg-white/[0.05] border border-gray-700 rounded-lg px-3 py-2 text-white text-sm focus:ring-2 focus:ring-blue-500"
            >
              <option value="all">All durations</option>
              <%= for range <- @filter_options.duration_ranges || [] do %>
                <option value={range.value} selected={@filters.duration_range == range.value}>
                  {range.label}
                </option>
              <% end %>
            </select>
          </div>
          
    <!-- Sort Options -->
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">Sort by</label>
            <select
              phx-change="sort"
              name="field"
              class="w-full appearance-none bg-white/[0.05] border border-gray-700 rounded-lg px-3 py-2 text-white text-sm focus:ring-2 focus:ring-blue-500"
            >
              <option value="">Default order</option>
              <option value="title" selected={assigns[:sort_by] == "title"}>Title</option>
              <option value="difficulty" selected={assigns[:sort_by] == "difficulty"}>Difficulty</option>
              <option value="duration" selected={assigns[:sort_by] == "duration"}>Duration</option>
              <option value="category" selected={assigns[:sort_by] == "category"}>Category</option>
            </select>
          </div>
        </div>
      <% end %>
      
    <!-- Active Filter Tags -->
      <%= if has_active_filters?(@filters) do %>
        <div class="flex flex-wrap items-center gap-2 mt-4">
          <span class="text-sm text-gray-400">Active filters:</span>

          <%= if @filters.category && @filters.category != "all" do %>
            <.filter_tag
              label={"Category: " <> format_category(@filters.category)}
              on_remove={JS.push("filter_category", value: %{category: "all"})}
            />
          <% end %>

          <%= if @filters.difficulty && @filters.difficulty != "all" do %>
            <.filter_tag
              label={"Difficulty: " <> String.capitalize(to_string(@filters.difficulty))}
              on_remove={JS.push("filter_difficulty", value: %{difficulty: "all"})}
            />
          <% end %>

          <%= if @filters.duration_range && @filters.duration_range != "all" do %>
            <.filter_tag
              label={"Duration: " <> get_duration_label(@filters.duration_range)}
              on_remove={JS.push("filter_duration", value: %{duration_range: "all"})}
            />
          <% end %>

          <button
            phx-click="clear_filters"
            class="text-sm text-blue-400 hover:text-blue-300 transition-colors"
          >
            Clear all
          </button>
        </div>
      <% end %>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :on_remove, :any, required: true

  defp filter_tag(assigns) do
    ~H"""
    <span class="inline-flex items-center gap-1.5 px-2.5 py-1 bg-blue-600/20 text-blue-300 text-sm rounded-full">
      {@label}
      <button class="hover:text-blue-200 transition-colors" phx-click={@on_remove}>
        <.icon name="hero-x-mark" class="w-3 h-3" />
      </button>
    </span>
    """
  end

  # Helper functions

  defp format_category(:osint), do: "OSINT"
  defp format_category(:ai), do: "AI & ML"
  defp format_category(:formal_methods), do: "Formal Methods"
  defp format_category(category), do: String.capitalize(to_string(category))

  defp format_item_name(item) when is_binary(item) do
    item
    |> String.replace("-", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp has_active_filters?(filters) do
    (Map.get(filters, :search) || "") != "" ||
      (Map.get(filters, :category) || "all") != "all" ||
      (Map.get(filters, :difficulty) || "all") != "all" ||
      (Map.get(filters, :duration_range) || "all") != "all"
  end

  defp count_active_filters(filters) do
    count = 0
    count = if (Map.get(filters, :search) || "") == "", do: count, else: count + 1
    count = if (Map.get(filters, :category) || "all") == "all", do: count, else: count + 1
    count = if (Map.get(filters, :difficulty) || "all") == "all", do: count, else: count + 1
    count = if (Map.get(filters, :duration_range) || "all") == "all", do: count, else: count + 1
    count
  end

  defp get_duration_label("short"), do: "Short (< 60 min)"
  defp get_duration_label("medium"), do: "Medium (60-120 min)"
  defp get_duration_label("long"), do: "Long (> 120 min)"
  defp get_duration_label(_), do: "Unknown"
end
