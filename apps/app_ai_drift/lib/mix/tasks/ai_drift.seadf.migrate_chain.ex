defmodule Mix.Tasks.AiDrift.Seadf.MigrateChain do
  @shortdoc "Migrate existing SEADF governance data to hash-chain format"

  @moduledoc """
  Rebuilds the SEADF governance hash chain from existing runs.json data.

  This is a one-time migration task that creates the hash chain for systems
  that already have SEADF governance data but were created before S9 hash-chain
  implementation.

  ## Usage

      mix ai_drift.seadf.migrate_chain [options]

  ## Options

    * `--history-root PATH` - Path to governance history directory
      (default: .claude/quality-dna/ai_drift)
    * `--backup` - Create backup of existing chain.json before migration
    * `--force` - Overwrite existing chain without confirmation
    * `--dry-run` - Show what would be migrated without making changes
    * `--verbose` - Detailed output during migration
    * `--quiet` - Suppress all output except errors

  ## Exit Codes

    * `0` - Migration completed successfully
    * `1` - Migration failed due to error
    * `2` - Usage error or invalid arguments

  ## Example

      # Migrate with backup (recommended)
      mix ai_drift.seadf.migrate_chain --backup

      # Dry run to see what would be migrated
      mix ai_drift.seadf.migrate_chain --dry-run

      # Force migration without confirmation
      mix ai_drift.seadf.migrate_chain --force

  ## Migration Process

  1. **Validation**: Checks that runs.json exists and is readable
  2. **Backup** (if --backup): Creates chain.json.backup if chain exists
  3. **Rebuild**: Deterministically rebuilds chain from runs.json entries
  4. **Verification**: Verifies the newly created chain integrity
  5. **Summary**: Reports migration statistics

  The migration is deterministic - running it multiple times will produce
  identical chain.json files.

  ## Safety

  - Migration is atomic - if it fails, no partial state is left
  - Existing runs.json, verdicts.json, fitness.json are never modified
  - Chain is verified after creation to ensure integrity
  - Backup option preserves any existing chain data
  """

  use Mix.Task
  alias AppAiDrift.SEADF.{HashChain, KnowledgeStore}
  require Logger

  @default_history_root ".claude/quality-dna/ai_drift"

  @impl Mix.Task
  def run(args) do
    case parse_args(args) do
      {:ok, opts} ->
        migrate_to_chain(opts)

      {:error, :help} ->
        print_help()
        System.halt(0)

      {:error, reason} ->
        Mix.shell().error("Error: #{reason}")
        System.halt(2)
    end
  end

  defp parse_args(args) do
    {parsed, remaining, invalid} =
      OptionParser.parse(args,
        strict: [
          history_root: :string,
          backup: :boolean,
          force: :boolean,
          dry_run: :boolean,
          verbose: :boolean,
          quiet: :boolean,
          help: :boolean
        ],
        aliases: [
          h: :help,
          v: :verbose,
          q: :quiet,
          n: :dry_run
        ]
      )

    cond do
      parsed[:help] ->
        {:error, :help}

      length(invalid) > 0 ->
        {:error, "Invalid options: #{inspect(invalid)}"}

      length(remaining) > 0 ->
        {:error, "Unexpected arguments: #{inspect(remaining)}"}

      parsed[:verbose] && parsed[:quiet] ->
        {:error, "Cannot specify both --verbose and --quiet"}

      true ->
        opts = [
          history_root: parsed[:history_root] || @default_history_root,
          backup: parsed[:backup] || false,
          force: parsed[:force] || false,
          dry_run: parsed[:dry_run] || false,
          verbose: parsed[:verbose] || false,
          quiet: parsed[:quiet] || false
        ]

        {:ok, opts}
    end
  end

  defp migrate_to_chain(opts) do
    history_root = opts[:history_root]
    _verbose = opts[:verbose]
    quiet = opts[:quiet]
    dry_run = opts[:dry_run]

    unless quiet do
      Mix.shell().info("🔄 S9 SEADF Hash Chain Migration")
      Mix.shell().info("History root: #{history_root}")

      if dry_run do
        Mix.shell().info("Mode: DRY RUN (no changes will be made)")
      end
    end

    # Step 1: Validate source data exists
    case validate_source_data(history_root, quiet) do
      {:ok, run_count} ->
        unless quiet do
          Mix.shell().info("✅ Found #{run_count} runs to migrate")
        end

        # Step 2: Check for existing chain
        chain_path = Path.join(history_root, "chain.json")
        existing_chain_exists = File.exists?(chain_path)

        if existing_chain_exists do
          case handle_existing_chain(opts, chain_path) do
            :proceed -> :ok
            :abort -> System.halt(0)
            :error -> System.halt(1)
          end
        end

        # Step 3: Perform migration
        if dry_run do
          unless quiet do
            Mix.shell().info(
              "✅ Dry run completed - migration would create chain with #{run_count} entries"
            )
          end

          System.halt(0)
        else
          perform_migration(history_root, run_count, opts)
        end

      {:error, :no_runs} ->
        unless quiet do
          Mix.shell().info("ℹ️  No runs.json found or file is empty - nothing to migrate")
        end

        System.halt(0)

      {:error, reason} ->
        Mix.shell().error("❌ Cannot read source data: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp validate_source_data(history_root, quiet) do
    case KnowledgeStore.load_runs(history_root) do
      {:ok, []} ->
        {:error, :no_runs}

      {:ok, runs} ->
        unless quiet do
          Mix.shell().info("📊 Source validation:")
          Mix.shell().info("   runs.json: #{length(runs)} entries")
        end

        {:ok, length(runs)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp handle_existing_chain(opts, chain_path) do
    force = opts[:force]
    backup = opts[:backup]
    quiet = opts[:quiet]

    if force do
      unless quiet do
        Mix.shell().info("⚠️  Existing chain.json will be overwritten (--force)")
      end

      if backup do
        create_backup(chain_path, quiet)
      end

      :proceed
    else
      Mix.shell().info("⚠️  chain.json already exists")

      if Mix.shell().yes?("   Continue with migration? This will overwrite the existing chain.") do
        if backup do
          case create_backup(chain_path, quiet) do
            :ok -> :proceed
            :error -> :error
          end
        else
          :proceed
        end
      else
        unless quiet do
          Mix.shell().info("Migration aborted by user")
        end

        :abort
      end
    end
  end

  defp create_backup(chain_path, quiet) do
    backup_path = chain_path <> ".backup"

    case File.copy(chain_path, backup_path) do
      {:ok, _} ->
        unless quiet do
          Mix.shell().info("💾 Created backup: #{backup_path}")
        end

        :ok

      {:error, reason} ->
        Mix.shell().error("❌ Failed to create backup: #{inspect(reason)}")
        :error
    end
  end

  defp perform_migration(history_root, _expected_count, opts) do
    verbose = opts[:verbose]
    quiet = opts[:quiet]

    unless quiet do
      Mix.shell().info("🔄 Starting migration...")
    end

    start_time = System.monotonic_time(:millisecond)

    case HashChain.rebuild_chain(history_root) do
      {:ok, migrated_count} ->
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        unless quiet do
          Mix.shell().info("✅ Migration completed successfully")
          Mix.shell().info("   Entries migrated: #{migrated_count}")
          Mix.shell().info("   Duration: #{duration_ms}ms")
        end

        # Verify the newly created chain
        case HashChain.verify_chain(history_root) do
          {:ok, :valid} ->
            unless quiet do
              Mix.shell().info("✅ Chain verification passed")
            end

            if verbose do
              display_migration_details(history_root)
            end

            unless quiet do
              Mix.shell().info("🎉 Hash chain migration complete!")
            end

            System.halt(0)

          {:error, reason} ->
            Mix.shell().error("❌ Chain verification failed after migration: #{inspect(reason)}")
            Mix.shell().error("   This indicates a serious bug in the migration process")
            System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Migration failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp display_migration_details(history_root) do
    case HashChain.load_chain(history_root) do
      {:ok, chain} ->
        Mix.shell().info("\n📋 Migration Details:")

        if length(chain) > 0 do
          first_entry = List.first(chain)
          last_entry = List.last(chain)

          Mix.shell().info("   First entry:")
          Mix.shell().info("     run_id: #{first_entry.run_id}")
          Mix.shell().info("     prev_hash: #{first_entry.prev_hash}")
          Mix.shell().info("     chain_hash: #{first_entry.chain_hash}")

          if length(chain) > 1 do
            Mix.shell().info("   Last entry:")
            Mix.shell().info("     run_id: #{last_entry.run_id}")
            Mix.shell().info("     prev_hash: #{last_entry.prev_hash}")
            Mix.shell().info("     chain_hash: #{last_entry.chain_hash}")
          end

          Mix.shell().info("   Genesis hash: #{HashChain.genesis_hash()}")
          Mix.shell().info("   Final chain hash: #{last_entry.chain_hash}")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to load migrated chain for details: #{inspect(reason)}")
    end
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
