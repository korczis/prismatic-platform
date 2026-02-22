defmodule PrismaticWeb.Components.ExperimentResults do
  @moduledoc """
  Experiment Results Display Component

  Renders experiment results based on experiment type with:
  - Dynamic result visualization
  - Progress indicators and metrics
  - Recommendation lists
  - Interactive result exploration
  """
  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  attr :results, :map, required: true
  attr :experiment, :map, required: true

  def experiment_results(assigns) do
    ~H"""
    <div class="experiment-results">
      <%= case @experiment.id do %>
        <% "ai-governance-simulator" -> %>
          <.ai_governance_results results={@results} />
        <% "security-scanner" -> %>
          <.security_scanner_results results={@results} />
        <% "osint-intelligence" -> %>
          <.osint_intelligence_results results={@results} />
        <% "compliance-simulator" -> %>
          <.compliance_simulator_results results={@results} />
        <% _ -> %>
          <.generic_results results={@results} />
      <% end %>
    </div>
    """
  end

  # AI Governance Simulator Results
  defp ai_governance_results(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Compliance Score -->
      <div class="bg-gradient-to-r from-blue-900/20 to-purple-900/20 border border-blue-700/30 rounded-xl p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-bold text-white">Compliance Assessment</h3>
          <div class={"px-4 py-2 rounded-lg text-sm font-medium #{compliance_badge_class(@results.compliance_score)}"}>
            {@results.compliance_score}%
          </div>
        </div>
        
    <!-- Progress Bar -->
        <div class="w-full bg-gray-700 rounded-full h-3 mb-4">
          <div
            class={"h-3 rounded-full transition-all duration-1000 #{compliance_bar_class(@results.compliance_score)}"}
            style={"width: #{@results.compliance_score}%"}
          >
          </div>
        </div>

        <div class="grid grid-cols-2 gap-4 text-sm">
          <div>
            <span class="text-gray-400">Risk Rating:</span>
            <span class={"ml-2 font-medium #{risk_rating_class(@results.risk_rating)}"}>
              {@results.risk_rating}
            </span>
          </div>
          <div>
            <span class="text-gray-400">Framework:</span>
            <span class="text-white ml-2">{@results.framework_applied}</span>
          </div>
        </div>
      </div>
      
    <!-- Assessment Summary -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-3">Assessment Summary</h4>
        <p class="text-gray-300 text-sm">{@results.assessment_summary}</p>
        <div class="mt-4 text-sm">
          <span class="text-gray-400">Estimated Timeline:</span>
          <span class="text-blue-300 ml-2 font-medium">{@results.estimated_compliance_timeline}</span>
        </div>
      </div>
      
    <!-- Regulatory Requirements -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Regulatory Requirements</h4>
        <ul class="space-y-2">
          <%= for requirement <- @results.regulatory_requirements do %>
            <li class="flex items-center text-sm text-gray-300">
              <.icon name="hero-check-circle" class="w-4 h-4 text-green-400 mr-3 flex-shrink-0" />
              {requirement}
            </li>
          <% end %>
        </ul>
      </div>
      
    <!-- Recommendations -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Recommendations</h4>
        <ul class="space-y-2">
          <%= for {recommendation, index} <- Enum.with_index(@results.recommendations) do %>
            <li class="flex items-start text-sm text-gray-300">
              <span class="bg-blue-600 text-white text-xs rounded-full w-5 h-5 flex items-center justify-center mr-3 mt-0.5 flex-shrink-0">
                {index + 1}
              </span>
              {recommendation}
            </li>
          <% end %>
        </ul>
      </div>
      
    <!-- Next Steps -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Next Steps</h4>
        <div class="space-y-3">
          <%= for {step, index} <- Enum.with_index(@results.next_steps) do %>
            <div class="flex items-center">
              <div class="w-6 h-6 bg-gray-700 rounded-full flex items-center justify-center mr-3 flex-shrink-0">
                <span class="text-white text-xs">{index + 1}</span>
              </div>
              <span class="text-gray-300 text-sm">{step}</span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Security Scanner Results
  defp security_scanner_results(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Security Score -->
      <div class="bg-gradient-to-r from-red-900/20 to-orange-900/20 border border-red-700/30 rounded-xl p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-bold text-white">Security Assessment</h3>
          <div class={"px-4 py-2 rounded-lg text-sm font-medium #{security_score_class(@results.security_score)}"}>
            {@results.security_score}/100
          </div>
        </div>

        <div class="grid grid-cols-2 gap-4 text-sm">
          <div>
            <span class="text-gray-400">Scan Duration:</span>
            <span class="text-white ml-2">{@results.scan_duration}</span>
          </div>
          <div>
            <span class="text-gray-400">Vulnerabilities:</span>
            <span class={"ml-2 font-medium #{if @results.vulnerabilities_found == 0, do: "text-green-400", else: "text-red-400"}"}>
              {@results.vulnerabilities_found} found
            </span>
          </div>
        </div>
      </div>
      
    <!-- Vulnerabilities -->
      <%= if length(@results.vulnerabilities) > 0 do %>
        <div class="bg-white/5 border border-white/10 rounded-xl p-6">
          <h4 class="font-semibold text-white mb-4">Vulnerabilities Detected</h4>
          <div class="space-y-3">
            <%= for vuln <- @results.vulnerabilities do %>
              <div class="bg-red-900/20 border border-red-700/50 rounded-lg p-4">
                <div class="flex items-center justify-between mb-2">
                  <span class="font-medium text-white">{vuln.type}</span>
                  <span class={"px-2 py-1 rounded text-xs font-medium #{severity_badge_class(vuln.severity)}"}>
                    {vuln.severity}
                  </span>
                </div>
                <p class="text-gray-300 text-sm mb-2">{vuln.description}</p>
                <div class="text-xs text-gray-400">
                  <span class="font-medium">Location:</span> {vuln.location}
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% else %>
        <div class="bg-green-900/20 border border-green-700/50 rounded-xl p-6 text-center">
          <.icon name="hero-shield-check" class="w-12 h-12 text-green-400 mx-auto mb-3" />
          <h4 class="font-semibold text-green-300 mb-2">No Vulnerabilities Detected</h4>
          <p class="text-green-400 text-sm">Your target appears to be well-secured!</p>
        </div>
      <% end %>
      
    <!-- Compliance Status -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Compliance Status</h4>
        <div class="space-y-3">
          <%= for {standard, status} <- @results.compliance_status do %>
            <div class="flex items-center justify-between">
              <span class="text-gray-300">{standard}</span>
              <span class={"px-3 py-1 rounded-full text-xs font-medium #{compliance_status_class(status)}"}>
                {status}
              </span>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Recommendations -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Security Recommendations</h4>
        <ul class="space-y-2">
          <%= for {recommendation, index} <- Enum.with_index(@results.recommendations) do %>
            <li class="flex items-start text-sm text-gray-300">
              <span class="bg-red-600 text-white text-xs rounded-full w-5 h-5 flex items-center justify-center mr-3 mt-0.5 flex-shrink-0">
                {index + 1}
              </span>
              {recommendation}
            </li>
          <% end %>
        </ul>
      </div>
    </div>
    """
  end

  # OSINT Intelligence Results
  defp osint_intelligence_results(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Intelligence Summary -->
      <div class="bg-gradient-to-r from-emerald-900/20 to-blue-900/20 border border-emerald-700/30 rounded-xl p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-bold text-white">Intelligence Summary</h3>
          <div class="px-4 py-2 bg-emerald-900/50 text-emerald-300 rounded-lg text-sm font-medium">
            {@results.intelligence_items} items
          </div>
        </div>

        <div class="grid grid-cols-2 gap-4 text-sm">
          <div>
            <span class="text-gray-400">Target:</span>
            <span class="text-white ml-2 font-medium">{@results.target_entity}</span>
          </div>
          <div>
            <span class="text-gray-400">Sources Queried:</span>
            <span class="text-emerald-300 ml-2">{@results.sources_queried}</span>
          </div>
        </div>
      </div>
      
    <!-- Confidence Distribution -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Confidence Distribution</h4>
        <div class="space-y-3">
          <%= for {level, count} <- @results.confidence_distribution do %>
            <div class="flex items-center justify-between">
              <span class="text-gray-300">{level}</span>
              <div class="flex items-center">
                <div class="w-32 bg-gray-700 rounded-full h-2 mr-3">
                  <div
                    class="bg-emerald-500 h-2 rounded-full"
                    style={"width: #{min(100, count * 10)}%"}
                  >
                  </div>
                </div>
                <span class="text-emerald-300 text-sm font-medium">{count}</span>
              </div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Key Findings -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Key Findings</h4>
        <ul class="space-y-2">
          <%= for finding <- @results.key_findings do %>
            <li class="flex items-center text-sm text-gray-300">
              <.icon name="hero-information-circle" class="w-4 h-4 text-blue-400 mr-3 flex-shrink-0" />
              {finding}
            </li>
          <% end %>
        </ul>
      </div>
      
    <!-- Risk Indicators -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Risk Assessment</h4>
        <ul class="space-y-2">
          <%= for indicator <- @results.risk_indicators do %>
            <li class="flex items-center text-sm text-gray-300">
              <.icon name="hero-shield-check" class="w-4 h-4 text-green-400 mr-3 flex-shrink-0" />
              {indicator}
            </li>
          <% end %>
        </ul>
      </div>
      
    <!-- Data Sources -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Data Sources Used</h4>
        <div class="flex flex-wrap gap-2">
          <%= for source <- @results.data_sources do %>
            <span class="px-3 py-1 bg-blue-900/50 text-blue-300 text-xs rounded-full border border-blue-700">
              {source}
            </span>
          <% end %>
        </div>
      </div>
      
    <!-- Recommended Actions -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Recommended Actions</h4>
        <ul class="space-y-2">
          <%= for {action, index} <- Enum.with_index(@results.recommended_actions) do %>
            <li class="flex items-start text-sm text-gray-300">
              <span class="bg-emerald-600 text-white text-xs rounded-full w-5 h-5 flex items-center justify-center mr-3 mt-0.5 flex-shrink-0">
                {index + 1}
              </span>
              {action}
            </li>
          <% end %>
        </ul>
      </div>
    </div>
    """
  end

  # Compliance Simulator Results
  defp compliance_simulator_results(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Overall Compliance Score -->
      <div class="bg-gradient-to-r from-purple-900/20 to-indigo-900/20 border border-purple-700/30 rounded-xl p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-bold text-white">Overall Compliance</h3>
          <div class={"px-4 py-2 rounded-lg text-sm font-medium #{compliance_badge_class(@results.overall_compliance_score)}"}>
            {@results.overall_compliance_score}%
          </div>
        </div>

        <div class="grid grid-cols-2 gap-4 text-sm">
          <div>
            <span class="text-gray-400">Assessment Date:</span>
            <span class="text-white ml-2">{@results.assessment_date}</span>
          </div>
          <div>
            <span class="text-gray-400">Frameworks:</span>
            <span class="text-purple-300 ml-2">{@results.frameworks_assessed}</span>
          </div>
        </div>
      </div>
      
    <!-- Framework Results -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Framework Assessment</h4>
        <div class="space-y-4">
          <%= for framework <- @results.framework_results do %>
            <div class="bg-white/5 border border-white/10 rounded-lg p-4">
              <div class="flex items-center justify-between mb-3">
                <span class="font-medium text-white">{framework.framework}</span>
                <div class="flex items-center space-x-2">
                  <span class="text-gray-400 text-sm">Current:</span>
                  <span class={"font-medium #{compliance_score_color(framework.current_score)}"}>
                    {framework.current_score}%
                  </span>
                  <span class="text-gray-400 text-sm">Target:</span>
                  <span class="text-green-300 font-medium">{framework.target_score}%</span>
                </div>
              </div>
              
    <!-- Progress Bar -->
              <div class="w-full bg-gray-700 rounded-full h-2 mb-3">
                <div
                  class="bg-purple-500 h-2 rounded-full transition-all duration-1000"
                  style={"width: #{framework.current_score}%"}
                >
                </div>
              </div>
              
    <!-- Priority Actions -->
              <div class="mt-3">
                <h5 class="text-sm font-medium text-gray-300 mb-2">Priority Actions:</h5>
                <ul class="text-xs text-gray-400 space-y-1">
                  <%= for action <- framework.priority_actions do %>
                    <li class="flex items-center">
                      <div class="w-1 h-1 bg-purple-400 rounded-full mr-2"></div>
                      {action}
                    </li>
                  <% end %>
                </ul>
              </div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Critical Gaps -->
      <div class="bg-red-900/10 border border-red-700/30 rounded-xl p-6">
        <h4 class="font-semibold text-red-300 mb-4">Critical Gaps</h4>
        <ul class="space-y-2">
          <%= for gap <- @results.critical_gaps do %>
            <li class="flex items-center text-sm text-gray-300">
              <.icon name="hero-exclamation-triangle" class="w-4 h-4 text-red-400 mr-3 flex-shrink-0" />
              {gap}
            </li>
          <% end %>
        </ul>
      </div>
      
    <!-- Implementation Roadmap -->
      <div class="bg-white/5 border border-white/10 rounded-xl p-6">
        <h4 class="font-semibold text-white mb-4">Implementation Roadmap</h4>
        <div class="space-y-4">
          <%= for {phase, activities} <- @results.implementation_roadmap do %>
            <div class="border-l-4 border-purple-500 pl-4">
              <h5 class="font-medium text-purple-300 mb-2">{phase}</h5>
              <ul class="text-sm text-gray-300 space-y-1">
                <%= for activity <- activities do %>
                  <li class="flex items-center">
                    <div class="w-1.5 h-1.5 bg-purple-400 rounded-full mr-3"></div>
                    {activity}
                  </li>
                <% end %>
              </ul>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Cost & Timeline -->
      <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div class="bg-white/5 border border-white/10 rounded-xl p-6">
          <h4 class="font-semibold text-white mb-3">Estimated Cost</h4>
          <div class="text-2xl font-bold text-green-400">{@results.estimated_cost}</div>
          <p class="text-gray-400 text-sm mt-2">Including implementation, tools, and training</p>
        </div>

        <div class="bg-white/5 border border-white/10 rounded-xl p-6">
          <h4 class="font-semibold text-white mb-3">Compliance Timeline</h4>
          <div class="text-2xl font-bold text-purple-400">{@results.compliance_timeline}</div>
          <p class="text-gray-400 text-sm mt-2">To achieve target compliance levels</p>
        </div>
      </div>
    </div>
    """
  end

  # Generic results fallback
  defp generic_results(assigns) do
    ~H"""
    <div class="bg-white/5 border border-white/10 rounded-xl p-6">
      <h4 class="font-semibold text-white mb-4">Results</h4>
      <pre class="text-gray-300 text-sm overflow-x-auto whitespace-pre-wrap bg-gray-900 p-4 rounded-lg">
        {Jason.encode!(@results, pretty: true)}
      </pre>
    </div>
    """
  end

  # Helper functions for styling
  defp compliance_badge_class(score) when score >= 90, do: "bg-green-900/50 text-green-300 border border-green-700"
  defp compliance_badge_class(score) when score >= 70, do: "bg-yellow-900/50 text-yellow-300 border border-yellow-700"
  defp compliance_badge_class(_), do: "bg-red-900/50 text-red-300 border border-red-700"

  defp compliance_bar_class(score) when score >= 90, do: "bg-green-500"
  defp compliance_bar_class(score) when score >= 70, do: "bg-yellow-500"
  defp compliance_bar_class(_), do: "bg-red-500"

  defp risk_rating_class("Low"), do: "text-green-400"
  defp risk_rating_class("Medium"), do: "text-yellow-400"
  defp risk_rating_class("High"), do: "text-red-400"

  defp security_score_class(score) when score >= 80, do: "bg-green-900/50 text-green-300 border border-green-700"
  defp security_score_class(score) when score >= 60, do: "bg-yellow-900/50 text-yellow-300 border border-yellow-700"
  defp security_score_class(_), do: "bg-red-900/50 text-red-300 border border-red-700"

  defp severity_badge_class("Low"), do: "bg-green-900/50 text-green-300 border border-green-700"
  defp severity_badge_class("Medium"), do: "bg-yellow-900/50 text-yellow-300 border border-yellow-700"
  defp severity_badge_class("High"), do: "bg-red-900/50 text-red-300 border border-red-700"
  defp severity_badge_class("Critical"), do: "bg-red-900 text-red-200 border border-red-600"

  defp compliance_status_class("Compliant"), do: "bg-green-900/50 text-green-300"
  defp compliance_status_class("Non-compliant"), do: "bg-red-900/50 text-red-300"
  defp compliance_status_class(_), do: "bg-yellow-900/50 text-yellow-300"

  defp compliance_score_color(score) when score >= 90, do: "text-green-400"
  defp compliance_score_color(score) when score >= 70, do: "text-yellow-400"
  defp compliance_score_color(_), do: "text-red-400"
end
