defmodule SparklineWeb.Api.V1.AuthJSON do
  @moduledoc """
  JSON rendering for authentication endpoints.
  """

  alias Sparkline.Auth.User
  alias Sparkline.Workspace.Workspace

  @doc """
  Renders registration response.
  """
  def register(%{
        user: user,
        workspace: workspace,
        access_token: access_token,
        refresh_token: refresh_token
      }) do
    %{
      data: %{
        user: user_data(user),
        workspace: workspace_data(workspace),
        tokens: %{
          access_token: access_token,
          refresh_token: refresh_token,
          token_type: "Bearer",
          # 15 minutes in seconds
          expires_in: 900
        }
      }
    }
  end

  @doc """
  Renders login response.
  """
  def login(%{user: user, access_token: access_token, refresh_token: refresh_token}) do
    %{
      data: %{
        user: user_data(user),
        tokens: %{
          access_token: access_token,
          refresh_token: refresh_token,
          token_type: "Bearer",
          expires_in: 900
        }
      }
    }
  end

  @doc """
  Renders token refresh response.
  """
  def refresh(%{access_token: access_token}) do
    %{
      data: %{
        access_token: access_token,
        token_type: "Bearer",
        expires_in: 900
      }
    }
  end

  defp user_data(%User{} = user) do
    %{
      id: user.id,
      email: user.email,
      confirmed_at: user.confirmed_at,
      created_at: user.inserted_at
    }
  end

  defp workspace_data(%Workspace{} = workspace) do
    %{
      id: workspace.id,
      name: workspace.name,
      slug: workspace.slug,
      subscription_plan: workspace.subscription_plan,
      trial_ends_at: workspace.trial_expires_at
    }
  end
end
