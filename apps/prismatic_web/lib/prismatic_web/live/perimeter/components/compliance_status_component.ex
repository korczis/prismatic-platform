defmodule PrismaticWeb.Perimeter.Components.ComplianceStatusComponent do
  @moduledoc """
  Compliance Status Display Component.

  Displays compliance framework status for:
  - NIS2 Directive (EU 2022/2555)
  - ZKB 264/2025 Sb. (Czech Cybersecurity Act)

  Shows:
  - Compliance score with progress bar
  - Requirements met/total
  - Critical gaps count
  - Next review date
  - Compliant/Non-Compliant status badge

  ## Usage

      <.live_component
        module={ComplianceStatusComponent}
        id="compliance-status"
        compliance={@compliance_status}
      />

  ## Required Assigns

  - `compliance` - Map with `:nis2` and `:zkb_264_2025` compliance data
  """
  use PrismaticWeb, :live_component

  @impl true
  def render(assigns) do
    ~H"""
    <div class="bg-gray-800 rounded-lg shadow-lg p-6 border border-gray-700 h-full">
      <h3 class="text-lg font-semibold text-white mb-6">Compliance Status</h3>

      <%= if @compliance do %>
        <div class="space-y-6">
          <!-- NIS2 Directive -->
          <div class="bg-gray-700/50 rounded-lg p-4">
            <div class="flex items-center justify-between mb-3">
              <div>
                <h4 class="text-white font-medium">NIS2 Directive</h4>
                <p class="text-gray-400 text-xs">EU 2022/2555</p>
              </div>
              <%= if @compliance.nis2.compliant do %>
                <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-green-100 text-green-800 bg-green-500/10 text-green-300">
                  Compliant
                </span>
              <% else %>
                <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-red-100 text-red-800 bg-red-500/10 text-red-300">
                  Non-Compliant
                </span>
              <% end %>
            </div>
            
    <!-- Score Progress Bar -->
            <div class="mb-3">
              <div class="flex items-center justify-between mb-1">
                <span class="text-gray-400 text-sm">Compliance Score</span>
                <span class="text-white font-medium">{@compliance.nis2.score}%</span>
              </div>
              <div class="w-full bg-gray-600 rounded-full h-2">
                <div
                  class={"h-2 rounded-full #{progress_color(@compliance.nis2.score)}"}
                  style={"width: #{@compliance.nis2.score}%"}
                >
                </div>
              </div>
            </div>
            
    <!-- Metrics -->
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2 text-center">
              <div>
                <p class="text-lg font-bold text-white">
                  {@compliance.nis2.requirements_met}/{@compliance.nis2.requirements_total}
                </p>
                <p class="text-xs text-gray-400">Requirements</p>
              </div>
              <div>
                <p class={"text-lg font-bold #{if @compliance.nis2.critical_gaps > 0, do: "text-red-400", else: "text-green-400"}"}>
                  {@compliance.nis2.critical_gaps}
                </p>
                <p class="text-xs text-gray-400">Critical Gaps</p>
              </div>
              <div>
                <p class="text-lg font-bold text-blue-400">{days_until(Map.get(@compliance.nis2, :next_review))}d</p>
                <p class="text-xs text-gray-400">Next Review</p>
              </div>
            </div>
          </div>
          
    <!-- ZKB 264/2025 -->
          <div class="bg-gray-700/50 rounded-lg p-4">
            <div class="flex items-center justify-between mb-3">
              <div>
                <h4 class="text-white font-medium">ZKB 264/2025 Sb.</h4>
                <p class="text-gray-400 text-xs">Czech Cybersecurity Act</p>
              </div>
              <%= if @compliance.zkb_264_2025.compliant do %>
                <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-green-100 text-green-800 bg-green-500/10 text-green-300">
                  Compliant
                </span>
              <% else %>
                <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-red-100 text-red-800 bg-red-500/10 text-red-300">
                  Non-Compliant
                </span>
              <% end %>
            </div>
            
    <!-- Score Progress Bar -->
            <div class="mb-3">
              <div class="flex items-center justify-between mb-1">
                <span class="text-gray-400 text-sm">Compliance Score</span>
                <span class="text-white font-medium">{@compliance.zkb_264_2025.score}%</span>
              </div>
              <div class="w-full bg-gray-600 rounded-full h-2">
                <div
                  class={"h-2 rounded-full #{progress_color(@compliance.zkb_264_2025.score)}"}
                  style={"width: #{@compliance.zkb_264_2025.score}%"}
                >
                </div>
              </div>
            </div>
            
    <!-- Metrics -->
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2 text-center">
              <div>
                <p class="text-lg font-bold text-white">
                  {@compliance.zkb_264_2025.requirements_met}/{@compliance.zkb_264_2025.requirements_total}
                </p>
                <p class="text-xs text-gray-400">Requirements</p>
              </div>
              <div>
                <p class={"text-lg font-bold #{if @compliance.zkb_264_2025.critical_gaps > 0, do: "text-red-400", else: "text-green-400"}"}>
                  {@compliance.zkb_264_2025.critical_gaps}
                </p>
                <p class="text-xs text-gray-400">Critical Gaps</p>
              </div>
              <div>
                <p class="text-lg font-bold text-blue-400">
                  {days_until(Map.get(@compliance.zkb_264_2025, :next_review))}d
                </p>
                <p class="text-xs text-gray-400">Next Review</p>
              </div>
            </div>
          </div>
        </div>
        
    <!-- View Details Link -->
        <div class="mt-4 pt-4 border-t border-gray-700">
          <button
            phx-click="view_details"
            phx-value-type="compliance"
            class="w-full text-center text-blue-400 hover:text-blue-300 text-sm"
          >
            View detailed compliance assessment
          </button>
        </div>
      <% else %>
        <div class="text-center text-gray-400 py-8">
          <p>No compliance data available</p>
        </div>
      <% end %>
    </div>
    """
  end

  defp progress_color(score) when score >= 85, do: "bg-green-500"
  defp progress_color(score) when score >= 70, do: "bg-blue-500"
  defp progress_color(score) when score >= 50, do: "bg-yellow-500"
  defp progress_color(_), do: "bg-red-500"

  defp days_until(nil), do: "N/A"

  defp days_until(date) do
    Date.diff(date, Date.utc_today())
  end
end
