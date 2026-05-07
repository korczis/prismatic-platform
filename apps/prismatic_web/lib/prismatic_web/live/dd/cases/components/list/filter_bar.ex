defmodule PrismaticWeb.DD.Cases.Components.List.FilterBar do
  @moduledoc """
  List-view filter + search bar — a status `<select>` (All / Draft /
  Active / Review / Closed) and a debounced search `<input>`.

  Two scalar attrs:
    `:filter_status` — atom or nil; drives the `selected={...}`
                       attribute on each `<option>`
    `:search_query`  — string; bound as the search input's `value`

  Emits:
    `phx-change="filter_status"` (on select)
    `phx-change="search_cases"`  (on the form wrapping the input;
                                  paired with `phx-debounce="300"`)

  Pure presentational — zero helpers, zero conditionals.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.render/1` (default
  list view; Phase 12 / M5M Task 5).
  """

  use PrismaticWeb, :html

  attr :filter_status, :atom, default: nil
  attr :search_query, :string, required: true

  def cases_filter_bar(assigns) do
    ~H"""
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
    """
  end
end
