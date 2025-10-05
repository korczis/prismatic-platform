defmodule PrismaticWeb.Accounts.Permissions do
  @moduledoc """
  Defines the permissions matrix for roles.
  """

  @permissions %{
    admin: [
      :read_all,
      :write_all,
      :manage_users,
      :read_dashboards,
      :write_reports,
      :manage_agents,
      :export_data,
      :admin_api
    ],
    analyst: [
      :read_dashboards,
      :write_reports,
      :export_data
    ],
    viewer: [
      :read_dashboards
    ],
    agent: [
      :read_dashboards,
      :write_reports,
      :manage_agents
    ]
  }

  @doc """
  Returns the list of capabilities for a given role.
  """
  def capabilities(role) when is_atom(role) do
    Map.get(@permissions, role, [])
  end

  @doc """
  Checks if a role has a specific capability.
  """
  def has_capability?(role, capability) do
    capabilities(role) |> Enum.member?(capability)
  end
end
