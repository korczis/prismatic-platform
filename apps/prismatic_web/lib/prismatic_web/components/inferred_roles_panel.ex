defmodule PrismaticWeb.Components.InferredRolesPanel do
  @moduledoc """
  LiveView component for displaying probabilistic role inference results.

  Shows inferred roles with confidence scores, evidence, and visual indicators.
  Includes epistemic disclaimers about the probabilistic nature of inferences.

  ## Features
  - Confidence bars with color coding (green >70%, yellow 50-70%, orange <50%)
  - Evidence display showing which pages/actions led to inference
  - Sorted by confidence (highest first)
  - Real-time updates via PubSub
  - Mobile-responsive design
  """

  use Phoenix.Component

  @doc """
  Renders the inferred roles panel with confidence scores and evidence.

  ## Examples

      <.inferred_roles_panel
        inferred_roles={@inferred_roles}
        session_id={@session_id}
      />
  """
  attr :inferred_roles, :map, default: %{}
  attr :session_id, :string, required: true
  attr :class, :string, default: ""

  def inferred_roles_panel(assigns) do
    # Extract and sort roles by confidence
    roles = extract_and_sort_roles(assigns.inferred_roles)
    assigns = assign(assigns, :sorted_roles, roles)

    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700",
      @class
    ]}>
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between">
          <div>
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
              Inferred Roles
            </h3>
            <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
              Probabilistic role inference based on behavioral patterns
            </p>
          </div>
          <div class="relative group">
            <svg
              class="w-5 h-5 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 cursor-help"
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path
                fill-rule="evenodd"
                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                clip-rule="evenodd"
              />
            </svg>
            <div class="absolute right-0 top-6 w-80 p-3 bg-gray-900 dark:bg-gray-700 text-white text-xs rounded-lg shadow-lg opacity-0 invisible group-hover:opacity-100 group-hover:visible transition-all duration-200 z-50">
              <p class="font-semibold mb-2">⚠️ PROBABILISTIC INFERENCE</p>
              <p>
                These are behavioral hypotheses, not confirmed identifications. Cannot identify individuals or verify actual job titles.
              </p>
              <div class="absolute top-[-6px] right-2 border-4 border-transparent border-b-gray-900 dark:border-b-gray-700">
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="p-4">
        <%= if Enum.empty?(@sorted_roles) do %>
          <div class="text-center py-8">
            <svg
              class="w-12 h-12 mx-auto text-gray-300 dark:text-gray-600 mb-4"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
              />
            </svg>
            <p class="text-gray-500 dark:text-gray-400">
              No role inference available
            </p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-2">
              Insufficient behavioral data for role hypothesis
            </p>
          </div>
        <% else %>
          <div class="space-y-4">
            <%= for {role_name, role_data} <- @sorted_roles do %>
              <.role_inference_card
                role_name={role_name}
                confidence={role_data.confidence}
                evidence={role_data.evidence}
                indicators={role_data.indicators}
              />
            <% end %>
            
    <!-- Probabilistic Disclaimer -->
            <div class="mt-6 p-3 bg-yellow-50 dark:bg-yellow-900/20 border border-yellow-200 dark:border-yellow-800 rounded-lg">
              <div class="flex">
                <svg
                  class="w-5 h-5 text-yellow-600 dark:text-yellow-400 mt-0.5 mr-2 flex-shrink-0"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                    clip-rule="evenodd"
                  />
                </svg>
                <div>
                  <p class="text-sm font-medium text-yellow-800 dark:text-yellow-200">
                    Probabilistic Inference Notice
                  </p>
                  <p class="text-xs text-yellow-700 dark:text-yellow-300 mt-1">
                    These are behavioral pattern hypotheses, not confirmed visitor identifications.
                    Cannot identify specific individuals or verify actual job titles.
                  </p>
                </div>
              </div>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc false
  attr :role_name, :string, required: true
  attr :confidence, :float, required: true
  attr :evidence, :list, default: []
  attr :indicators, :list, default: []

  defp role_inference_card(assigns) do
    confidence_percentage = round(assigns.confidence * 100)
    confidence_color = get_confidence_color(assigns.confidence)
    bar_width = "#{confidence_percentage}%"

    assigns =
      assigns
      |> assign(:confidence_percentage, confidence_percentage)
      |> assign(:confidence_color, confidence_color)
      |> assign(:bar_width, bar_width)

    ~H"""
    <div class="p-4 bg-gray-50 dark:bg-gray-700/50 rounded-lg border border-gray-200 dark:border-gray-600">
      <div class="flex items-start justify-between mb-3">
        <div>
          <h4 class="font-medium text-gray-900 dark:text-white">
            {@role_name}
          </h4>
          <div class="flex items-center gap-2 mt-1">
            <span class={[
              "text-sm font-semibold",
              @confidence_color.text
            ]}>
              {@confidence_percentage}% confidence
            </span>
            <span class="text-xs text-gray-500 dark:text-gray-400">
              ({confidence_label(@confidence)})
            </span>
          </div>
        </div>
        <div class={[
          "px-2 py-1 rounded-full text-xs font-medium",
          @confidence_color.badge
        ]}>
          {confidence_emoji(@confidence)} {confidence_label(@confidence)}
        </div>
      </div>
      
    <!-- Confidence Bar -->
      <div class="mb-3">
        <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
          <div
            class={["h-2 rounded-full transition-all duration-500", @confidence_color.bar]}
            style={"width: #{@bar_width}"}
          />
        </div>
      </div>
      
    <!-- Evidence Section -->
      <%= if not Enum.empty?(@evidence) do %>
        <div class="mb-3">
          <p class="text-xs font-medium text-gray-600 dark:text-gray-400 mb-2">
            Evidence:
          </p>
          <div class="flex flex-wrap gap-2">
            <%= for evidence_item <- @evidence do %>
              <span class="inline-flex items-center px-2 py-1 rounded-md text-xs font-medium bg-white dark:bg-gray-600 text-gray-700 dark:text-gray-200 border border-gray-300 dark:border-gray-500">
                {format_evidence(evidence_item)}
              </span>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Behavioral Indicators -->
      <%= if not Enum.empty?(@indicators) do %>
        <div>
          <p class="text-xs font-medium text-gray-600 dark:text-gray-400 mb-2">
            Behavioral Indicators:
          </p>
          <ul class="space-y-1">
            <%= for indicator <- @indicators do %>
              <li class="flex items-start">
                <svg class="w-3 h-3 text-gray-400 mt-0.5 mr-2 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-8.293l-3-3a1 1 0 00-1.414 1.414L10.586 9.5 8.707 7.621a1 1 0 00-1.414 1.414l2.5 2.5a1 1 0 001.414 0l4-4a1 1 0 000-1.414z"
                    clip-rule="evenodd"
                  />
                </svg>
                <span class="text-xs text-gray-600 dark:text-gray-300">
                  {indicator}
                </span>
              </li>
            <% end %>
          </ul>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper functions

  defp extract_and_sort_roles(nil), do: []
  defp extract_and_sort_roles(%{} = inferred_roles) when map_size(inferred_roles) == 0, do: []

  defp extract_and_sort_roles(inferred_roles) do
    case inferred_roles do
      %{roles: roles} when is_list(roles) ->
        roles
        |> Enum.map(fn role ->
          {Map.get(role, :name, "Unknown Role"),
           %{
             confidence: Map.get(role, :confidence, 0.0),
             evidence: Map.get(role, :evidence, []),
             indicators: Map.get(role, :indicators, [])
           }}
        end)
        |> Enum.sort_by(fn {_name, data} -> data.confidence end, :desc)

      %{primary_role: primary, secondary_roles: secondary} ->
        roles = []

        roles =
          if primary do
            [
              {Map.get(primary, :name, "Primary Role"),
               %{
                 confidence: Map.get(primary, :confidence, 0.0),
                 evidence: Map.get(primary, :evidence, []),
                 indicators: Map.get(primary, :indicators, [])
               }}
              | roles
            ]
          else
            roles
          end

        roles =
          if secondary && is_list(secondary) do
            secondary_list =
              Enum.map(secondary, fn role ->
                {Map.get(role, :name, "Secondary Role"),
                 %{
                   confidence: Map.get(role, :confidence, 0.0),
                   evidence: Map.get(role, :evidence, []),
                   indicators: Map.get(role, :indicators, [])
                 }}
              end)

            roles ++ secondary_list
          else
            roles
          end

        Enum.sort_by(roles, fn {_name, data} -> data.confidence end, :desc)

      _ ->
        []
    end
  end

  defp get_confidence_color(confidence) when confidence >= 0.7 do
    %{
      text: "text-green-600 dark:text-green-400",
      badge: "bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300",
      bar: "bg-gradient-to-r from-green-500 to-green-600"
    }
  end

  defp get_confidence_color(confidence) when confidence >= 0.5 do
    %{
      text: "text-yellow-600 dark:text-yellow-400",
      badge: "bg-yellow-100 dark:bg-yellow-900/30 text-yellow-700 dark:text-yellow-300",
      bar: "bg-gradient-to-r from-yellow-500 to-yellow-600"
    }
  end

  defp get_confidence_color(_) do
    %{
      text: "text-orange-600 dark:text-orange-400",
      badge: "bg-orange-100 dark:bg-orange-900/30 text-orange-700 dark:text-orange-300",
      bar: "bg-gradient-to-r from-orange-500 to-orange-600"
    }
  end

  defp confidence_label(confidence) when confidence >= 0.7, do: "High"
  defp confidence_label(confidence) when confidence >= 0.5, do: "Medium"
  defp confidence_label(_), do: "Low"

  defp confidence_emoji(confidence) when confidence >= 0.7, do: "✅"
  defp confidence_emoji(confidence) when confidence >= 0.5, do: "⚠️"
  defp confidence_emoji(_), do: "🔸"

  defp format_evidence(evidence) when is_binary(evidence), do: evidence

  defp format_evidence(%{page: page, duration: duration}) do
    "Viewed #{page} (#{format_duration(duration)})"
  end

  defp format_evidence(%{action: action, count: count}) do
    "#{action} (#{count}x)"
  end

  defp format_evidence(evidence) when is_map(evidence) do
    Jason.encode!(evidence)
  end

  defp format_evidence(evidence), do: inspect(evidence)

  defp format_duration(seconds) when is_number(seconds) do
    cond do
      seconds < 60 -> "#{round(seconds)}s"
      seconds < 3600 -> "#{round(seconds / 60)} min"
      true -> "#{Float.round(seconds / 3600, 1)} hr"
    end
  end

  defp format_duration(_), do: "N/A"
end
