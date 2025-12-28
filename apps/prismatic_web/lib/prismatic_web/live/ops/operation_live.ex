defmodule PrismaticWeb.Ops.OperationLive do
  @moduledoc """
  Detailed Operation View LiveView for the Ops Suite.

  Features:
  - Comprehensive operation details with real-time updates
  - Playbook execution interface with progress tracking
  - Metrics visualization and performance analytics
  - Audit trail with comprehensive logging
  - Classification-level security controls
  - Real-time status updates via PubSub
  - Interactive execution controls
  """
  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Accounts.Permissions
  alias PrismaticWeb.Ops

  # ARCHER SUPREME SECURITY: Secure operations workflow validation
  alias PrismaticWeb.Security.OperationsValidator

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"slug" => slug}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:operations")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:executions")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:metrics")
    end

    case Ops.get_operation(socket.assigns.current_user, slug) do
      {:ok, operation} ->
        socket =
          socket
          |> assign(:current_page, :ops)
          |> assign(:page_title, "Operation: #{operation.name}")
          |> assign(:operation, operation)
          |> assign(:loading, false)
          |> assign(:active_tab, :overview)
          |> assign(:playbooks, [])
          |> assign(:executions, [])
          |> assign(:metrics, [])
          |> assign(:audit_events, [])
          |> assign(:user_permissions, get_user_permissions(socket.assigns.current_user, operation))
          |> assign(:execution_form, nil)
          |> assign(:executing_playbook, nil)
          |> load_related_data()

        {:ok, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "Operation not found")
          |> push_navigate(to: ~p"/dashboard")

        {:ok, socket}

      {:error, :unauthorized} ->
        socket =
          socket
          |> put_flash(:error, "You don't have permission to view this operation")
          |> push_navigate(to: ~p"/dashboard")

        {:ok, socket}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"tab" => tab}, _url, socket) do
    # ARCHER SUPREME SECURITY: Validate tab before atom conversion
    tab_atom = OperationsValidator.validate_tab_with_fallback(tab, :overview)
    socket = assign(socket, :active_tab, tab_atom)
    {:noreply, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_tab", %{"_tab" => _tab}, socket) do
    _operation = socket.assigns._operation
    {:noreply, push_patch(socket, to: ~p"/dashboard")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_status", %{"status" => status_str}, socket) do
    operation_id = socket.assigns.operation.id
    user = socket.assigns.current_user

    # ARCHER SUPREME SECURITY: Validate status before atom conversion
    case OperationsValidator.validate_status(status_str) do
      {:ok, status_atom} ->
        case Ops.update_operation(user, operation_id, %{status: status_atom}) do
          {:ok, updated_operation} ->
            socket =
              socket
              |> assign(:operation, updated_operation)
              |> put_flash(:info, "Operation status updated to #{status_str}")

            {:noreply, socket}

          {:error, %Ecto.Changeset{} = changeset} ->
            errors = translate_changeset_errors(changeset)
            socket = put_flash(socket, :error, "Failed to update status: #{errors}")
            {:noreply, socket}

          {:error, reason} ->
            socket = put_flash(socket, :error, "Failed to update status: #{inspect(reason)}")
            {:noreply, socket}
        end

      {:error, :invalid_status} ->
        socket = put_flash(socket, :error, "Invalid status value: #{status_str}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("execute_playbook", %{"playbook_id" => playbook_id, "variables" => variables}, socket) do
    case get_playbook(socket.assigns.current_operation, playbook_id) do
      {:ok, playbook} ->
        case execute_playbook(playbook, variables, socket.assigns.current_operation) do
          {:ok, execution_id} ->
            socket =
              socket
              |> put_flash(:info, "Playbook '#{playbook.name}' started successfully")
              |> assign(:current_execution, execution_id)

            {:noreply, socket}

          {:error, reason} ->
            socket = put_flash(socket, :error, "Failed to execute playbook: #{reason}")
            {:noreply, socket}
        end

      {:error, :not_found} ->
        socket = put_flash(socket, :error, "Playbook not found")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    socket = load_related_data(socket)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("assign_to_me", _params, socket) do
    operation = socket.assigns.operation
    user = socket.assigns.current_user

    case Ops.update_operation(user, operation, %{assigned_to: user.id}) do
      {:ok, updated_operation} ->
        socket =
          socket
          |> assign(:operation, updated_operation)
          |> put_flash(:info, "Operation assigned to you successfully")

        {:noreply, socket}

      {:error, :unauthorized} ->
        {:noreply, put_flash(socket, :error, "You don't have permission to assign this operation")}

      {:error, {:feature_disabled, _feature, message}} ->
        {:noreply, put_flash(socket, :info, message)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to assign operation: #{reason}")}
    end
  end

  # PubSub message handlers
  @impl true
  def handle_info({:operation_updated, operation}, socket) do
    if operation.id == socket.assigns.operation.id do
      socket = assign(socket, :operation, operation)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:execution_created, execution}, socket) do
    if execution.operation_id == socket.assigns.operation.id do
      executions = [execution | socket.assigns.executions]
      socket = assign(socket, :executions, executions)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:execution_updated, execution}, socket) do
    if execution.operation_id == socket.assigns.operation.id do
      executions =
        Enum.map(socket.assigns.executions, fn ex ->
          if ex.id == execution.id, do: execution, else: ex
        end)

      socket =
        socket
        |> assign(:executions, executions)
        |> maybe_clear_executing_playbook(execution)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:metric_recorded, metric}, socket) do
    if metric.operation_id == socket.assigns.operation.id do
      metrics = [metric | socket.assigns.metrics]
      socket = assign(socket, :metrics, metrics)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user} current_page={@current_page}>
      <div class="space-y-6">
        <!-- Operation Header -->
        <.operation_header
          operation={@operation}
          user_permissions={@user_permissions}
          executing_playbook={@executing_playbook}
        />
        
    <!-- Navigation Tabs -->
        <.operation_tabs active_tab={@active_tab} operation={@operation} />
        
    <!-- Tab Content -->
        <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
          <%= case @active_tab do %>
            <% :overview -> %>
              <.overview_tab
                operation={@operation}
                executions={@executions}
                metrics={@metrics}
                user_permissions={@user_permissions}
              />
            <% :playbooks -> %>
              <.playbooks_tab
                operation={@operation}
                playbooks={@playbooks}
                executions={@executions}
                executing_playbook={@executing_playbook}
                user_permissions={@user_permissions}
              />
            <% :metrics -> %>
              <.metrics_tab
                operation={@operation}
                metrics={@metrics}
                user_permissions={@user_permissions}
              />
            <% :audit -> %>
              <.audit_tab
                operation={@operation}
                audit_events={@audit_events}
                user_permissions={@user_permissions}
              />
            <% _ -> %>
              <.overview_tab
                operation={@operation}
                executions={@executions}
                metrics={@metrics}
                user_permissions={@user_permissions}
              />
          <% end %>
        </div>
      </div>
    </Layouts.app>
    """
  end

  # Private helper functions

  defp load_related_data(socket) do
    operation = socket.assigns.operation
    user = socket.assigns.current_user

    playbooks = list_playbooks(operation, user)
    executions = list_executions(operation, user)
    metrics = get_metrics(operation, user)

    socket
    |> assign(:playbooks, playbooks)
    |> assign(:executions, executions)
    |> assign(:metrics, metrics)
    |> assign(:loading, false)
  end

  defp get_playbook(operation, playbook_id) do
    if function_exported?(Ops, :get_playbook, 2) do
      case apply(Ops, :get_playbook, [operation, playbook_id]) do
        {:ok, playbook} -> {:ok, playbook}
        {:error, :not_found} -> {:error, :not_found}
        {:error, reason} -> {:error, reason}
      end
    else
      # Fallback implementation
      {:error,
       {:feature_disabled, :ops_get_playbook,
        "Playbook retrieval requires Ops module. See apps/prismatic_web/lib/prismatic_web/ops.ex"}}
    end
  end

  defp execute_playbook(playbook, variables, operation) do
    if function_exported?(Ops, :execute_playbook, 3) do
      case apply(Ops, :execute_playbook, [playbook, variables, operation]) do
        {:ok, execution_id} -> {:ok, execution_id}
        {:error, reason} -> {:error, reason}
      end
    else
      # Fallback implementation
      {:error,
       {:feature_disabled, :ops_execute_playbook,
        "Playbook execution requires Ops module. See apps/prismatic_web/lib/prismatic_web/ops.ex"}}
    end
  end

  defp list_playbooks(operation, user) do
    if function_exported?(Ops, :list_playbooks, 2) do
      case apply(Ops, :list_playbooks, [operation, user]) do
        {:ok, playbooks} -> playbooks
        {:error, _reason} -> []
      end
    else
      # Fallback implementation - return empty list
      []
    end
  end

  defp list_executions(operation, user) do
    if function_exported?(Ops, :list_executions, 2) do
      case apply(Ops, :list_executions, [operation, user]) do
        {:ok, executions} -> executions
        {:error, _reason} -> []
      end
    else
      # Fallback implementation - return empty list
      []
    end
  end

  defp get_metrics(operation, user) do
    if function_exported?(Ops, :get_metrics, 2) do
      case apply(Ops, :get_metrics, [operation, user]) do
        {:ok, metrics} -> metrics
        {:error, _reason} -> %{}
      end
    else
      # Fallback implementation - return empty metrics
      %{}
    end
  end

  defp get_user_permissions(user, operation) do
    role = get_user_role(user)

    %{
      can_view: Permissions.can_access_classification?(role, operation.classification_level),
      can_edit: can_modify_operation?(user, operation),
      can_execute:
        can_execute_operations?(user) && Permissions.can_access_classification?(role, operation.classification_level),
      can_assign: can_modify_operation?(user, operation),
      can_view_metrics: Permissions.can_view_ops_metrics?(role),
      can_view_audit: Permissions.can_view_ops_audit?(role),
      accessible_classifications: Permissions.accessible_classification_levels(role),
      accessible_taxonomies: Permissions.accessible_taxonomy_categories(role)
    }
  end

  defp can_modify_operation?(user, operation) do
    role = get_user_role(user)

    Permissions.can_access_classification?(role, operation.classification_level) &&
      (operation.created_by == user.id || operation.assigned_to == user.id || role == :admin)
  end

  defp can_execute_operations?(user) do
    role = get_user_role(user)
    Permissions.can_execute_ops?(role)
  end

  defp get_user_role(user) do
    case user.role_bindings do
      [%{role: %{name: role_name}} | _] ->
        # ARCHER SUPREME SECURITY: Validate role before atom conversion
        OperationsValidator.validate_role_with_fallback(role_name, :viewer)

      _ ->
        :viewer
    end
  end

  defp maybe_clear_executing_playbook(socket, execution) do
    if execution.status in [:completed, :failed] &&
         socket.assigns.executing_playbook == execution.playbook_id do
      assign(socket, :executing_playbook, nil)
    else
      socket
    end
  end

  # Component functions
  defp operation_header(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
      <div class="px-6 py-4">
        <div class="flex items-start justify-between">
          <div class="flex-1">
            <div class="flex items-center space-x-3 mb-2">
              <.ops_taxonomy_badge taxonomy={@operation.taxonomy} />
              <.ops_classification_badge classification={@operation.classification_level} />
              <.ops_status_badge status={@operation.status} />
              <.ops_priority_badge priority={@operation.priority} />
            </div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-2">
              {@operation.name}
            </h1>
            <%= if @operation.description do %>
              <p class="text-gray-600 dark:text-gray-400 mb-4">
                {@operation.description}
              </p>
            <% end %>
            <div class="flex items-center space-x-6 text-sm text-gray-500 dark:text-gray-400">
              <span>Created: {format_datetime(@operation.inserted_at)}</span>
              <%= if @operation.started_at do %>
                <span>Started: {format_datetime(@operation.started_at)}</span>
              <% end %>
              <%= if @operation.completed_at do %>
                <span>Completed: {format_datetime(@operation.completed_at)}</span>
              <% end %>
            </div>
          </div>
          <div class="flex items-center space-x-3">
            <%= if @executing_playbook do %>
              <div class="flex items-center text-sm text-blue-600 dark:text-blue-400">
                <.icon name="hero-arrow-path" class="w-4 h-4 mr-2 animate-spin" /> Executing...
              </div>
            <% end %>
            <%= if @user_permissions.can_edit do %>
              <.operation_actions operation={@operation} user_permissions={@user_permissions} />
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp operation_tabs(assigns) do
    ~H"""
    <div class="border-b border-gray-200 dark:border-gray-700">
      <nav class="-mb-px flex space-x-8" aria-label="Tabs">
        <.tab_link tab={:overview} active_tab={@active_tab} operation={@operation}>
          <.icon name="hero-eye" class="w-5 h-5 mr-2" /> Overview
        </.tab_link>
        <.tab_link tab={:playbooks} active_tab={@active_tab} operation={@operation}>
          <.icon name="hero-document-text" class="w-5 h-5 mr-2" /> Playbooks
        </.tab_link>
        <.tab_link tab={:metrics} active_tab={@active_tab} operation={@operation}>
          <.icon name="hero-chart-bar" class="w-5 h-5 mr-2" /> Metrics
        </.tab_link>
        <.tab_link tab={:audit} active_tab={@active_tab} operation={@operation}>
          <.icon name="hero-clipboard-document-list" class="w-5 h-5 mr-2" /> Audit Trail
        </.tab_link>
      </nav>
    </div>
    """
  end

  defp tab_link(assigns) do
    ~H"""
    <button
      phx-click="change_tab"
      phx-value-tab={@tab}
      class={[
        "flex items-center py-2 px-1 border-b-2 font-medium text-sm transition-colors duration-200",
        if(@active_tab == @tab,
          do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  # Tab content components
  defp overview_tab(assigns) do
    ~H"""
    <div class="p-6">
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Operation Details -->
        <div class="lg:col-span-2 space-y-6">
          <.operation_details operation={@operation} />
          <.recent_executions executions={@executions} />
        </div>
        
    <!-- Sidebar -->
        <div class="space-y-6">
          <.operation_stats operation={@operation} metrics={@metrics} />
          <.quick_actions operation={@operation} user_permissions={@user_permissions} />
        </div>
      </div>
    </div>
    """
  end

  defp playbooks_tab(assigns) do
    ~H"""
    <div class="p-6">
      <.playbooks_list
        playbooks={@playbooks}
        executions={@executions}
        executing_playbook={@executing_playbook}
        user_permissions={@user_permissions}
      />
    </div>
    """
  end

  defp metrics_tab(assigns) do
    ~H"""
    <div class="p-6">
      <.metrics_dashboard metrics={@metrics} operation={@operation} />
    </div>
    """
  end

  defp audit_tab(assigns) do
    ~H"""
    <div class="p-6">
      <.audit_trail audit_events={@audit_events} operation={@operation} />
    </div>
    """
  end

  # Badge components
  defp ops_taxonomy_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      taxonomy_badge_classes(@taxonomy)
    ]}>
      {taxonomy_icon(@taxonomy)} {String.upcase(to_string(@taxonomy))}
    </span>
    """
  end

  defp ops_classification_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      classification_badge_classes(@classification)
    ]}>
      {classification_icon(@classification)} {String.upcase(to_string(@classification))}
    </span>
    """
  end

  defp ops_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      ops_status_badge_classes(@status)
    ]}>
      {ops_status_icon(@status)} {String.upcase(to_string(@status))}
    </span>
    """
  end

  defp ops_priority_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      priority_badge_classes(@priority)
    ]}>
      {priority_icon(@priority)} {String.upcase(to_string(@priority))}
    </span>
    """
  end

  # Badge styling functions
  defp taxonomy_badge_classes(:white), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp taxonomy_badge_classes(:gray), do: "bg-slate-100 text-slate-800 dark:bg-slate-700 dark:text-slate-300"
  defp taxonomy_badge_classes(:tactical), do: "bg-green-100 text-green-800 dark:bg-green-700 dark:text-green-300"
  defp taxonomy_badge_classes(:strategic), do: "bg-blue-100 text-blue-800 dark:bg-blue-700 dark:text-blue-300"

  defp taxonomy_badge_classes(:psychological),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-700 dark:text-purple-300"

  defp taxonomy_badge_classes(:cognitive), do: "bg-indigo-100 text-indigo-800 dark:bg-indigo-700 dark:text-indigo-300"
  defp taxonomy_badge_classes(:black), do: "bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300"

  defp classification_badge_classes(:public), do: "bg-green-100 text-green-800 dark:bg-green-700 dark:text-green-300"
  defp classification_badge_classes(:internal), do: "bg-blue-100 text-blue-800 dark:bg-blue-700 dark:text-blue-300"

  defp classification_badge_classes(:confidential),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-700 dark:text-yellow-300"

  defp classification_badge_classes(:secret),
    do: "bg-orange-100 text-orange-800 dark:bg-orange-700 dark:text-orange-300"

  defp classification_badge_classes(:top_secret), do: "bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300"

  defp ops_status_badge_classes(:pending), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp ops_status_badge_classes(:in_progress), do: "bg-blue-100 text-blue-800 dark:bg-blue-700 dark:text-blue-300"
  defp ops_status_badge_classes(:completed), do: "bg-green-100 text-green-800 dark:bg-green-700 dark:text-green-300"
  defp ops_status_badge_classes(:failed), do: "bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300"
  defp ops_status_badge_classes(:cancelled), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp ops_status_badge_classes(:on_hold), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-700 dark:text-yellow-300"

  defp priority_badge_classes(:low), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp priority_badge_classes(:medium), do: "bg-blue-100 text-blue-800 dark:bg-blue-700 dark:text-blue-300"
  defp priority_badge_classes(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-700 dark:text-orange-300"
  defp priority_badge_classes(:critical), do: "bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300"
  defp priority_badge_classes(:emergency), do: "bg-red-100 text-red-800 dark:bg-red-700 dark:text-red-300"

  # Icon functions
  defp taxonomy_icon(:white), do: "⚪"
  defp taxonomy_icon(:gray), do: "⚫"
  defp taxonomy_icon(:tactical), do: "🎯"
  defp taxonomy_icon(:strategic), do: "🗺️"
  defp taxonomy_icon(:psychological), do: "🧠"
  defp taxonomy_icon(:cognitive), do: "🤖"
  defp taxonomy_icon(:black), do: "🔒"

  defp classification_icon(:public), do: "🌐"
  defp classification_icon(:internal), do: "🏢"
  defp classification_icon(:confidential), do: "🔐"
  defp classification_icon(:secret), do: "🔒"
  defp classification_icon(:top_secret), do: "🚫"

  defp ops_status_icon(:pending), do: "⏳"
  defp ops_status_icon(:in_progress), do: "🔄"
  defp ops_status_icon(:completed), do: "✅"
  defp ops_status_icon(:failed), do: "❌"
  defp ops_status_icon(:cancelled), do: "🚫"
  defp ops_status_icon(:on_hold), do: "⏸️"

  defp priority_icon(:low), do: "🔵"
  defp priority_icon(:medium), do: "🟡"
  defp priority_icon(:high), do: "🟠"
  defp priority_icon(:critical), do: "🔴"
  defp priority_icon(:emergency), do: "🚨"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp translate_changeset_errors(changeset) do
    changeset
    |> Ecto.Changeset.traverse_errors(fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
    |> Enum.map_join("; ", fn {field, errors} -> "#{field}: #{Enum.join(errors, ", ")}" end)
  end

  # Component placeholders - these will be implemented as separate components
  defp operation_actions(assigns), do: ~H"<div>Operation actions placeholder</div>"
  defp operation_details(assigns), do: ~H"<div>Operation details placeholder</div>"
  defp recent_executions(assigns), do: ~H"<div>Recent executions placeholder</div>"
  defp operation_stats(assigns), do: ~H"<div>Operation stats placeholder</div>"
  defp quick_actions(assigns), do: ~H"<div>Quick actions placeholder</div>"
  defp playbooks_list(assigns), do: ~H"<div>Playbooks list placeholder</div>"
  defp metrics_dashboard(assigns), do: ~H"<div>Metrics dashboard placeholder</div>"
  defp audit_trail(assigns), do: ~H"<div>Audit trail placeholder</div>"
end
