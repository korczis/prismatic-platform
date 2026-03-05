defmodule Mix.Tasks.Prismatic.Sync.Modalities do
  @moduledoc """
  Sync modalities from registry to database.

  ## Usage

      mix prismatic.sync.modalities

  ## Examples

      # Sync all modalities
      $ mix prismatic.sync.modalities
      [ModalitiesLoader] Loaded 200 modalities (inserted: 200, updated: 0, skipped: 0, orphaned: 0)
      ✅ Seed success rate: 100% (200/200)
      ⏱️  Duration: 180ms

  """
  @shortdoc "Sync modalities from registry to database"

  use Mix.Task
  require Logger

  alias Prismatic.Social.Loaders.ModalitiesLoader

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(_args) do
    # Start only necessary apps for database access
    {:ok, _} = Application.ensure_all_started(:postgrex)
    {:ok, _} = Application.ensure_all_started(:ecto_sql)

    # Start Prismatic app (might start Repo automatically)
    _ = Application.ensure_all_started(:prismatic)

    # Repo might already be started by application supervision tree
    case Process.whereis(Prismatic.Repo) do
      nil -> {:ok, _} = Prismatic.Repo.start_link()
      _pid -> :ok
    end

    IO.puts("\n🔄 Syncing modalities from registry to database...\n")

    # Start loader GenServer for this task
    {:ok, _loader_pid} = ModalitiesLoader.start_link(name: :modalities_sync_task)

    case ModalitiesLoader.reload_modalities(:modalities_sync_task) do
      {:ok, stats} ->
        total = stats.inserted + stats.updated + stats.skipped

        success_rate =
          if total > 0,
            do: Float.round((stats.inserted + stats.updated) / total * 100, 1),
            else: 100.0

        IO.puts("✅ [ModalitiesLoader] Loaded #{total} modalities")
        IO.puts("   • Inserted: #{stats.inserted}")
        IO.puts("   • Updated:  #{stats.updated}")
        IO.puts("   • Skipped:  #{stats.skipped}")
        IO.puts("   • Orphaned: #{stats.orphaned}")
        IO.puts("   • Duration: #{stats.duration_ms}ms")

        IO.puts(
          "\n📊 Seed success rate: #{success_rate}% (#{stats.inserted + stats.updated}/#{total})"
        )

        if stats.orphaned > 0 do
          IO.puts(
            "\n⚠️  Warning: #{stats.orphaned} orphaned modalities found in DB (not in registry)"
          )
        end

        :ok

      {:error, reason} ->
        IO.puts("❌ Failed to sync modalities: #{inspect(reason)}")
        Mix.raise("Modality sync failed")
    end
  end
end
