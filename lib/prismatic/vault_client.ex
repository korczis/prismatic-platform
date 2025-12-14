defmodule Prismatic.VaultClient do
  @moduledoc """
  HashiCorp Vault client for secure secret management.

  Provides integration with Vault for:
  - Secret storage and retrieval
  - Dynamic credential generation
  - Secure configuration management
  - Token-based authentication
  """

  require Logger

  @vault_addr System.get_env("VAULT_ADDR", "https://prismatic-vault.fly.dev")
  @timeout 10_000

  # Public API

  @doc """
  Read a secret from Vault KV v2 secret engine.

  ## Examples

      iex> Prismatic.VaultClient.read_secret("database/credentials")
      {:ok, %{"username" => "app_user", "password" => "secret123"}}
  """
  def read_secret(path, token \\ get_token()) do
    url = "#{@vault_addr}/v1/secret/data/#{path}"
    headers = [
      {"X-Vault-Token", token},
      {"Content-Type", "application/json"}
    ]

    case HTTPoison.get(url, headers, recv_timeout: @timeout) do
      {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"data" => %{"data" => secret_data}}} ->
            {:ok, secret_data}

          {:ok, _} ->
            {:error, :invalid_response}

          {:error, reason} ->
            {:error, {:decode_error, reason}}
        end

      {:ok, %HTTPoison.Response{status_code: 404}} ->
        {:error, :not_found}

      {:ok, %HTTPoison.Response{status_code: 403}} ->
        {:error, :forbidden}

      {:ok, %HTTPoison.Response{status_code: status_code, body: body}} ->
        Logger.warning("Vault returned status #{status_code}: #{body}")
        {:error, {:vault_error, status_code}}

      {:error, %HTTPoison.Error{reason: reason}} ->
        Logger.error("Failed to connect to Vault: #{inspect(reason)}")
        {:error, {:connection_error, reason}}
    end
  end

  @doc """
  Write a secret to Vault KV v2 secret engine.

  ## Examples

      iex> Prismatic.VaultClient.write_secret("app/config", %{api_key: "xyz123"})
      :ok
  """
  def write_secret(path, data, token \\ get_token()) do
    url = "#{@vault_addr}/v1/secret/data/#{path}"
    headers = [
      {"X-Vault-Token", token},
      {"Content-Type", "application/json"}
    ]

    payload = Jason.encode!(%{data: data})

    case HTTPoison.post(url, payload, headers, recv_timeout: @timeout) do
      {:ok, %HTTPoison.Response{status_code: status_code}} when status_code in [200, 204] ->
        :ok

      {:ok, %HTTPoison.Response{status_code: 403}} ->
        {:error, :forbidden}

      {:ok, %HTTPoison.Response{status_code: status_code, body: body}} ->
        Logger.warning("Vault write failed with status #{status_code}: #{body}")
        {:error, {:vault_error, status_code}}

      {:error, %HTTPoison.Error{reason: reason}} ->
        Logger.error("Failed to write to Vault: #{inspect(reason)}")
        {:error, {:connection_error, reason}}
    end
  end

  @doc """
  Delete a secret from Vault.

  ## Examples

      iex> Prismatic.VaultClient.delete_secret("temp/data")
      :ok
  """
  def delete_secret(path, token \\ get_token()) do
    url = "#{@vault_addr}/v1/secret/metadata/#{path}"
    headers = [
      {"X-Vault-Token", token},
      {"Content-Type", "application/json"}
    ]

    case HTTPoison.delete(url, headers, recv_timeout: @timeout) do
      {:ok, %HTTPoison.Response{status_code: status_code}} when status_code in [200, 204, 404] ->
        :ok

      {:ok, %HTTPoison.Response{status_code: 403}} ->
        {:error, :forbidden}

      {:ok, %HTTPoison.Response{status_code: status_code, body: body}} ->
        Logger.warning("Vault delete failed with status #{status_code}: #{body}")
        {:error, {:vault_error, status_code}}

      {:error, %HTTPoison.Error{reason: reason}} ->
        Logger.error("Failed to delete from Vault: #{inspect(reason)}")
        {:error, {:connection_error, reason}}
    end
  end

  @doc """
  List secrets at a given path.

  ## Examples

      iex> Prismatic.VaultClient.list_secrets("database/")
      {:ok, ["credentials", "config", "migrations"]}
  """
  def list_secrets(path, token \\ get_token()) do
    # Ensure path ends with /
    normalized_path = if String.ends_with?(path, "/"), do: path, else: path <> "/"
    url = "#{@vault_addr}/v1/secret/metadata/#{normalized_path}"

    headers = [
      {"X-Vault-Token", token},
      {"Content-Type", "application/json"}
    ]

    case HTTPoison.request(:list, url, "", headers, recv_timeout: @timeout) do
      {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"data" => %{"keys" => keys}}} ->
            {:ok, keys}

          _ ->
            {:error, :invalid_response}
        end

      {:ok, %HTTPoison.Response{status_code: 404}} ->
        {:ok, []}

      {:ok, %HTTPoison.Response{status_code: 403}} ->
        {:error, :forbidden}

      {:ok, %HTTPoison.Response{status_code: status_code, body: body}} ->
        Logger.warning("Vault list failed with status #{status_code}: #{body}")
        {:error, {:vault_error, status_code}}

      {:error, %HTTPoison.Error{reason: reason}} ->
        Logger.error("Failed to list from Vault: #{inspect(reason)}")
        {:error, {:connection_error, reason}}
    end
  end

  @doc """
  Check Vault health status.

  ## Examples

      iex> Prismatic.VaultClient.health_check()
      {:ok, %{initialized: true, sealed: false, version: "1.15.0"}}
  """
  def health_check do
    url = "#{@vault_addr}/v1/sys/health"

    case HTTPoison.get(url, [], recv_timeout: @timeout) do
      {:ok, %HTTPoison.Response{status_code: status_code, body: body}}
      when status_code in [200, 429, 503] ->
        case Jason.decode(body) do
          {:ok, health_data} ->
            status = %{
              initialized: health_data["initialized"] || false,
              sealed: health_data["sealed"] || true,
              standby: health_data["standby"] || false,
              version: health_data["version"] || "unknown"
            }

            cond do
              status_code == 200 -> {:ok, status}
              status_code == 429 -> {:warning, Map.put(status, :status, :unsealed_standby)}
              status_code == 503 -> {:error, Map.put(status, :status, :sealed)}
              true -> {:error, status}
            end

          {:error, reason} ->
            {:error, {:decode_error, reason}}
        end

      {:error, %HTTPoison.Error{reason: reason}} ->
        {:error, {:connection_error, reason}}
    end
  end

  # Private helpers

  defp get_token do
    System.get_env("VAULT_TOKEN") ||
      Application.get_env(:prismatic, :vault_token) ||
      raise "VAULT_TOKEN not configured"
  end
end
