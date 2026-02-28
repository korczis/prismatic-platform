defmodule Mix.Tasks.Prismatic.Sync.Traits do
  @moduledoc """
  Sync traits from registry to database.

  ## Usage

      mix prismatic.sync.traits

  ## Examples

      # Sync all traits
      $ mix prismatic.sync.traits
      [TraitsLoader] Loaded 270 traits (inserted: 270, updated: 0, skipped: 0, orphaned: 0)
      ✅ Seed success rate: 100% (270/270)
      ⏱️  Duration: 245ms

  """
  @shortdoc "Sync traits from registry to database"

  use Mix.Task
  require Logger

  alias Prismatic.Social.Loaders.TraitsLoader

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

    IO.puts("\n🔄 Syncing traits from registry to database...\n")

    # Start loader GenServer for this task
    {:ok, _loader_pid} = TraitsLoader.start_link(name: :traits_sync_task)

    case TraitsLoader.reload_traits(:traits_sync_task) do
      {:ok, stats} ->
        total = stats.inserted + stats.updated + stats.skipped

        success_rate =
          if total > 0,
            do: Float.round((stats.inserted + stats.updated) / total * 100, 1),
            else: 100.0

        IO.puts("✅ [TraitsLoader] Loaded #{total} traits")
        IO.puts("   • Inserted: #{stats.inserted}")
        IO.puts("   • Updated:  #{stats.updated}")
        IO.puts("   • Skipped:  #{stats.skipped}")
        IO.puts("   • Orphaned: #{stats.orphaned}")
        IO.puts("   • Duration: #{stats.duration_ms}ms")

        IO.puts(
          "\n📊 Seed success rate: #{success_rate}% (#{stats.inserted + stats.updated}/#{total})"
        )

        if stats.orphaned > 0 do
          IO.puts("\n⚠️  Warning: #{stats.orphaned} orphaned traits found in DB (not in registry)")
        end

        :ok

      {:error, reason} ->
        IO.puts("❌ Failed to sync traits: #{inspect(reason)}")
        Mix.raise("Trait sync failed")
    end
  end
end
