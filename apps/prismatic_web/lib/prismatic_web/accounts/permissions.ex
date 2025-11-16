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
      :admin_api,
      :manage_ops,
      :ops_create,
      :ops_update,
      :ops_delete,
      :ops_execute,
      :ops_classify_all,
      :ops_playbook_approve,
      :ops_metrics_view,
      :ops_audit_view
    ],
    analyst: [
      :read_dashboards,
      :write_reports,
      :export_data,
      :ops_create,
      :ops_update,
      :ops_execute,
      :ops_classify_tactical,
      :ops_classify_strategic,
      :ops_metrics_view
    ],
    viewer: [
      :read_dashboards,
      :ops_view,
      :ops_classify_white,
      :ops_classify_gray
    ],
    agent: [
      :read_dashboards,
      :write_reports,
      :manage_agents,
      :ops_create,
      :ops_update,
      :ops_execute,
      :ops_classify_tactical,
      :ops_metrics_view
    ]
  }

  @doc """
  Returns the list of capabilities for a given role.
  """
  @spec capabilities(term()) :: term()
  def capabilities(role) when is_atom(role) do
    Map.get(@permissions, role, [])
  end

  @doc """
  Checks if a role has a specific capability.
  """
  def has_capability?(role, capability) do
    role |> capabilities() |> Enum.member?(capability)
  end

  @doc """
  Returns the classification levels accessible to a given role.
  """
  @spec accessible_classification_levels(term()) :: term()
  def accessible_classification_levels(role) when is_atom(role) do
    case role do
      :admin -> [:public, :internal, :confidential, :secret, :top_secret]
      :analyst -> [:public, :internal, :confidential, :secret]
      :agent -> [:public, :internal, :confidential]
      :viewer -> [:public, :internal]
      _ -> [:public]
    end
  end

  @doc """
  Checks if a role can access a specific classification level.
  """
  def can_access_classification?(role, classification_level) do
    classification_level in accessible_classification_levels(role)
  end

  @doc """
  Returns the taxonomy categories accessible to a given role.
  """
  @spec accessible_taxonomy_categories(term()) :: term()
  def accessible_taxonomy_categories(role) when is_atom(role) do
    case role do
      :admin -> [:white, :gray, :tactical, :strategic, :psychological, :cognitive, :black]
      :analyst -> [:white, :gray, :tactical, :strategic, :psychological, :cognitive]
      :agent -> [:white, :gray, :tactical]
      :viewer -> [:white, :gray]
      _ -> [:white]
    end
  end

  @doc """
  Checks if a role can access a specific taxonomy category.
  """
  def can_access_taxonomy?(role, taxonomy) do
    taxonomy in accessible_taxonomy_categories(role)
  end

  @doc """
  Checks if a role can perform ops operations.
  """
  def can_manage_ops?(role) do
    has_capability?(role, :manage_ops)
  end

  @doc """
  Checks if a role can create ops operations.
  """
  def can_create_ops?(role) do
    has_capability?(role, :ops_create)
  end

  @doc """
  Checks if a role can execute ops operations.
  """
  def can_execute_ops?(role) do
    has_capability?(role, :ops_execute)
  end

  @doc """
  Checks if a role can approve playbooks.
  """
  def can_approve_playbooks?(role) do
    has_capability?(role, :ops_playbook_approve)
  end

  @doc """
  Checks if a role can view ops metrics.
  """
  def can_view_ops_metrics?(role) do
    has_capability?(role, :ops_metrics_view)
  end

  @doc """
  Checks if a role can view audit logs.
  """
  def can_view_ops_audit?(role) do
    has_capability?(role, :ops_audit_view)
  end
end
