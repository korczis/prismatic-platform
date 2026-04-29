defmodule PrismaticFlatzone.RefreshWorker do
  @moduledoc """
  Periodický Oban refresh všech reportů z `config :prismatic_flatzone, :report_ids`.

  ## Cooldown guard

  Pro každý `report_id` worker zkontroluje, zda je entry v `Cache` ještě
  validní. Pokud ano, fetch přeskočí — zabraňuje to zbytečnému zatížení
  Flat Zone API při enqueue burst (PERF pillar).

  ## Production wiring (TODO Phase 9)

  Tato třída funguje jako Oban worker, ale samotná Oban instance
  `PrismaticFlatzone.Oban` zatím není přidaná do `config/oban.exs` ani
  do supervision tree v `Application`. Důvod: Oban potřebuje běžící
  `Prismatic.Repo` a auth flow (Q1) zatím není dořešen — bez tokenu
  by worker stejně failoval na první request.

  Worker je plně testovatelný přes `Oban.Testing.perform_job/2`.
  """

  use Oban.Worker, queue: :flatzone_refresh, max_attempts: 3

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.Reports
  alias PrismaticFlatzone.Telemetry

  require Logger

  @impl Oban.Worker
  @spec perform(Oban.Job.t()) :: :ok | {:error, term()}
  def perform(%Oban.Job{args: args}) do
    report_ids = list_report_ids(args)

    Telemetry.span([:prismatic_flatzone, :refresh], %{count: length(report_ids)}, fn ->
      do_refresh(report_ids)
    end)
  end

  defp do_refresh([]) do
    Logger.info("[flatzone] refresh skipped: no report_ids configured")
    :ok
  end

  defp do_refresh(report_ids) do
    results = Enum.map(report_ids, &refresh_one/1)
    log_summary(results)
    :ok
  end

  defp refresh_one(report_id) do
    case Cache.get(report_id) do
      {:ok, _data} ->
        Telemetry.emit([:prismatic_flatzone, :refresh, :skipped], %{}, %{report_id: report_id})
        {:skipped, report_id}

      {:error, _reason} ->
        case Reports.fetch(report_id) do
          {:ok, _data} ->
            Telemetry.emit([:prismatic_flatzone, :refresh, :ok], %{}, %{report_id: report_id})
            {:ok, report_id}

          {:error, reason} = error ->
            Logger.warning("[flatzone] refresh failed for #{report_id}: #{inspect(reason)}")
            error
        end
    end
  end

  defp list_report_ids(%{"report_ids" => ids}) when is_list(ids), do: ids
  defp list_report_ids(_args), do: Application.get_env(:prismatic_flatzone, :report_ids, [])

  defp log_summary(results) do
    counts = Enum.frequencies_by(results, &elem(&1, 0))
    Logger.info("[flatzone] refresh summary: #{inspect(counts)}")
  end
end
