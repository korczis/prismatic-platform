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
  Generates access and refresh tokens for a user.
  """
  @spec generate_tokens(User.t()) :: {:ok, String.t(), String.t()} | {:error, any()}
  def generate_tokens(%User{} = user) do
    with {:ok, access_token, _claims} <-
           encode_and_sign(user, %{}, token_type: "access", ttl: {15, :minute}),
         {:ok, refresh_token, _claims} <-
           encode_and_sign(user, %{}, token_type: "refresh", ttl: {7, :day}) do
      {:ok, access_token, refresh_token}
    end
  end

  @doc """
  Refreshes an access token using a refresh token.
  """
  @spec refresh_access_token(String.t()) :: {:ok, String.t()} | {:error, any()}
  def refresh_access_token(refresh_token) do
    with {:ok, _old_stuff, {new_token, _new_claims}} <-
           exchange(refresh_token, "refresh", "access") do
      {:ok, new_token}
    end
  end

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
