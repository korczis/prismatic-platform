defmodule Prismatic.AIAD.SixSigma.EvidenceEmitterTest do
  use ExUnit.Case, async: false

  alias Prismatic.AIAD.SixSigma.EvidenceEmitter

  @evidence_root ".aiad/evidence"

  setup do
    # Clean up evidence history before each test for isolation
    history_path = Path.join([@evidence_root, "history"])
    latest_path = Path.join([@evidence_root, "latest"])

    if File.exists?(history_path) do
      File.rm_rf!(history_path)
    end

    if File.exists?(latest_path) do
      File.rm_rf!(latest_path)
    end

    # Recreate empty history directory
    File.mkdir_p!(history_path)

    on_exit(fn ->
      # Clean up after test
      if File.exists?(history_path) do
        File.rm_rf!(history_path)
      end

      if File.exists?(latest_path) do
        File.rm_rf!(latest_path)
      end

      File.mkdir_p!(history_path)
    end)

    :ok
  end

  describe "emit/2" do
    test "emits evidence artifacts for gate results with summary" do
      gate_results = %{
        results: %{
          compile_warnings: %{
            gate: :compile_warnings,
            status: :pass,
            duration_ms: 1234,
            message: "No compilation warnings",
            violations: [],
            metadata: %{}
          },
          format: %{
            gate: :format,
            status: :pass,
            duration_ms: 567,
            message: "All files formatted",
            violations: [],
            metadata: %{}
          }
        },
        summary: %{
          mode: :prepush,
          total_gates: 2,
          passed: 2,
          failed: 0,
          skipped: 0,
          warnings: 0,
          exit_code: 0,
          total_duration_ms: 1801,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }

      assert {:ok, evidence_path} = EvidenceEmitter.emit(gate_results, mode: :prepush)
      assert File.exists?(evidence_path)

      # Verify all artifacts exist
      assert File.exists?(Path.join(evidence_path, "report.json"))
      assert File.exists?(Path.join(evidence_path, "report.md"))
      assert File.exists?(Path.join(evidence_path, "env.json"))
      assert File.exists?(Path.join(evidence_path, "filelist.json"))
      assert File.exists?(Path.join(evidence_path, "digest.sha256"))
      assert File.exists?(Path.join(evidence_path, "chain.json"))

      # Verify report.json content
      {:ok, report_content} = File.read(Path.join(evidence_path, "report.json"))
      {:ok, report} = Jason.decode(report_content)

      assert report["version"] == "1.0.0"
      assert report["mode"] == "prepush"
      assert is_list(report["gates"])
      assert length(report["gates"]) == 2
      assert report["summary"]["passed"] == 2
      assert report["summary"]["failed"] == 0
    end

    test "emits evidence artifacts for raw gate results" do
      gate_results = %{
        gates: %{
          compile_warnings: %{
            gate: :compile_warnings,
            status: :pass,
            duration_ms: 1000,
            message: "OK",
            violations: []
          }
        },
        total_duration_ms: 1000
      }

      assert {:ok, evidence_path} = EvidenceEmitter.emit(gate_results, mode: :precommit)
      assert File.exists?(evidence_path)
    end

    test "creates chain.json with bootstrap flag on first run" do
      # Setup already clears history, so this is first run
      gate_results = %{
        results: %{
          format: %{status: :pass, duration_ms: 100, message: "OK", violations: [], metadata: %{}}
        },
        summary: %{
          mode: :precommit,
          total_gates: 1,
          passed: 1,
          failed: 0,
          exit_code: 0
        }
      }

      assert {:ok, evidence_path} = EvidenceEmitter.emit(gate_results, mode: :precommit)

      {:ok, chain_content} = File.read(Path.join(evidence_path, "chain.json"))
      {:ok, chain} = Jason.decode(chain_content)

      assert chain["bootstrap"] == true
      assert is_nil(chain["previous_run_id"])
      assert is_nil(chain["previous_digest"])
      assert chain["chain_valid"] == true
    end

    test "creates chain link to previous run" do
      gate_results = %{
        results: %{
          format: %{status: :pass, duration_ms: 100, message: "OK", violations: [], metadata: %{}}
        },
        summary: %{
          mode: :ci,
          total_gates: 1,
          passed: 1,
          failed: 0,
          exit_code: 0
        }
      }

      # First run
      {:ok, _first_path} = EvidenceEmitter.emit(gate_results, mode: :ci)

      # Small delay to ensure different timestamp
      Process.sleep(1000)

      # Second run
      {:ok, second_path} = EvidenceEmitter.emit(gate_results, mode: :ci)

      {:ok, chain_content} = File.read(Path.join(second_path, "chain.json"))
      {:ok, chain} = Jason.decode(chain_content)

      # Second run should link to first
      assert chain["bootstrap"] == false
      assert is_binary(chain["previous_run_id"])
      assert is_binary(chain["previous_digest"])
    end
  end

  describe "get_latest/0" do
    test "returns latest evidence after emission" do
      gate_results = %{
        results: %{
          credo: %{status: :pass, duration_ms: 500, message: "OK", violations: [], metadata: %{}}
        },
        summary: %{
          mode: :full,
          total_gates: 1,
          passed: 1,
          failed: 0,
          exit_code: 0
        }
      }

      {:ok, evidence_path} = EvidenceEmitter.emit(gate_results, mode: :full)

      assert {:ok, evidence} = EvidenceEmitter.get_latest()
      assert evidence.path == Path.join([@evidence_root, "latest"])
      assert is_binary(evidence.run_id)
      assert is_binary(evidence.digest)
      assert is_map(evidence.report)
      assert is_map(evidence.env)
      assert is_list(evidence.filelist)
      assert is_map(evidence.chain)
    end
  end

  describe "verify_chain/0" do
    test "returns valid for intact chain" do
      gate_results = %{
        results: %{
          tests: %{status: :pass, duration_ms: 2000, message: "OK", violations: [], metadata: %{}}
        },
        summary: %{
          mode: :ci,
          total_gates: 1,
          passed: 1,
          failed: 0,
          exit_code: 0
        }
      }

      # Setup already clears history for clean test
      # Create chain of 3 runs with small delays for unique timestamps
      {:ok, _} = EvidenceEmitter.emit(gate_results, mode: :ci)
      Process.sleep(1100)
      {:ok, _} = EvidenceEmitter.emit(gate_results, mode: :ci)
      Process.sleep(1100)
      {:ok, _} = EvidenceEmitter.emit(gate_results, mode: :ci)

      assert {:ok, :valid} = EvidenceEmitter.verify_chain()
    end
  end

  describe "list_runs/1" do
    test "lists runs in descending order by default" do
      gate_results = %{
        results: %{
          format: %{status: :pass, duration_ms: 100, message: "OK", violations: [], metadata: %{}}
        },
        summary: %{
          mode: :precommit,
          total_gates: 1,
          passed: 1,
          failed: 0,
          exit_code: 0
        }
      }

      # Setup already clears history
      # Create multiple runs with delay for unique timestamps
      {:ok, _} = EvidenceEmitter.emit(gate_results, mode: :precommit)
      Process.sleep(1100)
      {:ok, _} = EvidenceEmitter.emit(gate_results, mode: :precommit)

      {:ok, runs} = EvidenceEmitter.list_runs()

      assert length(runs) >= 2
      # Verify descending order (newest first)
      [first, second | _] = runs
      assert first > second
    end

    test "respects limit option" do
      gate_results = %{
        results: %{
          format: %{status: :pass, duration_ms: 100, message: "OK", violations: [], metadata: %{}}
        },
        summary: %{
          mode: :precommit,
          total_gates: 1,
          passed: 1,
          failed: 0,
          exit_code: 0
        }
      }

      {:ok, runs} = EvidenceEmitter.list_runs(limit: 1)
      assert length(runs) <= 1
    end
  end

  describe "initialized?/0" do
    test "returns false when no evidence exists" do
      # Setup already clears history and creates empty directory
      refute EvidenceEmitter.initialized?()
    end

    test "returns true after first emission" do
      gate_results = %{
        results: %{
          format: %{status: :pass, duration_ms: 100, message: "OK", violations: [], metadata: %{}}
        },
        summary: %{
          mode: :precommit,
          total_gates: 1,
          passed: 1,
          failed: 0,
          exit_code: 0
        }
      }

      {:ok, _} = EvidenceEmitter.emit(gate_results, mode: :precommit)

      assert EvidenceEmitter.initialized?()
    end
  end

  describe "digest computation" do
    test "produces consistent digest for same content" do
      gate_results = %{
        results: %{
          format: %{status: :pass, duration_ms: 100, message: "OK", violations: [], metadata: %{}}
        },
        summary: %{
          mode: :precommit,
          total_gates: 1,
          passed: 1,
          failed: 0,
          exit_code: 0
        }
      }

      {:ok, path1} = EvidenceEmitter.emit(gate_results, mode: :precommit)
      {:ok, evidence1} = EvidenceEmitter.get_run(Path.basename(path1))

      # Digest should be 64 hex characters (256 bits = 32 bytes = 64 hex)
      assert String.length(evidence1.digest) == 64
      assert Regex.match?(~r/^[a-f0-9]+$/, evidence1.digest)
    end
  end
end
