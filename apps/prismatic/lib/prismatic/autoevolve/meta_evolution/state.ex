defmodule Prismatic.AutoEvolve.MetaEvolution.State do
  @moduledoc """
  State Management GenServer for 3NL Meta-Evolution Framework

  Handles persistence, checkpointing, and state restoration for the entire
  3NL recursive meta-evolution system. Provides atomic operations for
  state management across all three levels.
  """

  use GenServer
  require Logger

  @state_dir ".aiad/meta-evolution/state"
  @current_state_file "current_state.json"

  @default_config %{
    persistence_enabled: true,
    # 5 minutes
    backup_frequency: 300_000,
    max_backups: 20,
    # Keep last 50 checkpoints
    checkpoint_retention: 50,
    # 1 minute
    auto_save_frequency: 60_000
  }

  # Client API

  @spec start_link(map()) :: GenServer.on_start()
  def start_link(config \\ %{}) do
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @spec save_state(GenServer.server(), map()) :: :ok | {:error, term()}
  def save_state(server \\ __MODULE__, state) do
    GenServer.call(server, {:save_state, state}, 5_000)
  end

  @spec load_state(GenServer.server()) :: {:ok, map()} | {:error, term()}
  def load_state(server \\ __MODULE__) do
    GenServer.call(server, :load_state, 5_000)
  end

  @spec create_checkpoint(GenServer.server(), String.t() | nil) ::
          {:ok, String.t()} | {:error, term()}
  def create_checkpoint(server \\ __MODULE__, name \\ nil) do
    GenServer.call(server, {:create_checkpoint, name}, 5_000)
  end

  @spec create_system_checkpoint(GenServer.server(), String.t(), map()) ::
          {:ok, String.t()} | {:error, term()}
  def create_system_checkpoint(server \\ __MODULE__, name, system_state) do
    GenServer.call(server, {:create_system_checkpoint, name, system_state}, 5_000)
  end

  @spec restore_checkpoint(GenServer.server(), String.t()) :: {:ok, map()} | {:error, term()}
  def restore_checkpoint(server \\ __MODULE__, checkpoint_id) do
    GenServer.call(server, {:restore_checkpoint, checkpoint_id}, 5_000)
  end

  @spec restore_system_checkpoint(GenServer.server(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def restore_system_checkpoint(server \\ __MODULE__, checkpoint_id) do
    GenServer.call(server, {:restore_system_checkpoint, checkpoint_id}, 5_000)
  end

  @spec list_checkpoints(GenServer.server()) :: list(map())
  def list_checkpoints(server \\ __MODULE__) do
    GenServer.call(server, :list_checkpoints, 5_000)
  end

  # GenServer Callbacks

  @impl true
  def init(config) do
    Logger.info("Initializing 3NL State Management...")

    merged_config = Map.merge(@default_config, config)

    case ensure_state_directories() do
      :ok ->
        initial_state = %{
          config: merged_config,
          current_state: nil,
          checkpoints: %{},
          last_save: nil,
          started_at: DateTime.utc_now()
        }

        Logger.info("3NL State Management initialized successfully")
        {:ok, initial_state}

      {:error, reason} ->
        Logger.error("Failed to initialize state directories: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def handle_call({:save_state, state}, _from, server_state) do
    if server_state.config.persistence_enabled do
      case save_state_to_disk(state) do
        :ok ->
          updated_state = %{server_state | current_state: state, last_save: DateTime.utc_now()}
          {:reply, :ok, updated_state}

        {:error, reason} ->
          Logger.error("Failed to save state: #{inspect(reason)}")
          {:reply, {:error, reason}, server_state}
      end
    else
      updated_state = %{server_state | current_state: state, last_save: DateTime.utc_now()}
      {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call(:load_state, _from, server_state) do
    if server_state.config.persistence_enabled do
      case load_state_from_disk() do
        {:ok, state} ->
          updated_server_state = %{server_state | current_state: state}
          {:reply, {:ok, state}, updated_server_state}

        {:error, reason} ->
          {:reply, {:error, reason}, server_state}
      end
    else
      case server_state.current_state do
        nil -> {:reply, {:error, :no_state_available}, server_state}
        state -> {:reply, {:ok, state}, server_state}
      end
    end
  end

  @impl true
  def handle_call({:create_checkpoint, name}, _from, server_state) do
    checkpoint_name = name || generate_checkpoint_name()

    case create_checkpoint_file(checkpoint_name, server_state.current_state) do
      {:ok, checkpoint_id} ->
        updated_checkpoints =
          Map.put(server_state.checkpoints, checkpoint_id, %{
            name: checkpoint_name,
            created_at: DateTime.utc_now()
          })

        updated_state = %{server_state | checkpoints: updated_checkpoints}
        {:reply, {:ok, checkpoint_id}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, server_state}
    end
  end

  @impl true
  def handle_call({:create_system_checkpoint, name, system_state}, _from, server_state) do
    case create_checkpoint_file(name, system_state) do
      {:ok, checkpoint_id} ->
        {:reply, {:ok, checkpoint_id}, server_state}

      {:error, reason} ->
        {:reply, {:error, reason}, server_state}
    end
  end

  @impl true
  def handle_call({:restore_checkpoint, checkpoint_id}, _from, server_state) do
    case restore_checkpoint_file(checkpoint_id) do
      {:ok, state} ->
        updated_server_state = %{server_state | current_state: state}
        {:reply, {:ok, state}, updated_server_state}

      {:error, reason} ->
        {:reply, {:error, reason}, server_state}
    end
  end

  @impl true
  def handle_call({:restore_system_checkpoint, checkpoint_id}, _from, server_state) do
    case restore_checkpoint_file(checkpoint_id) do
      {:ok, system_state} ->
        {:reply, {:ok, system_state}, server_state}

      {:error, reason} ->
        {:reply, {:error, reason}, server_state}
    end
  end

  @impl true
  def handle_call(:list_checkpoints, _from, server_state) do
    checkpoint_list =
      Enum.map(server_state.checkpoints, fn {id, info} ->
        Map.put(info, :id, id)
      end)

    {:reply, checkpoint_list, server_state}
  end

  # Private Functions

  defp ensure_state_directories do
    directories = [
      @state_dir,
      Path.join(@state_dir, "checkpoints")
    ]

    try do
      Enum.each(directories, &File.mkdir_p!/1)
      :ok
    rescue
      error ->
        {:error, error}
    end
  end

  defp save_state_to_disk(state) do
    file_path = Path.join(@state_dir, @current_state_file)

    try do
      state_with_metadata =
        Map.merge(state, %{
          version: "1.0.0",
          saved_at: DateTime.utc_now()
        })

      json_data = Jason.encode!(state_with_metadata, pretty: true)
      File.write!(file_path, json_data)

      :ok
    rescue
      error ->
        {:error, error}
    end
  end

  defp load_state_from_disk do
    file_path = Path.join(@state_dir, @current_state_file)

    try do
      if File.exists?(file_path) do
        json_data = File.read!(file_path)
        state = Jason.decode!(json_data, keys: :atoms)
        {:ok, state}
      else
        {:error, :file_not_found}
      end
    rescue
      error ->
        {:error, error}
    end
  end

  defp create_checkpoint_file(checkpoint_name, state) do
    checkpoints_dir = Path.join(@state_dir, "checkpoints")
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    checkpoint_id = "#{checkpoint_name}_#{timestamp}"
    file_path = Path.join(checkpoints_dir, "#{checkpoint_id}.json")

    try do
      checkpoint_data = %{
        checkpoint_id: checkpoint_id,
        checkpoint_name: checkpoint_name,
        created_at: DateTime.utc_now(),
        state: state,
        version: "1.0.0"
      }

      json_data = Jason.encode!(checkpoint_data, pretty: true)
      File.write!(file_path, json_data)

      {:ok, checkpoint_id}
    rescue
      error ->
        {:error, error}
    end
  end

  defp restore_checkpoint_file(checkpoint_id) do
    checkpoints_dir = Path.join(@state_dir, "checkpoints")
    file_path = Path.join(checkpoints_dir, "#{checkpoint_id}.json")

    try do
      if File.exists?(file_path) do
        json_data = File.read!(file_path)
        checkpoint_data = Jason.decode!(json_data, keys: :atoms)
        {:ok, checkpoint_data.state}
      else
        {:error, :checkpoint_not_found}
      end
    rescue
      error ->
        {:error, error}
    end
  end

  defp generate_checkpoint_name do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601(:basic)
    "checkpoint_#{timestamp}"
  end
end
