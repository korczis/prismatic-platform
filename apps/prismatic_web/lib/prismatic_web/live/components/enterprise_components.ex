defmodule PrismaticWebWeb.EnterpriseComponents do
  @moduledoc """
  Modular interactive LiveView components for Enterprise dashboards.

  Provides reusable, interactive components with real-time updates and consistent UX patterns:
  - Interactive metric cards with trend indicators and drill-down actions
  - Real-time progress bars with smooth animations
  - Live status badges with click actions and state management
  - Dynamic data tables with sorting, filtering, and live updates
  - Interactive modals with forms and validation
  - Live notification toasts with animations and auto-dismiss
  """
  use Phoenix.LiveComponent

  import Phoenix.HTML.Form
  import PrismaticWeb.CoreComponents

  # Interactive Metric Card with live updates and trend indicators
  def metric_card(assigns) do
    assigns = assign_defaults(assigns, %{
      trend: nil,
      trend_percent: nil,
      icon: nil,
      color: "blue",
      clickable: false,
      loading: false
    })

    ~H"""
    <div
      class={[
        "bg-white/[0.03] rounded-lg border border-white/5 p-6 transition-all duration-200",
        @clickable && "hover:bg-white/[0.05] cursor-pointer hover:border-white/10",
        @loading && "animate-pulse"
      ]}
      {if @clickable, do: [phx_click: "metric_clicked", phx_value_metric: @id], else: []}
    >
      <div class="flex items-center justify-between">
        <div class="flex-1">
          <p class="text-sm text-gray-400">{@title}</p>
          <div class="flex items-center mt-1">
            <p class={[
              "text-2xl font-bold",
              get_color_class(@color, :text)
            ]}>
              {if @loading, do: "Loading...", else: format_value(@value, @format)}
            </p>

            <%= if @trend && @trend_percent do %>
              <span class={[
                "ml-2 text-sm font-medium inline-flex items-center px-2.5 py-0.5 rounded-full",
                case @trend do
                  :up -> "text-green-300 bg-green-500/10"
                  :down -> "text-red-300 bg-red-500/10"
                  :neutral -> "text-gray-300 bg-gray-500/10"
                end
              ]}>
                <svg class="w-3 h-3 mr-1" fill="currentColor" viewBox="0 0 20 20">
                  {case @trend do
                    :up -> ~s(<path d="M3 10l7-7 7 7-1.5 1.5L10 6l-5.5 5.5L3 10z"/>)
                    :down -> ~s(<path d="M17 10l-7 7-7-7 1.5-1.5L10 14l5.5-5.5L17 10z"/>)
                    :neutral -> ~s(<path d="M3 10h14v2H3z"/>)
                  end}
                </svg>
                {format_percent(@trend_percent)}
              </span>
            <% end %>
          </div>

          <%= if @subtitle do %>
            <p class="text-xs text-gray-500 mt-1">{@subtitle}</p>
          <% end %>
        </div>

        <%= if @icon do %>
          <div class={[
            "flex items-center justify-center w-12 h-12 rounded-lg",
            get_color_class(@color, :bg)
          ]}>
            <.icon name={@icon} class="w-6 h-6 text-white" />
          </div>
        <% end %>
      </div>

      {if @children do}
        <div class="mt-4 border-t border-white/5 pt-4">
          {@children}
        </div>
      {end}
    </div>
    """
  end

  # Real-time Progress Bar with smooth animations
  def live_progress_bar(assigns) do
    assigns = assign_defaults(assigns, %{
      color: "blue",
      size: "md", # sm, md, lg
      animated: true,
      show_percentage: true,
      striped: false
    })

    ~H"""
    <div class="w-full">
      {if @label do}
        <div class="flex justify-between items-center mb-2">
          <span class="text-sm text-gray-300">{@label}</span>
          {if @show_percentage do}
            <span class="text-sm text-gray-400">{@value}%</span>
          {end}
        </div>
      {end}

      <div class={[
        "bg-gray-700 rounded-full overflow-hidden",
        case @size do
          "sm" -> "h-2"
          "md" -> "h-3"
          "lg" -> "h-4"
        end
      ]}>
        <div
          class={[
            "h-full transition-all duration-500 ease-out rounded-full",
            get_color_class(@color, :bg),
            @striped && "bg-stripes",
            @animated && "bg-animate"
          ]}
          style={"width: #{min(@value, 100)}%"}
        >
          {if @animated do}
            <div class="h-full w-full bg-gradient-to-r from-transparent via-white/20 to-transparent animate-pulse"></div>
          {end}
        </div>
      </div>

      {if @description do}
        <p class="text-xs text-gray-500 mt-1">{@description}</p>
      {end}
    </div>
    """
  end

  # Interactive Status Badge with click actions
  def status_badge(assigns) do
    assigns = assign_defaults(assigns, %{
      clickable: false,
      size: "md", # sm, md, lg
      variant: "solid" # solid, outline, soft
    })

    ~H"""
    <span
      class={[
        "inline-flex items-center font-medium rounded-full transition-all duration-200",
        get_badge_classes(@status, @variant, @size),
        @clickable && "cursor-pointer hover:scale-105 hover:shadow-lg"
      ]}
      {if @clickable, do: [phx_click: "status_clicked", phx_value_status: @status], else: []}
    >
      <div class={[
        "rounded-full mr-1.5",
        case @size do
          "sm" -> "w-1.5 h-1.5"
          "md" -> "w-2 h-2"
          "lg" -> "w-2.5 h-2.5"
        end,
        get_status_dot_color(@status)
      ]}>
      </div>
      {@label}
    </span>
    """
  end

  # Live Data Table with sorting and filtering
  def live_data_table(assigns) do
    assigns = assign_defaults(assigns, %{
      sortable: true,
      filterable: true,
      paginated: true,
      selectable: false,
      actions: [],
      empty_message: "No data available",
      loading: false
    })

    ~H"""
    <div class="bg-white/[0.03] rounded-lg border border-white/5">
      {if @title do}
        <div class="px-6 py-4 border-b border-white/5">
          <div class="flex items-center justify-between">
            <h3 class="text-lg font-semibold text-white">{@title}</h3>

            {if @filterable do}
              <div class="flex items-center space-x-4">
                <.input
                  type="search"
                  placeholder="Search..."
                  value=""
                  phx-change="table_filter"
                  phx-target={@myself}
                  class="bg-white/5 border-white/10 text-white"
                />
              </div>
            {end}
          </div>
        </div>
      {end}

      <div class="overflow-x-auto">
        <table class="min-w-full divide-y divide-white/5">
          <thead class="bg-white/[0.02]">
            <tr>
              {if @selectable do}
                <th class="px-6 py-3 text-left">
                  <input
                    type="checkbox"
                    class="rounded border-white/20 bg-white/5 text-indigo-600 focus:ring-indigo-500"
                    phx-click="toggle_all"
                    phx-target={@myself}
                  />
                </th>
              {end}

              {for column <- @columns do}
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                  {if @sortable && column.sortable do}
                    <button
                      class="group inline-flex items-center hover:text-gray-300 transition-colors"
                      phx-click="sort_column"
                      phx-value-column={column.key}
                      phx-target={@myself}
                    >
                      {column.label}
                      <svg class="ml-1 w-3 h-3 text-gray-500 group-hover:text-gray-300" fill="currentColor" viewBox="0 0 20 20">
                        <path d="M5 8l5-5 5 5H5zM5 12l5 5 5-5H5z"/>
                      </svg>
                    </button>
                  {else}
                    {column.label}
                  {end}
                </th>
              {end}

              {if length(@actions) > 0 do}
                <th class="px-6 py-3 text-right text-xs font-medium text-gray-400 uppercase tracking-wider">
                  Actions
                </th>
              {end}
            </tr>
          </thead>

          <tbody class="divide-y divide-white/5">
            {if @loading do}
              <tr>
                <td colspan={length(@columns) + if(@selectable, do: 1, else: 0) + if(length(@actions) > 0, do: 1, else: 0)} class="px-6 py-8 text-center">
                  <div class="flex items-center justify-center">
                    <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-indigo-500"></div>
                    <span class="ml-3 text-gray-400">Loading...</span>
                  </div>
                </td>
              </tr>
            {else if length(@rows) == 0 do}
              <tr>
                <td colspan={length(@columns) + if(@selectable, do: 1, else: 0) + if(length(@actions) > 0, do: 1, else: 0)} class="px-6 py-8 text-center text-gray-400">
                  {@empty_message}
                </td>
              </tr>
            {else}
              {for {row, index} <- Enum.with_index(@rows) do}
                <tr class="hover:bg-white/[0.02] transition-colors">
                  {if @selectable do}
                    <td class="px-6 py-4">
                      <input
                        type="checkbox"
                        class="rounded border-white/20 bg-white/5 text-indigo-600 focus:ring-indigo-500"
                        phx-click="toggle_row"
                        phx-value-index={index}
                        phx-target={@myself}
                      />
                    </td>
                  {end}

                  {for column <- @columns do}
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-300">
                      {render_cell_content(row, column)}
                    </td>
                  {end}

                  {if length(@actions) > 0 do}
                    <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                      <div class="flex items-center justify-end space-x-2">
                        {for action <- @actions do}
                          <button
                            class={[
                              "inline-flex items-center px-2.5 py-1.5 rounded text-xs font-medium transition-colors",
                              get_action_classes(action.variant || "primary")
                            ]}
                            phx-click={action.event}
                            phx-value-id={get_row_id(row)}
                            phx-target={@myself}
                          >
                            {if action.icon do}
                              <.icon name={action.icon} class="w-3 h-3 mr-1" />
                            {end}
                            {action.label}
                          </button>
                        {end}
                      </div>
                    </td>
                  {end}
                </tr>
              {end}
            {end}
          </tbody>
        </table>
      </div>

      {if @paginated && length(@rows) > 0 do}
        <div class="px-6 py-3 border-t border-white/5">
          <div class="flex items-center justify-between">
            <div class="text-sm text-gray-400">
              Showing {@page_info.start} to {@page_info.end} of {@page_info.total} entries
            </div>
            <div class="flex items-center space-x-2">
              <button
                class="px-3 py-1 text-sm rounded border border-white/20 hover:bg-white/5 disabled:opacity-50"
                disabled={@page_info.current_page <= 1}
                phx-click="previous_page"
                phx-target={@myself}
              >
                Previous
              </button>
              <span class="text-sm text-gray-400">
                Page {@page_info.current_page} of {@page_info.total_pages}
              </span>
              <button
                class="px-3 py-1 text-sm rounded border border-white/20 hover:bg-white/5 disabled:opacity-50"
                disabled={@page_info.current_page >= @page_info.total_pages}
                phx-click="next_page"
                phx-target={@myself}
              >
                Next
              </button>
            </div>
          </div>
        </div>
      {end}
    </div>
    """
  end

  # Interactive Modal with forms and validation
  def interactive_modal(assigns) do
    assigns = assign_defaults(assigns, %{
      size: "md", # sm, md, lg, xl
      closable: true,
      backdrop_click_close: true
    })

    ~H"""
    <div
      class="fixed inset-0 z-50 overflow-y-auto"
      phx-window-keydown="close_modal"
      phx-key="escape"
      style="display: none;"
      x-data="{ show: false }"
      x-show="show"
      x-transition:enter="transition ease-out duration-300"
      x-transition:enter-start="opacity-0"
      x-transition:enter-end="opacity-100"
      x-transition:leave="transition ease-in duration-200"
      x-transition:leave-start="opacity-100"
      x-transition:leave-end="opacity-0"
    >
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <div
          class="fixed inset-0 bg-gray-900 bg-opacity-75 transition-opacity"
          {if @backdrop_click_close, do: [phx_click: "close_modal"], else: []}
        ></div>

        <span class="hidden sm:inline-block sm:align-middle sm:h-screen" aria-hidden="true">&#8203;</span>

        <div
          class={[
            "inline-block align-bottom bg-gray-800 rounded-lg border border-white/10 text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle",
            case @size do
              "sm" -> "sm:max-w-sm sm:w-full"
              "md" -> "sm:max-w-lg sm:w-full"
              "lg" -> "sm:max-w-2xl sm:w-full"
              "xl" -> "sm:max-w-4xl sm:w-full"
            end
          ]}
          x-transition:enter="transition ease-out duration-300"
          x-transition:enter-start="opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"
          x-transition:enter-end="opacity-100 translate-y-0 sm:scale-100"
          x-transition:leave="transition ease-in duration-200"
          x-transition:leave-start="opacity-100 translate-y-0 sm:scale-100"
          x-transition:leave-end="opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"
        >
          {if @title do}
            <div class="px-6 py-4 border-b border-white/10">
              <div class="flex items-center justify-between">
                <h3 class="text-lg font-semibold text-white">{@title}</h3>
                {if @closable do}
                  <button
                    class="text-gray-400 hover:text-gray-300 transition-colors"
                    phx-click="close_modal"
                  >
                    <.icon name="hero-x-mark" class="w-5 h-5" />
                  </button>
                {end}
              </div>
            </div>
          {end}

          <div class="px-6 py-4">
            {@children}
          </div>

          {if @actions do}
            <div class="px-6 py-4 bg-gray-700/50 border-t border-white/10 flex justify-end space-x-3">
              {for action <- @actions do}
                <.button
                  type="button"
                  phx-click={action.event}
                  class={get_action_classes(action.variant || "secondary")}
                >
                  {action.label}
                </.button>
              {end}
            </div>
          {end}
        </div>
      </div>
    </div>
    """
  end

  # Live Notification Toast with animations
  def notification_toast(assigns) do
    assigns = assign_defaults(assigns, %{
      type: "info", # success, error, warning, info
      position: "top-right", # top-right, top-left, bottom-right, bottom-left
      duration: 5000,
      closable: true
    })

    ~H"""
    <div
      class={[
        "fixed z-50 pointer-events-none",
        case @position do
          "top-right" -> "top-4 right-4"
          "top-left" -> "top-4 left-4"
          "bottom-right" -> "bottom-4 right-4"
          "bottom-left" -> "bottom-4 left-4"
        end
      ]}
      x-data={"{ show: true, timeout: null }"}
      x-init="timeout = setTimeout(() => show = false, #{@duration})"
      x-show="show"
      x-transition:enter="transition ease-out duration-300"
      x-transition:enter-start="opacity-0 translate-y-2 sm:translate-x-2"
      x-transition:enter-end="opacity-100 translate-y-0 sm:translate-x-0"
      x-transition:leave="transition ease-in duration-200"
      x-transition:leave-start="opacity-100 translate-y-0 sm:translate-x-0"
      x-transition:leave-end="opacity-0 translate-y-2 sm:translate-x-2"
    >
      <div
        class={[
          "pointer-events-auto w-full max-w-sm rounded-lg shadow-lg border",
          get_toast_classes(@type)
        ]}
      >
        <div class="p-4">
          <div class="flex items-start">
            <div class="flex-shrink-0">
              <.icon name={get_toast_icon(@type)} class="w-5 h-5" />
            </div>
            <div class="ml-3 flex-1">
              {if @title do}
                <p class="text-sm font-medium">{@title}</p>
              {end}
              <p class="text-sm opacity-90">{@message}</p>
            </div>
            {if @closable do}
              <div class="ml-4 flex-shrink-0 flex">
                <button
                  class="inline-flex rounded-md hover:opacity-75 focus:outline-none"
                  x-on:click="show = false"
                >
                  <.icon name="hero-x-mark" class="w-4 h-4" />
                </button>
              </div>
            {end}
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp assign_defaults(assigns, defaults) do
    Enum.reduce(defaults, assigns, fn {key, default_value}, acc ->
      Map.put_new(acc, key, default_value)
    end)
  end

  defp format_value(value, format \\ nil)
  defp format_value(value, "currency"), do: "$#{:erlang.float_to_binary(value / 1, decimals: 2)}M"
  defp format_value(value, "percentage"), do: "#{value}%"
  defp format_value(value, "number"), do: Number.Delimit.number_to_delimited(value)
  defp format_value(value, _), do: to_string(value)

  defp format_percent(value) when is_number(value) do
    sign = if value >= 0, do: "+", else: ""
    "#{sign}#{:erlang.float_to_binary(value, decimals: 1)}%"
  end

  defp get_color_class(color, type) do
    colors = %{
      "blue" => %{
        text: "text-blue-400",
        bg: "bg-blue-500/20",
        border: "border-blue-500/30"
      },
      "green" => %{
        text: "text-green-400",
        bg: "bg-green-500/20",
        border: "border-green-500/30"
      },
      "red" => %{
        text: "text-red-400",
        bg: "bg-red-500/20",
        border: "border-red-500/30"
      },
      "yellow" => %{
        text: "text-yellow-400",
        bg: "bg-yellow-500/20",
        border: "border-yellow-500/30"
      },
      "purple" => %{
        text: "text-purple-400",
        bg: "bg-purple-500/20",
        border: "border-purple-500/30"
      }
    }

    get_in(colors, [color, type]) || "text-gray-400"
  end

  defp get_badge_classes(status, variant, size) do
    base_classes = case size do
      "sm" -> "px-2 py-1 text-xs"
      "md" -> "px-2.5 py-1.5 text-sm"
      "lg" -> "px-3 py-2 text-sm"
    end

    color_classes = case status do
      "active" ->
        case variant do
          "solid" -> "bg-green-500 text-white"
          "outline" -> "border border-green-500 text-green-400 bg-transparent"
          "soft" -> "bg-green-500/10 text-green-400"
        end
      "inactive" ->
        case variant do
          "solid" -> "bg-gray-500 text-white"
          "outline" -> "border border-gray-500 text-gray-400 bg-transparent"
          "soft" -> "bg-gray-500/10 text-gray-400"
        end
      "warning" ->
        case variant do
          "solid" -> "bg-yellow-500 text-white"
          "outline" -> "border border-yellow-500 text-yellow-400 bg-transparent"
          "soft" -> "bg-yellow-500/10 text-yellow-400"
        end
      "error" ->
        case variant do
          "solid" -> "bg-red-500 text-white"
          "outline" -> "border border-red-500 text-red-400 bg-transparent"
          "soft" -> "bg-red-500/10 text-red-400"
        end
      _ ->
        case variant do
          "solid" -> "bg-blue-500 text-white"
          "outline" -> "border border-blue-500 text-blue-400 bg-transparent"
          "soft" -> "bg-blue-500/10 text-blue-400"
        end
    end

    "#{base_classes} #{color_classes}"
  end

  defp get_status_dot_color(status) do
    case status do
      "active" -> "bg-green-400"
      "inactive" -> "bg-gray-400"
      "warning" -> "bg-yellow-400"
      "error" -> "bg-red-400"
      _ -> "bg-blue-400"
    end
  end

  defp get_action_classes(variant) do
    case variant do
      "primary" -> "bg-indigo-600 hover:bg-indigo-700 text-white"
      "secondary" -> "bg-gray-600 hover:bg-gray-700 text-white"
      "danger" -> "bg-red-600 hover:bg-red-700 text-white"
      "success" -> "bg-green-600 hover:bg-green-700 text-white"
      _ -> "bg-gray-600 hover:bg-gray-700 text-white"
    end
  end

  defp get_toast_classes(type) do
    case type do
      "success" -> "bg-green-900 border-green-500/50 text-green-100"
      "error" -> "bg-red-900 border-red-500/50 text-red-100"
      "warning" -> "bg-yellow-900 border-yellow-500/50 text-yellow-100"
      "info" -> "bg-blue-900 border-blue-500/50 text-blue-100"
      _ -> "bg-gray-800 border-gray-600 text-gray-100"
    end
  end

  defp get_toast_icon(type) do
    case type do
      "success" -> "hero-check-circle"
      "error" -> "hero-x-circle"
      "warning" -> "hero-exclamation-triangle"
      "info" -> "hero-information-circle"
      _ -> "hero-information-circle"
    end
  end

  defp render_cell_content(row, column) do
    case Map.get(row, column.key) do
      nil -> "-"
      value when column.format == "currency" -> format_value(value, "currency")
      value when column.format == "percentage" -> format_value(value, "percentage")
      value when column.format == "number" -> format_value(value, "number")
      value -> to_string(value)
    end
  end

  defp get_row_id(row) do
    Map.get(row, :id) || Map.get(row, "id") || ""
  end
end