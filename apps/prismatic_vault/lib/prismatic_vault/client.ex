defmodule PrismaticVault.Client do
  @moduledoc """
  GenServer client for HashiCorp Vault with connection pooling,
  automatic token renewal, and caching.
  """
  use GenServer
  require Logger

  @cache_name :vault_cache
  @default_ttl :timer.minutes(5)

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def get_secret(path) do
    # Check cache first
    case Cachex.get(@cache_name, path) do
      {:ok, nil} ->
        GenServer.call(__MODULE__, {:get_secret, path})

      {:ok, value} ->
        {:ok, value}

      {:error, _} = error ->
        error
    end
  end

  def write_secret(path, value) do
    GenServer.call(__MODULE__, {:write_secret, path, value})
  end

  def delete_secret(path) do
    GenServer.call(__MODULE__, {:delete_secret, path})
  end

  def list_secrets(path) do
    GenServer.call(__MODULE__, {:list_secrets, path})
  end

  def health_check do
    GenServer.call(__MODULE__, :health_check)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    vault_url = Application.get_env(:prismatic_vault, :vault_url)
    vault_token = Application.get_env(:prismatic_vault, :vault_token)

    state = %{
      vault_url: vault_url,
      vault_token: vault_token,
      client: nil
    }

    # Initialize cache
    {:ok, _} = Cachex.start_link(@cache_name)

    # Schedule token renewal
    schedule_token_renewal()

    {:ok, state, {:continue, :connect}}
  end

  @impl true
  def handle_continue(:connect, state) do
    case connect_vault(state) do
      {:ok, client} ->
        {:noreply, %{state | client: client}}

      {:error, reason} ->
        Logger.error("Failed to connect to Vault: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_call({:get_secret, path}, _from, state) do
    case Vault.read(state.client, "secret/data/#{path}") do
      {:ok, %{"data" => %{"data" => data}}} ->
        value = Map.get(data, "value")
        # Cache the result
        Cachex.put(@cache_name, path, value, ttl: @default_ttl)
        {:reply, {:ok, value}, state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:write_secret, path, value}, _from, state) do
    data = %{"data" => %{"value" => value}}

    case Vault.write(state.client, "secret/data/#{path}", data) do
      {:ok, _} ->
        # Invalidate cache
        Cachex.del(@cache_name, path)
        {:reply, :ok, state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:delete_secret, path}, _from, state) do
    case Vault.delete(state.client, "secret/data/#{path}") do
      {:ok, _} ->
        # Invalidate cache
        Cachex.del(@cache_name, path)
        {:reply, :ok, state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:list_secrets, path}, _from, state) do
    case Vault.list(state.client, "secret/metadata/#{path}") do
      {:ok, %{"data" => %{"keys" => keys}}} ->
        {:reply, {:ok, keys}, state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    case Vault.health(state.client) do
      {:ok, _} -> {:reply, :ok, state}
      {:error, _} = error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_info(:renew_token, state) do
    case renew_token(state) do
      {:ok, new_client} ->
        schedule_token_renewal()
        {:noreply, %{state | client: new_client}}

      {:error, reason} ->
        Logger.error("Failed to renew Vault token: #{inspect(reason)}")
        schedule_token_renewal()
        {:noreply, state}
    end
  end

  ## Private Functions

  defp connect_vault(state) do
    Vault.new(
      host: state.vault_url,
      token: state.vault_token,
      engine: Vault.Engine.KVV2
    )
  end

  defp renew_token(state) do
    case Vault.Auth.Token.renew_self(state.client) do
      {:ok, _} -> {:ok, state.client}
      error -> error
    end
  end

  defp schedule_token_renewal do
    # Renew token every 24 hours
    Process.send_after(self(), :renew_token, :timer.hours(24))
  end
end
