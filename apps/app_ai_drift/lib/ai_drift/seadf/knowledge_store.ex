defmodule AppAiDrift.SEADF.KnowledgeStore do
  @moduledoc """
  Persistent knowledge store for SEADF drift detection runs.

  Loads and manages historical run data from the file system
  for trend analysis and regression detection.
  """

  @spec load_runs(String.t()) :: {:ok, [map()]} | {:error, term()}
  def load_runs(history_root) do
    runs_path = Path.join(history_root, "runs.json")

    case File.read(runs_path) do
      {:ok, content} ->
        runs = Jason.decode!(content)
        {:ok, runs}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, {:read_error, reason}}
    end
  rescue
    e -> {:error, {:parse_error, Exception.message(e)}}
  end

  @spec load_fitness(String.t()) :: {:ok, [map()]} | {:error, term()}
  def load_fitness(history_root) do
    fitness_path = Path.join(history_root, "fitness.json")

    case File.read(fitness_path) do
      {:ok, content} -> {:ok, Jason.decode!(content)}
      {:error, :enoent} -> {:ok, []}
      {:error, reason} -> {:error, {:read_error, reason}}
    end
  rescue
    e -> {:error, {:parse_error, Exception.message(e)}}
  end

  @spec load_verdicts(String.t()) :: {:ok, [map()]} | {:error, term()}
  def load_verdicts(history_root) do
    verdicts_path = Path.join(history_root, "verdicts.json")

    case File.read(verdicts_path) do
      {:ok, content} -> {:ok, Jason.decode!(content)}
      {:error, :enoent} -> {:ok, []}
      {:error, reason} -> {:error, {:read_error, reason}}
    end
  rescue
    e -> {:error, {:parse_error, Exception.message(e)}}
  end

  @spec upsert_run(map(), String.t()) :: {:ok, :inserted | :updated}
  def upsert_run(run_metadata, history_dir) do
    runs_path = Path.join(history_dir, "runs.json")
    File.mkdir_p!(history_dir)

    runs =
      case File.read(runs_path) do
        {:ok, content} -> Jason.decode!(content)
        {:error, :enoent} -> []
      end

    updated_runs = [run_metadata | runs]
    File.write!(runs_path, Jason.encode!(updated_runs, pretty: true))
    {:ok, :inserted}
  end

  @spec upsert_fitness(map(), String.t()) :: {:ok, :inserted | :updated}
  def upsert_fitness(fitness_entry, history_root) do
    fitness_path = Path.join(history_root, "fitness.json")
    File.mkdir_p!(history_root)

    fitness =
      case File.read(fitness_path) do
        {:ok, content} -> Jason.decode!(content)
        {:error, :enoent} -> []
      end

    updated_fitness = [fitness_entry | fitness]
    File.write!(fitness_path, Jason.encode!(updated_fitness, pretty: true))
    {:ok, :inserted}
  end

  @spec upsert_verdict(map(), String.t()) :: {:ok, :inserted | :updated}
  def upsert_verdict(verdict_entry, history_root) do
    verdicts_path = Path.join(history_root, "verdicts.json")
    File.mkdir_p!(history_root)

    verdicts =
      case File.read(verdicts_path) do
        {:ok, content} -> Jason.decode!(content)
        {:error, :enoent} -> []
      end

    updated_verdicts = [verdict_entry | verdicts]
    File.write!(verdicts_path, Jason.encode!(updated_verdicts, pretty: true))
    {:ok, :inserted}
  end
end
