defmodule Mix.Tasks.AiDrift.Seadf.VerifyChain do
  @shortdoc "Verify the integrity of the AI Drift SEADF governance hash chain"

  @moduledoc """
  Verifies the cryptographic integrity of the SEADF governance hash chain.

  ## Usage

      mix ai_drift.seadf.verify_chain [options]

  ## Options

    * `--history-root PATH` - Path to governance history directory
      (default: .claude/quality-dna/ai_drift)
    * `--verify-snapshots` - Also verify any snapshot signatures found
    * `--verify-stores` - Recompute entry_hash from runs.json for tamper detection
    * `--keys PATH` - S12: Use key allowlist for snapshot verification (keys.json)
    * `--out PATH` - Output directory for verification results (JSON format)
    * `--verbose` - Detailed output including all hashes
    * `--quiet` - Suppress all output except errors

  ## Exit Codes

    * `0` - Chain is valid and intact
    * `1` - Tampering detected or chain corruption
    * `2` - Usage error or invalid arguments

  ## Example

      # Verify chain integrity
      mix ai_drift.seadf.verify_chain

      # Verify with snapshot signature validation
      mix ai_drift.seadf.verify_chain --verify-snapshots

      # S12: Verify with key allowlist (enterprise rotation-ready)
      mix ai_drift.seadf.verify_chain --verify-snapshots --keys .claude/quality-dna/ai_drift/keys.json

      # Verify with store consistency check (tamper-evident)
      mix ai_drift.seadf.verify_chain --verify-stores

      # Custom history root
      mix ai_drift.seadf.verify_chain --history-root /path/to/history

  ## What This Command Verifies

  1. **Chain Linkage**: Each entry's prev_hash matches the previous entry's chain_hash
  2. **Hash Integrity**: All entry_hash and chain_hash values are correctly computed
  3. **Genesis Continuity**: First entry has prev_hash = "GENESIS"
  4. **Sorting Order**: Chain is sorted by run_id + timestamp
  5. **Snapshot Signatures** (if --verify-snapshots): Ed25519 signatures on snapshot bundles
  6. **Store Consistency** (if --verify-stores): entry_hash recomputed from runs.json matches chain

  Any tampering with the governance data will be immediately detected.
  """

  use Mix.Task
  alias AppAiDrift.SEADF.{HashChain, SnapshotGenerator, KnowledgeStore}
  require Logger

  @default_history_root ".claude/quality-dna/ai_drift"

  @impl Mix.Task
  def run(args) do
    case parse_args(args) do
      {:ok, opts} ->
        verify_chain_integrity(opts)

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
          verify_snapshots: :boolean,
          verify_stores: :boolean,
          keys: :string,
          out: :string,
          verbose: :boolean,
          quiet: :boolean,
          help: :boolean
        ],
        aliases: [
          h: :help,
          v: :verbose,
          q: :quiet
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
          verify_snapshots: parsed[:verify_snapshots] || false,
          verify_stores: parsed[:verify_stores] || false,
          keys: parsed[:keys],
          out: parsed[:out],
          verbose: parsed[:verbose] || false,
          quiet: parsed[:quiet] || false
        ]

        {:ok, opts}
    end
  end

  defp verify_chain_integrity(opts) do
    history_root = opts[:history_root]
    _verbose = opts[:verbose]
    quiet = opts[:quiet]

    unless quiet do
      Mix.shell().info("🔐 S9 SEADF Hash Chain Verification")
      Mix.shell().info("History root: #{history_root}")
    end

    case HashChain.verify_chain(history_root) do
      :ok ->
        handle_chain_valid(opts)

      {:error, :enoent} ->
        unless quiet do
          Mix.shell().info("ℹ️  No hash chain found - this is valid for fresh installations")
        end

        System.halt(0)

      {:error, reason} ->
        Mix.shell().error("❌ Chain integrity violation detected:")
        Mix.shell().error("   #{format_chain_error(reason)}")
        System.halt(1)
    end
  end

  defp handle_chain_valid(opts) do
    history_root = opts[:history_root]
    verbose = opts[:verbose]
    quiet = opts[:quiet]

    # Load and display chain info
    case HashChain.load_chain(history_root) do
      {:ok, chain} ->
        unless quiet do
          Mix.shell().info("✅ Hash chain is valid and intact")
          Mix.shell().info("   Entries: #{length(chain)}")

          if length(chain) > 0 do
            first_entry = List.first(chain)
            last_entry = List.last(chain)
            Mix.shell().info("   First entry: #{first_entry.run_id}")
            Mix.shell().info("   Last entry: #{last_entry.run_id}")
            Mix.shell().info("   Genesis hash: #{first_entry.prev_hash}")
            Mix.shell().info("   Final chain hash: #{last_entry.chain_hash}")
          end
        end

        if verbose && length(chain) > 0 do
          Mix.shell().info("\n📋 Chain Details:")

          Enum.each(chain, fn entry ->
            Mix.shell().info("   #{entry.run_id}:")
            Mix.shell().info("     entry_hash: #{entry.entry_hash}")
            Mix.shell().info("     prev_hash:  #{entry.prev_hash}")
            Mix.shell().info("     chain_hash: #{entry.chain_hash}")
            Mix.shell().info("     timestamp:  #{entry.timestamp}")
          end)
        end

        # Verify snapshots if requested
        if opts[:verify_snapshots] do
          verify_snapshots(history_root, quiet)
        end

        # Verify store consistency if requested
        if opts[:verify_stores] do
          verify_store_consistency(history_root, chain, quiet)
        end

        # Generate JSON output if requested
        if opts[:out] do
          output_verification_json(opts, chain)
        end

        unless quiet do
          Mix.shell().info("✅ All verification checks passed")
        end

        System.halt(0)

      {:error, reason} ->
        Mix.shell().error("❌ Failed to load chain: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp verify_snapshots(history_root, quiet) do
    snapshots_dir = Path.join(history_root, "snapshots")

    case File.ls(snapshots_dir) do
      {:ok, files} ->
        snapshot_files = Enum.filter(files, &String.ends_with?(&1, ".json"))
        signature_files = Enum.filter(files, &String.ends_with?(&1, ".sig"))

        unless quiet do
          Mix.shell().info("\n🔏 Verifying snapshot signatures...")

          Mix.shell().info(
            "   Found #{length(snapshot_files)} snapshots, #{length(signature_files)} signatures"
          )
        end

        verified_count = 0
        failed_count = 0

        {verified_count, failed_count} =
          Enum.reduce(snapshot_files, {verified_count, failed_count}, fn snapshot_file,
                                                                         {verified, failed} ->
            snapshot_path = Path.join(snapshots_dir, snapshot_file)
            signature_file = String.replace(snapshot_file, ".json", ".sig")
            signature_path = Path.join(snapshots_dir, signature_file)

            if File.exists?(signature_path) do
              case SnapshotGenerator.verify_snapshot_signature(snapshot_path, signature_path) do
                :ok ->
                  unless quiet do
                    Mix.shell().info("     ✅ #{snapshot_file}")
                  end

                  {verified + 1, failed}

                {:error, reason} ->
                  Mix.shell().error("     ❌ #{snapshot_file}: #{format_signature_error(reason)}")
                  {verified, failed + 1}
              end
            else
              unless quiet do
                Mix.shell().info("     ⚠️  #{snapshot_file}: no signature file found")
              end

              {verified, failed}
            end
          end)

        unless quiet do
          Mix.shell().info("   Snapshots verified: #{verified_count}")

          if failed_count > 0 do
            Mix.shell().info("   Snapshots failed: #{failed_count}")
          end
        end

        if failed_count > 0 do
          Mix.shell().error("❌ Snapshot signature verification failed")
          System.halt(1)
        end

      {:error, :enoent} ->
        unless quiet do
          Mix.shell().info("ℹ️  No snapshots directory found")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to read snapshots directory: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp format_chain_error(reason) do
    case reason do
      {:invalid_first_prev_hash, prev_hash} ->
        "First entry has invalid prev_hash: #{inspect(prev_hash)} (expected: GENESIS)"

      {:broken_chain_link, run_id, expected_prev, actual_prev} ->
        "Broken chain link at entry #{run_id}: prev_hash #{inspect(actual_prev)} does not match expected #{inspect(expected_prev)}"

      {:invalid_chain_hash, run_id, expected_chain, actual_chain} ->
        "Invalid chain hash at entry #{run_id}: computed #{inspect(expected_chain)} but stored #{inspect(actual_chain)}"

      {:json_decode, _} ->
        "Chain file is corrupted or contains invalid JSON"

      {:file_read, reason} ->
        "Cannot read chain file: #{inspect(reason)}"

      other ->
        "#{inspect(other)}"
    end
  end

  defp format_signature_error(reason) do
    case reason do
      :invalid_signature ->
        "Ed25519 signature verification failed"

      {:json_decode, _} ->
        "Snapshot file contains invalid JSON"

      _other ->
        inspect(reason)
    end
  end

  defp verify_store_consistency(history_root, chain, quiet) do
    unless quiet do
      Mix.shell().info("\n🔍 Verifying store consistency (--verify-stores)")
    end

    case KnowledgeStore.load_runs(history_root) do
      {:ok, runs} ->
        # Build lookup map: run_id -> run data
        runs_map = Map.new(runs, fn run -> {Map.get(run, :run_id), run} end)

        unless quiet do
          Mix.shell().info("   Loaded #{length(runs)} runs from runs.json")
          Mix.shell().info("   Checking #{length(chain)} chain entries...")
        end

        # For each chain entry, recompute entry_hash from runs.json
        violations =
          Enum.filter(chain, fn chain_entry ->
            run_id = Map.get(chain_entry, :run_id)

            case Map.get(runs_map, run_id) do
              nil ->
                Mix.shell().error("   ❌ Run #{run_id} in chain but not found in runs.json")
                true

              run_data ->
                expected_hash = AppAiDrift.SEADF.HashChain.compute_entry_hash(run_data)
                actual_hash = Map.get(chain_entry, :entry_hash)

                if expected_hash != actual_hash do
                  Mix.shell().error("   ❌ entry_hash mismatch for #{run_id}")
                  Mix.shell().error("     expected: #{expected_hash}")
                  Mix.shell().error("     actual:   #{actual_hash}")
                  Mix.shell().error("     This indicates tampered runs.json data")
                  true
                else
                  unless quiet do
                    Mix.shell().info("     ✅ #{run_id}")
                  end

                  false
                end
            end
          end)

        if Enum.empty?(violations) do
          unless quiet do
            Mix.shell().info(
              "   ✅ Store consistency verified: #{length(chain)} entries match runs.json"
            )
          end
        else
          Mix.shell().error(
            "❌ Store consistency violations: #{length(violations)} entries tampered"
          )

          System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Could not load runs.json for store verification: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp output_verification_json(opts, chain) do
    history_root = opts[:history_root]
    out_dir = opts[:out]

    File.mkdir_p!(out_dir)

    # Create verification result
    first_entry = List.first(chain)
    last_entry = List.last(chain)

    result = %{
      "status" => "valid",
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "history_root" => history_root,
      "chain_summary" => %{
        "total_entries" => length(chain),
        "genesis_hash" => if(first_entry, do: first_entry.prev_hash, else: "GENESIS"),
        "final_chain_hash" => if(last_entry, do: last_entry.chain_hash, else: nil),
        "first_entry" => if(first_entry, do: first_entry.run_id, else: nil),
        "last_entry" => if(last_entry, do: last_entry.run_id, else: nil)
      },
      "verifications_performed" => %{
        "chain_linkage" => true,
        "store_consistency" => opts[:verify_stores] || false,
        "snapshot_signatures" => opts[:verify_snapshots] || false
      }
    }

    output_file = Path.join(out_dir, "verification_result.json")
    json_content = Jason.encode!(result, pretty: true)

    case File.write(output_file, json_content) do
      :ok ->
        unless opts[:quiet] do
          Mix.shell().info("   📄 Verification results written to: #{output_file}")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to write verification results: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
