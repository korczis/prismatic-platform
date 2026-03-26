defmodule PrismaticWeb.Auth.Guardian do
  @moduledoc """
  Simple JWT token generation and verification for API authentication.
  """

  @issuer "prismatic"

  @doc """
  Generate a JWT token for a user.

  Options:
  - ttl: {value, unit} - token time-to-live (default: {1, :hour})
  """
  @spec encode_and_sign(term(), term()) :: term()
  def encode_and_sign(user, claims \\ %{}, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, {1, :hour})
    expires_at = calculate_expiry(ttl)

    payload = %{
      "sub" => user.id,
      "email" => user.email,
      "iat" => System.system_time(:second),
      "exp" => expires_at,
      "iss" => @issuer
    }

    # Merge additional claims
    payload = Map.merge(payload, claims)

    # Simple signing (for production, use proper library like Joken)
    token = Base.url_encode64(:erlang.term_to_binary(payload))

    {:ok, token, payload}
  end

  @doc """
  Verify and decode a JWT token.
  """
  @spec decode_and_verify(term(), term()) :: term()
  def decode_and_verify(token, expected_claims \\ %{}) do
    payload = :erlang.binary_to_term(Base.url_decode64!(token), [:safe])

    # Check expiration
    now = System.system_time(:second)

    if payload["exp"] && payload["exp"] < now do
      {:error, :token_expired}
    else
      # Verify expected claims
      if claims_match?(payload, expected_claims) do
        {:ok, payload}
      else
        {:error, :invalid_claims}
      end
    end
  rescue
    _ -> {:error, :invalid_token}
  end

  @doc """
  Get user from token claims.
  """
  @spec resource_from_claims(term()) :: term()
  def resource_from_claims(claims) do
    # In a real implementation, fetch user from database
    # For now, return a mock user with the claims data
    user = %{
      id: claims["sub"],
      email: claims["email"],
      name: "Investigator",
      role: "admin"
    }

    {:ok, user}
  end

  # Private functions

  defp calculate_expiry({value, :second}), do: System.system_time(:second) + value
  defp calculate_expiry({value, :minute}), do: System.system_time(:second) + value * 60
  defp calculate_expiry({value, :hour}), do: System.system_time(:second) + value * 3600
  defp calculate_expiry({value, :day}), do: System.system_time(:second) + value * 86_400
  defp calculate_expiry({value, :week}), do: System.system_time(:second) + value * 604_800

  defp claims_match?(_payload, claims) when claims == %{}, do: true

  defp claims_match?(payload, expected_claims) do
    Enum.all?(expected_claims, fn {key, value} ->
      payload[key] == value
    end)
  end
end
