defmodule SparklineWeb.Api.V1.ApiKeyJSON do
  @moduledoc """
  JSON rendering for API key endpoints.
  """

  alias Sparkline.Auth.ApiKey

  @doc """
  Renders list of API keys.
  """
  def index(%{api_keys: api_keys}) do
    %{
      data: Enum.map(api_keys, &api_key_data/1)
    }
  end

  @doc """
  Renders created API key with raw key.
  """
  def create(%{api_key: api_key, raw_key: raw_key}) do
    %{
      data: %{
        api_key: api_key_data(api_key),
        key: raw_key,
        message: "Store this key securely. It will not be shown again."
      }
    }
  end

  @doc """
  Renders API key details.
  """
  def show(%{api_key: api_key}) do
    %{
      data: api_key_data(api_key)
    }
  end

  defp api_key_data(%ApiKey{} = api_key) do
    %{
      id: api_key.id,
      name: api_key.name,
      key_prefix: api_key.key_prefix,
      permissions: api_key.permissions,
      last_used_at: api_key.last_used_at,
      usage_count: api_key.usage_count,
      expires_at: api_key.expires_at,
      created_at: api_key.inserted_at
    }
  end
end
