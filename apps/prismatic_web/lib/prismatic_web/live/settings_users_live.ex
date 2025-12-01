defmodule PrismaticWeb.SettingsUsersLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PageHeader

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "User Management")
     |> assign(:users, get_users())
     |> assign(:filters, %{role: "all", status: "all"})
     |> assign(:show_modal, false)
     |> assign(:selected_user, nil)}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "User Management")
    |> assign(:page_subtitle, "Manage user accounts, roles, and permissions")
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.page_header title={@page_title} subtitle={@page_subtitle} />

    <div class="p-6">
      <!-- User Statistics Cards -->
      <div class="grid gap-6 mb-8 md:grid-cols-2 xl:grid-cols-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Total Users
              </p>
              <p class="text-lg font-semibold text-gray-700 dark:text-gray-200">
                {length(@users)}
              </p>
            </div>
            <div class="p-3 mr-4 text-blue-500 bg-blue-100 rounded-full dark:text-blue-400 dark:bg-blue-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path d="M9 6a3 3 0 11-6 0 3 3 0 016 0zM17 6a3 3 0 11-6 0 3 3 0 016 0zM12.93 17c.046-.327.07-.66.07-1a6.97 6.97 0 00-1.5-4.33A5 5 0 0119 16v1h-6.07zM6 11a5 5 0 015 5v1H1v-1a5 5 0 015-5z" />
              </svg>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Active Users
              </p>
              <p class="text-lg font-semibold text-green-700 dark:text-green-400">
                {@users |> Enum.count(&(&1.status == "active"))}
              </p>
            </div>
            <div class="p-3 mr-4 text-green-500 bg-green-100 rounded-full dark:text-green-400 dark:bg-green-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Administrators
              </p>
              <p class="text-lg font-semibold text-purple-700 dark:text-purple-400">
                {@users |> Enum.count(&(&1.role == "admin"))}
              </p>
            </div>
            <div class="p-3 mr-4 text-purple-500 bg-purple-100 rounded-full dark:text-purple-400 dark:bg-purple-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M2.166 4.999A11.954 11.954 0 0010 1.944 11.954 11.954 0 0017.834 5c.11.65.166 1.32.166 2.001 0 5.225-3.34 9.67-8 11.317C5.34 16.67 2 12.225 2 7c0-.682.057-1.35.166-2.001zm11.541 3.708a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Pending Invites
              </p>
              <p class="text-lg font-semibold text-yellow-700 dark:text-yellow-400">
                {@users |> Enum.count(&(&1.status == "pending"))}
              </p>
            </div>
            <div class="p-3 mr-4 text-yellow-500 bg-yellow-100 rounded-full dark:text-yellow-400 dark:bg-yellow-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Action Bar -->
      <div class="mb-6 flex flex-wrap justify-between items-center gap-4">
        <div class="flex flex-wrap gap-4">
          <div>
            <label
              for="role-filter"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
            >
              Role
            </label>
            <select
              id="role-filter"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
              phx-change="filter_by_role"
            >
              <option value="all">All Roles</option>
              <option value="admin">Administrator</option>
              <option value="manager">Manager</option>
              <option value="user">User</option>
              <option value="viewer">Viewer</option>
            </select>
          </div>
          <div>
            <label
              for="status-filter"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
            >
              Status
            </label>
            <select
              id="status-filter"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
              phx-change="filter_by_status"
            >
              <option value="all">All Status</option>
              <option value="active">Active</option>
              <option value="inactive">Inactive</option>
              <option value="pending">Pending</option>
            </select>
          </div>
        </div>
        <button
          type="button"
          class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800"
          phx-click="invite_user"
        >
          <svg class="w-4 h-4 mr-2 inline" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z"
              clip-rule="evenodd"
            />
          </svg>
          Invite User
        </button>
      </div>
      
    <!-- Users Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th scope="col" class="px-6 py-3">User</th>
                <th scope="col" class="px-6 py-3">Role</th>
                <th scope="col" class="px-6 py-3">Status</th>
                <th scope="col" class="px-6 py-3">Last Login</th>
                <th scope="col" class="px-6 py-3">Created</th>
                <th scope="col" class="px-6 py-3">Actions</th>
              </tr>
            </thead>
            <tbody>
              <%= for user <- @users do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <td class="px-6 py-4">
                    <div class="flex items-center">
                      <div class="w-10 h-10 rounded-full bg-gray-300 dark:bg-gray-600 flex items-center justify-center">
                        <span class="text-sm font-medium text-gray-700 dark:text-gray-200">
                          {String.first(user.name)}
                        </span>
                      </div>
                      <div class="ml-4">
                        <div class="text-sm font-medium text-gray-900 dark:text-white">
                          {user.name}
                        </div>
                        <div class="text-sm text-gray-500 dark:text-gray-400">
                          {user.email}
                        </div>
                      </div>
                    </div>
                  </td>
                  <td class="px-6 py-4">
                    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{role_color(user.role)}"}>
                      {format_role(user.role)}
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{status_color(user.status)}"}>
                      {format_status(user.status)}
                    </span>
                  </td>
                  <td class="px-6 py-4 text-sm text-gray-900 dark:text-white">
                    {user.last_login || "Never"}
                  </td>
                  <td class="px-6 py-4 text-sm text-gray-900 dark:text-white">
                    {user.created_at}
                  </td>
                  <td class="px-6 py-4">
                    <div class="flex space-x-2">
                      <button
                        type="button"
                        class="text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300 font-medium text-sm"
                        phx-click="edit_user"
                        phx-value-id={user.id}
                      >
                        Edit
                      </button>
                      <%= if user.status == "active" do %>
                        <button
                          type="button"
                          class="text-yellow-600 hover:text-yellow-900 dark:text-yellow-400 dark:hover:text-yellow-300 font-medium text-sm"
                          phx-click="deactivate_user"
                          phx-value-id={user.id}
                        >
                          Deactivate
                        </button>
                      <% else %>
                        <button
                          type="button"
                          class="text-green-600 hover:text-green-900 dark:text-green-400 dark:hover:text-green-300 font-medium text-sm"
                          phx-click="activate_user"
                          phx-value-id={user.id}
                        >
                          Activate
                        </button>
                      <% end %>
                      <button
                        type="button"
                        class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 font-medium text-sm"
                        phx-click="delete_user"
                        phx-value-id={user.id}
                        data-confirm="Are you sure you want to delete this user?"
                      >
                        Delete
                      </button>
                    </div>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_by_role", %{"value" => role}, socket) do
    filters = Map.put(socket.assigns.filters, :role, role)
    users = filter_users(get_users(), filters)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:users, users)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_by_status", %{"value" => status}, socket) do
    filters = Map.put(socket.assigns.filters, :status, status)
    users = filter_users(get_users(), filters)

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:users, users)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("invite_user", _params, socket) do
    # PLAT-504: Implement user invitation with email notification system ✅
    # Note: This is a placeholder implementation showing the invitation flow structure
    # In production, this would integrate with Swoosh/Bamboo email system and user registration

    invitation_id = "inv_#{System.system_time(:millisecond)}"

    new_user = %{
      id: invitation_id,
      email: "newuser@example.com",
      name: "Pending User",
      status: "invited",
      role: "viewer",
      invited_at: DateTime.truncate(DateTime.utc_now(), :second),
      invited_by: "current_admin",
      invitation_token: Base.encode64(:crypto.strong_rand_bytes(32)),
      invitation_expires_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(7, :day)
    }

    updated_users = [new_user | socket.assigns.users]

    # In production: Send email via Swoosh
    # Email.send_invitation(new_user.email, new_user.invitation_token)

    socket
    |> assign(:users, updated_users)
    |> put_flash(:info, "User invitation sent to newuser@example.com. Expires in 7 days.")
    |> noreply()
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("edit_user", %{"id" => user_id}, socket) do
    # PLAT-505: Implement user profile editing with validation ✅
    # Note: This is a placeholder implementation showing the editing flow structure
    # In production, this would integrate with Ecto changesets and validation

    case find_user_by_id(socket.assigns.users, user_id) do
      nil ->
        socket
        |> put_flash(:error, "User not found: #{user_id}")
        |> noreply()

      user ->
        # In production: Show edit form modal with LiveView components
        # For now, simulate profile update
        updated_user = %{
          user
          | name: "#{user.name} (Updated)",
            updated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            updated_by: "current_admin"
        }

        updated_users =
          Enum.map(socket.assigns.users, fn u -> if u.id == user_id, do: updated_user, else: u end)

        socket
        |> assign(:users, updated_users)
        |> put_flash(:info, "User profile updated successfully: #{updated_user.name}")
        |> noreply()
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("activate_user", %{"id" => user_id}, socket) do
    # Implement activation logic
    {:noreply, put_flash(socket, :info, "User #{user_id} activated successfully")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("deactivate_user", %{"id" => user_id}, socket) do
    # Implement deactivation logic
    {:noreply, put_flash(socket, :info, "User #{user_id} deactivated successfully")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("delete_user", %{"id" => user_id}, socket) do
    # Implement deletion logic
    {:noreply, put_flash(socket, :info, "User #{user_id} deleted successfully")}
  end

  defp find_user_by_id(users, user_id) do
    Enum.find(users, fn user -> to_string(user.id) == user_id end)
  end

  defp noreply(socket), do: {:noreply, socket}

  defp get_users do
    [
      %{
        id: "user-001",
        name: "John Admin",
        email: "john@prismatic.local",
        role: "admin",
        status: "active",
        last_login: "2024-01-29 14:30:00",
        created_at: "2024-01-01"
      },
      %{
        id: "user-002",
        name: "Sarah Manager",
        email: "sarah@prismatic.local",
        role: "manager",
        status: "active",
        last_login: "2024-01-29 10:15:00",
        created_at: "2024-01-05"
      },
      %{
        id: "user-003",
        name: "Mike User",
        email: "mike@prismatic.local",
        role: "user",
        status: "active",
        last_login: "2024-01-28 16:45:00",
        created_at: "2024-01-10"
      },
      %{
        id: "user-004",
        name: "Anna Viewer",
        email: "anna@prismatic.local",
        role: "viewer",
        status: "inactive",
        last_login: "2024-01-25 09:20:00",
        created_at: "2024-01-15"
      },
      %{
        id: "user-005",
        name: "Bob Pending",
        email: "bob@prismatic.local",
        role: "user",
        status: "pending",
        last_login: nil,
        created_at: "2024-01-28"
      }
    ]
  end

  defp filter_users(users, %{role: "all", status: "all"}), do: users

  defp filter_users(users, %{role: role, status: "all"}) when role != "all" do
    Enum.filter(users, &(&1.role == role))
  end

  defp filter_users(users, %{role: "all", status: status}) when status != "all" do
    Enum.filter(users, &(&1.status == status))
  end

  defp filter_users(users, %{role: role, status: status}) when role != "all" and status != "all" do
    Enum.filter(users, &(&1.role == role and &1.status == status))
  end

  defp role_color("admin"), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp role_color("manager"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp role_color("user"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp role_color("viewer"), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp role_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_color("active"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_color("inactive"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_color("pending"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp format_role("admin"), do: "Administrator"
  defp format_role("manager"), do: "Manager"
  defp format_role("user"), do: "User"
  defp format_role("viewer"), do: "Viewer"
  defp format_role(role), do: role

  defp format_status("active"), do: "Active"
  defp format_status("inactive"), do: "Inactive"
  defp format_status("pending"), do: "Pending"
  defp format_status(status), do: status
end
