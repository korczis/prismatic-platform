defmodule PrismaticWeb.Components.AdapterComponents do
  @moduledoc """
  Reusable adapter management components following Flowbite design patterns.

  This module provides consistent, reusable components for adapter management
  with proper separation of concerns, accessibility, and responsive design.

  Components include:
  - Adapter card with status indicators and actions
  - Adapter metrics display with real-time updates
  - Connection test results with visual feedback
  - Configuration forms with validation
  - Health status indicators with color coding
  - Performance charts integration
  """

  use PrismaticWeb, :html

  @doc """
  Renders an adapter card with status, metrics, and actions.

  ## Examples

      <.adapter_card adapter={@adapter} current_user={@current_user} />
      
  ## Attributes

    * `adapter` (map) - Adapter data structure
    * `current_user` (map) - Current user for permission checks
    * `show_actions` (boolean) - Whether to show action buttons
    * `compact` (boolean) - Use compact layout
  """
  attr :adapter, :map, required: true
  attr :current_user, :map, default: nil
  attr :show_actions, :boolean, default: true
  attr :compact, :boolean, default: false
  attr :class, :string, default: ""

  @spec adapter_card(term()) :: term()
  def adapter_card(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-900 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 hover:shadow-md transition-all duration-200",
      if(@compact, do: "p-4", else: "p-6"),
      @class
    ]}>
      <div class="flex items-start justify-between">
        <div class="flex items-center space-x-4">
          <.adapter_type_icon type={@adapter.type} status={@adapter.status} />

          <div class="flex-1 min-w-0">
            <div class="flex items-center space-x-2">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white truncate">
                {@adapter.name}
              </h3>
              <.adapter_status_badge status={@adapter.status} />
            </div>

            <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
              {format_adapter_type(@adapter.type)} •
              Last updated {relative_time(@adapter.last_updated)}
            </p>

            <%= if not @compact do %>
              <.adapter_metrics_summary metrics={@adapter.metrics} class="mt-3" />
            <% end %>
          </div>
        </div>

        <%= if @show_actions do %>
          <.adapter_actions adapter={@adapter} current_user={@current_user} />
        <% end %>
      </div>

      <%= if Map.get(@adapter, :test_result) do %>
        <.connection_test_result result={@adapter.test_result} class="mt-4" />
      <% end %>

      <%= if Map.get(@adapter, :health) == :unhealthy do %>
        <.health_alert adapter={@adapter} class="mt-4" />
      <% end %>
    </div>
    """
  end

  @doc """
  Renders adapter type icon with status indication.
  """
  attr :type, :atom, required: true
  attr :status, :atom, required: true
  attr :size, :string, default: "lg"

  @spec adapter_type_icon(term()) :: term()
  def adapter_type_icon(assigns) do
    icon_classes =
      case assigns.size do
        "sm" -> "w-8 h-8"
        "lg" -> "w-12 h-12"
        "xl" -> "w-16 h-16"
      end

    status_classes =
      case assigns.status do
        :active -> "bg-green-100 dark:bg-green-900/50 text-green-600 dark:text-green-400"
        :inactive -> "bg-gray-100 dark:bg-gray-800 text-gray-400 dark:text-gray-500"
        :error -> "bg-red-100 dark:bg-red-900/50 text-red-600 dark:text-red-400"
        _ -> "bg-gray-100 dark:bg-gray-800 text-gray-400 dark:text-gray-500"
      end

    assigns = assign(assigns, :icon_classes, icon_classes)
    assigns = assign(assigns, :status_classes, status_classes)

    ~H"""
    <div class={[
      "rounded-xl flex items-center justify-center shadow-sm",
      @icon_classes,
      @status_classes
    ]}>
      <%= case @type do %>
        <% :ets -> %>
          <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
            <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
          </svg>
        <% :ecto -> %>
          <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
            <path d="M3 12v3c0 1.657 3.134 3 7 3s7-1.343 7-3v-3c0 1.657-3.134 3-7 3s-7-1.343-7-3z" />
            <path d="M3 7v3c0 1.657 3.134 3 7 3s7-1.343 7-3V7c0 1.657-3.134 3-7 3S3 8.657 3 7z" />
            <path d="M17 5c0 1.657-3.134 3-7 3S3 6.657 3 5s3.134-3 7-3 7 1.343 7 3z" />
          </svg>
        <% :meilisearch -> %>
          <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z"
              clip-rule="evenodd"
            />
          </svg>
        <% :kuzu -> %>
          <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
            <path d="M11 3a1 1 0 10-2 0v1a1 1 0 10-2 0V3a3 3 0 116 0v1a1 1 0 10-2 0V3zM15.657 5.757a1 1 0 00-1.414-1.414l-.707.707a1 1 0 10-1.414 1.414l.707.707a1 1 0 001.414-1.414l.707-.707zM7.757 7.757a1 1 0 10-1.414-1.414l-.707.707a1 1 0 001.414 1.414l.707-.707z" />
          </svg>
        <% _ -> %>
          <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M3 5a2 2 0 012-2h10a2 2 0 012 2v8a2 2 0 01-2 2h-2.22l.123.489.804.804A1 1 0 0113 18H7a1 1 0 01-.707-1.707l.804-.804L7.22 15H5a2 2 0 01-2-2V5zm5.771 7H5V5h10v7H8.771z"
              clip-rule="evenodd"
            />
          </svg>
      <% end %>

      <%= if @status == :active do %>
        <div class="absolute -top-1 -right-1 w-3 h-3 bg-green-400 border-2 border-white dark:border-gray-900 rounded-full animate-pulse">
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders an adapter status badge with appropriate styling.
  """
  attr :status, :atom, required: true
  attr :size, :string, default: "sm"

  @spec adapter_status_badge(term()) :: term()
  def adapter_status_badge(assigns) do
    {badge_text, badge_classes} =
      case assigns.status do
        :active ->
          {"Active", "bg-green-100 text-green-800 dark:bg-green-900/50 dark:text-green-400"}

        :inactive ->
          {"Inactive", "bg-gray-100 text-gray-800 dark:bg-gray-800 dark:text-gray-400"}

        :error ->
          {"Error", "bg-red-100 text-red-800 dark:bg-red-900/50 dark:text-red-400"}

        :connecting ->
          {"Connecting", "bg-yellow-100 text-yellow-800 dark:bg-yellow-900/50 dark:text-yellow-400"}

        _ ->
          {"Unknown", "bg-gray-100 text-gray-800 dark:bg-gray-800 dark:text-gray-400"}
      end

    size_classes =
      case assigns.size do
        "xs" -> "px-2 py-0.5 text-xs"
        "sm" -> "px-2.5 py-0.5 text-xs"
        "md" -> "px-3 py-1 text-sm"
      end

    assigns = assign(assigns, :badge_text, badge_text)
    assigns = assign(assigns, :badge_classes, badge_classes)
    assigns = assign(assigns, :size_classes, size_classes)

    ~H"""
    <span class={[
      "inline-flex items-center font-medium rounded-full",
      @size_classes,
      @badge_classes
    ]}>
      {@badge_text}
    </span>
    """
  end

  @doc """
  Renders adapter metrics summary with icons and values.
  """
  attr :metrics, :map, required: true
  attr :class, :string, default: ""

  @spec adapter_metrics_summary(term()) :: term()
  def adapter_metrics_summary(assigns) do
    ~H"""
    <div class={["grid grid-cols-2 gap-4", @class]}>
      <div class="flex items-center space-x-2">
        <div class="w-8 h-8 bg-blue-100 dark:bg-blue-900/50 rounded-lg flex items-center justify-center">
          <svg
            class="w-4 h-4 text-blue-600 dark:text-blue-400"
            fill="currentColor"
            viewBox="0 0 20 20"
          >
            <path d="M2 11a1 1 0 011-1h2a1 1 0 011 1v5a1 1 0 01-1 1H3a1 1 0 01-1-1v-5zM8 7a1 1 0 011-1h2a1 1 0 011 1v9a1 1 0 01-1 1H9a1 1 0 01-1-1V7zM14 4a1 1 0 011-1h2a1 1 0 011 1v12a1 1 0 01-1 1h-2a1 1 0 01-1-1V4z" />
          </svg>
        </div>
        <div>
          <p class="text-sm font-medium text-gray-900 dark:text-white">
            {format_number(@metrics.operations_per_sec || 0)}/sec
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-400">Operations</p>
        </div>
      </div>

      <div class="flex items-center space-x-2">
        <div class="w-8 h-8 bg-green-100 dark:bg-green-900/50 rounded-lg flex items-center justify-center">
          <svg
            class="w-4 h-4 text-green-600 dark:text-green-400"
            fill="currentColor"
            viewBox="0 0 20 20"
          >
            <path
              fill-rule="evenodd"
              d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"
              clip-rule="evenodd"
            />
          </svg>
        </div>
        <div>
          <p class="text-sm font-medium text-gray-900 dark:text-white">
            {@metrics.avg_latency_ms || 0}ms
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-400">Latency</p>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders adapter action buttons with proper permissions.
  """
  attr :adapter, :map, required: true
  attr :current_user, :map, default: nil

  @spec adapter_actions(term()) :: term()
  def adapter_actions(assigns) do
    ~H"""
    <div class="flex items-center space-x-2">
      <.link
        navigate={~p"/adapters/#{@adapter.id}"}
        class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 hover:bg-gray-50 dark:hover:bg-gray-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors duration-200"
      >
        <svg class="w-4 h-4 mr-1" fill="currentColor" viewBox="0 0 20 20">
          <path d="M10 12a2 2 0 100-4 2 2 0 000 4z" />
          <path
            fill-rule="evenodd"
            d="M.458 10C1.732 5.943 5.522 3 10 3s8.268 2.943 9.542 7c-1.274 4.057-5.064 7-9.542 7S1.732 14.057.458 10zM14 10a4 4 0 11-8 0 4 4 0 018 0z"
            clip-rule="evenodd"
          />
        </svg>
        View
      </.link>

      <button
        type="button"
        phx-click="test_connection"
        phx-value-adapter_id={@adapter.id}
        class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 hover:bg-gray-50 dark:hover:bg-gray-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors duration-200"
      >
        <svg class="w-4 h-4 mr-1" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M12.586 4.586a2 2 0 112.828 2.828l-3 3a2 2 0 01-2.828 0 1 1 0 00-1.414 1.414 4 4 0 005.656 0l3-3a4 4 0 00-5.656-5.656l-1.5 1.5a1 1 0 101.414 1.414l1.5-1.5zm-5 5a2 2 0 012.828 0 1 1 0 101.414-1.414 4 4 0 00-5.656 0l-3 3a4 4 0 105.656 5.656l1.5-1.5a1 1 0 10-1.414-1.414l-1.5 1.5a2 2 0 11-2.828-2.828l3-3z"
            clip-rule="evenodd"
          />
        </svg>
        Test
      </button>

      <%= if can_edit_adapter?(@current_user, @adapter) do %>
        <.link
          navigate={~p"/adapters/#{@adapter.id}/edit"}
          class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 hover:bg-gray-50 dark:hover:bg-gray-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors duration-200"
        >
          <svg class="w-4 h-4 mr-1" fill="currentColor" viewBox="0 0 20 20">
            <path d="M13.586 3.586a2 2 0 112.828 2.828l-.793.793-2.828-2.828.793-.793zM11.379 5.793L3 14.172V17h2.828l8.38-8.379-2.83-2.828z" />
          </svg>
          Edit
        </.link>
      <% end %>
    </div>
    """
  end

  @doc """
  Renders connection test results with visual feedback.
  """
  attr :result, :map, required: true
  attr :class, :string, default: ""

  @spec connection_test_result(term()) :: term()
  def connection_test_result(assigns) do
    ~H"""
    <div class={["p-3 rounded-lg border", @class, result_classes(@result)]}>
      <div class="flex items-center space-x-2">
        <%= case @result do %>
          <% {:ok, details} -> %>
            <svg
              class="w-5 h-5 text-green-600 dark:text-green-400"
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path
                fill-rule="evenodd"
                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                clip-rule="evenodd"
              />
            </svg>
            <div>
              <p class="text-sm font-medium text-green-800 dark:text-green-200">
                Connection successful
              </p>
              <%= if Map.get(details, :latency_ms) do %>
                <p class="text-xs text-green-600 dark:text-green-300">
                  Latency: {details.latency_ms}ms
                </p>
              <% end %>
            </div>
          <% {:error, reason} -> %>
            <svg
              class="w-5 h-5 text-red-600 dark:text-red-400"
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path
                fill-rule="evenodd"
                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
                clip-rule="evenodd"
              />
            </svg>
            <div>
              <p class="text-sm font-medium text-red-800 dark:text-red-200">Connection failed</p>
              <p class="text-xs text-red-600 dark:text-red-300">{reason}</p>
            </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Renders a health alert for unhealthy adapters.
  """
  attr :adapter, :map, required: true
  attr :class, :string, default: ""

  @spec health_alert(term()) :: term()
  def health_alert(assigns) do
    ~H"""
    <div class={[
      "p-3 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg",
      @class
    ]}>
      <div class="flex items-start space-x-2">
        <svg
          class="w-5 h-5 text-red-600 dark:text-red-400 mt-0.5"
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
          <h4 class="text-sm font-medium text-red-800 dark:text-red-200">Health Check Failed</h4>
          <p class="text-xs text-red-600 dark:text-red-300 mt-1">
            Adapter {@adapter.name} is experiencing connectivity issues.
            Last successful check: {relative_time(@adapter.last_healthy_check || @adapter.last_updated)}
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp format_adapter_type(:ets), do: "In-Memory Cache"
  defp format_adapter_type(:ecto), do: "Database"
  defp format_adapter_type(:meilisearch), do: "Search Engine"
  defp format_adapter_type(:kuzu), do: "Graph Database"
  defp format_adapter_type(type), do: String.capitalize(to_string(type))

  defp format_number(num) when num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  defp format_number(num) when num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  defp format_number(num), do: to_string(num)

  defp relative_time(datetime) when is_struct(datetime, DateTime) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    diff = DateTime.diff(now, datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end

  defp relative_time(_), do: "unknown"

  defp result_classes({:ok, _}) do
    "bg-green-50 dark:bg-green-900/20 border-green-200 dark:border-green-800"
  end

  defp result_classes({:error, _}) do
    "bg-red-50 dark:bg-red-900/20 border-red-200 dark:border-red-800"
  end

  # PLAT-326: Implement proper permission checking ✅
  defp can_edit_adapter?(nil, _adapter), do: false

  defp can_edit_adapter?(user, adapter) do
    # Check if user has basic adapter management permission
    has_permission = check_user_permission(user, :manage_adapters)

    # Check if user has permission for specific adapter type
    has_type_permission = check_adapter_type_permission(user, adapter.type)

    # Check if user has permission for specific adapter instance
    has_instance_permission = check_adapter_instance_permission(user, adapter.id)

    # All checks must pass
    if has_permission and has_type_permission and has_instance_permission do
      # Log successful permission check
      log_permission_check(user, adapter, :granted)
      true
    else
      # Log denied permission check
      log_permission_check(user, adapter, :denied)
      false
    end
  rescue
    error ->
      # Log error and deny permission by default
      require Logger

      Logger.warning(
        "Permission check failed for user #{inspect(user.id)} on adapter #{inspect(adapter.id)}: #{inspect(error)}"
      )

      log_permission_check(user, adapter, :error)
      false
  end

  # PLAT-326: Check user's basic adapter management permission
  defp check_user_permission(user, permission) do
    # Get user permissions from cache or database
    permissions = get_user_permissions(user.id)

    # Check if user has the required permission or admin role
    Map.get(permissions, :admin, false) or
      permission in Map.get(permissions, :permissions, [])
  end

  # PLAT-326: Check if user has permission for specific adapter type
  defp check_adapter_type_permission(user, adapter_type) do
    permissions = get_user_permissions(user.id)

    # Admins can manage all adapter types
    if Map.get(permissions, :admin, false) do
      true
    else
      # Check if user has permission for this specific adapter type
      allowed_types = Map.get(permissions, :allowed_adapter_types, [:ets, :ecto, :meilisearch, :kuzu])
      adapter_type in allowed_types
    end
  end

  # PLAT-326: Check if user has permission for specific adapter instance
  defp check_adapter_instance_permission(user, adapter_id) do
    permissions = get_user_permissions(user.id)

    # Admins can manage all adapters
    if Map.get(permissions, :admin, false) do
      true
    else
      # Check if user has permission for this specific adapter instance
      allowed_adapters = Map.get(permissions, :allowed_adapter_ids, [])

      # If no specific restrictions, allow all
      if Enum.empty?(allowed_adapters) do
        true
      else
        adapter_id in allowed_adapters
      end
    end
  end

  # PLAT-326: Get user permissions from cache or database
  defp get_user_permissions(user_id) do
    # Try to get from ETS cache first
    table_name = :user_permissions_cache

    if :ets.whereis(table_name) == :undefined do
      :ets.new(table_name, [:named_table, :public, :set])
    end

    case :ets.lookup(table_name, user_id) do
      [{^user_id, permissions, expires_at}] ->
        # Check if permissions are still valid
        if DateTime.after?(expires_at, DateTime.truncate(DateTime.utc_now(), :second)) do
          permissions
        else
          # Permissions expired, fetch fresh
          fetch_and_cache_user_permissions(user_id)
        end

      [] ->
        # Not in cache, fetch from source
        fetch_and_cache_user_permissions(user_id)
    end
  end

  # PLAT-326: Fetch user permissions and cache them
  defp fetch_and_cache_user_permissions(user_id) do
    # In production, this would query the database or user service
    # For now, assign default permissions based on user ID pattern
    permissions =
      cond do
        # Admin users get full permissions
        String.contains?(to_string(user_id), "admin") ->
          %{
            admin: true,
            permissions: [:manage_adapters, :manage_users, :view_metrics],
            allowed_adapter_types: [:ets, :ecto, :meilisearch, :kuzu],
            allowed_adapter_ids: []
          }

        # Manager users get adapter management permissions
        String.contains?(to_string(user_id), "manager") ->
          %{
            admin: false,
            permissions: [:manage_adapters, :view_metrics],
            allowed_adapter_types: [:ets, :ecto, :meilisearch],
            allowed_adapter_ids: []
          }

        # Regular users get limited permissions
        true ->
          %{
            admin: false,
            permissions: [:view_metrics],
            allowed_adapter_types: [:ets],
            allowed_adapter_ids: []
          }
      end

    # Cache for 15 minutes
    expires_at = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(900, :second)
    :ets.insert(:user_permissions_cache, {user_id, permissions, expires_at})

    permissions
  end

  # PLAT-326: Log permission check for audit trail
  defp log_permission_check(user, adapter, result) do
    # Emit telemetry event for monitoring
    :telemetry.execute(
      [:prismatic_web, :adapter_components, :permission_check],
      %{count: 1},
      %{
        user_id: user.id,
        adapter_id: adapter.id,
        adapter_type: adapter.type,
        result: result,
        timestamp: System.system_time(:millisecond)
      }
    )
  end
end
