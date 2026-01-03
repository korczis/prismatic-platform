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
  def refresh(%{access_token: access_token, refresh_token: refresh_token}) do
    %{
      data: %{
        access_token: access_token,
        refresh_token: refresh_token,
        token_type: "Bearer",
        expires_in: 900
      }
    }
  end

  defp user_data(%User{} = user) do
    # Unwrap any OpenApiSpex.Cast structs from user fields (FIX #3)
    # Explicit datetime serialization for JSON encoding (FIX #4)
    %{
      id: SparklineWeb.JsonUtils.unwrap_openapi_cast(user.id),
      email: SparklineWeb.JsonUtils.unwrap_openapi_cast(user.email),
      confirmed_at: serialize_datetime(user.confirmed_at),
      created_at: serialize_datetime(user.inserted_at)
    }
  end

  defp workspace_data(%Workspace{} = workspace) do
    # Unwrap any OpenApiSpex.Cast structs from workspace fields (FIX #3)
    # Explicit datetime serialization for JSON encoding (FIX #4)
    %{
      id: SparklineWeb.JsonUtils.unwrap_openapi_cast(workspace.id),
      name: SparklineWeb.JsonUtils.unwrap_openapi_cast(workspace.name),
      slug: SparklineWeb.JsonUtils.unwrap_openapi_cast(workspace.slug),
      subscription_plan: SparklineWeb.JsonUtils.unwrap_openapi_cast(workspace.subscription_plan),
      trial_ends_at: serialize_datetime(workspace.trial_expires_at)
    }
  end

  # Explicit datetime serialization helper (FIX #4)
  # Converts Ecto datetime fields to ISO8601 strings for JSON encoding
  # Handles tuple format {microseconds, 6} from :utc_datetime_usec fields
  defp serialize_datetime(nil), do: nil

  defp serialize_datetime(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)

  defp serialize_datetime(%NaiveDateTime{} = datetime), do: NaiveDateTime.to_iso8601(datetime)

  defp serialize_datetime({microseconds, 6}) when is_integer(microseconds) do
    # Handle :utc_datetime_usec tuple format from Ecto
    DateTime.from_unix!(microseconds, :microsecond) |> DateTime.to_iso8601()
  end

  defp serialize_datetime(value) do
    # Pass through any other values (already processed by unwrap_openapi_cast)
    SparklineWeb.JsonUtils.unwrap_openapi_cast(value)
  end
end
