defmodule PrismaticWeb.Components.SyncButton do
  @moduledoc """
  Sync button component with progress indicator.

  Provides a sync button that can be integrated into page headers to trigger
  synchronization processes with real-time progress tracking.

  ## Features:
  - Flowbite-styled button with loading states
  - Real-time progress bar and status updates
  - Responsive design (mobile + desktop)
  - Accessible with ARIA attributes
  - Integration with Phoenix LiveView
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  @doc """
  Renders a sync button with optional progress indicator.

  ## Examples

      <.sync_button
        syncing={@syncing}
        progress={@sync_progress}
        on_click="start_sync" />

      <.sync_button
        syncing={true}
        progress={%{percent: 45, status: "Syncing providers...", current: 450, total: 1000}}
        class="ml-4" />
  """
  attr :syncing, :boolean, default: false, doc: "whether sync is in progress"
  attr :progress, :map, default: nil, doc: "progress data (percent, status, current, total)"
  attr :on_click, :string, default: "start_sync", doc: "event name to trigger sync"
  attr :class, :string, default: "", doc: "additional CSS classes"
  attr :rest, :global, doc: "additional HTML attributes"

  @spec sync_button(term()) :: term()
  def sync_button(assigns) do
    ~H"""
    <div class={["inline-flex flex-col items-end", @class]} {@rest}>
      <button
        type="button"
        phx-click={@on_click}
        disabled={@syncing}
        class={[
          "inline-flex items-center justify-center px-4 py-2.5 text-sm font-medium text-white rounded-lg transition-all duration-200",
          @syncing && "bg-blue-400 cursor-not-allowed opacity-75",
          !@syncing &&
            "bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
        ]}
        aria-label={if @syncing, do: "Sync in progress", else: "Start synchronization"}
      >
        <.icon
          :if={!@syncing}
          name="hero-arrow-path"
          class="w-5 h-5 mr-2"
        />
        <svg
          :if={@syncing}
          class="w-5 h-5 mr-2 text-white animate-spin"
          xmlns="http://www.w3.org/2000/svg"
          fill="none"
          viewBox="0 0 24 24"
          aria-hidden="true"
        >
          <circle
            class="opacity-25"
            cx="12"
            cy="12"
            r="10"
            stroke="currentColor"
            stroke-width="4"
          >
          </circle>
          <path
            class="opacity-75"
            fill="currentColor"
            d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
          >
          </path>
        </svg>
        <span>{if @syncing, do: "Syncing...", else: "Sync"}</span>
      </button>
      
    <!-- Progress indicator (appears below button when syncing) -->
      <div
        :if={@syncing && @progress}
        class="mt-3 w-80 bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg shadow-lg p-4 animate-slide-down"
        role="status"
        aria-live="polite"
      >
        <div class="flex items-center justify-between mb-2">
          <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
            {@progress.status || "Processing..."}
          </span>
          <span class="text-sm text-gray-500 dark:text-gray-400">
            {format_progress_text(@progress)}
          </span>
        </div>
        
    <!-- Progress bar -->
        <div class="w-full bg-gray-200 rounded-full h-2.5 dark:bg-gray-700 overflow-hidden">
          <div
            class="bg-blue-600 h-2.5 rounded-full transition-all duration-300 ease-out"
            style={"width: #{@progress.percent || 0}%"}
            role="progressbar"
            aria-valuenow={@progress.percent || 0}
            aria-valuemin="0"
            aria-valuemax="100"
          >
          </div>
        </div>
        
    <!-- Detailed stats -->
        <div
          :if={@progress.current && @progress.total}
          class="mt-2 flex items-center justify-between text-xs text-gray-500 dark:text-gray-400"
        >
          <span>
            {@progress.current |> format_number()} / {@progress.total |> format_number()} items
          </span>
          <span :if={@progress.elapsed_ms}>
            {format_duration(@progress.elapsed_ms)}
          </span>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp format_progress_text(%{percent: percent}) when is_number(percent) do
    "#{Float.round(percent, 1)}%"
  end

  defp format_progress_text(%{current: current, total: total})
       when is_number(current) and is_number(total) and total > 0 do
    percent = current / total * 100
    "#{Float.round(percent, 1)}%"
  end

  defp format_progress_text(_), do: "0%"

  defp format_number(number) when number >= 1_000_000 do
    "#{Float.round(number / 1_000_000, 1)}M"
  end

  defp format_number(number) when number >= 1_000 do
    "#{Float.round(number / 1_000, 1)}K"
  end

  defp format_number(number), do: to_string(number)

  defp format_duration(ms) when ms >= 60_000 do
    minutes = div(ms, 60_000)
    seconds = div(rem(ms, 60_000), 1000)
    "#{minutes}m #{seconds}s"
  end

  defp format_duration(ms) when ms >= 1_000 do
    seconds = div(ms, 1000)
    "#{seconds}s"
  end

  defp format_duration(ms), do: "#{ms}ms"
end
