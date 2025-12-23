defmodule Prismatic.Auth.ApiKey do
  @moduledoc """
  API key validation for Prismatic authentication.
  Stub implementation.
  """

  @spec validate_key(String.t()) :: {:ok, map()} | {:error, :invalid_key}
  def validate_key(_key), do: {:error, :invalid_key}
end
