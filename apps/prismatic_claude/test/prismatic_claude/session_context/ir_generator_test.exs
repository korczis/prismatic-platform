defmodule PrismaticClaude.SessionContext.IRGeneratorTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.IRGenerator

  @moduletag :session_ir

  describe "from_markdown/2" do
    test "generates IR.Case from simple session markdown" do
      markdown = """
      # Simple Session

      **Date**: 2025-11-17
      **Mission**: Test IR Generation
      **Agent**: test-agent
      **Status**: ✅ COMPLETE

      ## Objective

      Generate IR from session context

      ## Actions

      1. Created test file
      2. Added tests
      3. Ran quality checks

      ## Files Modified

      - apps/test/lib/test.ex
      - apps/test/test/test_test.exs

      ## Quality Checks

      - mix compile --warnings-as-errors
      - mix test
      - mix credo --strict

      ## Deliverables

      - IR generator implementation
      - Comprehensive tests
      """

      assert {:ok, ir_case} = IRGenerator.from_markdown(markdown)

      # Verify IR.Case structure
      assert is_binary(ir_case.case_id)
      assert ir_case.version == "1.0.0"
      assert String.contains?(ir_case.pilot_scenario, "session_context")

      # Verify metadata
      assert ir_case.metadata.session_date == "2025-11-17"
      assert ir_case.metadata.agent == "test-agent"
      assert ir_case.metadata.mission == "Test IR Generation"
      assert ir_case.metadata.status == "✅ COMPLETE"

      # Verify nodes created
      refute Enum.empty?(ir_case.nodes)

      # Should have session_start and session_end nodes
      assert Enum.any?(ir_case.nodes, &(&1.id == "session_start"))
      assert Enum.any?(ir_case.nodes, &(&1.id == "session_end"))

      # Should have objective node
      assert Enum.any?(ir_case.nodes, &String.starts_with?(&1.id, "objective_"))

      # Should have action nodes
      action_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "action_"))
      assert length(action_nodes) == 3

      # Should have file_change nodes
      file_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "file_"))
      assert length(file_nodes) == 2

      # Should have quality_check nodes
      quality_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "quality_check_"))
      assert length(quality_nodes) == 3

      # Verify edges created
      refute Enum.empty?(ir_case.edges)

      # Edges should connect consecutive nodes
      assert Enum.all?(ir_case.edges, fn edge ->
               is_binary(edge.from) and is_binary(edge.to)
             end)

      # Verify outputs
      refute Enum.empty?(ir_case.outputs)
      assert Enum.all?(ir_case.outputs, &(&1.from == "session_end"))
    end

    test "generates IR.Case from complex session with squads" do
      markdown = """
      # Complex Multi-Agent Session

      **Date**: 2025-11-16
      **Mission**: MULTI-AGENT ORCHESTRATION
      **Agent**: supreme-coordinator
      **Classification**: PRODUCTION READY
      **Status**: ✅ MISSION ACCOMPLISHED

      ## Objectives

      1. Deploy ECHO Squad for quality elimination
      2. Deploy QA Squad for testing
      3. Deploy Performance Squad for validation

      ## Squad Deployments

      - ECHO Squad: alpha-squad-critical-ops
      - QA Squad: qa-testing-specialist
      - Performance Squad: backend-performance-engineer

      ## Decisions

      - Use sequential squad deployment strategy
      - Prioritize quality elimination before testing
      - Validate performance claims with benchmarks

      ## Actions

      1. Deployed ECHO Squad (3 hours)
      2. Deployed QA Squad (3 hours)
      3. Deployed Performance Squad (2 hours)
      4. Created comprehensive documentation

      ## Files Created

      - .claude/session-context/2025-11-16-echo-squad-session.md
      - .claude/session-context/2025-11-16-qa-squad-session.md
      - .claude/session-context/2025-11-16-performance-squad-session.md

      ## Tickets Created

      - PLAT-001: Implement IR generator
      - PLAT-002: Add comprehensive tests

      ## Tickets Completed

      - PLAT-001: IR generator complete

      ## Quality Checks

      - mix compile --warnings-as-errors --force
      - MIX_ENV=test mix compile --warnings-as-errors
      - mix credo --strict
      - mix test --cover

      ## Git Operations

      - git commit -m "feat: Add IR generator for session contexts"
      - git push origin main

      ## Benchmarks

      - Session compression: 10:1 ratio
      - IR generation: <100ms

      ## Test Runs

      - Unit tests: 89 passing
      - Integration tests: 12 passing

      ## Deliverables

      - IR generator implementation
      - Comprehensive test suite
      - Session context documentation
      """

      assert {:ok, ir_case} = IRGenerator.from_markdown(markdown)

      # Verify complex session structure
      assert ir_case.metadata.classification == "PRODUCTION READY"
      assert ir_case.metadata.agent == "supreme-coordinator"

      # Should have multiple objectives
      objective_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "objective_"))
      assert length(objective_nodes) == 3

      # Should have squad deployment nodes
      squad_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "squad_deploy_"))
      assert length(squad_nodes) == 3

      # Should have decision nodes
      decision_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "decision_"))
      assert length(decision_nodes) == 3

      # Should have ticket nodes
      ticket_create_nodes =
        Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "ticket_create_"))

      ticket_complete_nodes =
        Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "ticket_complete_"))

      assert length(ticket_create_nodes) == 2
      assert length(ticket_complete_nodes) == 1

      # Should have git operation nodes
      git_commit_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "git_commit_"))
      git_push_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "git_push_"))

      assert length(git_commit_nodes) == 1
      assert length(git_push_nodes) == 1

      # Should have benchmark nodes
      benchmark_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "benchmark_"))
      assert length(benchmark_nodes) == 2

      # Should have test_run nodes
      test_run_nodes = Enum.filter(ir_case.nodes, &String.starts_with?(&1.id, "test_run_"))
      assert length(test_run_nodes) == 2

      # Verify all nodes have proper IR.Node structure
      Enum.each(ir_case.nodes, fn node ->
        assert is_binary(node.id)
        assert node.kind in [:input, :transform, :side_effect, :decision, :aggregate]
        assert is_binary(node.name)
        assert is_binary(node.op)
        assert is_map(node.params)
        assert is_list(node.inputs)
        assert is_list(node.outputs)
        assert is_map(node.constraints)
        assert is_list(node.tags)
      end)

      # Verify all edges have proper IR.Edge structure
      Enum.each(ir_case.edges, fn edge ->
        assert is_binary(edge.from)
        assert is_binary(edge.to)
        assert is_list(edge.artifacts)
        assert edge.kind in [:data, :control]
      end)
    end

    test "handles missing optional sections gracefully" do
      markdown = """
      # Minimal Session

      **Date**: 2025-11-17

      ## Objective

      Test minimal session
      """

      assert {:ok, ir_case} = IRGenerator.from_markdown(markdown)

      # Should still have session_start and session_end
      assert Enum.any?(ir_case.nodes, &(&1.id == "session_start"))
      assert Enum.any?(ir_case.nodes, &(&1.id == "session_end"))

      # Should have objective
      assert Enum.any?(ir_case.nodes, &String.starts_with?(&1.id, "objective_"))

      # Should have edges connecting them
      refute Enum.empty?(ir_case.edges)
    end

    test "validates generated IR by default" do
      invalid_markdown = """
      # Invalid Session

      This is not valid session markdown with structured sections
      """

      # Should still succeed but with minimal nodes
      assert {:ok, ir_case} = IRGenerator.from_markdown(invalid_markdown)

      # Validation should pass even with minimal structure
      assert :ok == IR.Case.validate(ir_case)
    end

    test "accepts custom case_id option" do
      markdown = """
      # Test Session

      **Date**: 2025-11-17

      ## Objective

      Test custom ID
      """

      assert {:ok, ir_case} = IRGenerator.from_markdown(markdown, case_id: "custom-test-001")
      assert ir_case.case_id == "custom-test-001"
    end

    test "accepts custom pilot_scenario option" do
      markdown = """
      # Test Session

      **Date**: 2025-11-17

      ## Objective

      Test custom scenario
      """

      assert {:ok, ir_case} =
               IRGenerator.from_markdown(markdown, pilot_scenario: "test_scenario_v1")

      assert ir_case.pilot_scenario == "test_scenario_v1"
    end

    test "includes custom tags in metadata" do
      markdown = """
      # Test Session

      **Date**: 2025-11-17

      ## Objective

      Test tags
      """

      assert {:ok, ir_case} =
               IRGenerator.from_markdown(markdown, tags: ["custom:tag", "test:run"])

      assert "custom:tag" in ir_case.metadata.tags
      assert "test:run" in ir_case.metadata.tags
    end
  end

  describe "from_file/2" do
    setup do
      # Create temporary test file
      test_dir = System.tmp_dir!()
      test_file = Path.join(test_dir, "test-session-#{System.unique_integer()}.md")

      markdown = """
      # Test Session File

      **Date**: 2025-11-17
      **Mission**: Test file loading

      ## Objective

      Load session from file

      ## Actions

      1. Created test file
      2. Loaded via from_file/2
      """

      File.write!(test_file, markdown)

      on_exit(fn ->
        File.rm(test_file)
      end)

      {:ok, test_file: test_file}
    end

    test "loads and generates IR from file", %{test_file: test_file} do
      assert {:ok, ir_case} = IRGenerator.from_file(test_file)

      # Source should be set to file path
      assert ir_case.metadata.source == test_file

      # Should have parsed content
      assert ir_case.metadata.mission == "Test file loading"
      assert Enum.any?(ir_case.nodes, &String.starts_with?(&1.id, "objective_"))
    end

    test "returns error for non-existent file" do
      assert {:error, {:file_read_error, :enoent}} =
               IRGenerator.from_file("/non/existent/file.md")
    end
  end

  describe "batch_generate/2" do
    setup do
      # Create multiple temporary test files
      test_dir = System.tmp_dir!()
      unique_id = System.unique_integer()

      files =
        for i <- 1..3 do
          file = Path.join(test_dir, "test-session-#{unique_id}-#{i}.md")

          markdown = """
          # Test Session #{i}

          **Date**: 2025-11-17
          **Mission**: Batch test #{i}

          ## Objective

          Test batch generation

          ## Actions

          1. Action for session #{i}
          """

          File.write!(file, markdown)
          file
        end

      on_exit(fn ->
        Enum.each(files, &File.rm/1)
      end)

      {:ok, test_files: files}
    end

    test "generates IR for multiple files", %{test_files: files} do
      assert {:ok, ir_cases} = IRGenerator.batch_generate(files)

      assert length(ir_cases) == 3

      # Each should be valid IR.Case
      Enum.each(ir_cases, fn ir_case ->
        assert is_struct(ir_case, IR.Case)
        refute Enum.empty?(ir_case.nodes)
        refute Enum.empty?(ir_case.edges)
      end)
    end

    test "returns failures for invalid files" do
      valid_file = hd(test_files = [_ | _])
      invalid_file = "/non/existent/file.md"

      assert {:error, failures} = IRGenerator.batch_generate([valid_file, invalid_file])

      assert length(failures) == 1
      assert {^invalid_file, {:error, {:file_read_error, :enoent}}} = hd(failures)
    end
  end

  describe "IR.Case validation integration" do
    test "generated IR passes IR.Validator checks" do
      markdown = """
      # Validation Test Session

      **Date**: 2025-11-17
      **Mission**: Validate IR structure

      ## Objective

      Ensure generated IR passes validation

      ## Actions

      1. Generate IR
      2. Validate structure
      3. Verify acyclicity

      ## Files Modified

      - apps/test/lib/test.ex

      ## Quality Checks

      - mix compile
      - mix test
      """

      assert {:ok, ir_case} = IRGenerator.from_markdown(markdown)

      # Should pass IR.Validator checks
      assert :ok == IR.Case.validate(ir_case)

      # Verify @enforce_keys are set
      assert is_binary(ir_case.case_id)
      assert is_binary(ir_case.version)
      assert is_binary(ir_case.pilot_scenario)
      assert is_list(ir_case.nodes)
      assert is_list(ir_case.edges)
      assert is_list(ir_case.outputs)
    end

    test "generated graph is acyclic (DAG)" do
      markdown = """
      # DAG Test Session

      **Date**: 2025-11-17

      ## Objective

      Test acyclic graph

      ## Actions

      1. Action A
      2. Action B
      3. Action C
      """

      assert {:ok, ir_case} = IRGenerator.from_markdown(markdown)

      # Validator should confirm acyclicity
      assert :ok == IR.Case.validate(ir_case)

      # Manually verify no cycles
      graph = build_adjacency_list(ir_case.edges)
      assert acyclic?(graph, ir_case.nodes)
    end

    test "all nodes have valid IR.Node structure" do
      markdown = """
      # Node Structure Test

      **Date**: 2025-11-17

      ## Objective

      Validate node structure

      ## Actions

      1. Test action

      ## Decisions

      - Important decision

      ## Files Modified

      - test.ex
      """

      assert {:ok, ir_case} = IRGenerator.from_markdown(markdown)

      # Every node should have @enforce_keys
      Enum.each(ir_case.nodes, fn node ->
        assert is_binary(node.id)
        assert node.kind in [:input, :transform, :side_effect, :decision, :aggregate]
        assert is_binary(node.name)
        assert is_binary(node.op)
        assert is_list(node.inputs)
        assert is_list(node.outputs)
        assert is_map(node.constraints)

        # Constraints should have required keys
        assert is_boolean(node.constraints.required)
        assert is_integer(node.constraints.max_retries)
        assert is_integer(node.constraints.timeout_ms)
      end)
    end

    test "all edges have valid IR.Edge structure" do
      markdown = """
      # Edge Structure Test

      **Date**: 2025-11-17

      ## Objective

      Validate edge structure

      ## Actions

      1. Action 1
      2. Action 2
      3. Action 3
      """

      assert {:ok, ir_case} = IRGenerator.from_markdown(markdown)

      # Every edge should have @enforce_keys
      Enum.each(ir_case.edges, fn edge ->
        assert is_binary(edge.from)
        assert is_binary(edge.to)
        assert is_list(edge.artifacts)
        assert edge.kind in [:data, :control]

        # From and to should reference actual nodes
        assert Enum.any?(ir_case.nodes, &(&1.id == edge.from))
        assert Enum.any?(ir_case.nodes, &(&1.id == edge.to))
      end)
    end
  end

  # Helper Functions

  defp build_adjacency_list(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      Map.update(acc, edge.from, [edge.to], fn tos -> [edge.to | tos] end)
    end)
  end

  defp acyclic?(graph, nodes) do
    # Simplified cycle detection using DFS
    visited = MapSet.new()
    rec_stack = MapSet.new()

    Enum.all?(nodes, fn node ->
      !has_cycle?(node.id, graph, visited, rec_stack)
    end)
  end

  defp has_cycle?(node_id, graph, visited, rec_stack) do
    cond do
      MapSet.member?(rec_stack, node_id) ->
        true

      MapSet.member?(visited, node_id) ->
        false

      true ->
        visited = MapSet.put(visited, node_id)
        rec_stack = MapSet.put(rec_stack, node_id)

        neighbors = Map.get(graph, node_id, [])

        has_cycle =
          Enum.any?(neighbors, fn neighbor ->
            has_cycle?(neighbor, graph, visited, rec_stack)
          end)

        rec_stack = MapSet.delete(rec_stack, node_id)

        has_cycle
    end
  end
end
