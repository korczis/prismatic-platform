defmodule PrismaticWeb.DD.Cases.Components.List.EmptyState do
  @moduledoc """
  List-view empty state — shown when `@cases` is empty in the
  default cases list. Pure static markup: an icon, headline,
  one-line description, and a "Create First Case" CTA navigating
  to `/hub/dd/cases/new`.

  Zero attrs — caller still owns the `<%= if Enum.empty?(@cases) do %>`
  toggle. Component is pure markup, easy to render anywhere a
  cases-empty-state is needed.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.render/1` (default
  list view; Phase 12 / M5M Task 4).
  """

  use PrismaticWeb, :html

  def cases_empty_state(assigns) do
    ~H"""
    <div class="bg-gray-800/50 border border-gray-700 rounded-lg shadow p-12 text-center">
      <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path
          stroke-linecap="round"
          stroke-linejoin="round"
          stroke-width="2"
          d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
        />
      </svg>
      <h3 class="mt-4 text-lg font-medium text-white">No cases</h3>
      <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
        Create your first investigation case to organize entities, relationships, and evidence.
      </p>
      <.link
        navigate={~p"/hub/dd/cases/new"}
        class="mt-6 inline-flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 font-medium text-sm"
      >
        <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
        </svg>
        Create First Case
      </.link>
    </div>
    """
  end
end
