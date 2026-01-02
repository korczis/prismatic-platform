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
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given opts.

iex> PrismaticLean4.TheoremLoader.start_link([])
    result

iex> PrismaticLean4.TheoremLoader.start_link([])
    result

iex> PrismaticLean4.TheoremLoader.start_link([])
    result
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
  @doc """
  Gets theorem given file name.

iex> PrismaticLean4.TheoremLoader.get_theorem("name_1")
    {:ok, result}

iex> PrismaticLean4.TheoremLoader.get_theorem("name_2")
    {:ok, result}

iex> PrismaticLean4.TheoremLoader.get_theorem("name_3")
    {:ok, result}
  """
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
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

iex> PrismaticLean4.TheoremLoader.init([])
    result

iex> PrismaticLean4.TheoremLoader.init([])
    result

iex> PrismaticLean4.TheoremLoader.init([])
    result
  """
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
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> PrismaticLean4.TheoremLoader.handle_call(:value, arg_1, %{})
    result

iex> PrismaticLean4.TheoremLoader.handle_call(:value, arg_2, %{})
    result

iex> PrismaticLean4.TheoremLoader.handle_call(:value, arg_3, %{})
    result
  """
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
  @spec handle_cast(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast given state.

iex> PrismaticLean4.TheoremLoader.handle_cast(:value, %{})
    result

iex> PrismaticLean4.TheoremLoader.handle_cast(:value, %{})
    result

iex> PrismaticLean4.TheoremLoader.handle_cast(:value, %{})
    result
  """
  def handle_cast(:reload, state) do
    Logger.info("[TheoremLoader] Reloading theorems...")
    send(self(), :load_initial_theorems)
    {:noreply, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticLean4.TheoremLoader.handle_info(:value, %{})
    result

iex> PrismaticLean4.TheoremLoader.handle_info(:value, %{})
    result

iex> PrismaticLean4.TheoremLoader.handle_info(:value, %{})
    result
  """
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
    # Use :code.priv_dir to robustly find the app's priv directory,
    # which is the standard place for assets like theorems.
    priv_dir = :code.priv_dir(:prismatic_lean4)

    theorems_dir = Path.join(priv_dir, "theorems")
    trinity_bridge_dir = Path.join(priv_dir, "trinity_bridge")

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
      # Try git ls-tree first for O(1) indexed lookup on priv directories
      lean_files = list_lean_files_via_git(dir, prefix) || list_lean_files_via_fs(dir)

      Enum.map(lean_files, fn file ->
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

  # Use git ls-tree for O(1) indexed lookup (priv directories are git-tracked)
  defp list_lean_files_via_git(_dir, prefix) do
    # Convert absolute priv path to relative path for git ls-tree
    relative_path = "apps/prismatic_lean4/priv/#{prefix}"

    # Find project root (where .git is)
    project_root = find_project_root()

    if project_root do
      case System.cmd("git", ["ls-tree", "--name-only", "HEAD", relative_path],
             cd: project_root,
             stderr_to_stdout: true
           ) do
        {output, 0} ->
          output
          |> String.split("\n", trim: true)
          |> Enum.map(&Path.basename/1)
          |> Enum.filter(&String.ends_with?(&1, ".lean"))

        {_, _} ->
          nil
      end
    else
      nil
    end
  rescue
    _ -> nil
  end

  # Fallback to File.ls! for non-git environments
  defp list_lean_files_via_fs(dir) do
    dir
    # credo:disable-for-next-line Prismatic.Credo.Check.PathWildcardInLib
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, ".lean"))
  end

  # Find project root by looking for .git directory
  defp find_project_root do
    priv_dir = :code.priv_dir(:prismatic_lean4) |> to_string()

    # Walk up to find project root (contains .git)
    priv_dir
    |> Path.split()
    |> Enum.reduce_while(nil, fn _segment, _acc ->
      # Try progressively shorter paths
      case find_git_root(priv_dir) do
        nil -> {:cont, nil}
        root -> {:halt, root}
      end
    end)
    |> case do
      nil -> find_git_root(priv_dir)
      root -> root
    end
  end

  defp find_git_root(path) do
    cond do
      path == "/" or path == "" ->
        nil

      File.dir?(Path.join(path, ".git")) ->
        path

      true ->
        find_git_root(Path.dirname(path))
    end
  end

end