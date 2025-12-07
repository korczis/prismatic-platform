defmodule PrismaticVault do
  @moduledoc """
  HashiCorp Vault integration for Prismatic Platform.

  Provides secure secrets management with automatic token renewal,
  connection pooling, and intelligent caching.

  ## Configuration

      config :prismatic_vault,
        vault_url: "https://prismatic-vault.fly.dev",
        vault_token: System.get_env("VAULT_TOKEN"),
        cache_ttl: :timer.minutes(5),
        retry_attempts: 3

  ## Usage

      # Get a secret
      {:ok, value} = PrismaticVault.get_secret("database/postgres/password")

      # Write a secret
      :ok = PrismaticVault.write_secret("app/api_key", "secret-value")

      # Delete a secret
      :ok = PrismaticVault.delete_secret("temp/token")
  """

  @doc """
  Gets a secret from Vault.

  ## Examples

      iex> PrismaticVault.get_secret("database/password")
      {:ok, "super-secret-password"}

      iex> PrismaticVault.get_secret("nonexistent")
      {:error, :not_found}
  """
  @spec get_secret(String.t()) :: {:ok, String.t()} | {:error, term()}
  def get_secret(path) do
    PrismaticVault.Client.get_secret(path)
  end

  @doc """
  Writes a secret to Vault.

  ## Examples

      iex> PrismaticVault.write_secret("app/key", "value")
      :ok
  """
  @spec write_secret(String.t(), String.t()) :: :ok | {:error, term()}
  def write_secret(path, value) do
    PrismaticVault.Client.write_secret(path, value)
  end

  @doc """
  Deletes a secret from Vault.

  ## Examples

      iex> PrismaticVault.delete_secret("temp/token")
      :ok
  """
  @spec delete_secret(String.t()) :: :ok | {:error, term()}
  def delete_secret(path) do
    PrismaticVault.Client.delete_secret(path)
  end

  @doc """
  Lists secrets at a given path.

  ## Examples

      iex> PrismaticVault.list_secrets("database/")
      {:ok, ["postgres", "redis", "mongodb"]}
  """
  @spec list_secrets(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def list_secrets(path) do
    PrismaticVault.Client.list_secrets(path)
  end

  @doc """
  Checks Vault health status.

  ## Examples

      iex> PrismaticVault.health_check()
      :ok
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    PrismaticVault.Client.health_check()
  end
end
