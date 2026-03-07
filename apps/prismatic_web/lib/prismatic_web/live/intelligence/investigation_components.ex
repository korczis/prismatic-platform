defmodule PrismaticWeb.Intelligence.InvestigationComponents do
  @moduledoc """
  Reusable components for the Intelligence Investigation Dashboard.

  Provides consistent UI patterns and styling for investigation case management,
  evidence tracking, and threat assessment visualization.
  """

  use Phoenix.Component

  @doc """
  Renders a metric card for the investigation dashboard.
  """
  attr :title, :string, required: true
  attr :value, :any, required: true
  attr :icon, :string, required: true
  attr :color, :string, default: "blue"

  def metric_card(assigns) do
    ~H"""
    <div class="rounded-lg border border-gray-700 bg-gray-800 p-6">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-400">{@title}</p>
          <p class="text-2xl font-semibold text-white">{@value}</p>
        </div>
        <div class={[
          "rounded-lg p-3",
          get_icon_background_color(@color)
        ]}>
          {get_icon(@icon)}
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a status badge for investigation cases.
  """
  attr :status, :string, required: true

  def status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium",
      get_status_classes(@status)
    ]}>
      {@status}
    </span>
    """
  end

  @doc """
  Renders a priority badge for investigation cases.
  """
  attr :priority, :string, required: true

  def priority_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium",
      get_priority_classes(@priority)
    ]}>
      {@priority}
    </span>
    """
  end

  @doc """
  Renders a threat level badge for investigation cases.
  """
  attr :threat_level, :string, required: true

  def threat_level_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium",
      get_threat_level_classes(@threat_level)
    ]}>
      {@threat_level}
    </span>
    """
  end

  @doc """
  Renders a confidence score visualization.
  """
  attr :confidence, :integer, required: true
  attr :label, :string, default: "Confidence"

  def confidence_score(assigns) do
    ~H"""
    <div class="flex items-center space-x-3">
      <span class="text-sm font-medium text-gray-300">{@label}</span>
      <div class="flex-1">
        <div class="flex items-center justify-between mb-1">
          <span class="text-sm text-gray-400">{@confidence}%</span>
        </div>
        <div class="w-full bg-gray-700 rounded-full h-2">
          <div
            class={[
              "h-2 rounded-full transition-all duration-300",
              get_confidence_color(@confidence)
            ]}
            style={"width: #{@confidence}%"}
          >
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders an attribution matrix visualization.
  """
  attr :matrix, :map, required: true

  def attribution_matrix(assigns) do
    ~H"""
    <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
      <%= for {factor, score} <- @matrix do %>
        <div class="rounded-lg border border-gray-700 bg-gray-800 p-4">
          <div class="flex items-center justify-between mb-2">
            <span class="text-sm font-medium text-gray-300">{humanize_factor(factor)}</span>
            <span class="text-sm font-semibold text-white">{score}%</span>
          </div>
          <div class="w-full bg-gray-700 rounded-full h-2">
            <div
              class={[
                "h-2 rounded-full transition-all duration-300",
                get_attribution_score_color(score)
              ]}
              style={"width: #{score}%"}
            >
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders a timeline event item.
  """
  attr :event, :map, required: true
  attr :is_last, :boolean, default: false

  def timeline_event(assigns) do
    ~H"""
    <div class="flex">
      <div class="flex-shrink-0">
        <div class={[
          "flex h-8 w-8 items-center justify-center rounded-full",
          get_event_icon_color(@event.type)
        ]}>
          {get_timeline_icon(@event.type)}
        </div>
        <%= if not @is_last do %>
          <div class="ml-4 mt-2 h-8 w-px bg-gray-600"></div>
        <% end %>
      </div>
      <div class="ml-4 pb-8">
        <div class="flex items-center space-x-2">
          <h4 class="text-sm font-medium text-white">{@event.title}</h4>
          <span class="text-xs text-gray-400">{@event.date}</span>
        </div>
        <p class="mt-1 text-sm text-gray-400">{@event.description}</p>
        <%= if @event[:confidence] do %>
          <div class="mt-2">
            <.confidence_score confidence={@event.confidence} label="Confidence" />
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Renders an evidence item card.
  """
  attr :evidence, :map, required: true

  def evidence_card(assigns) do
    ~H"""
    <div class="rounded-lg border border-gray-700 bg-gray-800 p-4">
      <div class="flex items-start justify-between mb-3">
        <div class="flex-1">
          <h4 class="text-sm font-medium text-white">{@evidence.title}</h4>
          <p class="text-xs text-gray-400 mt-1">
            {@evidence.type} • {@evidence.source}
          </p>
        </div>
        <.confidence_score confidence={@evidence.confidence} label="" />
      </div>

      <%= if @evidence[:description] do %>
        <p class="text-sm text-gray-300 mb-3">{@evidence.description}</p>
      <% end %>

      <%= if @evidence[:significance] do %>
        <div class="border-t border-gray-600 pt-3">
          <p class="text-xs font-medium text-gray-400 mb-1">Significance:</p>
          <p class="text-xs text-gray-300">{@evidence.significance}</p>
        </div>
      <% end %>

      <div class="mt-3 flex items-center justify-between text-xs text-gray-400">
        <span>Added: {@evidence[:date_added] || "Unknown"}</span>
        <span class={[
          "px-2 py-1 rounded",
          get_verification_status_color(@evidence[:verified] || false)
        ]}>
          {if @evidence[:verified], do: "Verified", else: "Pending"}
        </span>
      </div>
    </div>
    """
  end

  @doc """
  Renders a threat assessment summary.
  """
  attr :assessment, :map, required: true

  def threat_assessment_summary(assigns) do
    ~H"""
    <div class="rounded-lg border border-gray-700 bg-gray-800 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-white">Threat Assessment</h3>
        <.threat_level_badge threat_level={@assessment.level} />
      </div>

      <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <div>
          <p class="text-sm font-medium text-gray-400 mb-2">Risk Score</p>
          <div class="flex items-center">
            <span class="text-2xl font-bold text-white mr-2">{@assessment.risk_score}</span>
            <span class="text-sm text-gray-400">/ 10</span>
          </div>
          <div class="w-full bg-gray-700 rounded-full h-2 mt-2">
            <div
              class={[
                "h-2 rounded-full",
                get_risk_score_color(@assessment.risk_score)
              ]}
              style={"width: #{@assessment.risk_score * 10}%"}
            >
            </div>
          </div>
        </div>

        <div>
          <p class="text-sm font-medium text-gray-400 mb-2">Assessment Date</p>
          <p class="text-sm text-white">{@assessment.date}</p>

          <p class="text-sm font-medium text-gray-400 mt-4 mb-2">Next Review</p>
          <p class="text-sm text-white">{@assessment.next_review}</p>
        </div>
      </div>

      <%= if @assessment[:summary] do %>
        <div class="mt-4 pt-4 border-t border-gray-600">
          <p class="text-sm text-gray-300">{@assessment.summary}</p>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders an empty state for lists.
  """
  attr :title, :string, required: true
  attr :description, :string, required: true
  attr :action_text, :string, default: nil
  attr :action_event, :string, default: nil

  def empty_state(assigns) do
    ~H"""
    <div class="text-center py-12">
      <svg class="w-16 h-16 mx-auto mb-4 text-gray-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path
          stroke-linecap="round"
          stroke-linejoin="round"
          stroke-width="1"
          d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
        >
        </path>
      </svg>
      <h3 class="text-lg font-medium text-gray-300 mb-2">{@title}</h3>
      <p class="text-sm text-gray-400 mb-6">{@description}</p>
      <%= if @action_text && @action_event do %>
        <button
          phx-click={@action_event}
          class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
        >
          {@action_text}
        </button>
      <% end %>
    </div>
    """
  end

  # Helper functions for styling

  defp get_status_classes("ACTIVE"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp get_status_classes("COMPLETED"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp get_status_classes("MONITORING"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp get_status_classes("CLOSED"), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp get_status_classes(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp get_priority_classes("CRITICAL"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp get_priority_classes("HIGH"), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp get_priority_classes("MEDIUM"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp get_priority_classes("LOW"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp get_priority_classes(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp get_threat_level_classes("CRITICAL"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp get_threat_level_classes("HIGH"), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp get_threat_level_classes("MEDIUM"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp get_threat_level_classes("LOW"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp get_threat_level_classes(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp get_confidence_color(confidence) when confidence >= 90, do: "bg-green-600"
  defp get_confidence_color(confidence) when confidence >= 75, do: "bg-indigo-600"
  defp get_confidence_color(confidence) when confidence >= 50, do: "bg-yellow-600"
  defp get_confidence_color(_), do: "bg-red-600"

  defp get_attribution_score_color(score) when score >= 85, do: "bg-green-600"
  defp get_attribution_score_color(score) when score >= 70, do: "bg-indigo-600"
  defp get_attribution_score_color(score) when score >= 50, do: "bg-yellow-600"
  defp get_attribution_score_color(_), do: "bg-red-600"

  defp get_risk_score_color(score) when score <= 3.0, do: "bg-green-600"
  defp get_risk_score_color(score) when score <= 6.0, do: "bg-yellow-600"
  defp get_risk_score_color(score) when score <= 8.0, do: "bg-orange-600"
  defp get_risk_score_color(_), do: "bg-red-600"

  defp get_verification_status_color(true), do: "bg-green-900 text-green-300"
  defp get_verification_status_color(false), do: "bg-yellow-900 text-yellow-300"

  defp get_icon_background_color("blue"), do: "bg-blue-500"
  defp get_icon_background_color("green"), do: "bg-green-500"
  defp get_icon_background_color("red"), do: "bg-red-500"
  defp get_icon_background_color("purple"), do: "bg-purple-500"
  defp get_icon_background_color("yellow"), do: "bg-yellow-500"
  defp get_icon_background_color(_), do: "bg-gray-500"

  defp get_event_icon_color("technical"), do: "bg-blue-500"
  defp get_event_icon_color("academic"), do: "bg-purple-500"
  defp get_event_icon_color("geographic"), do: "bg-green-500"
  defp get_event_icon_color("temporal"), do: "bg-yellow-500"
  defp get_event_icon_color(_), do: "bg-gray-500"

  defp get_icon("folder") do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M3 7v10a2 2 0 002 2h14a2 2 0 002-2V9a2 2 0 00-2-2h-6l-2-2H5a2 2 0 00-2 2z"
      >
      </path>
    </svg>
    """
  end

  defp get_icon("play") do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M14.828 14.828a4 4 0 01-5.656 0M9 10h1.5a2.5 2.5 0 011.664.89L12.5 11h2.25a2.5 2.5 0 011.664.89"
      >
      </path>
    </svg>
    """
  end

  defp get_icon("exclamation") do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.732-.833-2.5 0L4.268 18.5c-.77.833.192 2.5 1.732 2.5z"
      >
      </path>
    </svg>
    """
  end

  defp get_icon("chart") do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
      >
      </path>
    </svg>
    """
  end

  defp get_icon(_), do: ""

  defp get_timeline_icon("technical") do
    assigns = %{}

    ~H"""
    <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
      >
      </path>
    </svg>
    """
  end

  defp get_timeline_icon("academic") do
    assigns = %{}

    ~H"""
    <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
      >
      </path>
    </svg>
    """
  end

  defp get_timeline_icon("geographic") do
    assigns = %{}

    ~H"""
    <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z"
      >
      </path>
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 11a3 3 0 11-6 0 3 3 0 016 0z"></path>
    </svg>
    """
  end

  defp get_timeline_icon("temporal") do
    assigns = %{}

    ~H"""
    <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z">
      </path>
    </svg>
    """
  end

  defp get_timeline_icon(_) do
    assigns = %{}

    ~H"""
    <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
      >
      </path>
    </svg>
    """
  end

  defp humanize_factor(:academic_correlation), do: "Academic Correlation"
  defp humanize_factor(:technical_correlation), do: "Technical Correlation"
  defp humanize_factor(:geographic_correlation), do: "Geographic Correlation"
  defp humanize_factor(:temporal_correlation), do: "Temporal Correlation"
  defp humanize_factor(:overall_confidence), do: "Overall Confidence"
  defp humanize_factor(factor), do: factor |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()
end
