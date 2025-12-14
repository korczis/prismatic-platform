defmodule PrismaticLean4.TheoremLoader do
  @moduledoc """
  GenServer for loading and caching Lean4 theorem files.

  Provides efficient access to Lean4 theorems used in formal verification.
  Caches loaded theorems in memory for performance and provides file watching
  for automatic reloading during development.
  """

  use GenServer
  require Logger

  # Client API

  @doc """
  Starts the TheoremLoader GenServer.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Loads all available theorems from the theorems/ and trinity_bridge/ directories.
  """
  @spec load_theorems() :: {:ok, map()} | {:error, String.t()}
  def load_theorems do
    GenServer.call(__MODULE__, :load_theorems)
  end

  @doc """
  Lists all available Lean4 theorem files.
  """
  @spec list_theorem_files() :: [String.t()]
  def list_theorem_files do
    GenServer.call(__MODULE__, :list_files)
  end

  @doc """
  Gets a specific theorem by file name.
  """
  @spec get_theorem(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def get_theorem(file_name) do
    GenServer.call(__MODULE__, {:get_theorem, file_name})
  end

  @doc """
  Reloads all theorems from disk.
  """
  @spec reload_theorems() :: :ok
  def reload_theorems do
    GenServer.cast(__MODULE__, :reload)
  end

  # Server Implementation

  @impl true
  def init(_opts) do
    Logger.info("[TheoremLoader] Initializing theorem loader...")

    state = %{
      theorems: %{},
      last_loaded: nil,
      file_paths: []
    }

    # Load theorems on startup
    send(self(), :load_initial_theorems)

    {:ok, state}
  end

  @impl true
  def handle_call(:load_theorems, _from, state) do
    case load_all_theorems() do
      {:ok, theorems, file_paths} ->
        new_state = %{state |
          theorems: theorems,
          last_loaded: DateTime.utc_now(),
          file_paths: file_paths
        }
        {:reply, {:ok, theorems}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:list_files, _from, state) do
    {:reply, state.file_paths, state}
  end

  @impl true
  def handle_call({:get_theorem, file_name}, _from, state) do
    case Map.get(state.theorems, file_name) do
      nil -> {:reply, {:error, "Theorem file not found: #{file_name}"}, state}
      content -> {:reply, {:ok, content}, state}
    end
  end

  @impl true
  def handle_cast(:reload, state) do
    Logger.info("[TheoremLoader] Reloading theorems...")
    send(self(), :load_initial_theorems)
    {:noreply, state}
  end

  @impl true
  def handle_info(:load_initial_theorems, state) do
    case load_all_theorems() do
      {:ok, theorems, file_paths} ->
        Logger.info("[TheoremLoader] Loaded #{map_size(theorems)} theorem files")
        new_state = %{state |
          theorems: theorems,
          last_loaded: DateTime.utc_now(),
          file_paths: file_paths
        }
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("[TheoremLoader] Failed to load theorems: #{reason}")
        {:noreply, state}
    end
  end

  # Private Functions

  defp load_all_theorems do
    # Try multiple paths to find the theorem files
    app_dirs = [
      # Source directory (development)
      Path.join([File.cwd!(), "apps", "prismatic_lean4"]),
      # Try Application.app_dir (release mode)
      try_app_dir()
    ] |> Enum.filter(&(&1 != nil))

    # Find first directory that has theorems
    app_dir = Enum.find(app_dirs, List.first(app_dirs), fn dir ->
      File.exists?(Path.join(dir, "theorems")) or
      File.exists?(Path.join(dir, "trinity_bridge"))
    end)

    theorems_dir = Path.join(app_dir, "theorems")
    trinity_bridge_dir = Path.join(app_dir, "trinity_bridge")

    directories = [
      {"theorems", theorems_dir},
      {"trinity_bridge", trinity_bridge_dir}
    ]

    results =
      directories
      |> Enum.flat_map(fn {prefix, dir} -> load_theorems_from_dir(dir, prefix) end)
      |> Enum.split_with(fn {status, _} -> status == :ok end)

    case results do
      {successes, []} ->
        theorems = Enum.into(successes, %{}, fn {:ok, {name, content}} -> {name, content} end)
        file_paths = Map.keys(theorems)
        {:ok, theorems, file_paths}

      {_successes, errors} ->
        error_messages = Enum.map(errors, fn {:error, msg} -> msg end)
        {:error, "Failed to load some theorems: #{Enum.join(error_messages, ", ")}"}
    end
  end

  defp load_theorems_from_dir(dir, prefix) do
    if File.exists?(dir) do
      dir
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".lean"))
      |> Enum.map(fn file ->
        file_path = Path.join(dir, file)
        file_name = "#{prefix}/#{file}"

        case File.read(file_path) do
          {:ok, content} -> {:ok, {file_name, content}}
          {:error, reason} -> {:error, "Failed to read #{file_name}: #{reason}"}
        end
      end)
    else
      Logger.warning("[TheoremLoader] Directory not found: #{dir}")
      []
    end
  end

  defp try_app_dir do
    try do
      Application.app_dir(:prismatic_lean4)
    rescue
      ArgumentError -> nil
    end
  end
end