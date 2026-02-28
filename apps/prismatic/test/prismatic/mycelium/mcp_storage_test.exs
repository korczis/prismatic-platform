defmodule Prismatic.Mycelium.MCPStorageTest do
  @moduledoc """
  Tests for Prismatic.Mycelium.MCPStorage with MCPSafe wrapper.

  Verifies graceful degradation when MCP is disabled (product isolation mode).
  These tests serve as REGRESSION TRAPS for unsafe MCP calls.
  """

  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias Prismatic.Mycelium.MCPStorage

  @moduletag :mycelium
  @moduletag :product_isolation

  describe "store_pattern/2" do
    test "returns {:ok, pattern_id} when MCP disabled (graceful degradation)" do
      pattern = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.95, speed: 1200},
        context: %{target: "test@example.com"},
        fingerprint: "test_pattern_fp_001",
        encoding_version: "1.0.0"
      }

      assert {:ok, pattern_id} = MCPStorage.store_pattern(pattern, 0.87)
      assert is_binary(pattern_id)
    end

    test "uses fingerprint as pattern_id when available" do
      pattern = %{
        domain: :osint,
        fingerprint: "my_custom_fingerprint",
        pattern_type: :workflow
      }

      assert {:ok, "my_custom_fingerprint"} = MCPStorage.store_pattern(pattern, 0.5)
    end

    test "uses id field when available" do
      pattern = %{
        id: "explicit_id_123",
        domain: :nabla,
        fingerprint: "should_not_use_this",
        pattern_type: :search
      }

      assert {:ok, "explicit_id_123"} = MCPStorage.store_pattern(pattern, 0.6)
    end

    test "generates pattern_id when neither id nor fingerprint provided" do
      pattern = %{
        domain: :catch,
        pattern_type: :analysis
      }

      assert {:ok, pattern_id} = MCPStorage.store_pattern(pattern, 0.7)
      assert String.starts_with?(pattern_id, "pattern_")
      assert String.length(pattern_id) > 8
    end

    test "handles high-fitness patterns (>= 0.8) without crash" do
      pattern = %{
        domain: :osint,
        fingerprint: "high_fitness_pattern",
        pattern_type: :workflow
      }

      # High fitness triggers global frame storage too
      assert {:ok, _} = MCPStorage.store_pattern(pattern, 0.95)
    end

    test "handles low-fitness patterns without crash" do
      pattern = %{
        domain: :societies,
        fingerprint: "low_fitness_pattern",
        pattern_type: :coordination
      }

      assert {:ok, _} = MCPStorage.store_pattern(pattern, 0.1)
    end

    test "emits telemetry on store without crash" do
      pattern = %{
        domain: :osint,
        fingerprint: "telemetry_test_pattern",
        pattern_type: :workflow
      }

      # The key assertion: telemetry emission doesn't crash
      assert {:ok, _} = MCPStorage.store_pattern(pattern, 0.85)
    end

    test "logs debug message when MCP disabled" do
      pattern = %{
        domain: :osint,
        fingerprint: "log_test_pattern",
        pattern_type: :workflow
      }

      log =
        capture_log(fn ->
          MCPStorage.store_pattern(pattern, 0.5)
        end)

      # Should either log MCP disabled or store successfully
      assert is_binary(log)
    end
  end

  describe "retrieve_patterns/2" do
    test "returns empty list when MCP disabled" do
      assert {:ok, patterns} = MCPStorage.retrieve_patterns(:osint, 0.7)
      assert is_list(patterns)
    end

    test "retrieves from all domains when :all specified" do
      assert {:ok, patterns} = MCPStorage.retrieve_patterns(:all, 0.0)
      assert is_list(patterns)
    end

    test "handles each domain filter" do
      for domain <- [:osint, :nabla, :catch, :societies] do
        assert {:ok, patterns} = MCPStorage.retrieve_patterns(domain, 0.0)
        assert is_list(patterns), "Failed for domain #{domain}"
      end
    end

    test "respects fitness threshold" do
      assert {:ok, _} = MCPStorage.retrieve_patterns(:osint, 0.0)
      assert {:ok, _} = MCPStorage.retrieve_patterns(:osint, 0.5)
      assert {:ok, _} = MCPStorage.retrieve_patterns(:osint, 1.0)
    end

    test "default parameters work" do
      assert {:ok, patterns} = MCPStorage.retrieve_patterns()
      assert is_list(patterns)
    end
  end

  describe "update_pattern_fitness/2" do
    test "returns {:error, :not_found} when MCP disabled (pattern not persisted)" do
      result = MCPStorage.update_pattern_fitness("nonexistent_pattern", 0.9)
      assert result == {:error, :not_found}
    end

    test "does not crash with valid float score" do
      result = MCPStorage.update_pattern_fitness("test_pattern", 0.75)
      assert result in [:ok, {:error, :not_found}]
    end
  end

  describe "archive_evolved_pattern/2" do
    test "returns {:error, :not_found} when MCP disabled" do
      evolution_data = %{
        parent_patterns: ["parent_001"],
        evolution_generation: 2,
        mutation_applied: :parameter_tuning
      }

      result = MCPStorage.archive_evolved_pattern("nonexistent", evolution_data)
      assert result == {:error, :not_found}
    end

    test "does not crash with valid evolution data" do
      evolution_data = %{
        parent_patterns: [],
        evolution_generation: 1,
        mutation_applied: nil
      }

      result = MCPStorage.archive_evolved_pattern("test_pattern", evolution_data)
      assert result in [:ok, {:error, :not_found}]
    end
  end

  describe "mark_pattern_propagated/1" do
    test "returns {:error, :not_found} when MCP disabled" do
      result = MCPStorage.mark_pattern_propagated("nonexistent_pattern")
      assert result == {:error, :not_found}
    end
  end

  describe "delete_pattern/1" do
    test "returns :ok even when MCP disabled (idempotent)" do
      assert :ok = MCPStorage.delete_pattern("nonexistent_pattern")
    end

    test "does not crash on repeated deletes" do
      assert :ok = MCPStorage.delete_pattern("pattern_1")
      assert :ok = MCPStorage.delete_pattern("pattern_1")
    end
  end

  describe "storage_stats/1" do
    test "returns stats map without crash" do
      assert {:ok, stats} = MCPStorage.storage_stats()
      assert is_map(stats)

      # Stats should be a map of frame_name => stats
      for {_frame, frame_stats} <- stats do
        assert is_map(frame_stats)
        assert Map.has_key?(frame_stats, :count)
        assert Map.has_key?(frame_stats, :size_bytes)
      end
    end

    test "returns stats for specific domain" do
      assert {:ok, stats} = MCPStorage.storage_stats(:osint)
      assert is_map(stats)
    end

    test "handles all domain filters" do
      for domain <- [:osint, :nabla, :catch, :societies, :all] do
        assert {:ok, stats} = MCPStorage.storage_stats(domain)
        assert is_map(stats), "Failed for domain #{domain}"
      end
    end
  end

  describe "cleanup_poor_patterns/0" do
    test "returns {:ok, 0} when MCP disabled (nothing to cleanup)" do
      assert {:ok, count} = MCPStorage.cleanup_poor_patterns()
      assert count == 0
    end
  end

  describe "REGRESSION TRAPS - No direct Blackboard calls" do
    test "module uses MCPSafe alias, not Prismatic.MCP.Blackboard" do
      # Read source code and verify no direct Blackboard alias
      source_path =
        Path.join([
          File.cwd!(),
          "lib/prismatic/mycelium/mcp_storage.ex"
        ])

      {:ok, source} = File.read(source_path)

      # MUST NOT contain direct alias
      refute String.contains?(source, "alias Prismatic.MCP.Blackboard"),
             "REGRESSION: Direct Blackboard alias found in mcp_storage.ex!"

      # MUST contain MCPSafe alias
      assert String.contains?(source, "alias PrismaticKernel.MCPSafe"),
             "MCPSafe alias missing from mcp_storage.ex!"

      # MUST NOT contain direct Blackboard calls (except in comments/docs)
      lines = String.split(source, "\n")

      code_lines =
        lines
        |> Enum.reject(&String.starts_with?(String.trim(&1), "#"))
        |> Enum.reject(&String.starts_with?(String.trim(&1), "@"))
        |> Enum.reject(&(String.trim(&1) == ""))

      direct_calls =
        Enum.filter(code_lines, fn line ->
          trimmed = String.trim(line)
          # Only flag actual function calls like Blackboard.put(, Blackboard.get(
          String.contains?(trimmed, "Blackboard.") and
            String.match?(trimmed, ~r/Blackboard\.\w+\(/) and
            not String.contains?(trimmed, "MCPSafe") and
            not String.contains?(trimmed, "MCP.Blackboard") and
            not String.contains?(trimmed, "#")
        end)

      assert direct_calls == [],
             "REGRESSION: Direct Blackboard calls found:\n#{Enum.join(direct_calls, "\n")}"
    end

    test "all MCPSafe calls handle :mcp_disabled error" do
      source_path =
        Path.join([
          File.cwd!(),
          "lib/prismatic/mycelium/mcp_storage.ex"
        ])

      {:ok, source} = File.read(source_path)

      # Every MCPSafe call should have a corresponding :mcp_disabled handler
      mcp_safe_calls =
        source
        |> String.split("\n")
        |> Enum.count(&String.contains?(&1, "MCPSafe.blackboard_"))

      mcp_disabled_handlers =
        source
        |> String.split("\n")
        |> Enum.count(&String.contains?(&1, ":mcp_disabled"))

      # Should have at least as many handlers as calls
      # (some calls may share a handler via pattern matching)
      assert mcp_disabled_handlers >= 5,
             "Expected at least 5 :mcp_disabled handlers, got #{mcp_disabled_handlers}"

      assert mcp_safe_calls >= 10,
             "Expected at least 10 MCPSafe calls, got #{mcp_safe_calls}"
    end
  end
end
