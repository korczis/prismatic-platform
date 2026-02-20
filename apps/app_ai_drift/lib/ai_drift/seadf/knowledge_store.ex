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
end
