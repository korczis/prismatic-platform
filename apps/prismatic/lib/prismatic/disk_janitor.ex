defmodule Prismatic.DiskJanitor do
  @moduledoc """
  Periodic cleanup of build artifacts and database residue from the project disk.

  Targets:
  - `:memory:*` files (DuckDB in-memory DB artifacts)
  - `erl_crash.dump` files (Erlang crash dumps)
  - Stray `.beam` files in project root
  - `cover/` directories (ExCoveralls HTML reports)

  Runs every 30 minutes by default. Configurable via:

      config :prismatic, Prismatic.DiskJanitor,
        interval_ms: :timer.minutes(30),
        enabled: true
  """

  use GenServer
  require Logger

  @default_interval_ms :timer.minutes(30)

  defstruct [:project_root, :interval_ms, :total_cleaned, :last_run_at]

  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc "Trigger an immediate cleanup and return stats."
  @spec clean_now() :: {:ok, map()}
  def clean_now do
    GenServer.call(__MODULE__, :clean_now, 30_000)
  end

  @doc "Get current janitor status."
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  # Server

  @impl true
  def init(opts) do
    project_root = Keyword.get(opts, :project_root, find_project_root())
    interval_ms = config(:interval_ms, @default_interval_ms)
    enabled = config(:enabled, true)

    state = %__MODULE__{
      project_root: project_root,
      interval_ms: interval_ms,
      total_cleaned: 0,
      last_run_at: nil
    }

    if enabled do
      # Run first cleanup after 10 seconds (let app finish booting)
      Process.send_after(self(), :cleanup, :timer.seconds(10))
    end

    {:ok, state}
  end

  @impl true
  def handle_call(:clean_now, _from, state) do
    {count, details} = run_cleanup(state.project_root)

    new_state = %{
      state
      | total_cleaned: state.total_cleaned + count,
        last_run_at: DateTime.utc_now()
    }

    {:reply, {:ok, details}, new_state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    {:reply,
     %{
       project_root: state.project_root,
       interval_ms: state.interval_ms,
       total_cleaned: state.total_cleaned,
       last_run_at: state.last_run_at
     }, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    {count, _details} = run_cleanup(state.project_root)

    new_state = %{
      state
      | total_cleaned: state.total_cleaned + count,
        last_run_at: DateTime.utc_now()
    }

    schedule_next(state.interval_ms)
    {:noreply, new_state}
  end

  # Cleanup logic

  defp run_cleanup(root) do
    cleaners = [
      {:memory_files, &clean_memory_files/1},
      {:crash_dumps, &clean_crash_dumps/1},
      {:stray_beams, &clean_stray_beams/1},
      {:cover_dirs, &clean_cover_dirs/1}
    ]

    results =
      Enum.map(cleaners, fn {name, fun} ->
        count = fun.(root)

        if count > 0 do
          Logger.info("[DiskJanitor] Cleaned #{count} #{name}")
        end

        {name, count}
      end)

    total = results |> Enum.map(&elem(&1, 1)) |> Enum.sum()
    details = Map.new(results) |> Map.put(:total, total)

    if total > 0 do
      Logger.info("[DiskJanitor] Total cleaned: #{total} items")
    end

    {total, details}
  end

  defp clean_memory_files(root) do
    find_and_delete(root, ~r/^:memory:/)
  end

  defp clean_crash_dumps(root) do
    find_and_delete(root, ~r/^erl_crash\.dump$/)
  end

  defp clean_stray_beams(root) do
    # Only delete .beam files in the project root, not in _build/
    root
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, ".beam"))
    |> Enum.reduce(0, fn file, acc ->
      path = Path.join(root, file)
      File.rm(path)
      acc + 1
    end)
  rescue
    _ -> 0
  end

  defp clean_cover_dirs(root) do
    # Root cover/ directory
    root_cover = Path.join(root, "cover")
    root_count = delete_dir_if_exists(root_cover)

    # Per-app cover/ directories
    apps_dir = Path.join(root, "apps")

    app_count =
      if File.dir?(apps_dir) do
        apps_dir
        |> File.ls!()
        |> Enum.reduce(0, fn app, acc ->
          cover_path = Path.join([apps_dir, app, "cover"])
          acc + delete_dir_if_exists(cover_path)
        end)
      else
        0
      end

    root_count + app_count
  rescue
    _ -> 0
  end

  # Helpers

  defp find_and_delete(root, pattern) do
    walk_and_delete(root, pattern, 0)
  end

  defp walk_and_delete(dir, pattern, acc) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.reduce(entries, acc, fn entry, count ->
          # Skip _build, deps, .git, node_modules
          if entry in ["_build", "deps", ".git", "node_modules", ".elixir_ls"] do
            count
          else
            path = Path.join(dir, entry)

            cond do
              Regex.match?(pattern, entry) and File.regular?(path) ->
                File.rm(path)
                count + 1

              File.dir?(path) ->
                walk_and_delete(path, pattern, count)

              true ->
                count
            end
          end
        end)

      {:error, _} ->
        acc
    end
  end

  defp delete_dir_if_exists(path) do
    if File.dir?(path) do
      File.rm_rf!(path)
      1
    else
      0
    end
  end

  defp schedule_next(interval_ms) do
    Process.send_after(self(), :cleanup, interval_ms)
  end

  defp find_project_root do
    # Walk up from the app dir to find the umbrella root (contains mix.exs + apps/)
    Application.app_dir(:prismatic)
    |> Path.join("../../..")
    |> Path.expand()
  end

  defp config(key, default) do
    :prismatic
    |> Application.get_env(__MODULE__, [])
    |> Keyword.get(key, default)
  end
end
