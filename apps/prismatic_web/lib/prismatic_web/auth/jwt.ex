defmodule PrismaticWeb.Auth.JWT do
  @moduledoc """
  JSON Web Token (JWT) utilities for Prismatic Platform authentication.

  Handles JWT generation, verification, and claims management using the Joken library.
  Supports configurable token expiration and secure signing.

  ## Configuration

      config :prismatic_web, PrismaticWeb.Auth.JWT,
        secret_key: "***REMOVED***",
        token_ttl: 3600  # 1 hour in seconds

  ## Usage

      # Generate a token
      {:ok, token} = JWT.generate_token(%{user_id: 1, role: "admin"})

      # Verify a token
      {:ok, claims} = JWT.verify_token(token)
  """

  use Joken.Config

  require Logger

  @type claims :: map()
  @type token :: String.t()

  # Default configuration
  # 1 hour
  @default_ttl 3600
  @issuer "prismatic-platform"

  @doc """
  Generates a JWT token with the given claims.

  ## Examples

      iex> PrismaticWeb.Auth.JWT.generate_token(%{user_id: 1, role: "admin"})
      {:ok, "***REMOVED***"}

      iex> PrismaticWeb.Auth.JWT.generate_token(%{})
      {:error, :missing_required_claims}
  """
  @spec generate_token(claims()) :: {:ok, token()} | {:error, term()}
  def generate_token(claims) when is_map(claims) do
    with :ok <- validate_claims(claims) do
      enriched_claims = enrich_claims(claims)

      case generate_and_sign(enriched_claims) do
        {:ok, token, _claims} ->
          Logger.debug("Generated JWT token for user_id: #{Map.get(claims, :user_id)}")
          {:ok, token}

        {:error, reason} ->
          Logger.error("Failed to generate JWT token: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  def generate_token(_), do: {:error, :invalid_claims}

  @doc """
  Verifies a JWT token and returns the claims.

  ## Examples

      iex> PrismaticWeb.Auth.JWT.verify_token(valid_token)
      {:ok, %{"user_id" => 1, "role" => "admin"}}

      iex> PrismaticWeb.Auth.JWT.verify_token("invalid.token")
      {:error, :invalid_token}
  """
  @spec verify_token(token()) :: {:ok, claims()} | {:error, term()}
  def verify_token(token) when is_binary(token) do
    case verify_and_validate(token) do
      {:ok, claims} ->
        Logger.debug("Verified JWT token for user_id: #{claims["user_id"]}")
        {:ok, claims}

      {:error, reason} ->
        Logger.debug("Failed to verify JWT token: #{inspect(reason)}")
        {:error, :invalid_token}
    end
  end

  def verify_token(_), do: {:error, :invalid_token}

  @doc """
  Decodes a JWT token without verification (for debugging).

  ## Examples

      iex> PrismaticWeb.Auth.JWT.decode_token(token)
      {:ok, %{"user_id" => 1, "exp" => 1234567890}}
  """
  @spec decode_token(token()) :: {:ok, claims()} | {:error, term()}
  def decode_token(token) when is_binary(token) do
    case Joken.peek_claims(token) do
      {:ok, claims} -> {:ok, claims}
      {:error, reason} -> {:error, reason}
    end
  end

  def decode_token(_), do: {:error, :invalid_token}

  @doc """
  Checks if a token is expired without full verification.

  ## Examples

      iex> PrismaticWeb.Auth.JWT.expired?(valid_token)
      false

      iex> PrismaticWeb.Auth.JWT.expired?(expired_token)
      true
  """
  @spec expired?(token()) :: boolean()
  def expired?(token) do
    case decode_token(token) do
      {:ok, %{"exp" => exp}} ->
        current_time = System.system_time(:second)
        exp < current_time

      _ ->
        true
    end
  end

  # Joken.Config implementation

  @impl Joken.Config
  @spec token_config() :: term()
  def token_config do
    default_claims(
      iss: @issuer,
      aud: @issuer,
      exp: default_exp(),
      iat: default_iat(),
      jti: default_jti()
    )
  end

  # Private functions

  defp validate_claims(claims) do
    required_fields = [:user_id]

    missing_fields = Enum.reject(required_fields, &Map.has_key?(claims, &1))

    case missing_fields do
      [] -> :ok
      fields -> {:error, {:missing_required_claims, fields}}
    end
  end

  defp enrich_claims(claims) do
    claims
    |> Map.put(:iat, System.system_time(:second))
    |> Map.put(:exp, System.system_time(:second) + get_ttl())
    |> Map.put(:iss, @issuer)
    |> Map.put(:aud, @issuer)
  end

  defp get_ttl do
    :prismatic_web
    |> Application.get_env(__MODULE__, [])
    |> Keyword.get(:token_ttl, @default_ttl)
  end

  defp get_secret_key do
    config = Application.get_env(:prismatic_web, __MODULE__, [])

    case Keyword.get(config, :secret_key) do
      nil ->
        Logger.warning("No JWT secret key configured, using default (not secure for production!)")
        "default-secret-key-change-in-production"

      key when is_binary(key) ->
        key

      _ ->
        raise "Invalid JWT secret key configuration"
    end
  end

  # Joken callbacks

  defp default_exp do
    System.system_time(:second) + get_ttl()
  end

  defp default_iat do
    System.system_time(:second)
  end

  defp default_jti do
    Base.encode64(:crypto.strong_rand_bytes(16))
  end

  # Override the signer to use our secret
  @spec get_signer() :: {:ok, term()} | {:error, term()}
  def get_signer do
    Joken.Signer.create("HS256", get_secret_key())
  end
end
