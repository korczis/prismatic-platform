defmodule SparklineWeb.Components.VisionResults do
  @moduledoc """
  Vision Analysis Results Component with Progressive Disclosure.

  Implements a 3-level progressive disclosure pattern:
  1. Summary Level - Always visible, key findings and warnings
  2. Details Level - Expandable, perception results
  3. Technical Level - Further expandable, confidence and cost breakdown

  Educational warnings are prominently displayed for high-risk detections.
  """

  use Phoenix.Component
  alias Phoenix.LiveView.JS

  @doc """
  Main vision results component with progressive disclosure.
  """
  attr :result, :map, required: true
  attr :id, :string, default: "vision-results"

  def vision_results(assigns) do
    ~H"""
    <div id={@id} class="space-y-4">
      <!-- Summary Level (Always Visible) -->
      <.summary_card result={@result} id={"#{@id}-summary"} />
      
    <!-- Educational Warnings (if applicable) -->
      <.educational_warnings
        :if={@result.truth_laundering.risk_level in [:high, :critical]}
        laundering={@result.truth_laundering}
        id={"#{@id}-warnings"}
      />
      
    <!-- Details Level (Collapsible) -->
      <.details_section result={@result} id={"#{@id}-details"} />
      
    <!-- Technical Level (Collapsible within Details) -->
      <div id={"#{@id}-technical-wrapper"} class="hidden">
        <.technical_section result={@result} id={"#{@id}-technical"} />
      </div>
    </div>
    """
  end

  # Summary card component - always visible.
  attr :result, :map, required: true
  attr :id, :string, required: true

  defp summary_card(assigns) do
    confidence_percentage = Float.round(assigns.result.confidence.final * 100, 1)
    base_confidence = Float.round(assigns.result.confidence.base * 100, 1)

    assigns =
      assigns
      |> assign(:confidence_percentage, confidence_percentage)
      |> assign(:base_confidence, base_confidence)
      |> assign(:has_reduction, confidence_percentage < base_confidence)

    ~H"""
    <div
      id={@id}
      class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700"
    >
      <div class="p-6">
        <!-- Header -->
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-gray-100 flex items-center gap-2">
            <svg class="w-5 h-5 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
              >
              </path>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
              >
              </path>
            </svg>
            Vision Analysis Results
          </h3>
          <button
            phx-click={toggle_details(@id)}
            class="text-blue-600 hover:text-blue-700 text-sm font-medium focus:outline-none focus:ring-2 focus:ring-blue-500 rounded"
          >
            View Details
            <svg
              class="inline-block w-4 h-4 ml-1 transition-transform duration-200"
              id={"#{@id}-chevron"}
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7">
              </path>
            </svg>
          </button>
        </div>
        
    <!-- Confidence Display -->
        <div class="mb-4">
          <div class="flex items-center justify-between mb-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Final Confidence</span>
            <span class={[
              "text-lg font-bold",
              confidence_class(@confidence_percentage)
            ]}>
              {@confidence_percentage}%
              <%= if @has_reduction do %>
                <span class="text-sm text-yellow-600 ml-2">
                  ⚠️ (reduced from {@base_confidence}%)
                </span>
              <% end %>
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2.5">
            <div
              class={[
                "h-2.5 rounded-full transition-all duration-500",
                confidence_bar_class(@confidence_percentage)
              ]}
              style={"width: #{@confidence_percentage}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Risk Warning (if applicable) -->
        <%= if @result.truth_laundering.risk_level in [:high, :critical] do %>
          <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-3 mb-4">
            <div class="flex items-start">
              <svg
                class="w-5 h-5 text-red-600 mt-0.5 mr-2 flex-shrink-0"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path
                  fill-rule="evenodd"
                  d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
                  clip-rule="evenodd"
                >
                </path>
              </svg>
              <div class="text-sm">
                <p class="font-semibold text-red-800 dark:text-red-200">
                  {risk_level_text(@result.truth_laundering.risk_level)}: Truth Laundering Detected
                </p>
                <p class="text-red-700 dark:text-red-300 mt-1">
                  Visual authority ({Float.round(@result.truth_laundering.visual_authority_score, 2)})
                  exceeds evidence strength ({Float.round(
                    @result.truth_laundering.evidence_strength_score,
                    2
                  )})
                </p>
                <button
                  phx-click={JS.toggle(to: "##{@id}-warnings")}
                  class="text-red-600 hover:text-red-700 underline text-sm mt-1"
                >
                  Learn More ↓
                </button>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Cost Summary -->
        <div class="flex items-center justify-between pt-3 border-t border-gray-200 dark:border-gray-700">
          <span class="text-sm text-gray-600 dark:text-gray-400">Processing Cost</span>
          <span class="text-sm font-medium text-gray-900 dark:text-gray-100">
            ${Decimal.to_string(@result.cost.total)}
            <span class="text-gray-500">/ $0.30 budget</span>
          </span>
        </div>
      </div>
    </div>
    """
  end

  # Educational warnings component for truth laundering detection.
  attr :laundering, :map, required: true
  attr :id, :string, required: true

  defp educational_warnings(assigns) do
    ~H"""
    <div
      id={@id}
      class="bg-yellow-50 dark:bg-yellow-900/20 border-2 border-yellow-300 dark:border-yellow-700 rounded-lg shadow-md"
    >
      <div class="p-6">
        <!-- Header -->
        <div class="flex items-start mb-4">
          <svg
            class="w-6 h-6 text-yellow-600 mt-1 mr-3 flex-shrink-0"
            fill="currentColor"
            viewBox="0 0 20 20"
          >
            <path
              fill-rule="evenodd"
              d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
              clip-rule="evenodd"
            >
            </path>
          </svg>
          <div class="flex-1">
            <h4 class="text-lg font-semibold text-yellow-800 dark:text-yellow-200">
              Truth Laundering Detected ({String.capitalize(to_string(@laundering.risk_level))} Risk)
            </h4>
            <p class="text-sm text-yellow-700 dark:text-yellow-300 mt-1">
              {@laundering.warning_message}
            </p>
          </div>
        </div>
        
    <!-- Visual Authority Gap -->
        <div class="bg-white dark:bg-gray-800 rounded-lg p-4 mb-4">
          <p class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Visual Authority Gap
          </p>
          <div class="flex items-center space-x-4">
            <div class="flex-1">
              <div class="flex justify-between text-xs text-gray-600 dark:text-gray-400 mb-1">
                <span>Visual Authority</span>
                <span>{Float.round(@laundering.visual_authority_score, 2)}</span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                <div
                  class="bg-orange-500 h-2 rounded-full"
                  style={"width: #{@laundering.visual_authority_score * 100}%"}
                >
                </div>
              </div>
            </div>
            <div class="flex-1">
              <div class="flex justify-between text-xs text-gray-600 dark:text-gray-400 mb-1">
                <span>Evidence Strength</span>
                <span>{Float.round(@laundering.evidence_strength_score, 2)}</span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                <div
                  class="bg-green-500 h-2 rounded-full"
                  style={"width: #{@laundering.evidence_strength_score * 100}%"}
                >
                </div>
              </div>
            </div>
          </div>
          <p class="text-xs text-gray-600 dark:text-gray-400 mt-2 text-center">
            Gap: {Float.round(@laundering.authority_gap, 2)} (Higher gap = Higher risk)
          </p>
        </div>
        
    <!-- What This Means -->
        <div class="space-y-3">
          <div>
            <p class="text-sm font-semibold text-yellow-800 dark:text-yellow-200 flex items-center gap-1 mb-1">
              <span class="text-lg">⚡</span> What this means:
            </p>
            <p class="text-sm text-yellow-700 dark:text-yellow-300">
              {@laundering.educational_context}
            </p>
          </div>
          
    <!-- Specific Concerns -->
          <%= if Enum.any?(@laundering.specific_concerns) do %>
            <div>
              <p class="text-sm font-semibold text-yellow-800 dark:text-yellow-200 mb-1">
                Specific Concerns:
              </p>
              <ul class="list-disc list-inside text-sm text-yellow-700 dark:text-yellow-300 space-y-1">
                <%= for concern <- @laundering.specific_concerns do %>
                  <li>{concern}</li>
                <% end %>
              </ul>
            </div>
          <% end %>
          
    <!-- Recommendations -->
          <div class="bg-yellow-100 dark:bg-yellow-900/40 rounded-lg p-3">
            <p class="text-sm font-semibold text-yellow-800 dark:text-yellow-200 flex items-center gap-1 mb-1">
              <span class="text-lg">💡</span> Recommendation:
            </p>
            <p class="text-sm text-yellow-700 dark:text-yellow-300">
              Look for: peer review, methodology transparency, data provenance, independent verification.
              Professional presentation does not guarantee accuracy.
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Details section component - expandable perception results.
  attr :result, :map, required: true
  attr :id, :string, required: true

  defp details_section(assigns) do
    ~H"""
    <div id={@id} class="hidden">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
        <div class="p-6">
          <!-- Header -->
          <h4 class="text-md font-semibold text-gray-900 dark:text-gray-100 flex items-center gap-2 mb-4">
            <svg class="w-5 h-5 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
              >
              </path>
            </svg>
            Perception Results
          </h4>
          
    <!-- OCR Text Extraction -->
          <div class="mb-6">
            <h5 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Text Extracted (OCR)
            </h5>
            <div class="space-y-2">
              <%= for region <- @result.perception.text_regions do %>
                <div class="flex items-start gap-2">
                  <%= if Map.get(region, :confidence, 0) >= 0.7 do %>
                    <svg
                      class="w-4 h-4 text-green-500 mt-0.5 flex-shrink-0"
                      fill="currentColor"
                      viewBox="0 0 20 20"
                    >
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                  <% else %>
                    <svg
                      class="w-4 h-4 text-yellow-500 mt-0.5 flex-shrink-0"
                      fill="currentColor"
                      viewBox="0 0 20 20"
                    >
                      <path
                        fill-rule="evenodd"
                        d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                  <% end %>
                  <div class="flex-1">
                    <p class="text-sm text-gray-800 dark:text-gray-200">
                      <%= if Map.get(region, :confidence, 0) < 0.45 do %>
                        <span class="text-red-600">[UNREADABLE]</span>
                      <% else %>
                        "{Map.get(region, :text, "")}"
                      <% end %>
                    </p>
                    <p class="text-xs text-gray-500">
                      {Float.round(Map.get(region, :confidence, 0) * 100, 1)}% confidence
                      <%= if Map.get(region, :confidence, 0) < 0.45 do %>
                        <span class="text-red-500">- too low</span>
                      <% end %>
                    </p>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Scene Understanding -->
          <%= if @result.perception.scene_description do %>
            <div class="mb-6">
              <h5 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Scene Understanding
              </h5>
              <p class="text-sm text-gray-600 dark:text-gray-400 leading-relaxed">
                {@result.perception.scene_description}
              </p>
            </div>
          <% end %>
          
    <!-- Visual Elements -->
          <%= if map_size(@result.perception.visual_elements) > 0 do %>
            <div class="mb-6">
              <h5 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Visual Elements Detected
              </h5>
              <div class="flex flex-wrap gap-2">
                <%= for {key, value} <- @result.perception.visual_elements do %>
                  <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                    {humanize_key(key)}: {format_value(value)}
                  </span>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Technical Details Toggle -->
          <button
            phx-click={toggle_technical(@id)}
            class="text-blue-600 hover:text-blue-700 text-sm font-medium focus:outline-none focus:ring-2 focus:ring-blue-500 rounded flex items-center gap-1"
          >
            View Technical Details
            <svg
              class="w-4 h-4"
              id={"#{@id}-tech-chevron"}
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7">
              </path>
            </svg>
          </button>
        </div>
      </div>
    </div>
    """
  end

  # Technical section component - expandable technical details.
  attr :result, :map, required: true
  attr :id, :string, required: true

  defp technical_section(assigns) do
    ~H"""
    <div
      id={@id}
      class="bg-gray-50 dark:bg-gray-900 rounded-lg shadow-inner border border-gray-200 dark:border-gray-700"
    >
      <div class="p-6">
        <!-- Header -->
        <h4 class="text-md font-semibold text-gray-900 dark:text-gray-100 flex items-center gap-2 mb-4">
          <svg class="w-5 h-5 text-gray-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
            >
            </path>
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
            >
            </path>
          </svg>
          Technical Analysis
        </h4>

        <div class="grid md:grid-cols-2 gap-6">
          <!-- Confidence Breakdown -->
          <div>
            <h5 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Confidence Breakdown
            </h5>
            <div class="bg-white dark:bg-gray-800 rounded-lg p-4 space-y-2">
              <div class="flex justify-between text-sm">
                <span class="text-gray-600 dark:text-gray-400">Base epistemic:</span>
                <span class="font-mono text-gray-900 dark:text-gray-100">
                  {Float.round(@result.confidence.base * 100, 1)}%
                </span>
              </div>
              <%= for adjustment <- @result.confidence.adjustments do %>
                <div class="flex justify-between text-sm">
                  <span class="text-gray-600 dark:text-gray-400">
                    {Map.get(adjustment, :reason, "Adjustment")}:
                  </span>
                  <span class={[
                    "font-mono",
                    if(Map.get(adjustment, :value, 0) < 0, do: "text-red-600", else: "text-green-600")
                  ]}>
                    {format_adjustment_value(Map.get(adjustment, :value, 0))}%
                  </span>
                </div>
              <% end %>
              <div class="pt-2 border-t border-gray-200 dark:border-gray-700 flex justify-between text-sm font-semibold">
                <span class="text-gray-700 dark:text-gray-300">Final:</span>
                <span class="font-mono text-gray-900 dark:text-gray-100">
                  {Float.round(@result.confidence.final * 100, 1)}%
                </span>
              </div>
            </div>
          </div>
          
    <!-- Cost Breakdown -->
          <div>
            <h5 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">Cost Breakdown</h5>
            <div class="bg-white dark:bg-gray-800 rounded-lg p-4 space-y-2">
              <div class="flex justify-between text-sm">
                <span class="text-gray-600 dark:text-gray-400">OCR (Tesseract):</span>
                <span class="font-mono text-gray-900 dark:text-gray-100">
                  ${Decimal.to_string(@result.cost.ocr)}
                </span>
              </div>
              <div class="flex justify-between text-sm">
                <span class="text-gray-600 dark:text-gray-400">Vision LLM (GPT-4V):</span>
                <span class="font-mono text-gray-900 dark:text-gray-100">
                  ${Decimal.to_string(@result.cost.vision_llm)}
                </span>
              </div>
              <div class="flex justify-between text-sm">
                <span class="text-gray-600 dark:text-gray-400">Processing:</span>
                <span class="font-mono text-gray-900 dark:text-gray-100">
                  $0.03
                </span>
              </div>
              <div class="pt-2 border-t border-gray-200 dark:border-gray-700 flex justify-between text-sm font-semibold">
                <span class="text-gray-700 dark:text-gray-300">Total:</span>
                <span class="font-mono text-gray-900 dark:text-gray-100">
                  ${Decimal.to_string(@result.cost.total)}
                </span>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Provider Details -->
        <div class="mt-6">
          <h5 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">Provider Details</h5>
          <div class="bg-white dark:bg-gray-800 rounded-lg p-4">
            <div class="grid grid-cols-3 gap-4 text-sm">
              <div>
                <span class="text-gray-600 dark:text-gray-400 block">OCR Provider:</span>
                <span class="font-mono text-gray-900 dark:text-gray-100">
                  {format_provider(@result.ocr_results && @result.ocr_results.provider)}
                </span>
              </div>
              <div>
                <span class="text-gray-600 dark:text-gray-400 block">Vision Provider:</span>
                <span class="font-mono text-gray-900 dark:text-gray-100">
                  {format_provider(@result.vision_llm_results && @result.vision_llm_results.provider)}
                </span>
              </div>
              <div>
                <span class="text-gray-600 dark:text-gray-400 block">Analysis Time:</span>
                <span class="font-mono text-gray-900 dark:text-gray-100">
                  {@result.processing_time_ms / 1000}s
                </span>
              </div>
            </div>
            
    <!-- Provenance -->
            <%= if @result.confidence.provenance && @result.confidence.provenance != "" do %>
              <div class="mt-4 pt-4 border-t border-gray-200 dark:border-gray-700">
                <span class="text-sm text-gray-600 dark:text-gray-400 block mb-1">
                  Confidence Provenance:
                </span>
                <p class="text-xs font-mono text-gray-700 dark:text-gray-300 bg-gray-100 dark:bg-gray-900 p-2 rounded">
                  {@result.confidence.provenance}
                </p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp toggle_details(id) do
    JS.toggle(to: "##{id}-details")
    |> JS.toggle_class("rotate-180", to: "##{id}-summary-chevron")
  end

  defp toggle_technical(id) do
    JS.toggle(to: "##{id}-technical-wrapper")
    |> JS.toggle_class("rotate-180", to: "##{id}-tech-chevron")
  end

  defp confidence_class(percentage) when percentage >= 80, do: "text-green-600"
  defp confidence_class(percentage) when percentage >= 60, do: "text-yellow-600"
  defp confidence_class(percentage) when percentage >= 40, do: "text-orange-600"
  defp confidence_class(_), do: "text-red-600"

  defp confidence_bar_class(percentage) when percentage >= 80, do: "bg-green-500"
  defp confidence_bar_class(percentage) when percentage >= 60, do: "bg-yellow-500"
  defp confidence_bar_class(percentage) when percentage >= 40, do: "bg-orange-500"
  defp confidence_bar_class(_), do: "bg-red-500"

  defp risk_level_text(:critical), do: "CRITICAL RISK"
  defp risk_level_text(:high), do: "HIGH RISK"
  defp risk_level_text(:medium), do: "MEDIUM RISK"
  defp risk_level_text(:low), do: "LOW RISK"
  defp risk_level_text(_), do: "NO RISK"

  defp humanize_key(key) when is_atom(key) do
    key
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp humanize_key(key), do: to_string(key)

  defp format_value(value) when is_list(value), do: Enum.count(value)
  defp format_value(value) when is_map(value), do: map_size(value)
  defp format_value(value) when is_float(value), do: Float.round(value, 2)
  defp format_value(value), do: value

  defp format_adjustment_value(value) when value > 0, do: "+#{Float.round(value * 100, 1)}"
  defp format_adjustment_value(value), do: "#{Float.round(value * 100, 1)}"

  defp format_provider(nil), do: "N/A"
  defp format_provider(:tesseract), do: "Tesseract 5.0"
  defp format_provider(:openai), do: "OpenAI GPT-4V"
  defp format_provider(:anthropic), do: "Claude Vision"
  defp format_provider(provider), do: to_string(provider)
end
