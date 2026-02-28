defmodule Sparkline.Accounts.Authentication do
  @moduledoc """
  Authentication behavior for provider-agnostic authentication.

  This behavior defines the contract that authentication providers must implement.
  It supports multiple authentication strategies including OAuth, API keys, JWT, etc.

  ## Implementation Example

      defmodule MyApp.OAuthProvider do
        @behaviour Sparkline.Accounts.Authentication

        @impl true
        def authenticate(%{provider: :google, token: token}) do
          case GoogleOAuth.verify_token(token) do
            {:ok, user_info} ->
              user = %Sparkline.Accounts.User{
                id: user_info["sub"],
                email: user_info["email"],
                name: user_info["name"],
                status: :active
              }
              {:ok, user}

            {:error, reason} ->
              {:error, reason}
          end
        end

        @impl true
        def verify_token(token) do
          # JWT verification logic
        end

        @impl true
        def refresh_token(refresh_token) do
          # Token refresh logic
        end

        @impl true
        def revoke_token(token) do
          # Token revocation logic
        end
      end
  """

  @type credentials :: map()
  @type token :: String.t()
  @type user :: Sparkline.Accounts.User.t()
  @type error_reason :: atom() | String.t()

  @doc """
  Authenticates a user based on provided credentials.

  The credentials map can contain various authentication parameters
  depending on the provider implementation:
  - OAuth: `%{provider: atom, token: string}`
  - API Key: `%{api_key: string}`
  - Password: `%{email: string, password: string}`

  ## Returns

  - `{:ok, user}` - Successfully authenticated user
  - `{:error, reason}` - Authentication failed with reason
  """
  @callback authenticate(credentials()) :: {:ok, user()} | {:error, error_reason()}

  @doc """
  Verifies if a token is valid and returns associated user.

  ## Returns

  - `{:ok, user}` - Token is valid, returns associated user
  - `{:error, reason}` - Token is invalid or expired
  """
  @callback verify_token(token()) :: {:ok, user()} | {:error, error_reason()}

  @doc """
  Refreshes an authentication token.

  ## Returns

  - `{:ok, new_token}` - Successfully refreshed token
  - `{:error, reason}` - Refresh failed
  """
  @callback refresh_token(token()) :: {:ok, token()} | {:error, error_reason()}

  @doc """
  Revokes an authentication token.

  ## Returns

  - `:ok` - Token successfully revoked
  - `{:error, reason}` - Revocation failed
  """
  @callback revoke_token(token()) :: :ok | {:error, error_reason()}
end
