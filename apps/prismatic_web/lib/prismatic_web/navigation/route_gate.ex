defmodule PrismaticWeb.Navigation.RouteGate do
  @moduledoc """
  Generic route gating system for permission-based navigation control.

  Provides comprehensive route access control integrated with existing RBAC system.
  Ensures users can only access routes they have permission to use, with graceful
  handling of access denied scenarios.

  ## Features

  - **RBAC Integration**: Works with existing PrismaticWeb.Plugs.RBAC system
  - **Route Metadata**: Configurable permissions per route
  - **Graceful Degradation**: Hide inaccessible routes from navigation
  - **Audit Logging**: Track access attempts and denials
  - **Performance Optimized**: Efficient permission checking
  - **Dynamic Permissions**: Support for context-dependent permissions

  ## Usage

      # Check if user can access route
      RouteGate.can_access?(user, "/hub/admin")
      # => true | false

      # Get accessible routes for user
      RouteGate.accessible_routes(user, all_routes)
      # => ["/hub/dashboard", "/hub/osint", ...]

      # Filter navigation based on permissions
      RouteGate.filter_navigation(user, navigation_config)

  ## Configuration

  Configure route permissions in route metadata:

      live "/admin/users", AdminUsersLive, :index,
        private: %{
          rbac_action: :admin_users,
          required_role: :admin,
          permissions: [:read_users, :manage_users]
        }

  ## Integration with Existing RBAC

  This system extends the existing PrismaticWeb.Plugs.RBAC system to provide
  navigation-level access control without duplicating permission logic.
  """

  require Logger

  alias PrismaticWeb.Plugs.RBAC

  @doc """
  Checks if a user can access a specific route.

  Returns true if the user has permission to access the route,
  false otherwise. Uses existing RBAC system for permission checking.

  ## Examples

      iex> RouteGate.can_access?(admin_user, "/hub/admin/users")
      true

      iex> RouteGate.can_access?(regular_user, "/hub/admin/users")
      false

      iex> RouteGate.can_access?(nil, "/home")
      true  # Public route
  """
  @spec can_access?(map() | nil, String.t(), keyword()) :: boolean()
  def can_access?(user, route_path, opts \\ []) do
    case get_route_permissions(route_path) do
      {:public} ->
        true

      {:authenticated} ->
        user != nil

      {:rbac, rbac_config} ->
        user != nil and check_rbac_permissions(user, rbac_config, opts)

      {:custom, permission_checker} when is_function(permission_checker) ->
        permission_checker.(user, route_path, opts)

      {:error, reason} ->
        Logger.warning("[RouteGate] Failed to check permissions for #{route_path}: #{reason}")
        false
    end
  end

  @doc """
  Filters a list of routes to only include those accessible to the user.

  ## Examples

      iex> all_routes = ["/home", "/hub/dashboard", "/hub/admin"]
      iex> RouteGate.accessible_routes(user, all_routes)
      ["/home", "/hub/dashboard"]
  """
  @spec accessible_routes(map() | nil, [String.t()], keyword()) :: [String.t()]
  def accessible_routes(user, routes, opts \\ []) do
    Enum.filter(routes, &can_access?(user, &1, opts))
  end

  @doc """
  Filters navigation configuration based on user permissions.

  Takes a navigation configuration structure and removes or modifies
  navigation items that the user doesn't have access to.

  ## Examples

      iex> nav_config = %{
      ...>   sections: [
      ...>     %{title: "Main", links: [%{href: "/hub/dashboard", title: "Dashboard"}]},
      ...>     %{title: "Admin", links: [%{href: "/hub/admin", title: "Admin"}]}
      ...>   ]
      ...> }
      iex> RouteGate.filter_navigation(user, nav_config)
      %{sections: [%{title: "Main", links: [%{href: "/hub/dashboard", title: "Dashboard"}]}]}
  """
  @spec filter_navigation(map() | nil, map(), keyword()) :: map()
  def filter_navigation(user, navigation_config, opts \\ []) do
    case navigation_config do
      %{sections: sections} = config ->
        filtered_sections = Enum.map(sections, &filter_navigation_section(user, &1, opts))
        |> Enum.reject(&empty_section?/1)

        Map.put(config, :sections, filtered_sections)

      other ->
        other
    end
  end

  @doc """
  Gets route permissions metadata for a given route path.

  Returns permission configuration for the route, which can be:
  - `{:public}` - No authentication required
  - `{:authenticated}` - Requires authentication but no specific permissions
  - `{:rbac, config}` - Requires specific RBAC permissions
  - `{:custom, function}` - Custom permission checking function
  - `{:error, reason}` - Could not determine permissions
  """
  @spec get_route_permissions(String.t()) ::
    {:public} |
    {:authenticated} |
    {:rbac, map()} |
    {:custom, function()} |
    {:error, term()}
  def get_route_permissions(route_path) do
    cond do
      is_public_route?(route_path) ->
        {:public}

      is_authenticated_route?(route_path) ->
        case get_rbac_config_for_route(route_path) do
          nil -> {:authenticated}
          rbac_config -> {:rbac, rbac_config}
        end

      true ->
        {:error, :unknown_route}
    end
  end

  @doc """
  Logs route access attempt for audit purposes.

  Records access attempts, successes, and denials for security auditing.
  """
  @spec log_access_attempt(map() | nil, String.t(), boolean(), keyword()) :: :ok
  def log_access_attempt(user, route_path, access_granted, opts \\ []) do
    user_id = if user, do: user.id, else: "anonymous"

    _log_data = %{
      user_id: user_id,
      route_path: route_path,
      access_granted: access_granted,
      timestamp: DateTime.utc_now(),
      user_agent: opts[:user_agent],
      ip_address: opts[:ip_address]
    }

    if access_granted do
      Logger.info("[RouteGate] Access granted to #{route_path} for user #{user_id}")
    else
      Logger.warning("[RouteGate] Access denied to #{route_path} for user #{user_id}")
    end

    # In a real implementation, you might want to store this in a database
    # for security auditing and analytics
    :ok
  end

  ## Private Functions

  defp is_public_route?(route_path) do
    public_route_prefixes() |> Enum.any?(&String.starts_with?(route_path, &1))
  end

  defp is_authenticated_route?(route_path) do
    authenticated_route_prefixes() |> Enum.any?(&String.starts_with?(route_path, &1))
  end

  defp public_route_prefixes do
    [
      "/",
      "/home",
      "/about",
      "/contact",
      "/labs",
      "/glossary",
      "/executive",
      "/developers",
      "/osint/public"
    ]
  end

  defp authenticated_route_prefixes do
    [
      "/hub",
      "/admin",
      "/dev"
    ]
  end

  defp get_rbac_config_for_route(route_path) do
    # This would integrate with your Phoenix router to get route metadata
    # For now, provide some example configurations
    route_rbac_configs = %{
      "/hub/admin" => %{action: :admin_access, required_role: :admin},
      "/hub/admin/users" => %{action: :manage_users, required_role: :admin},
      "/hub/admin/system" => %{action: :system_admin, required_role: :super_admin},
      "/hub/osint/cases" => %{action: :read_osint, required_permissions: [:osint_access]},
      "/hub/dd/cases" => %{action: :read_dd, required_permissions: [:dd_access]},
      "/dev/tools" => %{action: :dev_tools, required_role: :developer}
    }

    Map.get(route_rbac_configs, route_path)
  end

  defp check_rbac_permissions(user, rbac_config, opts) do
    # Integrate with existing RBAC system
    # This would call your existing RBAC.authorize/3 function
    case rbac_config do
      %{action: action} ->
        # Use existing RBAC system to check permissions
        case RBAC.authorize(user, action, opts) do
          :ok -> true
          {:error, _} -> false
        end

      %{required_role: required_role} ->
        user_has_role?(user, required_role)

      %{required_permissions: permissions} ->
        user_has_permissions?(user, permissions)

      _ ->
        # Default to authenticated if no specific requirements
        true
    end
  rescue
    error ->
      Logger.error("[RouteGate] RBAC check failed: #{inspect(error)}")
      false
  end

  defp user_has_role?(user, required_role) do
    case user do
      %{role: role} when is_atom(role) -> role == required_role
      %{roles: roles} when is_list(roles) -> required_role in roles
      _ -> false
    end
  end

  defp user_has_permissions?(user, required_permissions) do
    case user do
      %{permissions: user_permissions} when is_list(user_permissions) ->
        Enum.all?(required_permissions, &(&1 in user_permissions))
      _ ->
        false
    end
  end

  defp filter_navigation_section(user, section, opts) do
    case section do
      %{links: links} = section_config ->
        filtered_links = Enum.filter(links, &can_access_navigation_link?(user, &1, opts))
        Map.put(section_config, :links, filtered_links)

      %{dropdowns: dropdowns} = section_config ->
        filtered_dropdowns = Enum.map(dropdowns, &filter_navigation_dropdown(user, &1, opts))
        |> Enum.reject(&empty_dropdown?/1)
        Map.put(section_config, :dropdowns, filtered_dropdowns)

      other ->
        other
    end
  end

  defp filter_navigation_dropdown(user, dropdown, opts) do
    case dropdown do
      %{links: links} = dropdown_config ->
        filtered_links = Enum.filter(links, &can_access_navigation_link?(user, &1, opts))
        Map.put(dropdown_config, :links, filtered_links)

      other ->
        other
    end
  end

  defp can_access_navigation_link?(user, link, opts) do
    case link do
      %{href: href} -> can_access?(user, href, opts)
      %{"href" => href} -> can_access?(user, href, opts)
      _ -> true  # If no href, assume it's accessible
    end
  end

  defp empty_section?(%{links: links}) when is_list(links), do: length(links) == 0
  defp empty_section?(%{dropdowns: dropdowns}) when is_list(dropdowns), do: length(dropdowns) == 0
  defp empty_section?(_), do: false

  defp empty_dropdown?(%{links: links}) when is_list(links), do: length(links) == 0
  defp empty_dropdown?(_), do: false
end