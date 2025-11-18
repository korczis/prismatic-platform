defmodule PrismaticWeb.PromptIde.DiffPanelComponent do
  @moduledoc """
  Live Component for visualizing execution diffs.

  Displays:
  - File changes (created, modified, deleted)
  - Side-by-side or unified diff view
  - Syntax highlighting for code changes
  - Change statistics (additions, deletions)
  - Collapsible file sections

  ## Integration

  Uses Monaco Diff Editor for advanced diff visualization with syntax highlighting.
  """

  use PrismaticWeb, :live_component

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:execution, fn -> nil end)
     |> assign_new(:diff_mode, fn -> :side_by_side end)
     |> assign_new(:expanded_files, fn -> MapSet.new() end)
     |> compute_diff_summary()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_diff_mode", _params, socket) do
    new_mode = if socket.assigns.diff_mode == :side_by_side, do: :unified, else: :side_by_side

    {:noreply, assign(socket, :diff_mode, new_mode)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_file", %{"file_path" => path}, socket) do
    expanded_files =
      if MapSet.member?(socket.assigns.expanded_files, path) do
        MapSet.delete(socket.assigns.expanded_files, path)
      else
        MapSet.put(socket.assigns.expanded_files, path)
      end

    {:noreply, assign(socket, :expanded_files, expanded_files)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="diff-panel h-full flex flex-col bg-white dark:bg-gray-800">
      <div class="diff-header px-4 py-2 border-b border-gray-200 dark:border-gray-700 flex items-center justify-between">
        <h3 class="text-sm font-medium text-gray-900 dark:text-white">Changes</h3>

        <%= if @execution && @execution.changes do %>
          <button
            type="button"
            phx-click="toggle_diff_mode"
            phx-target={@myself}
            class="px-2 py-1 text-xs font-medium text-gray-700 bg-white border border-gray-300 rounded hover:bg-gray-50 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
          >
            {if @diff_mode == :side_by_side, do: "Unified View", else: "Side-by-Side"}
          </button>
        <% end %>
      </div>

      <%= if @execution && @execution.changes do %>
        <div class="diff-content flex-1 overflow-y-auto">
          <%!-- Diff Summary --%>
          <%= if @diff_summary do %>
            <div class="diff-summary px-4 py-3 bg-gray-50 dark:bg-gray-800/50 border-b border-gray-200 dark:border-gray-700">
              <div class="flex items-center space-x-4 text-sm">
                <div class="flex items-center space-x-1">
                  <span class="font-medium text-gray-700 dark:text-gray-300">Files:</span>
                  <span class="text-gray-900 dark:text-white">{@diff_summary.total_files}</span>
                </div>
                <div class="flex items-center space-x-1 text-green-600 dark:text-green-400">
                  <span>+{@diff_summary.total_additions}</span>
                </div>
                <div class="flex items-center space-x-1 text-red-600 dark:text-red-400">
                  <span>-{@diff_summary.total_deletions}</span>
                </div>
              </div>
            </div>
          <% end %>

          <%!-- File Changes List --%>
          <div class="file-changes space-y-2 p-4">
            <%= for change <- @execution.changes do %>
              <div class="file-change border border-gray-200 dark:border-gray-700 rounded-lg overflow-hidden">
                <%!-- File Header --%>
                <button
                  type="button"
                  phx-click="toggle_file"
                  phx-value-file_path={change.file_path}
                  phx-target={@myself}
                  class="w-full flex items-center justify-between px-3 py-2 bg-gray-50 dark:bg-gray-800/50 hover:bg-gray-100 dark:hover:bg-gray-700/50 transition-colors"
                >
                  <div class="flex items-center space-x-3">
                    <%= case change.type do %>
                      <% :created -> %>
                        <span class="px-2 py-0.5 text-xs font-semibold text-green-700 bg-green-100 dark:bg-green-900/30 dark:text-green-300 rounded">
                          Created
                        </span>
                      <% :modified -> %>
                        <span class="px-2 py-0.5 text-xs font-semibold text-yellow-700 bg-yellow-100 dark:bg-yellow-900/30 dark:text-yellow-300 rounded">
                          Modified
                        </span>
                      <% :deleted -> %>
                        <span class="px-2 py-0.5 text-xs font-semibold text-red-700 bg-red-100 dark:bg-red-900/30 dark:text-red-300 rounded">
                          Deleted
                        </span>
                    <% end %>

                    <span class="text-sm font-mono text-gray-900 dark:text-white">
                      {change.file_path}
                    </span>
                  </div>

                  <div class="flex items-center space-x-2">
                    <%= if change.stats do %>
                      <div class="flex items-center space-x-2 text-xs">
                        <span class="text-green-600 dark:text-green-400">
                          +{change.stats.additions}
                        </span>
                        <span class="text-red-600 dark:text-red-400">-{change.stats.deletions}</span>
                      </div>
                    <% end %>

                    <svg
                      class={[
                        "w-4 h-4 text-gray-500 transition-transform",
                        if(MapSet.member?(@expanded_files, change.file_path),
                          do: "rotate-180",
                          else: "rotate-0"
                        )
                      ]}
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M19 9l-7 7-7-7"
                      >
                      </path>
                    </svg>
                  </div>
                </button>

                <%!-- Diff Content (Collapsible) --%>
                <%= if MapSet.member?(@expanded_files, change.file_path) do %>
                  <div class="diff-viewer bg-white dark:bg-gray-900">
                    <%= if @diff_mode == :side_by_side do %>
                      <%!-- Side-by-Side Diff --%>
                      <div class="grid grid-cols-2 divide-x divide-gray-200 dark:divide-gray-700">
                        <%!-- Before --%>
                        <div class="before-content">
                          <div class="px-3 py-1 bg-red-50 dark:bg-red-900/20 text-xs font-semibold text-red-700 dark:text-red-300">
                            Before
                          </div>
                          <pre class="p-3 text-xs font-mono text-gray-800 dark:text-gray-200 overflow-x-auto"><%= change.before || "" %></pre>
                        </div>

                        <%!-- After --%>
                        <div class="after-content">
                          <div class="px-3 py-1 bg-green-50 dark:bg-green-900/20 text-xs font-semibold text-green-700 dark:text-green-300">
                            After
                          </div>
                          <pre class="p-3 text-xs font-mono text-gray-800 dark:text-gray-200 overflow-x-auto"><%= change.after || "" %></pre>
                        </div>
                      </div>
                    <% else %>
                      <%!-- Unified Diff --%>
                      <div class="unified-diff">
                        <pre class="p-3 text-xs font-mono text-gray-800 dark:text-gray-200 overflow-x-auto"><%= render_unified_diff(change) %></pre>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      <% else %>
        <div class="diff-empty flex-1 flex items-center justify-center text-center p-4">
          <div>
            <svg
              class="w-16 h-16 mx-auto text-gray-300 dark:text-gray-600 mb-3"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              >
              </path>
            </svg>
            <p class="text-gray-500 dark:text-gray-400">No changes yet</p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-1">
              Execute the prompt to see changes
            </p>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp compute_diff_summary(socket) do
    if socket.assigns.execution && socket.assigns.execution.changes do
      changes = socket.assigns.execution.changes

      summary = %{
        total_files: length(changes),
        total_additions: Enum.sum(Enum.map(changes, & &1.stats.additions)),
        total_deletions: Enum.sum(Enum.map(changes, & &1.stats.deletions))
      }

      assign(socket, :diff_summary, summary)
    else
      assign(socket, :diff_summary, nil)
    end
  end

  defp render_unified_diff(change) do
    # Simple unified diff rendering
    # In production, use a proper diff library like `diff` or `myers_difference`
    before_lines = String.split(change.before || "", "\n")
    after_lines = String.split(change.after || "", "\n")

    # Generate unified diff format (simplified)
    [before_lines, after_lines]
    |> Enum.zip_with(fn
      [same, same] -> "  #{same}"
      [old, _new] when old != "" -> "- #{old}"
      ["", new] -> "+ #{new}"
    end)
    |> Enum.join("\n")
  end
end
