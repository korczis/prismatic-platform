defmodule PrismaticWeb.Security.Authorization do
  @moduledoc """
  Role-based authorization and access control for PrismaticWeb.

  Provides capability-based authorization where each role maps to a set of
  allowed capabilities. Supports atom and string map keys, string role values,
  and defaults to the `:guest` role (no capabilities) when role is absent.

  ## Roles and Capabilities

    * `:admin` - All capabilities (`:read_all`, `:manage_users`, `:admin_api`,
      `:read_dashboards`, `:write_reports`, `:export_data`, `:manage_agents`)
    * `:analyst` - `:read_dashboards`, `:write_reports`, `:export_data`
    * `:viewer` - `:read_dashboards`
    * `:guest` - No capabilities

  ## Usage

      user = %{id: "user-1", role: :admin}
      Authorization.authorized?(user, :read_all)
      # => true

      Authorization.authorize!(user, :read_all)
      # => :ok

      guest = %{id: "guest-1", role: :guest}
      Authorization.authorize!(guest, :manage_users)
      # => raises PrismaticWeb.UnauthorizedError
  """

  require Logger

  @type user :: map() | String.t()
  @type action :: atom()
  @type resource :: any()

  @role_capabilities %{
    admin:
      MapSet.new([
        :read_all,
        :manage_users,
        :admin_api,
        :read_dashboards,
        :write_reports,
        :export_data,
        :manage_agents
      ]),
    analyst:
      MapSet.new([
        :read_dashboards,
        :write_reports,
        :export_data
      ]),
    viewer:
      MapSet.new([
        :read_dashboards
      ]),
    guest: MapSet.new()
  }

  @doc """
  Checks whether the user is authorized for the given action.

  Returns `true` if the user's role includes the capability, `false` otherwise.
  Delegates to `authorized?/3` with a `nil` resource.
  """
  @spec authorized?(user(), action()) :: boolean()
  def authorized?(user, action) do
    authorized?(user, action, nil)
  end

  @doc """
  Checks whether the user is authorized for the given action on a resource.

  The `resource` parameter is accepted for future resource-level authorization
  but is not currently used in capability evaluation.

  Returns `true` if the user's role includes the capability, `false` otherwise.
  """
  @spec authorized?(user(), action(), resource()) :: boolean()
  def authorized?(user, action, resource) do
    role = extract_role(user)
    user_id = extract_user_id(user)
    capabilities = Map.get(@role_capabilities, role, MapSet.new())
    result = MapSet.member?(capabilities, action)

    :telemetry.execute(
      [:prismatic_web, :authorization, :check],
      %{authorized: result},
      %{user_id: user_id, role: role, action: action, resource: resource}
    )

    Logger.debug(
      "Authorization check: user=#{inspect(user_id)}, role=#{role}, " <>
        "action=#{action}, resource=#{inspect(resource)}, result=#{result}"
    )

    result
  end

  @doc """
  Authorizes a user for a specific action and resource.

  Returns `:ok` if the user is authorized. Raises `PrismaticWeb.UnauthorizedError`
  if the user lacks the required capability.
  """
  @spec authorize!(user(), action(), resource()) :: :ok
  def authorize!(user, action, resource \\ nil) do
    if authorized?(user, action, resource) do
      :ok
    else
      user_id = extract_user_id(user)

      raise PrismaticWeb.UnauthorizedError,
        message: "User #{user_id} is not authorized to perform #{action}"
    end
  end

  @spec extract_role(user()) :: atom()
  defp extract_role(%{role: role}) when is_atom(role), do: role

  defp extract_role(%{role: role}) when is_binary(role), do: String.to_existing_atom(role)

  defp extract_role(%{"role" => role}) when is_atom(role), do: role

  defp extract_role(%{"role" => role}) when is_binary(role), do: String.to_existing_atom(role)

  defp extract_role(%{}), do: :guest

  defp extract_role(user_id) when is_binary(user_id), do: :guest

  @spec extract_user_id(user()) :: String.t()
  defp extract_user_id(%{id: id}), do: to_string(id)
  defp extract_user_id(%{"id" => id}), do: to_string(id)
  defp extract_user_id(user_id) when is_binary(user_id), do: user_id
  defp extract_user_id(_), do: "unknown"
end
