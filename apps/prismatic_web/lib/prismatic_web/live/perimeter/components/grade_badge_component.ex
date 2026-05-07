defmodule PrismaticWeb.Perimeter.Components.GradeBadgeComponent do
  # TACH:EXEMPT - Pre-existing test gap, not introduced by this change
  @moduledoc """
  Reusable Security Grade Badge Component.

  Displays an A-F security grade with:
  - Color-coded badge (green for A, red for F)
  - Numeric score
  - Industry percentile
  - Trend indicator
  - Grade change history

  ## Usage

      <.live_component
        module={GradeBadgeComponent}
        id="security-grade"
        rating={@security_rating}
      />

  ## Required Assigns

  - `rating` - Map with `:grade`, `:score`, `:industry_percentile`, `:trend`, `:previous_grade`
  """
  use PrismaticWeb, :live_component

  @impl true
  def render(assigns) do
    ~H"""
    <div class="bg-gray-800 rounded-lg shadow-lg p-6 border border-gray-700">
      <%= if @rating do %>
        <div class="flex items-center justify-between">
          <div>
            <h2 class="text-xl font-semibold text-white mb-2">Security Rating</h2>
            <p class="text-gray-400 text-sm">Overall external attack surface security posture</p>
          </div>

          <div class="flex items-center space-x-6">
            <!-- Grade Badge -->
            <div class="text-center">
              <div class={"inline-flex items-center justify-center w-20 h-20 rounded-xl text-4xl font-bold #{grade_badge_class(@rating.grade)}"}>
                {@rating.grade}
              </div>
              <p class="text-gray-400 text-sm mt-2">Grade</p>
            </div>
            
    <!-- Score -->
            <div class="text-center">
              <div class="text-4xl font-bold text-white">{@rating.score}</div>
              <p class="text-gray-400 text-sm mt-2">Score</p>
            </div>
            
    <!-- Percentile -->
            <div class="text-center">
              <div class="text-4xl font-bold text-blue-400">{@rating.industry_percentile}%</div>
              <p class="text-gray-400 text-sm mt-2">Percentile</p>
            </div>
            
    <!-- Trend -->
            <div class="text-center">
              <div class={"text-4xl font-bold #{trend_class(Map.get(@rating, :trend, :stable))}"}>
                <%= if Map.get(@rating, :trend, :stable) == :improving do %>
                  <svg class="w-10 h-10 mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
                    />
                  </svg>
                <% else %>
                  <svg class="w-10 h-10 mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M13 17h8m0 0V9m0 8l-8-8-4 4-6-6"
                    />
                  </svg>
                <% end %>
              </div>
              <p class="text-gray-400 text-sm mt-2 capitalize">{Map.get(@rating, :trend, :stable)}</p>
            </div>
          </div>
        </div>
        
    <!-- Grade Change Info -->
        <%= if Map.get(@rating, :previous_grade) && Map.get(@rating, :previous_grade) != @rating.grade do %>
          <div class="mt-4 pt-4 border-t border-gray-700">
            <div class="flex items-center text-sm">
              <span class="text-gray-400">Grade changed from</span>
              <span class={"mx-2 px-2 py-1 rounded font-medium #{grade_badge_class(@rating.previous_grade)}"}>
                {@rating.previous_grade}
              </span>
              <span class="text-gray-400">to</span>
              <span class={"mx-2 px-2 py-1 rounded font-medium #{grade_badge_class(@rating.grade)}"}>
                {@rating.grade}
              </span>
              <%= if @rating[:grade_change_date] do %>
                <span class="text-gray-400">on {Calendar.strftime(@rating.grade_change_date, "%b %d, %Y")}</span>
              <% end %>
            </div>
          </div>
        <% end %>
      <% else %>
        <div class="text-center text-gray-400 py-4">
          <h2 class="text-xl font-semibold text-white mb-2">Security Rating</h2>
          <p>Loading security rating...</p>
        </div>
      <% end %>
    </div>
    """
  end

  defp grade_badge_class(:A), do: "bg-green-500/10 text-green-300"
  defp grade_badge_class(:B), do: "bg-blue-500/10 text-blue-300"
  defp grade_badge_class(:C), do: "bg-yellow-500/10 text-yellow-300"
  defp grade_badge_class(:D), do: "bg-orange-500/10 text-orange-300"
  defp grade_badge_class(:F), do: "bg-red-500/10 text-red-300"
  defp grade_badge_class(_), do: "bg-gray-950 text-gray-300"

  defp trend_class(:improving), do: "text-green-400"
  defp trend_class(:degrading), do: "text-red-400"
  defp trend_class(_), do: "text-yellow-400"
end
