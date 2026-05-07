defmodule PrismaticWeb.DD.Cases.Components.EntitiesFilterBar do
  @moduledoc """
  Search input + type-filter dropdown + filtered/total counter + the
  "Add Entity" toggle button. All four event handlers
  (`search_entities`, `filter_entities`, `toggle_add_entity`) are wired
  through the EventHandlers dispatcher unchanged.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.entities_tab/1` (Phase 6).
  """

  use PrismaticWeb, :html

  attr :entity_search_query, :string, required: true
  attr :entity_filter, :atom, required: true
  attr :filtered_count, :integer, required: true
  attr :total_count, :integer, required: true

  def entities_filter_bar(assigns) do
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
            {@filtered_count} of {@total_count}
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
    """
  end
end
