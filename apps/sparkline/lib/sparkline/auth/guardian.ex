defmodule Sparkline.Auth.Guardian do
  @moduledoc """
  Guardian implementation for JWT authentication.
  """
  use Guardian, otp_app: :sparkline

  alias Sparkline.Auth
  alias Sparkline.Auth.User

  @impl Guardian
  def subject_for_token(%User{} = user, _claims) do
    {:ok, to_string(user.id)}
  end

  def subject_for_token(_, _) do
    {:error, :invalid_resource}
  end

  @impl Guardian
  def resource_from_claims(%{"sub" => id}) do
    case Auth.get_user(id) do
      nil -> {:error, :resource_not_found}
      user -> {:ok, user}
    end
  end

  def resource_from_claims(_claims) do
    {:error, :invalid_claims}
  end

  @doc """
  Gets the user from a refresh token by decoding it.
  """
  @spec get_user_from_refresh_token(String.t()) :: {:ok, User.t()} | {:error, any()}
  def get_user_from_refresh_token(token) do
    with {:ok, claims} <- decode_and_verify(token, %{}, token_type: "refresh"),
         {:ok, resource} <- resource_from_claims(claims) do
      {:ok, resource}
    end
  end

  @doc """
  Generates access and refresh tokens for a user.

  Security Note: Adds "typ" claim to distinguish token types:
  - Access tokens: NO "typ" claim (for backward compatibility)
  - Refresh tokens: "typ" => "refresh" (required for refresh operations)
  This prevents token type confusion attacks where access tokens could be misused as refresh tokens.
  """
  @spec generate_tokens(User.t()) :: {:ok, String.t(), String.t()} | {:error, any()}
  def generate_tokens(%User{} = user) do
    with {:ok, access_token, _claims} <-
           encode_and_sign(user, %{}, token_type: "access", ttl: {1, :hour}),
         # Add explicit "typ" claim to refresh tokens for security
         {:ok, refresh_token, _claims} <-
           encode_and_sign(user, %{"typ" => "refresh"}, token_type: "refresh", ttl: {7, :days}) do
      {:ok, access_token, refresh_token}
    end
  end

  @doc """
  Generates access and refresh tokens for a user with workspace context.

  Note: Workspace parameter is currently ignored but kept for API compatibility.
  In the future, workspace-specific claims could be added to tokens.
  """
  @spec generate_tokens(User.t(), any()) :: {:ok, String.t(), String.t()} | {:error, any()}
  def generate_tokens(%User{} = user, _workspace) do
    generate_tokens(user)
  end

  @doc """
  Refreshes an access token using a refresh token.
  Returns both a new access token and a new refresh token (token rotation).

  Security Notes:
  1. Validates "typ" claim to ensure only refresh tokens can be used (prevents access token misuse)
  2. Implements stateless token rotation (new refresh token issued, old one remains valid until TTL)

  Design Note (Stateless Architecture):
  Current implementation uses stateless token rotation for scalability - old refresh tokens remain valid
  until their TTL expires. Database-backed refresh token revocation could be implemented as a future
  enhancement for enhanced security (preventing old token replay), but would require additional storage
  and coordination overhead. Trade-off: scalability vs. immediate revocation capability.
  """
  @spec refresh_access_token(String.t()) :: {:ok, String.t(), String.t()} | {:error, any()}
  def refresh_access_token(refresh_token) do
    # First validate this is actually a refresh token (security check)
    with {:ok, claims} <- decode_and_verify(refresh_token, %{}, token_type: "refresh"),
         # SECURITY: Require "typ" => "refresh" claim to prevent access tokens being used as refresh tokens
         {:ok, _} <- validate_refresh_token_type(claims),
         {:ok, _old_stuff, {new_access_token, _new_claims}} <-
           exchange(refresh_token, "refresh", "access"),
         {:ok, user} <- get_user_from_refresh_token(refresh_token),
         # Issue new refresh token with "typ" claim for rotation
         {:ok, new_refresh_token, _} <-
           encode_and_sign(user, %{"typ" => "refresh"}, token_type: "refresh", ttl: {7, :days}) do
      {:ok, new_access_token, new_refresh_token}
    end
  end

  # Private helper to validate refresh token type claim
  defp validate_refresh_token_type(%{"typ" => "refresh"}), do: {:ok, :valid}
  defp validate_refresh_token_type(_), do: {:error, :invalid_token}

  @doc """
  Revokes a token.
  """
  @spec revoke_token(String.t()) :: {:ok, map()} | {:error, any()}
  def revoke_token(token) do
    revoke(token)
  end

  @doc """
  Verifies a token and returns the user.
  """
  @spec verify_token(String.t()) :: {:ok, User.t()} | {:error, any()}
  def verify_token(token) do
    case decode_and_verify(token) do
      {:ok, claims} -> resource_from_claims(claims)
      {:error, reason} -> {:error, reason}
    end
  end
end
