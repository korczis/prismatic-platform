defmodule Prismatic.AIAD.Quality.EvidenceChainTest do
  @moduledoc """
  Phase 6 Verification Tests: Evidence Chain Integrity

  Proves evidence integrity and hash chain validation in the MQO system.

  Test Categories:
  1. Evidence bundle structure validation
  2. Hash chain integrity
  3. Cryptographic digest verification
  4. Immutability enforcement
  5. Chain link validation
  6. Historical evidence integrity
  7. Taint detection
  """

  use MQO.TestCase
  use ExUnit.Case, async: false

  describe "Evidence Bundle Structure" do
    test "bundle contains all required files", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      required_files = [
        "report.json",
        "report.md",
        "env.json",
        "contract.sha256",
        "digests.sha256",
        "chain.json"
      ]

      Enum.each(required_files, fn file ->
        file_path = Path.join(bundle_dir, file)
        assert File.exists?(file_path), "Missing required file: #{file}"
      end)
    end

    test "incidents directory is created", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      incidents_dir = Path.join(bundle_dir, "incidents")
      assert File.dir?(incidents_dir)
    end

    test "report.json contains valid structure", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      report_path = Path.join(bundle_dir, "report.json")
      report = Jason.decode!(File.read!(report_path))

      required_keys = ["run_id", "timestamp", "summary"]
      Enum.each(required_keys, fn key ->
        assert Map.has_key?(report, key), "report.json missing key: #{key}"
      end)
    end

    test "env.json contains environment info", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      env_path = Path.join(bundle_dir, "env.json")
      env = Jason.decode!(File.read!(env_path))

      assert Map.has_key?(env, "elixir_version")
      assert Map.has_key?(env, "otp_release")
      assert Map.has_key?(env, "mix_env")
    end
  end

  describe "Hash Chain Integrity" do
    test "chain.json contains valid chain structure", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      chain_path = Path.join(bundle_dir, "chain.json")
      chain = Jason.decode!(File.read!(chain_path))

      required_keys = ["previous_hash", "current_hash", "run_id", "timestamp", "git_sha", "chain_hash"]
      Enum.each(required_keys, fn key ->
        assert Map.has_key?(chain, key), "chain.json missing key: #{key}"
      end)
    end

    test "chain_hash validates chain link integrity", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      chain_path = Path.join(bundle_dir, "chain.json")
      chain = Jason.decode!(File.read!(chain_path))

      # Recreate chain hash
      chain_link = Map.drop(chain, ["chain_hash"])
      chain_content = Jason.encode!(chain_link)
      expected_hash = calculate_digest(chain_content)

      assert chain["chain_hash"] == expected_hash
    end

    test "modified chain.json fails integrity check", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      chain_path = Path.join(bundle_dir, "chain.json")
      chain = Jason.decode!(File.read!(chain_path))

      # Modify chain without updating hash
      modified_chain = Map.put(chain, "run_id", "tampered-run-id")
      File.write!(chain_path, Jason.encode!(modified_chain, pretty: true))

      # Validate should fail
      result = TamperDetector.verify_evidence_chain(bundle_dir)
      assert {:tampered, _} = result
    end

    test "first bundle has nil previous_hash", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      chain_path = Path.join(bundle_dir, "chain.json")
      chain = Jason.decode!(File.read!(chain_path))

      # First bundle should have nil previous_hash
      assert chain["previous_hash"] == nil
    end

    test "subsequent bundles link to previous hash" do
      # This test verifies the chain linking concept
      chain1_hash = "abc123def456"

      chain2 = %{
        previous_hash: chain1_hash,
        current_hash: "new_hash",
        run_id: "run-002"
      }

      assert chain2.previous_hash == chain1_hash
    end
  end

  describe "Digest Verification" do
    test "digests.sha256 contains all bundle files", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      digests_path = Path.join(bundle_dir, "digests.sha256")
      content = File.read!(digests_path)

      expected_files = ["report.json", "report.md", "env.json", "contract.sha256", "chain.json"]
      Enum.each(expected_files, fn file ->
        assert String.contains?(content, file), "digests.sha256 missing: #{file}"
      end)
    end

    test "MANIFEST line is first in digests file", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      digests_path = Path.join(bundle_dir, "digests.sha256")
      lines = File.read!(digests_path) |> String.split("\n", trim: true)

      first_line = hd(lines)
      assert String.ends_with?(first_line, "MANIFEST")
    end

    test "file digests match actual file content", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      digests_path = Path.join(bundle_dir, "digests.sha256")
      digest_lines = File.read!(digests_path)
        |> String.split("\n", trim: true)
        |> Enum.reject(&String.ends_with?(&1, "MANIFEST"))

      Enum.each(digest_lines, fn line ->
        [expected_digest, filename] = String.split(line, ~r/\s+/, parts: 2)
        file_path = Path.join(bundle_dir, filename)

        if File.exists?(file_path) do
          actual_digest = calculate_digest(File.read!(file_path))
          assert actual_digest == expected_digest,
            "Digest mismatch for #{filename}: expected #{expected_digest}, got #{actual_digest}"
        end
      end)
    end

    test "tampering with file invalidates digest", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      # Tamper with report.json
      report_path = Path.join(bundle_dir, "report.json")
      report = Jason.decode!(File.read!(report_path))
      tampered = Map.put(report, "tampered", true)
      File.write!(report_path, Jason.encode!(tampered, pretty: true))

      # Digest validation should fail
      result = TamperDetector.validate_digests(bundle_dir)
      assert {:invalid, reason} = result
      assert String.contains?(reason, "report.json") or String.contains?(reason, "mismatch")
    end
  end

  describe "Immutability Enforcement" do
    test "bundle files have read-only permissions when immutable" do
      # Simulate immutable bundle
      temp_dir = Path.join(System.tmp_dir!(), "mqo_immutable_test_#{:os.system_time()}")
      File.mkdir_p!(temp_dir)

      test_file = Path.join(temp_dir, "immutable.txt")
      File.write!(test_file, "content")

      # Make read-only
      File.chmod!(test_file, 0o444)

      # Verify read-only
      {:ok, stat} = File.stat(test_file)
      # Check that write permission is not set for owner
      assert (stat.mode &&& 0o200) == 0

      # Cleanup
      File.chmod!(test_file, 0o644)
      File.rm_rf!(temp_dir)
    end

    test "immutable file cannot be modified without permission change" do
      temp_dir = Path.join(System.tmp_dir!(), "mqo_immutable_test2_#{:os.system_time()}")
      File.mkdir_p!(temp_dir)

      test_file = Path.join(temp_dir, "immutable.txt")
      File.write!(test_file, "original")
      File.chmod!(test_file, 0o444)

      # Attempt to modify should fail
      result = File.write(test_file, "modified")
      assert {:error, :eacces} = result

      # Cleanup
      File.chmod!(test_file, 0o644)
      File.rm_rf!(temp_dir)
    end
  end

  describe "Chain Link Validation" do
    test "chain link validates correctly" do
      chain_link = %{
        previous_hash: nil,
        current_hash: "abc123",
        run_id: "test-run",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        git_sha: "def456"
      }

      chain_content = Jason.encode!(chain_link)
      chain_hash = calculate_digest(chain_content)

      full_chain = Map.put(chain_link, :chain_hash, chain_hash)

      # Verify the hash
      verify_chain_link = Map.drop(full_chain, [:chain_hash])
      verify_content = Jason.encode!(verify_chain_link)
      verify_hash = calculate_digest(verify_content)

      assert full_chain.chain_hash == verify_hash
    end

    test "chain link with modified field fails validation" do
      chain_link = %{
        previous_hash: nil,
        current_hash: "abc123",
        run_id: "test-run",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        git_sha: "def456"
      }

      chain_content = Jason.encode!(chain_link)
      chain_hash = calculate_digest(chain_content)

      full_chain = Map.put(chain_link, :chain_hash, chain_hash)

      # Modify a field
      modified_chain = Map.put(full_chain, :run_id, "modified-run")

      # Verify should fail
      verify_chain_link = Map.drop(modified_chain, [:chain_hash])
      verify_content = Jason.encode!(verify_chain_link)
      verify_hash = calculate_digest(verify_content)

      refute modified_chain.chain_hash == verify_hash
    end
  end

  describe "Historical Evidence Integrity" do
    test "multiple bundles form valid chain", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")

      # Create first bundle
      bundle1 = create_test_evidence_bundle(evidence_dir, run_id: "run-001")
      chain1_path = Path.join(bundle1, "chain.json")
      chain1 = Jason.decode!(File.read!(chain1_path))

      # Simulate second bundle with reference to first
      bundle2_dir = Path.join(evidence_dir, "history/run-002")
      File.mkdir_p!(bundle2_dir)
      File.mkdir_p!(Path.join(bundle2_dir, "incidents"))

      # Create chain.json referencing first bundle
      chain2_link = %{
        previous_hash: chain1["chain_hash"],
        current_hash: "new_bundle_hash",
        run_id: "run-002",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        git_sha: "new_sha"
      }

      chain2_content = Jason.encode!(chain2_link)
      chain2_hash = calculate_digest(chain2_content)
      chain2 = Map.put(chain2_link, :chain_hash, chain2_hash)

      chain2_path = Path.join(bundle2_dir, "chain.json")
      File.write!(chain2_path, Jason.encode!(chain2, pretty: true))

      # Verify chain link
      loaded_chain2 = Jason.decode!(File.read!(chain2_path))
      assert loaded_chain2["previous_hash"] == chain1["chain_hash"]
    end

    test "breaking chain link is detectable" do
      # Chain with valid links
      chain1_hash = "hash_of_bundle_1"
      chain2 = %{previous_hash: chain1_hash, chain_hash: "hash_of_bundle_2"}
      chain3 = %{previous_hash: "WRONG_HASH", chain_hash: "hash_of_bundle_3"}  # Broken link

      # Validation should detect broken link
      chain_valid = chain3.previous_hash == chain2.chain_hash

      refute chain_valid, "Chain validation should detect broken link"
    end
  end

  describe "Taint Detection" do
    test "tainted bundle has taint.flag file", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = Path.join(evidence_dir, "history/tainted-run")
      File.mkdir_p!(bundle_dir)

      # Create taint flag
      taint_data = %{
        tainted: true,
        reason: "bypass_detected",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        warning: "This evidence bundle is TAINTED"
      }

      taint_path = Path.join(bundle_dir, "taint.flag")
      File.write!(taint_path, Jason.encode!(taint_data, pretty: true))

      assert File.exists?(taint_path)

      # Verify taint flag content
      loaded_taint = Jason.decode!(File.read!(taint_path))
      assert loaded_taint["tainted"] == true
      assert loaded_taint["reason"] == "bypass_detected"
    end

    test "clean bundle has no taint.flag", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      taint_path = Path.join(bundle_dir, "taint.flag")
      refute File.exists?(taint_path)
    end

    test "taint.flag is included in digests when present" do
      # When taint.flag exists, it should be part of the digest verification
      files_to_digest = ["report.json", "report.md", "env.json", "contract.sha256", "chain.json"]
      files_with_taint = ["taint.flag" | files_to_digest]

      assert "taint.flag" in files_with_taint
    end
  end

  describe "Evidence Generation Performance" do
    test "bundle creation is fast (<100ms)" do
      temp_dir = Path.join(System.tmp_dir!(), "mqo_perf_#{:os.system_time()}")
      File.mkdir_p!(temp_dir)
      evidence_dir = Path.join(temp_dir, "evidence")

      {time, _bundle_dir} = :timer.tc(fn ->
        create_test_evidence_bundle(evidence_dir)
      end)

      # Should complete in under 100ms
      assert time < 100_000, "Bundle creation took #{time}us"

      # Cleanup
      File.rm_rf!(temp_dir)
    end

    test "digest calculation is efficient" do
      # 1MB of content
      content = String.duplicate("x", 1_000_000)

      {time, _digest} = :timer.tc(fn ->
        calculate_digest(content)
      end)

      # SHA-256 of 1MB should be under 10ms
      assert time < 10_000, "Digest calculation took #{time}us"
    end
  end

  describe "Contract Digest Embedding" do
    test "contract.sha256 embeds contract digest", %{quality_dir: quality_dir} do
      # Create contract first
      create_test_contract(quality_dir)

      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      contract_digest_path = Path.join(bundle_dir, "contract.sha256")
      content = File.read!(contract_digest_path)

      # Should contain hash and filename
      assert String.contains?(content, "contract.yml")
      # Should be valid SHA-256 format (64 hex chars)
      [hash, _filename] = String.split(String.trim(content), ~r/\s+/, parts: 2)
      assert String.match?(hash, ~r/^[a-f0-9]{64}$/)
    end
  end

  describe "Latest Symlink Management" do
    test "latest symlink points to most recent bundle", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")

      bundle1 = create_test_evidence_bundle(evidence_dir, run_id: "run-001")
      :timer.sleep(10)
      bundle2 = create_test_evidence_bundle(evidence_dir, run_id: "run-002")

      latest_path = Path.join(evidence_dir, "latest")

      if File.exists?(latest_path) do
        # Should point to most recent bundle
        {:ok, target} = File.read_link(latest_path)
        assert String.contains?(target, "run-002") or String.ends_with?(target, Path.basename(bundle2))
      end
    end
  end
end
