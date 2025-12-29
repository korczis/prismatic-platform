defmodule SparklineWeb.Api.V1.UserJSON do
  @moduledoc """
  JSON rendering for user endpoints.
  """

  alias Sparkline.Auth.User
  alias Sparkline.Workspace.Workspace

  @doc """
  Renders user profile with workspaces.
  """
  def me(%{user: user, workspaces: workspaces}) do
    %{
      data: %{
        user: user_data(user),
        workspaces: Enum.map(workspaces, fn {workspace, role} ->
          workspace_data(workspace, role)
        end)
      }
    }
  end

  @doc """
  Renders updated user.
  """
  def update(%{user: user}) do
    %{data: %{user: user_data(user)}}
  end

  @doc """
  Renders password change response with new tokens.
  """
  def password_changed(%{access_token: access_token, refresh_token: refresh_token}) do
    %{
      data: %{
        message: "Password changed successfully",
        tokens: %{
          access_token: access_token,
          refresh_token: refresh_token,
          token_type: "Bearer",
          expires_in: 900
        }
      }
    }
  end

  defp user_data(%User{} = user) do
    %{
      id: user.id,
      email: user.email,
      confirmed_at: user.confirmed_at,
      sign_in_count: user.sign_in_count,
      last_sign_in_at: user.last_sign_in_at,
      created_at: user.inserted_at,
      updated_at: user.updated_at
    }
  end

  defp workspace_data(%Workspace{} = workspace, role) do
    %{
      id: workspace.id,
      name: workspace.name,
      slug: workspace.slug,
      role: role,
      subscription_plan: workspace.subscription_plan,
      trial_ends_at: workspace.trial_ends_at,
      is_active: workspace.is_active
    }
  end
end