defmodule Prismatic.Ops.API.Mock do
  @moduledoc """
  Mock adapter for OPS API - reads from priv/ops/mock/*.json files.

  Used for development and testing. No external dependencies.
  """

  @behaviour Prismatic.Ops.API

  require Logger

  @impl true
  @spec get_metrics() :: {:ok, term()} | {:error, term()}
  def get_metrics do
    case read_mock_file("metrics.json") do
      {:ok, data} ->
        {:ok, data}

      {:error, reason} ->
        Logger.warning("[Ops.Mock] Failed to read metrics: #{inspect(reason)}")
        {:ok, default_metrics()}
    end
  end

  @impl true
  @spec get_playbook_runs(term()) :: {:ok, term()} | {:error, term()}
  def get_playbook_runs(opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    status_filter = Keyword.get(opts, :status)

    case read_mock_file("playbook_runs.json") do
      {:ok, runs} ->
        filtered =
          runs
          |> maybe_filter_by_status(status_filter)
          |> Enum.take(limit)

        {:ok, filtered}

      {:error, reason} ->
        Logger.warning("[Ops.Mock] Failed to read playbook runs: #{inspect(reason)}")
        {:ok, []}
    end
  end

  @impl true
  @spec get_pending_mrs(term()) :: {:ok, term()} | {:error, term()}
  def get_pending_mrs(opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    status_filter = Keyword.get(opts, :status)

    case read_mock_file("pending_mrs.json") do
      {:ok, mrs} ->
        filtered =
          mrs
          |> maybe_filter_by_status(status_filter)
          |> Enum.take(limit)

        {:ok, filtered}

      {:error, reason} ->
        Logger.warning("[Ops.Mock] Failed to read pending MRs: #{inspect(reason)}")
        {:ok, []}
    end
  end

  @impl true
  @spec get_run_details(term()) :: {:ok, term()} | {:error, term()}
  def get_run_details(run_id) do
    case get_playbook_runs(limit: 100) do
      {:ok, runs} ->
        case Enum.find(runs, &(&1["id"] == run_id)) do
          nil -> {:error, :not_found}
          run -> {:ok, run}
        end

      error ->
        error
    end
  end

  # Private helpers

  defp read_mock_file(filename) do
    path = Path.join([:code.priv_dir(:prismatic), "ops", "mock", filename])

    with {:ok, content} <- File.read(path),
         {:ok, data} <- Jason.decode(content) do
      {:ok, data}
    end
  end

  defp maybe_filter_by_status(items, nil), do: items

  defp maybe_filter_by_status(items, status) when is_binary(status) do
    Enum.filter(items, fn item -> item["status"] == status end)
  end

  defp maybe_filter_by_status(items, status) when is_atom(status) do
    maybe_filter_by_status(items, Atom.to_string(status))
  end

  defp default_metrics do
    %{
      "coverage" => %{"current" => 0.0, "trend_7d" => 0.0, "status" => "unknown"},
      "todo_debt" => %{"current" => 0, "trend_7d" => 0, "status" => "unknown"},
      "ci_p95_ms" => %{"current" => 0, "trend_7d" => 0, "status" => "unknown"},
      "warnings" => %{"current" => 0, "trend_7d" => 0, "status" => "unknown"}
    }
  end
end
