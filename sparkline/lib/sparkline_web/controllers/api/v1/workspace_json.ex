defmodule SparklineWeb.Api.V1.WorkspaceJSON do
  @moduledoc """
  JSON rendering for workspace endpoints.
  """

  alias Sparkline.Workspace.{Workspace, Membership}
  alias Sparkline.Auth.User

  @doc """
  Renders list of workspaces.
  """
  def index(%{workspaces: workspaces}) do
    %{
      data: Enum.map(workspaces, fn {workspace, role} ->
        workspace_summary(workspace, role)
      end)
    }
  end

  @doc """
  Renders workspace details.
  """
  def show(%{workspace: workspace, members: members, usage: usage}) do
    %{
      data: %{
        workspace: workspace_data(workspace),
        members: Enum.map(members, &member_data/1),
        usage: usage_data(usage)
      }
    }
  end

  @doc """
  Renders created workspace.
  """
  def create(%{workspace: workspace}) do
    %{data: %{workspace: workspace_data(workspace)}}
  end

  @doc """
  Renders updated workspace.
  """
  def update(%{workspace: workspace}) do
    %{data: %{workspace: workspace_data(workspace)}}
  end

  defp workspace_summary(%Workspace{} = workspace, role) do
    %{
      id: workspace.id,
      name: workspace.name,
      slug: workspace.slug,
      role: role,
      subscription_plan: workspace.subscription_plan,
      is_active: workspace.is_active
    }
  end

  defp workspace_data(%Workspace{} = workspace) do
    %{
      id: workspace.id,
      name: workspace.name,
      slug: workspace.slug,
      subscription_plan: workspace.subscription_plan,
      trial_ends_at: workspace.trial_ends_at,
      is_active: workspace.is_active,
      settings: workspace.settings,
      limits: %{
        api_calls: workspace.api_calls_limit,
        analyses: workspace.analyses_limit,
        storage_mb: workspace.storage_limit_mb
      },
      created_at: workspace.inserted_at,
      updated_at: workspace.updated_at
    }
  end

  defp member_data(%Membership{} = membership) do
    %{
      id: membership.id,
      user: user_summary(membership.user),
      role: membership.role,
      permissions: membership.permissions,
      accepted_at: membership.accepted_at,
      joined_at: membership.inserted_at
    }
  end

  defp user_summary(%User{} = user) do
    %{
      id: user.id,
      email: user.email
    }
  end

  defp usage_data(usage) do
    %{
      api_calls: %{
        used: usage.api_calls.used,
        limit: usage.api_calls.limit,
        percentage: calculate_percentage(usage.api_calls.used, usage.api_calls.limit)
      },
      analyses: %{
        used: usage.analyses.used,
        limit: usage.analyses.limit,
        percentage: calculate_percentage(usage.analyses.used, usage.analyses.limit)
      },
      storage_mb: %{
        used: usage.storage_mb.used,
        limit: usage.storage_mb.limit,
        percentage: calculate_percentage(usage.storage_mb.used, usage.storage_mb.limit)
      }
    }
  end

  defp calculate_percentage(_used, nil), do: 0
  defp calculate_percentage(used, limit) when limit > 0 do
    Float.round(used / limit * 100, 2)
  end
  defp calculate_percentage(_, _), do: 0
end