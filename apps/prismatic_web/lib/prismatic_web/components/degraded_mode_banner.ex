defmodule PrismaticWeb.Components.DegradedModeBanner do
  @moduledoc """
  Function component for displaying degraded mode notifications.

  Shows a prominent banner when the platform is running in degraded mode due
  to unavailable external services (Meilisearch, KuzuDB).

  ## Usage

      # In any template
      <.degraded_mode_banner />

  ## Note

  This is a simple status banner that checks current degraded mode state.
  For real-time updates in LiveViews, subscribe to the storage topics directly.

  ## Examples

      # In a template
      <.degraded_mode_banner />
  """

  use Phoenix.Component

  require Logger

  attr :class, :string, default: ""

  @spec degraded_mode_banner(term()) :: term()
  def degraded_mode_banner(assigns) do
    # Check current degraded mode status
    status = check_degraded_status()
    assigns = assign(assigns, :status, status)

    ~H"""
    <%= if @status.show_banner do %>
      <div class={"fixed top-0 left-0 right-0 z-50 shadow-lg #{@class}"}>
        <%= if @status.is_critical do %>
          <div class="bg-red-600 text-white px-4 py-3">
            <div class="container mx-auto flex items-center gap-3">
              <svg class="w-6 h-6 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
                />
              </svg>
              <div>
                <div class="font-bold">Critical: Storage Services Unavailable</div>
                <div class="text-sm">{@status.message}</div>
              </div>
            </div>
          </div>
        <% else %>
          <div class="bg-yellow-500 text-gray-900 px-4 py-3">
            <div class="container mx-auto flex items-center gap-3">
              <svg class="w-6 h-6 flex-shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
                />
              </svg>
              <div>
                <div class="font-bold">Degraded Mode Active</div>
                <div class="text-sm">{@status.message}</div>
              </div>
            </div>
          </div>
        <% end %>
      </div>
    <% end %>
    """
  end

  # Private Functions

  defp check_degraded_status do
    status = PrismaticStorage.Failover.degraded_mode_status()

    cond do
      status.search == :degraded and status.graph == :degraded ->
        %{
          show_banner: true,
          is_critical: true,
          message: "Multiple storage services running on fallback"
        }

      status.search == :degraded or status.graph == :degraded ->
        services =
          []
          |> add_if_degraded(status.search, "Search")
          |> add_if_degraded(status.graph, "Graph")
          |> Enum.join(", ")

        %{
          show_banner: true,
          is_critical: false,
          message: "Running on fallback storage: #{services}"
        }

      true ->
        %{show_banner: false, is_critical: false, message: ""}
    end
  rescue
    _ ->
      # If failover module not available, assume healthy
      %{show_banner: false, is_critical: false, message: ""}
  end

  defp add_if_degraded(list, :degraded, service_name), do: [service_name | list]
  defp add_if_degraded(list, _status, _service_name), do: list
end
