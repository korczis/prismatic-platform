defmodule PrismaticWeb.Components.AiDriftComponents do
  @moduledoc """
  Reusable components for AI Drift Calibration Laboratory dashboard.
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  attr :environment, :string, required: true
  def environment_badge(assigns) do
    ~H"""
    <span class={[
      "px-3 py-1 rounded-full text-sm font-medium",
      environment_badge_class(@environment)
    ]}>
      <%= String.upcase(@environment) %>
    </span>
    """
  end

  attr :health, :integer, required: true
  def health_status_indicator(assigns) do
    ~H"""
    <div class="flex items-center space-x-2">
      <div class={[
        "w-3 h-3 rounded-full",
        health_indicator_class(@health)
      ]}>
      </div>
      <span class="text-sm text-gray-300">
        Health: <%= @health %>%
      </span>
    </div>
    """
  end

  attr :current_range, :string, required: true
  def time_range_selector(assigns) do
    ~H"""
    <select
      phx-change="change_time_range"
      name="range"
      class="bg-gray-700 border border-gray-600 text-white rounded px-3 py-2 text-sm"
    >
      <option value="1h" selected={@current_range == "1h"}>Last Hour</option>
      <option value="6h" selected={@current_range == "6h"}>Last 6 Hours</option>
      <option value="24h" selected={@current_range == "24h"}>Last 24 Hours</option>
      <option value="7d" selected={@current_range == "7d"}>Last 7 Days</option>
      <option value="30d" selected={@current_range == "30d"}>Last 30 Days</option>
    </select>
    """
  end

  attr :enabled, :boolean, required: true
  def auto_refresh_toggle(assigns) do
    ~H"""
    <button
      phx-click="toggle_auto_refresh"
      class={[
        "flex items-center space-x-2 px-4 py-2 rounded-lg transition-colors",
        if(@enabled, do: "bg-green-600 hover:bg-green-700", else: "bg-gray-600 hover:bg-gray-700")
      ]}
    >
      <div class={[
        "w-2 h-2 rounded-full",
        if(@enabled, do: "bg-green-300 animate-pulse", else: "bg-gray-400")
      ]}>
      </div>
      <span class="text-sm">
        <%= if @enabled, do: "Auto Refresh", else: "Manual" %>
      </span>
    </button>
    """
  end

  attr :title, :string, required: true
  attr :value, :any, required: true
  attr :format, :string, default: "number"
  attr :trend, :atom, default: :stable
  attr :alert, :boolean, default: false
  def kpi_card(assigns) do
    ~H"""
    <div class={[
      "bg-gray-800 rounded-lg p-6 border",
      if(@alert, do: "border-red-500", else: "border-gray-700")
    ]}>
      <div class="flex items-center justify-between mb-2">
        <h3 class="text-sm font-medium text-gray-300"><%= @title %></h3>
        <.trend_indicator trend={@trend} />
      </div>
      <div class="text-3xl font-bold text-white">
        <%= format_kpi_value(@value, @format) %>
      </div>
      <%= if @alert do %>
        <div class="mt-2 text-sm text-red-400">
          ⚠ Threshold exceeded
        </div>
      <% end %>
    </div>
    """
  end

  attr :trend, :atom, required: true
  def trend_indicator(assigns) do
    ~H"""
    <div class={[
      "flex items-center text-sm",
      trend_color_class(@trend)
    ]}>
      <%= case @trend do %>
        <% :up -> %>
          <.icon name="hero-arrow-trending-up" class="w-4 h-4" />
        <% :down -> %>
          <.icon name="hero-arrow-trending-down" class="w-4 h-4" />
        <% :stable -> %>
          <.icon name="hero-minus" class="w-4 h-4" />
      <% end %>
    </div>
    """
  end

  slot :inner_block, required: true
  def card(assigns) do
    ~H"""
    <div class="bg-gray-800 rounded-lg border border-gray-700 overflow-hidden">
      <%= render_slot(@inner_block) %>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :actions, :list, default: []
  def card_header(assigns) do
    ~H"""
    <div class="px-6 py-4 border-b border-gray-700 flex items-center justify-between">
      <h3 class="text-lg font-semibold text-white"><%= @title %></h3>
      <%= if @actions != [] do %>
        <div class="flex items-center space-x-2">
          <%= for action <- @actions do %>
            <%= action %>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  attr :detections, :list, required: true
  def detection_timeline(assigns) do
    ~H"""
    <div class="p-6">
      <%= if Enum.empty?(@detections) do %>
        <div class="text-center text-gray-400 py-8">
          <.icon name="hero-chart-bar" class="w-12 h-12 mx-auto mb-4" />
          <p>No recent detection events</p>
        </div>
      <% else %>
        <div class="space-y-3 max-h-96 overflow-y-auto">
          <%= for detection <- Enum.take(@detections, 20) do %>
            <.detection_event detection={detection} />
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  attr :detection, :map, required: true
  def detection_event(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-700 rounded-lg">
      <div class="flex items-center space-x-3">
        <div class={[
          "w-3 h-3 rounded-full",
          if(@detection.detected, do: "bg-red-500", else: "bg-green-500")
        ]}>
        </div>
        <div>
          <div class="text-sm font-medium text-white">
            <%= if @detection.detected, do: "Drift Detected", else: "No Drift" %>
          </div>
          <div class="text-xs text-gray-400">
            P(<%= Float.round(@detection.probability, 3) %>) |
            T(<%= Float.round(@detection.threshold, 3) %>) |
            v<%= @detection.policy_version %>
          </div>
        </div>
      </div>
      <div class="text-right">
        <div class="text-xs text-gray-400">
          <%= format_timestamp(@detection.timestamp) %>
        </div>
        <div class="text-xs text-gray-500">
          <%= @detection.duration %>ms
        </div>
      </div>
    </div>
    """
  end

  attr :policies, :list, required: true
  def policy_status_list(assigns) do
    ~H"""
    <div class="p-6">
      <%= if Enum.empty?(@policies) do %>
        <div class="text-center text-gray-400 py-8">
          <.icon name="hero-document-text" class="w-12 h-12 mx-auto mb-4" />
          <p>No active policies</p>
        </div>
      <% else %>
        <div class="space-y-3">
          <%= for policy <- @policies do %>
            <.policy_status_item policy={policy} />
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  attr :policy, :map, required: true
  def policy_status_item(assigns) do
    ~H"""
    <div class="p-3 bg-gray-700 rounded-lg">
      <div class="flex items-center justify-between mb-2">
        <div class="font-medium text-white"><%= @policy.name %></div>
        <.policy_status_badge status={@policy.status} />
      </div>
      <div class="text-sm text-gray-400">
        Version: <%= @policy.version %> |
        Profile: <%= @policy.profile %> |
        Threshold: <%= Float.round(AiDrift.Enterprise.Policy.calculate_threshold(@policy), 3) %>
      </div>
      <div class="mt-2 flex items-center space-x-2">
        <button
          phx-click="emergency_rollback"
          phx-value-policy_id={@policy.id}
          class="text-xs bg-red-600 hover:bg-red-700 px-2 py-1 rounded transition-colors"
          onclick="return confirm('Are you sure you want to initiate emergency rollback?')"
        >
          Emergency Rollback
        </button>
      </div>
    </div>
    """
  end

  attr :status, :atom, required: true
  def policy_status_badge(assigns) do
    ~H"""
    <span class={[
      "px-2 py-1 rounded text-xs font-medium",
      policy_status_class(@status)
    ]}>
      <%= String.upcase(to_string(@status)) %>
    </span>
    """
  end

  attr :metrics, :map, required: true
  def calibration_metrics(assigns) do
    ~H"""
    <div class="p-6">
      <div class="grid grid-cols-2 gap-4">
        <.metric_item label="Accuracy" value={@metrics.accuracy} format="percentage" />
        <.metric_item label="Precision" value={@metrics.precision} format="percentage" />
        <.metric_item label="Recall" value={@metrics.recall} format="percentage" />
        <.metric_item label="F1 Score" value={@metrics.f1_score} format="percentage" />
      </div>
      <div class="mt-4 pt-4 border-t border-gray-600">
        <.metric_item
          label="Calibration Error"
          value={@metrics.calibration_error}
          format="percentage"
          alert={@metrics.calibration_error > 0.1}
        />
      </div>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :format, :string, default: "number"
  attr :alert, :boolean, default: false
  def metric_item(assigns) do
    ~H"""
    <div class={[
      "p-3 bg-gray-700 rounded",
      if(@alert, do: "border border-red-500", else: "")
    ]}>
      <div class="text-xs text-gray-400 mb-1"><%= @label %></div>
      <div class={[
        "text-lg font-semibold",
        if(@alert, do: "text-red-400", else: "text-white")
      ]}>
        <%= format_kpi_value(@value, @format) %>
      </div>
    </div>
    """
  end

  attr :deployments, :list, required: true
  def deployment_history(assigns) do
    ~H"""
    <div class="p-6">
      <%= if Enum.empty?(@deployments) do %>
        <div class="text-center text-gray-400 py-8">
          <.icon name="hero-rocket-launch" class="w-12 h-12 mx-auto mb-4" />
          <p>No recent deployments</p>
        </div>
      <% else %>
        <div class="space-y-3 max-h-96 overflow-y-auto">
          <%= for deployment <- @deployments do %>
            <.deployment_item deployment={deployment} />
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  attr :deployment, :map, required: true
  def deployment_item(assigns) do
    ~H"""
    <div class="p-3 bg-gray-700 rounded-lg">
      <div class="flex items-center justify-between mb-2">
        <div class="font-medium text-white">
          <%= @deployment.policy_name %> v<%= @deployment.policy_version %>
        </div>
        <.deployment_status_badge status={@deployment.status} />
      </div>
      <div class="text-sm text-gray-400">
        <%= @deployment.environment %> | <%= @deployment.rollout_strategy %>
        <%= if @deployment.is_rollback do %>
          | ROLLBACK
        <% end %>
      </div>
      <div class="mt-2 flex items-center justify-between">
        <div class="text-xs text-gray-500">
          <%= format_timestamp(@deployment.started_at) %>
        </div>
        <div class="text-xs text-gray-500">
          <%= if @deployment.duration, do: "#{@deployment.duration}s", else: "Running..." %>
        </div>
      </div>
    </div>
    """
  end

  attr :status, :atom, required: true
  def deployment_status_badge(assigns) do
    ~H"""
    <span class={[
      "px-2 py-1 rounded text-xs font-medium",
      deployment_status_class(@status)
    ]}>
      <%= String.upcase(to_string(@status)) %>
    </span>
    """
  end

  attr :alerts, :list, required: true
  def alerts_panel(assigns) do
    ~H"""
    <div class="p-6">
      <%= if Enum.empty?(@alerts) do %>
        <div class="text-center text-gray-400 py-8">
          <.icon name="hero-check-circle" class="w-12 h-12 mx-auto mb-4 text-green-500" />
          <p>No active alerts</p>
        </div>
      <% else %>
        <div class="space-y-3">
          <%= for alert <- @alerts do %>
            <.alert_item alert={alert} />
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  attr :alert, :map, required: true
  def alert_item(assigns) do
    ~H"""
    <div class={[
      "p-4 rounded-lg border-l-4",
      alert_class(@alert.severity)
    ]}>
      <div class="flex items-start justify-between">
        <div class="flex-1">
          <div class="flex items-center space-x-2 mb-1">
            <.alert_icon severity={@alert.severity} />
            <span class="font-medium text-white">
              <%= severity_label(@alert.severity) %>
            </span>
          </div>
          <div class="text-sm text-gray-300"><%= @alert.message %></div>
          <div class="text-xs text-gray-500 mt-1">
            <%= format_timestamp(@alert.timestamp) %>
            <%= if @alert.policy_id do %>
              | Policy: <%= @alert.policy_id %>
            <% end %>
          </div>
        </div>
        <button class="text-gray-400 hover:text-white">
          <.icon name="hero-x-mark" class="w-4 h-4" />
        </button>
      </div>
    </div>
    """
  end

  attr :severity, :atom, required: true
  def alert_icon(assigns) do
    ~H"""
    <%= case @severity do %>
      <% :critical -> %>
        <.icon name="hero-exclamation-triangle" class="w-4 h-4 text-red-500" />
      <% :warning -> %>
        <.icon name="hero-exclamation-triangle" class="w-4 h-4 text-yellow-500" />
      <% :info -> %>
        <.icon name="hero-information-circle" class="w-4 h-4 text-blue-500" />
    <% end %>
    """
  end

  # Helper functions for styling

  defp environment_badge_class("production"), do: "bg-red-500 text-white"
  defp environment_badge_class("staging"), do: "bg-yellow-500 text-black"
  defp environment_badge_class("development"), do: "bg-green-500 text-white"
  defp environment_badge_class(_), do: "bg-gray-500 text-white"

  defp health_indicator_class(health) when health >= 80, do: "bg-green-500"
  defp health_indicator_class(health) when health >= 60, do: "bg-yellow-500"
  defp health_indicator_class(_), do: "bg-red-500"

  defp trend_color_class(:up), do: "text-green-400"
  defp trend_color_class(:down), do: "text-red-400"
  defp trend_color_class(:stable), do: "text-gray-400"

  defp policy_status_class(:active), do: "bg-green-500 text-white"
  defp policy_status_class(:inactive), do: "bg-gray-500 text-white"
  defp policy_status_class(:deprecated), do: "bg-yellow-500 text-black"

  defp deployment_status_class(:completed), do: "bg-green-500 text-white"
  defp deployment_status_class(:in_progress), do: "bg-blue-500 text-white"
  defp deployment_status_class(:failed), do: "bg-red-500 text-white"
  defp deployment_status_class(:rolled_back), do: "bg-orange-500 text-white"

  defp alert_class(:critical), do: "bg-red-900 border-red-500"
  defp alert_class(:warning), do: "bg-yellow-900 border-yellow-500"
  defp alert_class(:info), do: "bg-blue-900 border-blue-500"

  defp severity_label(:critical), do: "Critical Alert"
  defp severity_label(:warning), do: "Warning"
  defp severity_label(:info), do: "Information"

  # Value formatting functions

  defp format_kpi_value(value, "percentage") when is_number(value) do
    "#{Float.round(value * 100, 1)}%"
  end

  defp format_kpi_value(value, "health_score") when is_number(value) do
    "#{value}%"
  end

  defp format_kpi_value(value, _format) when is_number(value) do
    :erlang.float_to_binary(value, [:compact, {:decimals, 2}])
  end

  defp format_kpi_value(value, _format), do: to_string(value)

  defp format_timestamp(%DateTime{} = datetime) do
    datetime
    |> DateTime.to_time()
    |> Time.truncate(:second)
    |> Time.to_string()
  end

  defp format_timestamp(_), do: "Unknown"
end