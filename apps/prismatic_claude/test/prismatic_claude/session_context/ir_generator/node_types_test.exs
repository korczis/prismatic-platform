defmodule PrismaticClaude.SessionContext.IRGenerator.NodeTypesTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.IRGenerator.NodeTypes

  @moduletag :session_ir

  describe "to_ir_kind/1" do
    test "maps session node types to IR.Node kinds" do
      assert NodeTypes.to_ir_kind(:session_start) == :input
      assert NodeTypes.to_ir_kind(:session_end) == :input
      assert NodeTypes.to_ir_kind(:objective) == :input
      assert NodeTypes.to_ir_kind(:action) == :transform
      assert NodeTypes.to_ir_kind(:decision) == :decision
      assert NodeTypes.to_ir_kind(:file_change) == :transform
      assert NodeTypes.to_ir_kind(:ticket_create) == :side_effect
      assert NodeTypes.to_ir_kind(:ticket_complete) == :side_effect
      assert NodeTypes.to_ir_kind(:quality_check) == :transform
      assert NodeTypes.to_ir_kind(:git_commit) == :side_effect
      assert NodeTypes.to_ir_kind(:git_push) == :side_effect
      assert NodeTypes.to_ir_kind(:squad_deploy) == :aggregate
      assert NodeTypes.to_ir_kind(:benchmark) == :transform
      assert NodeTypes.to_ir_kind(:test_run) == :transform
    end

    test "all node types map to valid IR kinds" do
      valid_kinds = [:input, :transform, :side_effect, :decision, :aggregate]

      Enum.each(NodeTypes.all(), fn node_type ->
        ir_kind = NodeTypes.to_ir_kind(node_type)
        assert ir_kind in valid_kinds
      end)
    end
  end

  describe "to_operation/1" do
    test "generates operation names from node types" do
      assert NodeTypes.to_operation(:session_start) == "session_context.session_start"
      assert NodeTypes.to_operation(:file_change) == "session_context.file_change"
      assert NodeTypes.to_operation(:git_commit) == "session_context.git_commit"
      assert NodeTypes.to_operation(:squad_deploy) == "session_context.squad_deploy"
    end

    test "all operations have session_context prefix" do
      Enum.each(NodeTypes.all(), fn node_type ->
        operation = NodeTypes.to_operation(node_type)
        assert String.starts_with?(operation, "session_context.")
      end)
    end
  end

  describe "default_constraints/1" do
    test "returns constraints map for each node type" do
      constraints = NodeTypes.default_constraints(:session_start)

      assert is_map(constraints)
      assert is_boolean(constraints.required)
      assert is_integer(constraints.max_retries)
      assert is_integer(constraints.timeout_ms)
      assert is_boolean(constraints.idempotent)
    end

    test "session_start has strict constraints" do
      constraints = NodeTypes.default_constraints(:session_start)

      assert constraints.required == true
      assert constraints.max_retries == 0
      assert constraints.timeout_ms == 1000
      assert constraints.idempotent == true
    end

    test "git_push has relaxed constraints" do
      constraints = NodeTypes.default_constraints(:git_push)

      assert constraints.required == false
      assert constraints.max_retries == 3
      assert constraints.timeout_ms == 30_000
      assert constraints.idempotent == false
    end

    test "quality_check has longer timeout" do
      constraints = NodeTypes.default_constraints(:quality_check)

      assert constraints.timeout_ms == 60_000
      assert constraints.max_retries == 1
    end

    test "all node types have valid constraints" do
      Enum.each(NodeTypes.all(), fn node_type ->
        constraints = NodeTypes.default_constraints(node_type)

        assert is_map(constraints)
        assert is_boolean(constraints.required)
        assert is_integer(constraints.max_retries) and constraints.max_retries >= 0
        assert is_integer(constraints.timeout_ms) and constraints.timeout_ms > 0
      end)
    end
  end

  describe "default_tags/1" do
    test "returns tags list for each node type" do
      tags = NodeTypes.default_tags(:session_start)

      assert is_list(tags)
      assert length(tags) > 0
      assert Enum.all?(tags, &is_binary/1)
    end

    test "all tags include session:context" do
      Enum.each(NodeTypes.all(), fn node_type ->
        tags = NodeTypes.default_tags(node_type)
        assert "session:context" in tags
      end)
    end

    test "git operations have git tags" do
      assert "git:commit" in NodeTypes.default_tags(:git_commit)
      assert "git:push" in NodeTypes.default_tags(:git_push)
    end

    test "side effects are tagged appropriately" do
      assert "side_effect:vcs" in NodeTypes.default_tags(:git_commit)
      assert "side_effect:todo" in NodeTypes.default_tags(:ticket_create)
    end

    test "multi-agent operations have squad tags" do
      assert "multi_agent:squad" in NodeTypes.default_tags(:squad_deploy)
    end
  end

  describe "source_node?/1" do
    test "identifies source nodes correctly" do
      assert NodeTypes.source_node?(:session_start) == true
      assert NodeTypes.source_node?(:objective) == true
      assert NodeTypes.source_node?(:action) == false
      assert NodeTypes.source_node?(:file_change) == false
      assert NodeTypes.source_node?(:session_end) == false
    end

    test "only session_start and objective are sources" do
      sources = Enum.filter(NodeTypes.all(), &NodeTypes.source_node?/1)
      assert :session_start in sources
      assert :objective in sources
      assert length(sources) == 2
    end
  end

  describe "sink_node?/1" do
    test "identifies sink nodes correctly" do
      assert NodeTypes.sink_node?(:session_end) == true
      assert NodeTypes.sink_node?(:git_push) == true
      assert NodeTypes.sink_node?(:session_start) == false
      assert NodeTypes.sink_node?(:action) == false
    end

    test "session_end and git_push are sinks" do
      sinks = Enum.filter(NodeTypes.all(), &NodeTypes.sink_node?/1)
      assert :session_end in sinks
      assert :git_push in sinks
      assert length(sinks) == 2
    end
  end

  describe "all/0" do
    test "returns complete list of node types" do
      all_types = NodeTypes.all()

      assert is_list(all_types)
      assert length(all_types) == 14

      # Verify all expected types
      assert :session_start in all_types
      assert :session_end in all_types
      assert :objective in all_types
      assert :action in all_types
      assert :decision in all_types
      assert :file_change in all_types
      assert :ticket_create in all_types
      assert :ticket_complete in all_types
      assert :quality_check in all_types
      assert :git_commit in all_types
      assert :git_push in all_types
      assert :squad_deploy in all_types
      assert :benchmark in all_types
      assert :test_run in all_types
    end

    test "all types are atoms" do
      Enum.each(NodeTypes.all(), fn node_type ->
        assert is_atom(node_type)
      end)
    end
  end

  describe "consistency checks" do
    test "all node types have complete configuration" do
      Enum.each(NodeTypes.all(), fn node_type ->
        # Should have IR kind mapping
        assert NodeTypes.to_ir_kind(node_type) in [
                 :input,
                 :transform,
                 :side_effect,
                 :decision,
                 :aggregate
               ]

        # Should have operation name
        assert is_binary(NodeTypes.to_operation(node_type))

        # Should have constraints
        constraints = NodeTypes.default_constraints(node_type)
        assert is_map(constraints)
        assert Map.has_key?(constraints, :required)
        assert Map.has_key?(constraints, :max_retries)
        assert Map.has_key?(constraints, :timeout_ms)

        # Should have tags
        tags = NodeTypes.default_tags(node_type)
        assert is_list(tags)
        assert length(tags) > 0

        # Should have source/sink classification
        assert is_boolean(NodeTypes.source_node?(node_type))
        assert is_boolean(NodeTypes.sink_node?(node_type))
      end)
    end
  end
end
