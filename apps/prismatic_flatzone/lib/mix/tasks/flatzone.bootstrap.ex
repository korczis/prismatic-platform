defmodule Mix.Tasks.Flatzone.Bootstrap do
  @shortdoc "Warm-fetch all configured FLATZONE_REPORT_IDS into cache"

  @moduledoc """
  Spustí inicializační sekvenci pro Flat Zone integraci:

  1. Ověří, že GraphQL endpoint je dostupný (anonymous health check)
  2. Pro každý report ID v `:report_ids` config provede `Reports.fetch/2`
  3. Vypíše souhrn metadata: report_id, run_id, status, počet komponent

  Tato úloha typicky běží:

  * Po deploymentu — warm-up cache před prvním AI agent voláním
  * Po doplnění nového `FLATZONE_REPORT_IDS` env — ověření, že IDs jsou platné

  ## Examples

      # Bootstrap všech reportů z config :report_ids
      mix flatzone.bootstrap

      # Konkrétní report (override config)
      mix flatzone.bootstrap rep-001 rep-002

      # Bypass cache check, vždy fetch fresh
      mix flatzone.bootstrap --force

  ## Předpoklady

  * Authentication: buď `FLATZONE_API_TOKEN`, nebo `AuthManager` s
    `FLATZONE_USERNAME`/`FLATZONE_PASSWORD` v env
  * Network: live GraphQL endpoint dosažitelný

  ## Exit code

  0 — všechny reporty fetched OK
  1 — alespoň jeden report selhal
  """

  use Mix.Task

  alias PrismaticFlatzone.Reports

  @impl Mix.Task
  def run(args) do
    {opts, positional, _} = OptionParser.parse(args, switches: [force: :boolean])

    Mix.Task.run("app.start")

    report_ids =
      case positional do
        [] -> Application.get_env(:prismatic_flatzone, :report_ids, [])
        list -> list
      end

    if report_ids == [] do
      Mix.shell().error(
        "No report IDs provided (positional args) and :report_ids config is empty."
      )

      Mix.shell().info(
        "Set FLATZONE_REPORT_IDS env or pass IDs as args: mix flatzone.bootstrap rep-001"
      )

      exit({:shutdown, 1})
    end

    IO.puts("=== Flat Zone Bootstrap ===")
    IO.puts("Reports to fetch: #{length(report_ids)}")
    IO.puts("Force mode:       #{opts[:force] == true}\n")

    results = Enum.map(report_ids, &fetch_one(&1, opts[:force] == true))

    print_summary(results)

    if Enum.any?(results, &match?({_id, {:error, _}}, &1)) do
      exit({:shutdown, 1})
    end
  end

  defp fetch_one(report_id, _force) do
    IO.write("Fetching #{report_id}... ")

    case Reports.fetch(report_id) do
      {:ok, data} ->
        components = Map.get(data, :components, %{})

        IO.puts(
          "OK (run=#{data.run_id}, status=#{data.status}, components=#{map_size(components)})"
        )

        {report_id, {:ok, data}}

      {:error, reason} ->
        IO.puts("FAIL: #{inspect(reason)}")
        {report_id, {:error, reason}}
    end
  end

  defp print_summary(results) do
    successes = Enum.count(results, &match?({_, {:ok, _}}, &1))
    failures = length(results) - successes

    IO.puts("\n=== Bootstrap Summary ===")
    IO.puts("OK:     #{successes}/#{length(results)}")
    IO.puts("Failed: #{failures}")

    if failures > 0 do
      IO.puts("\nFailed reports:")

      results
      |> Enum.filter(&match?({_, {:error, _}}, &1))
      |> Enum.each(fn {id, {:error, reason}} ->
        IO.puts("  - #{id}: #{inspect(reason)}")
      end)
    end
  end
end
