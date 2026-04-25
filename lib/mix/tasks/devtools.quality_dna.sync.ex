defmodule Mix.Tasks.Devtools.QualityDna.Sync do
  @moduledoc """
  Synchronize Quality DNA across applications.

  ## Usage

      # Auto-sync based on git changes
      mix devtools.quality_dna.sync --auto

      # Sync specific apps
      mix devtools.quality_dna.sync --apps "perimeter,api,core"

      # Verify all Quality DNA
      mix devtools.quality_dna.sync --verify

      # Quiet mode (for git hooks)
      mix devtools.quality_dna.sync --auto --quiet

  ## Options

      --auto          Automatically detect changed apps from git
      --apps APPS     Comma-separated list of apps to sync
      --verify        Verify Quality DNA integrity instead of syncing
      --quiet         Suppress non-error output
      --force         Force sync even if no changes detected

  """

  use Mix.Task

  alias PrismaticDevtools.QualityDnaSync

  @shortdoc "Synchronize Quality DNA across applications"

  @doc false
  def run(args) do
    {opts, _remaining_args, _invalid} = OptionParser.parse(args,
      switches: [
        auto: :boolean,
        apps: :string,
        verify: :boolean,
        quiet: :boolean,
        force: :boolean
      ]
    )

    # Configure logging based on quiet flag
    if opts[:quiet] do
      Logger.configure(level: :warn)
    end

    # Ensure application is started
    Mix.Task.run("app.start")

    cond do
      opts[:verify] ->
        run_verify()

      opts[:auto] ->
        run_auto_sync(opts)

      apps_list = opts[:apps] ->
        run_apps_sync(apps_list, opts)

      true ->
        Mix.shell().info("Usage: mix devtools.quality_dna.sync [--auto | --apps APPS | --verify]")
        Mix.shell().info("Run with --help for detailed options")
    end
  end

  defp run_verify do
    Mix.shell().info("🔍 Verifying Quality DNA integrity...")

    case QualityDnaSync.verify_integrity() do
      {:ok, message} ->
        Mix.shell().info("✅ #{message}")

      {:error, reason} ->
        Mix.shell().error("❌ Verification failed: #{reason}")
        System.halt(1)
    end
  end

  defp run_auto_sync(opts) do
    if not opts[:quiet] do
      Mix.shell().info("🔄 Auto-syncing Quality DNA based on git changes...")
    end

    case QualityDnaSync.sync_auto() do
      {:ok, []} ->
        if not opts[:quiet] do
          Mix.shell().info("📝 No apps changed - Quality DNA up to date")
        end

      {:ok, synced_apps} ->
        Mix.shell().info("✅ Quality DNA synced for #{length(synced_apps)} apps: #{Enum.join(synced_apps, ", ")}")

      {:error, reason} ->
        Mix.shell().error("❌ Auto-sync failed: #{reason}")
        System.halt(1)
    end
  end

  defp run_apps_sync(apps_string, opts) do
    apps = apps_string |> String.split(",") |> Enum.map(&String.trim/1)

    if not opts[:quiet] do
      Mix.shell().info("🔄 Syncing Quality DNA for #{length(apps)} apps: #{Enum.join(apps, ", ")}")
    end

    case QualityDnaSync.sync_apps(apps) do
      {:ok, synced_apps} ->
        Mix.shell().info("✅ Quality DNA synced for #{length(synced_apps)} apps")

      {:error, reason} ->
        Mix.shell().error("❌ Apps sync failed: #{reason}")
        System.halt(1)
    end
  end
end
