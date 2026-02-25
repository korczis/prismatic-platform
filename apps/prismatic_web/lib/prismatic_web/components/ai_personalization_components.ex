defmodule PrismaticWeb.AIPersonalizationComponents do
  @moduledoc """
  AI-Driven Personalization Components for Adaptive Interface Management

  NO MERCY, NO DOUBTS implementation of intelligent interface adaptation
  based on user behavior, preferences, and predictive modeling.
  """

  use Phoenix.Component
  alias Phoenix.LiveView.JS

  # AI personalization categories
  @personalization_categories %{
    layout: %{
      types: [:sidebar_position, :panel_density, :widget_arrangement],
      adaptation_threshold: 0.7
    },
    behavior: %{
      types: [:shortcuts, :navigation_patterns, :feature_usage],
      adaptation_threshold: 0.8
    },
    content: %{
      types: [:priority_filtering, :suggestion_ranking, :notification_urgency],
      adaptation_threshold: 0.75
    },
    accessibility: %{
      types: [:font_scaling, :contrast_adjustment, :motion_reduction],
      adaptation_threshold: 0.9
    }
  }

  # Learning algorithms for different adaptation types
  @learning_algorithms %{
    collaborative_filtering: :user_similarity,
    content_based: :feature_preference,
    reinforcement: :action_reward,
    neural_network: :deep_preference
  }

  @doc """
  Adaptive layout component that learns user preferences and adjusts accordingly

  ## Features:
  - Dynamic sidebar positioning based on usage patterns
  - Panel density optimization for user workflow
  - Widget arrangement learning with drag-and-drop memory
  - Real-time adaptation with smooth transitions
  """
  attr :user_id, :string, required: true
  attr :current_layout, :map, default: %{}
  attr :adaptation_level, :float, default: 0.5
  attr :widgets, :list, required: true
  attr :class, :string, default: ""

  def adaptive_layout(assigns) do
    ~H"""
    <div
      class={["adaptive-layout", @class]}
      phx-hook="AdaptiveLayoutLearner"
      id={"adaptive-layout-#{@user_id}"}
      data-user-id={@user_id}
      data-adaptation-level={@adaptation_level}
    >
      <!-- Sidebar Position Learning -->
      <div
        class={[
          "sidebar transition-all duration-500",
          get_sidebar_position(@current_layout, @adaptation_level)
        ]}
        id="adaptive-sidebar"
        data-original-position="left"
        data-learned-position={@current_layout[:sidebar_position] || "left"}
      >
        <div class="sidebar-content p-4">
          <!-- Navigation with usage tracking -->
          <nav class="space-y-2" data-track-usage="navigation">
            <a
              href="/dashboard"
              class="nav-item block px-3 py-2 rounded-md hover:bg-gray-100 dark:hover:bg-gray-700"
              data-feature="dashboard"
              phx-click={track_usage("navigation_click", %{feature: "dashboard", user_id: @user_id})}
            >
              Dashboard
            </a>
            <a
              href="/analytics"
              class="nav-item block px-3 py-2 rounded-md hover:bg-gray-100 dark:hover:bg-gray-700"
              data-feature="analytics"
              phx-click={track_usage("navigation_click", %{feature: "analytics", user_id: @user_id})}
            >
              Analytics
            </a>
            <a
              href="/settings"
              class="nav-item block px-3 py-2 rounded-md hover:bg-gray-100 dark:hover:bg-gray-700"
              data-feature="settings"
              phx-click={track_usage("navigation_click", %{feature: "settings", user_id: @user_id})}
            >
              Settings
            </a>
          </nav>

          <!-- Quick Actions (learns frequency) -->
          <div class="mt-6">
            <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Quick Actions</h3>
            <div class="space-y-1" id="adaptive-quick-actions">
              <%= for action <- get_recommended_actions(@current_layout, @user_id) do %>
                <button
                  type="button"
                  class="w-full text-left px-3 py-1.5 text-sm rounded hover:bg-gray-100 dark:hover:bg-gray-700"
                  phx-click={action.event}
                  phx-value-id={action.id}
                  data-action-id={action.id}
                  data-frequency={action.frequency}
                >
                  <%= action.label %>
                </button>
              <% end %>
            </div>
          </div>
        </div>
      </div>

      <!-- Main Content Area with Adaptive Widget Grid -->
      <div class="main-content flex-1 p-6">
        <div
          class={[
            "widget-grid grid gap-6 transition-all duration-300",
            get_grid_density(@current_layout, @adaptation_level)
          ]}
          id="adaptive-widget-grid"
          phx-hook="DragDropLearner"
          data-track-usage="widget_interaction"
        >
          <%= for widget <- @widgets do %>
            <div
              class={[
                "widget bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700",
                "cursor-move transition-all duration-200 hover:shadow-md",
                get_widget_classes(widget, @current_layout)
              ]}
              id={"widget-#{widget.id}"}
              data-widget-id={widget.id}
              data-widget-type={widget.type}
              data-usage-count={widget.usage_count || 0}
              data-priority={widget.priority || 0.5}
              draggable="true"
            >
              <div class="widget-header flex items-center justify-between p-4 border-b border-gray-200 dark:border-gray-700">
                <h3 class="font-medium text-gray-900 dark:text-gray-100">
                  <%= widget.title %>
                </h3>
                <div class="flex items-center space-x-2">
                  <!-- Personalization Indicator -->
                  <%= if widget.is_personalized do %>
                    <div
                      class="w-2 h-2 bg-blue-500 rounded-full"
                      title="Personalized for you"
                      aria-label="This widget has been personalized based on your usage"
                    ></div>
                  <% end %>

                  <!-- Widget Controls -->
                  <button
                    type="button"
                    class="text-gray-400 hover:text-gray-500"
                    phx-click="minimize_widget"
                    phx-value-widget-id={widget.id}
                    data-track-action="widget_minimize"
                  >
                    <span class="sr-only">Minimize</span>
                    <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M20 12H4" />
                    </svg>
                  </button>
                </div>
              </div>

              <div class="widget-content p-4">
                <%= case widget.type do %>
                  <% :metrics -> %>
                    <.metrics_widget widget={widget} user_preferences={@current_layout[:widget_preferences]} />
                  <% :chart -> %>
                    <.chart_widget widget={widget} user_preferences={@current_layout[:widget_preferences]} />
                  <% :notifications -> %>
                    <.notifications_widget widget={widget} user_preferences={@current_layout[:widget_preferences]} />
                  <% _ -> %>
                    <div class="text-sm text-gray-500">
                      <%= widget.content || "No content available" %>
                    </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>

      <!-- AI Learning Status Indicator -->
      <div class="fixed bottom-4 right-4 z-50" id="ai-learning-status">
        <div
          class={[
            "inline-flex items-center px-3 py-2 rounded-full text-sm font-medium transition-all duration-300",
            get_learning_status_classes(@adaptation_level)
          ]}
          title={get_learning_status_text(@adaptation_level)}
        >
          <div class="w-2 h-2 rounded-full mr-2 animate-pulse bg-current"></div>
          AI Learning
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Intelligent suggestions engine with behavioral prediction

  ## Features:
  - Context-aware suggestions based on current activity
  - Predictive modeling for next likely actions
  - A/B testing for suggestion effectiveness
  - Real-time adaptation based on acceptance rates
  """
  attr :user_id, :string, required: true
  attr :current_context, :map, required: true
  attr :suggestions, :list, default: []
  attr :prediction_confidence, :float, default: 0.0
  attr :class, :string, default: ""

  def intelligent_suggestions(assigns) do
    ~H"""
    <div
      class={["intelligent-suggestions bg-gradient-to-br from-blue-50 to-indigo-50 dark:from-gray-800 dark:to-gray-900 rounded-lg p-4", @class]}
      phx-hook="SuggestionLearner"
      id={"suggestions-#{@user_id}"}
      data-user-id={@user_id}
      data-context={Jason.encode!(@current_context)}
    >
      <div class="flex items-center justify-between mb-3">
        <h3 class="text-sm font-medium text-gray-900 dark:text-gray-100">
          AI Suggestions
        </h3>
        <div class="flex items-center text-xs text-gray-500 dark:text-gray-400">
          <div class={["w-2 h-2 rounded-full mr-1", confidence_indicator_color(@prediction_confidence)]}></div>
          <%= round(@prediction_confidence * 100) %>% confident
        </div>
      </div>

      <!-- Primary Suggestions -->
      <div class="space-y-2">
        <%= for {suggestion, index} <- Enum.with_index(@suggestions) |> Enum.take(3) do %>
          <div
            class={[
              "suggestion-item flex items-center justify-between p-3 rounded-md border transition-all duration-200",
              get_suggestion_priority_classes(suggestion.priority),
              "hover:shadow-sm cursor-pointer"
            ]}
            data-suggestion-id={suggestion.id}
            data-priority={suggestion.priority}
            data-confidence={suggestion.confidence}
            phx-click="accept_suggestion"
            phx-value-suggestion-id={suggestion.id}
            phx-value-context={Jason.encode!(@current_context)}
          >
            <div class="flex items-center flex-1">
              <div class={["w-8 h-8 rounded-full flex items-center justify-center mr-3", get_suggestion_icon_bg(suggestion.type)]}>
                <svg class="h-4 w-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d={get_suggestion_icon_path(suggestion.type)} />
                </svg>
              </div>

              <div class="flex-1 min-w-0">
                <p class="text-sm font-medium text-gray-900 dark:text-gray-100 truncate">
                  <%= suggestion.title %>
                </p>
                <p class="text-xs text-gray-500 dark:text-gray-400 truncate">
                  <%= suggestion.description %>
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-2 ml-3">
              <!-- Confidence Meter -->
              <div class="hidden sm:block">
                <div class="w-16 h-1 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden">
                  <div
                    class={["h-full rounded-full", get_confidence_color(suggestion.confidence)]}
                    style={"width: #{suggestion.confidence * 100}%"}
                  ></div>
                </div>
              </div>

              <!-- Quick Actions -->
              <button
                type="button"
                class="text-green-600 hover:text-green-700 p-1 rounded"
                phx-click="accept_suggestion"
                phx-value-suggestion-id={suggestion.id}
                title="Accept suggestion"
                data-track-action="suggestion_accept"
              >
                <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
                </svg>
              </button>

              <button
                type="button"
                class="text-red-600 hover:text-red-700 p-1 rounded"
                phx-click="reject_suggestion"
                phx-value-suggestion-id={suggestion.id}
                title="Reject suggestion"
                data-track-action="suggestion_reject"
              >
                <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                </svg>
              </button>
            </div>
          </div>
        <% end %>
      </div>

      <!-- Learning Progress -->
      <div class="mt-4 pt-3 border-t border-gray-200 dark:border-gray-700">
        <div class="flex items-center justify-between text-xs text-gray-500 dark:text-gray-400">
          <span>Learning Progress</span>
          <span><%= get_learning_sessions_count(@user_id) %> sessions analyzed</span>
        </div>
        <div class="mt-1 w-full h-1 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden">
          <div
            class="h-full bg-blue-500 rounded-full transition-all duration-500"
            style={"width: #{min(@prediction_confidence * 100, 100)}%"}
          ></div>
        </div>
      </div>

      <!-- Feedback Learning -->
      <div class="mt-3 text-center">
        <button
          type="button"
          class="text-xs text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300"
          phx-click={JS.toggle(to: "#suggestion-feedback")}
        >
          Improve suggestions
        </button>

        <div id="suggestion-feedback" class="hidden mt-2">
          <div class="flex justify-center space-x-4">
            <button
              type="button"
              class="inline-flex items-center px-2 py-1 text-xs bg-green-100 dark:bg-green-900/20 text-green-700 dark:text-green-300 rounded"
              phx-click="provide_feedback"
              phx-value-feedback="helpful"
              phx-value-context={Jason.encode!(@current_context)}
            >
              👍 Helpful
            </button>
            <button
              type="button"
              class="inline-flex items-center px-2 py-1 text-xs bg-red-100 dark:bg-red-900/20 text-red-700 dark:text-red-300 rounded"
              phx-click="provide_feedback"
              phx-value-feedback="not_helpful"
              phx-value-context={Jason.encode!(@current_context)}
            >
              👎 Not helpful
            </button>
            <button
              type="button"
              class="inline-flex items-center px-2 py-1 text-xs bg-yellow-100 dark:bg-yellow-900/20 text-yellow-700 dark:text-yellow-300 rounded"
              phx-click="provide_feedback"
              phx-value-feedback="wrong_timing"
              phx-value-context={Jason.encode!(@current_context)}
            >
              ⏰ Wrong timing
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Adaptive accessibility controls with automatic adjustments

  ## Features:
  - Automatic font scaling based on reading patterns
  - Smart contrast adjustment for visual comfort
  - Motion reduction learning from user interactions
  - Voice control integration and learning
  """
  attr :user_id, :string, required: true
  attr :accessibility_profile, :map, required: true
  attr :auto_adjustments, :boolean, default: true
  attr :class, :string, default: ""

  def adaptive_accessibility(assigns) do
    ~H"""
    <div
      class={["adaptive-accessibility", @class]}
      phx-hook="AccessibilityLearner"
      id={"accessibility-#{@user_id}"}
      data-user-id={@user_id}
      data-auto-adjustments={@auto_adjustments}
      data-accessibility-profile={Jason.encode!(@accessibility_profile)}
    >
      <!-- Accessibility Quick Controls -->
      <div class="accessibility-panel fixed top-1/2 right-0 transform -translate-y-1/2 z-50">
        <div class="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-l-lg shadow-lg">
          <!-- Panel Toggle -->
          <button
            type="button"
            class="w-10 h-10 bg-blue-600 hover:bg-blue-700 text-white rounded-l-lg flex items-center justify-center"
            phx-click={JS.toggle_class("translate-x-full", to: "#accessibility-controls")}
            aria-label="Toggle accessibility controls"
          >
            <svg class="h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6V4m0 2a2 2 0 100 4m0-4a2 2 0 110 4m-6 8a2 2 0 100-4m0 4a2 2 0 100 4m0-4v2m0-6V4m6 6v10m6-2a2 2 0 100-4m0 4a2 2 0 100 4m0-4v2m0-6V4" />
            </svg>
          </button>

          <!-- Controls Panel -->
          <div
            id="accessibility-controls"
            class="w-64 p-4 transform translate-x-full transition-transform duration-300"
          >
            <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
              Accessibility Controls
            </h3>

            <!-- Font Size Control -->
            <div class="mb-4">
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Font Size
                <%= if @accessibility_profile.font_scaling_auto do %>
                  <span class="text-xs text-blue-600 dark:text-blue-400">(Auto-adjusting)</span>
                <% end %>
              </label>
              <div class="flex items-center space-x-2">
                <button
                  type="button"
                  class="w-8 h-8 bg-gray-100 dark:bg-gray-700 rounded flex items-center justify-center hover:bg-gray-200 dark:hover:bg-gray-600"
                  phx-click="adjust_font_size"
                  phx-value-direction="decrease"
                  data-track-adjustment="font_size_decrease"
                >
                  <span class="text-lg">A</span>
                </button>

                <div class="flex-1">
                  <input
                    type="range"
                    min="80"
                    max="200"
                    value={@accessibility_profile.font_scale || 100}
                    class="w-full h-2 bg-gray-200 dark:bg-gray-700 rounded-lg appearance-none cursor-pointer"
                    phx-change="set_font_scale"
                    data-track-adjustment="font_scale"
                  />
                </div>

                <button
                  type="button"
                  class="w-8 h-8 bg-gray-100 dark:bg-gray-700 rounded flex items-center justify-center hover:bg-gray-200 dark:hover:bg-gray-600"
                  phx-click="adjust_font_size"
                  phx-value-direction="increase"
                  data-track-adjustment="font_size_increase"
                >
                  <span class="text-xl">A</span>
                </button>
              </div>
            </div>

            <!-- Contrast Control -->
            <div class="mb-4">
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Contrast
                <%= if @accessibility_profile.contrast_auto do %>
                  <span class="text-xs text-blue-600 dark:text-blue-400">(Auto-adjusting)</span>
                <% end %>
              </label>
              <div class="space-y-2">
                <button
                  type="button"
                  class={[
                    "w-full py-2 px-3 text-sm rounded border transition-colors duration-200",
                    (@accessibility_profile.contrast_level == "normal" &&
                      "bg-blue-600 text-white border-blue-600" ||
                      "bg-white dark:bg-gray-800 text-gray-700 dark:text-gray-300 border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-700")
                  ]}
                  phx-click="set_contrast_level"
                  phx-value-level="normal"
                  data-track-adjustment="contrast_normal"
                >
                  Normal
                </button>
                <button
                  type="button"
                  class={[
                    "w-full py-2 px-3 text-sm rounded border transition-colors duration-200",
                    (@accessibility_profile.contrast_level == "high" &&
                      "bg-blue-600 text-white border-blue-600" ||
                      "bg-white dark:bg-gray-800 text-gray-700 dark:text-gray-300 border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-700")
                  ]}
                  phx-click="set_contrast_level"
                  phx-value-level="high"
                  data-track-adjustment="contrast_high"
                >
                  High Contrast
                </button>
                <button
                  type="button"
                  class={[
                    "w-full py-2 px-3 text-sm rounded border transition-colors duration-200",
                    (@accessibility_profile.contrast_level == "maximum" &&
                      "bg-blue-600 text-white border-blue-600" ||
                      "bg-white dark:bg-gray-800 text-gray-700 dark:text-gray-300 border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-700")
                  ]}
                  phx-click="set_contrast_level"
                  phx-value-level="maximum"
                  data-track-adjustment="contrast_maximum"
                >
                  Maximum Contrast
                </button>
              </div>
            </div>

            <!-- Motion Control -->
            <div class="mb-4">
              <label class="flex items-center">
                <input
                  type="checkbox"
                  class="rounded border-gray-300 dark:border-gray-600 text-blue-600 focus:ring-blue-500"
                  checked={@accessibility_profile.reduce_motion}
                  phx-change="toggle_reduce_motion"
                  data-track-adjustment="motion_toggle"
                />
                <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">
                  Reduce Motion
                  <%= if @accessibility_profile.motion_auto do %>
                    <span class="text-xs text-blue-600 dark:text-blue-400">(Auto-detected)</span>
                  <% end %>
                </span>
              </label>
            </div>

            <!-- Voice Control -->
            <div class="mb-4">
              <label class="flex items-center">
                <input
                  type="checkbox"
                  class="rounded border-gray-300 dark:border-gray-600 text-blue-600 focus:ring-blue-500"
                  checked={@accessibility_profile.voice_control_enabled}
                  phx-change="toggle_voice_control"
                  data-track-adjustment="voice_control_toggle"
                />
                <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">
                  Voice Control
                </span>
              </label>
            </div>

            <!-- Auto-Learning Toggle -->
            <div class="border-t border-gray-200 dark:border-gray-700 pt-4">
              <label class="flex items-center">
                <input
                  type="checkbox"
                  class="rounded border-gray-300 dark:border-gray-600 text-blue-600 focus:ring-blue-500"
                  checked={@auto_adjustments}
                  phx-change="toggle_auto_adjustments"
                  data-track-adjustment="auto_adjustments_toggle"
                />
                <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">
                  Auto-adjust based on usage
                </span>
              </label>
              <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                Learn from your behavior and automatically adjust settings
              </p>
            </div>
          </div>
        </div>
      </div>

      <!-- Global Accessibility Styles -->
      <style>
        <%= if @accessibility_profile.font_scale && @accessibility_profile.font_scale != 100 do %>
          html { font-size: <%= @accessibility_profile.font_scale %>%; }
        <% end %>

        <%= if @accessibility_profile.contrast_level == "high" do %>
          :root {
            --text-contrast: 1.5;
            --border-contrast: 1.3;
          }
          .dark { filter: contrast(1.2); }
        <% end %>

        <%= if @accessibility_profile.contrast_level == "maximum" do %>
          :root {
            --text-contrast: 2.0;
            --border-contrast: 1.8;
          }
          .dark { filter: contrast(1.5) brightness(0.9); }
          * { border-color: #000 !important; }
          body { background: #fff !important; color: #000 !important; }
        <% end %>

        <%= if @accessibility_profile.reduce_motion do %>
          *, *::before, *::after {
            animation-duration: 0.01ms !important;
            animation-iteration-count: 1 !important;
            transition-duration: 0.01ms !important;
            scroll-behavior: auto !important;
          }
        <% end %>
      </style>
    </div>
    """
  end

  # Private widget components

  defp metrics_widget(assigns) do
    ~H"""
    <div class="space-y-2">
      <%= for metric <- @widget.metrics || [] do %>
        <div class="flex justify-between items-center">
          <span class="text-sm text-gray-600 dark:text-gray-400">
            <%= metric.label %>
          </span>
          <span class={["text-sm font-medium", get_metric_color(metric.trend)]}>
            <%= metric.value %>
            <%= if metric.trend do %>
              <span class="ml-1 text-xs">
                <%= if metric.trend > 0, do: "↗", else: "↘" %>
              </span>
            <% end %>
          </span>
        </div>
      <% end %>
    </div>
    """
  end

  defp chart_widget(assigns) do
    ~H"""
    <div id={"chart-container-#{@widget.id}"} class="h-32" phx-hook="MiniChart" data-chart-data={Jason.encode!(@widget.chart_data || %{})}>
      <canvas id={"chart-#{@widget.id}"}></canvas>
    </div>
    """
  end

  defp notifications_widget(assigns) do
    ~H"""
    <div class="space-y-2 max-h-32 overflow-y-auto">
      <%= for notification <- Enum.take(@widget.notifications || [], 3) do %>
        <div class="flex items-start space-x-2 p-2 bg-gray-50 dark:bg-gray-700 rounded">
          <div class={["w-2 h-2 rounded-full mt-1.5", get_notification_color(notification.type)]}></div>
          <div class="flex-1 min-w-0">
            <p class="text-sm text-gray-900 dark:text-gray-100 truncate">
              <%= notification.message %>
            </p>
            <p class="text-xs text-gray-500 dark:text-gray-400">
              <%= notification.time %>
            </p>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Private helper functions

  defp track_usage(event_type, metadata) do
    JS.push("track_usage", value: Map.merge(%{event_type: event_type}, metadata))
  end

  defp get_sidebar_position(layout, adaptation_level) do
    position = layout[:sidebar_position] || "left"
    case position do
      "right" when adaptation_level > 0.7 -> "order-last"
      "hidden" when adaptation_level > 0.5 -> "hidden"
      _ -> "order-first"
    end
  end

  defp get_grid_density(layout, adaptation_level) do
    density = layout[:grid_density] || "normal"
    case density do
      "compact" when adaptation_level > 0.6 -> "grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 xl:grid-cols-5"
      "spacious" when adaptation_level > 0.6 -> "grid-cols-1 lg:grid-cols-2"
      _ -> "grid-cols-1 sm:grid-cols-2 lg:grid-cols-3"
    end
  end

  defp get_widget_classes(widget, layout) do
    base_classes = ["transition-all", "duration-200"]
    priority_classes = case widget.priority do
      priority when priority > 0.8 -> ["col-span-2", "row-span-2"]
      priority when priority > 0.6 -> ["col-span-2"]
      _ -> []
    end
    personalized_classes = if widget.is_personalized do
      ["ring-2", "ring-blue-200", "dark:ring-blue-800"]
    else
      []
    end

    base_classes ++ priority_classes ++ personalized_classes
  end

  defp get_recommended_actions(_layout, _user_id) do
    # Placeholder - would be generated by AI based on user behavior
    [
      %{id: "create_report", label: "Create Report", event: "create_report", frequency: 0.8},
      %{id: "export_data", label: "Export Data", event: "export_data", frequency: 0.6},
      %{id: "schedule_task", label: "Schedule Task", event: "schedule_task", frequency: 0.4}
    ]
  end

  defp get_learning_status_classes(adaptation_level) when adaptation_level < 0.3 do
    "bg-yellow-100 text-yellow-800 dark:bg-yellow-900/20 dark:text-yellow-300"
  end
  defp get_learning_status_classes(adaptation_level) when adaptation_level < 0.7 do
    "bg-blue-100 text-blue-800 dark:bg-blue-900/20 dark:text-blue-300"
  end
  defp get_learning_status_classes(_) do
    "bg-green-100 text-green-800 dark:bg-green-900/20 dark:text-green-300"
  end

  defp get_learning_status_text(adaptation_level) when adaptation_level < 0.3, do: "Learning your preferences"
  defp get_learning_status_text(adaptation_level) when adaptation_level < 0.7, do: "Adapting to your behavior"
  defp get_learning_status_text(_), do: "Fully personalized"

  defp confidence_indicator_color(confidence) when confidence < 0.5, do: "bg-red-500"
  defp confidence_indicator_color(confidence) when confidence < 0.8, do: "bg-yellow-500"
  defp confidence_indicator_color(_), do: "bg-green-500"

  defp get_suggestion_priority_classes(:high), do: "border-blue-200 dark:border-blue-800 bg-blue-50 dark:bg-blue-900/20"
  defp get_suggestion_priority_classes(:medium), do: "border-yellow-200 dark:border-yellow-800 bg-yellow-50 dark:bg-yellow-900/20"
  defp get_suggestion_priority_classes(_), do: "border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-800"

  defp get_suggestion_icon_bg(:action), do: "bg-blue-500"
  defp get_suggestion_icon_bg(:navigation), do: "bg-green-500"
  defp get_suggestion_icon_bg(:optimization), do: "bg-purple-500"
  defp get_suggestion_icon_bg(_), do: "bg-gray-500"

  defp get_suggestion_icon_path(:action), do: "M13 10V3L4 14h7v7l9-11h-7z"
  defp get_suggestion_icon_path(:navigation), do: "M9 20l-5.447-2.724A1 1 0 013 16.382V5.618a1 1 0 01.553-.894L9 2l6 3v11l-6 4z"
  defp get_suggestion_icon_path(:optimization), do: "M13 10V3L4 14h7v7l9-11h-7z"
  defp get_suggestion_icon_path(_), do: "M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"

  defp get_confidence_color(confidence) when confidence < 0.5, do: "bg-red-400"
  defp get_confidence_color(confidence) when confidence < 0.8, do: "bg-yellow-400"
  defp get_confidence_color(_), do: "bg-green-400"

  defp get_learning_sessions_count(_user_id) do
    # Placeholder - would fetch from user analytics
    42
  end

  defp get_metric_color(trend) when trend > 0, do: "text-green-600 dark:text-green-400"
  defp get_metric_color(trend) when trend < 0, do: "text-red-600 dark:text-red-400"
  defp get_metric_color(_), do: "text-gray-600 dark:text-gray-400"

  defp get_notification_color(:error), do: "bg-red-500"
  defp get_notification_color(:warning), do: "bg-yellow-500"
  defp get_notification_color(:success), do: "bg-green-500"
  defp get_notification_color(_), do: "bg-blue-500"
end