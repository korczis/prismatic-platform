defmodule PrismaticWeb.DD.Cases.Components.Overview.InvestigationNotes do
  @moduledoc """
  Sidebar "Investigation Notes" panel inside the overview tab —
  toggles between an Edit form (gated on `@editing_notes`) and a
  read-only markdown render (or empty-state prompt) of `@notes`.

  Three event handlers fire from this component (handled by the
  parent LiveView's EventHandlers dispatcher):

    * `phx-click="edit_notes"`          (Edit button — enters edit mode)
    * `phx-submit="save_notes"`         (form — persists notes)
    * `phx-click="cancel_notes"`        (Cancel button — exits without saving)

  First stateful function-component target — two attrs.

  Extracted from `PrismaticWeb.DD.CasesLiveNew.overview_tab/1`
  (Phase 11 / M5M Task 2).
  """

  use PrismaticWeb, :html

  import PrismaticWeb.DD.Cases.Helpers.MarkdownRenderer, only: [render_markdown_safe: 1]

  attr :editing_notes, :boolean, required: true
  attr :notes, :string, required: true

  def investigation_notes(assigns) do
    ~H"""
    <div class="bg-gray-950 rounded-lg p-3 sm:p-5 border border-white/5">
      <div class="flex items-center justify-between mb-3">
        <h3 class="text-sm font-semibold text-white">Investigation Notes</h3>
        <%= if not @editing_notes do %>
          <button phx-click="edit_notes" class="text-xs text-blue-400 hover:underline hover:text-blue-300">Edit</button>
        <% end %>
      </div>
      <%= if @editing_notes do %>
        <form phx-submit="save_notes">
          <textarea
            name="notes"
            rows="6"
            class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm"
          >{@notes}</textarea>
          <div class="mt-2 flex justify-end gap-2">
            <button type="button" phx-click="cancel_notes" class="px-3 py-1.5 text-sm text-gray-400">
              Cancel
            </button>
            <button type="submit" class="px-3 py-1.5 text-sm bg-blue-600 text-white rounded-lg hover:bg-blue-700">
              Save Notes
            </button>
          </div>
        </form>
      <% else %>
        <%= if @notes != "" do %>
          <div class="prose prose-invert prose-sm max-w-none
                      prose-headings:text-white prose-p:text-gray-300 prose-a:text-blue-400
                      prose-strong:text-white prose-code:text-emerald-400
                      prose-li:text-gray-300 prose-blockquote:border-blue-500 prose-blockquote:text-gray-400">
            {render_markdown_safe(@notes)}
          </div>
        <% else %>
          <div class="text-center py-6">
            <svg
              class="mx-auto h-8 w-8 text-gray-500"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z"
              />
            </svg>
            <p class="mt-2 text-sm text-gray-500">
              No notes yet. Click Edit to add investigation notes.
            </p>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end
end
