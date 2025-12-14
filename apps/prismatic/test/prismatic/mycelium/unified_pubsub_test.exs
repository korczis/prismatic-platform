defmodule Prismatic.Mycelium.UnifiedPubSubTest do
  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.UnifiedPubSub

  describe "build_topic/2" do
    test "builds topic with atom subcategory" do
      assert UnifiedPubSub.build_topic(:signals, :assembly_call) ==
               "mycelium:signals:assembly_call"
    end

    test "builds topic with string subcategory" do
      assert UnifiedPubSub.build_topic(:agents, "email-osint") == "mycelium:agents:email-osint"
    end

    test "builds wildcard topic for :all" do
      assert UnifiedPubSub.build_topic(:mcp, :all) == "mycelium:mcp:*"
    end

    test "builds topic for various categories" do
      assert UnifiedPubSub.build_topic(:ir, :investigation_init) ==
               "mycelium:ir:investigation_init"

      assert UnifiedPubSub.build_topic(:devcode, :worker_available) ==
               "mycelium:devcode:worker_available"

      assert UnifiedPubSub.build_topic(:societies, "society-123") ==
               "mycelium:societies:society-123"
    end
  end

  describe "parse_topic/1" do
    test "parses valid unified topic with atom subcategory" do
      assert {:ok, {:signals, :assembly_call}} =
               UnifiedPubSub.parse_topic("mycelium:signals:assembly_call")
    end

    test "parses valid unified topic with string subcategory" do
      assert {:ok, {:agents, "email-osint"}} =
               UnifiedPubSub.parse_topic("mycelium:agents:email-osint")
    end

    test "parses wildcard topic" do
      assert {:ok, {:mcp, :all}} = UnifiedPubSub.parse_topic("mycelium:mcp:*")
    end

    test "returns error for invalid topic" do
      assert {:error, :invalid_topic} = UnifiedPubSub.parse_topic("invalid_topic")
      assert {:error, :invalid_topic} = UnifiedPubSub.parse_topic("agents:registered")
    end

    test "returns error for non-existent category" do
      assert {:error, :invalid_topic} = UnifiedPubSub.parse_topic("mycelium:nonexistent:foo")
    end
  end

  describe "list_categories/0" do
    test "returns all topic categories" do
      categories = UnifiedPubSub.list_categories()

      assert :signals in categories
      assert :agents in categories
      assert :mcp in categories
      assert :ir in categories
      assert :devcode in categories
      assert :societies in categories
      assert :blackboard in categories
      assert :investigations in categories
    end

    test "returns non-empty list" do
      assert length(UnifiedPubSub.list_categories()) > 0
    end
  end

  describe "list_subcategories/1" do
    test "returns signal subcategories" do
      subcategories = UnifiedPubSub.list_subcategories(:signals)

      assert :nutrient_abundant in subcategories
      assert :assembly_call in subcategories
      assert :network_stress in subcategories
    end

    test "returns agent event subcategories" do
      subcategories = UnifiedPubSub.list_subcategories(:agents)

      assert :registered in subcategories
      assert :claimed in subcategories
      assert :released in subcategories
    end

    test "returns MCP subcategories" do
      subcategories = UnifiedPubSub.list_subcategories(:mcp)

      assert :epistemic_init in subcategories
      assert :pattern_discovery in subcategories
      assert :emergency_stop in subcategories
    end

    test "returns empty list for unknown category" do
      assert UnifiedPubSub.list_subcategories(:unknown) == []
    end
  end

  describe "valid_category?/1" do
    test "returns true for valid categories" do
      assert UnifiedPubSub.valid_category?(:signals)
      assert UnifiedPubSub.valid_category?(:agents)
      assert UnifiedPubSub.valid_category?(:mcp)
    end

    test "returns false for invalid categories" do
      refute UnifiedPubSub.valid_category?(:invalid)
      refute UnifiedPubSub.valid_category?(:foo)
    end
  end

  describe "legacy_topic_mapping/0" do
    test "returns a non-empty map" do
      mapping = UnifiedPubSub.legacy_topic_mapping()
      assert is_map(mapping)
      assert map_size(mapping) > 0
    end

    test "contains expected legacy topics" do
      mapping = UnifiedPubSub.legacy_topic_mapping()

      assert Map.has_key?(mapping, "agents")
      assert Map.has_key?(mapping, "mcp:events")
      assert Map.has_key?(mapping, "societies")
    end

    test "maps to tuples of {category, subcategory}" do
      mapping = UnifiedPubSub.legacy_topic_mapping()

      assert {:agents, :all} = Map.get(mapping, "agents")
      assert {:mcp, :events} = Map.get(mapping, "mcp:events")
      assert {:societies, :all} = Map.get(mapping, "societies")
    end
  end

  describe "subscribe/2 and unsubscribe/2" do
    test "subscribe returns :ok" do
      assert :ok = UnifiedPubSub.subscribe(:signals, :assembly_call)
      # Cleanup
      UnifiedPubSub.unsubscribe(:signals, :assembly_call)
    end

    test "subscribe with default subcategory" do
      assert :ok = UnifiedPubSub.subscribe(:signals)
      UnifiedPubSub.unsubscribe(:signals)
    end

    test "unsubscribe returns :ok" do
      UnifiedPubSub.subscribe(:agents, :registered)
      assert :ok = UnifiedPubSub.unsubscribe(:agents, :registered)
    end
  end

  describe "broadcast/3" do
    setup do
      topic_category = :signals
      topic_subcategory = :"test_#{System.unique_integer([:positive])}"
      UnifiedPubSub.subscribe(topic_category, topic_subcategory)

      on_exit(fn ->
        UnifiedPubSub.unsubscribe(topic_category, topic_subcategory)
      end)

      {:ok, category: topic_category, subcategory: topic_subcategory}
    end

    test "broadcasts message to subscribers", %{category: category, subcategory: subcategory} do
      message = %{test: "message", value: 42}

      assert :ok = UnifiedPubSub.broadcast(category, subcategory, message)

      assert_receive %{
        __unified_pubsub__: true,
        category: ^category,
        subcategory: ^subcategory,
        payload: ^message
      }
    end

    test "includes timestamp in wrapped message", %{category: category, subcategory: subcategory} do
      UnifiedPubSub.broadcast(category, subcategory, :test)

      assert_receive %{
        __unified_pubsub__: true,
        timestamp: timestamp
      }

      assert %DateTime{} = timestamp
    end

    test "includes source node in wrapped message", %{
      category: category,
      subcategory: subcategory
    } do
      UnifiedPubSub.broadcast(category, subcategory, :test)

      assert_receive %{
        __unified_pubsub__: true,
        source: source
      }

      assert is_atom(source)
    end
  end

  describe "direct_broadcast/3" do
    setup do
      topic_category = :agents
      topic_subcategory = :"direct_test_#{System.unique_integer([:positive])}"
      UnifiedPubSub.subscribe(topic_category, topic_subcategory)

      on_exit(fn ->
        UnifiedPubSub.unsubscribe(topic_category, topic_subcategory)
      end)

      {:ok, category: topic_category, subcategory: topic_subcategory}
    end

    test "broadcasts without routing to components", %{
      category: category,
      subcategory: subcategory
    } do
      message = %{direct: true}

      assert :ok = UnifiedPubSub.direct_broadcast(category, subcategory, message)

      assert_receive %{
        __unified_pubsub__: true,
        payload: ^message
      }
    end
  end
end

defmodule Prismatic.Mycelium.UnifiedPubSub.MigrationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.UnifiedPubSub.Migration

  describe "audit_codebase/0" do
    test "returns audit report with expected keys" do
      {:ok, report} = Migration.audit_codebase()

      assert Map.has_key?(report, :legacy_topics)
      assert Map.has_key?(report, :migration_mappings)
      assert Map.has_key?(report, :summary)
      assert Map.has_key?(report, :total_legacy_count)
    end

    test "migration mappings map legacy to unified topics" do
      {:ok, report} = Migration.audit_codebase()

      assert is_map(report.migration_mappings)

      Enum.each(report.migration_mappings, fn {legacy, unified} ->
        assert is_binary(legacy)
        assert String.starts_with?(unified, "mycelium:")
      end)
    end
  end

  describe "generate_migration_plan/0" do
    test "returns plan with phases" do
      {:ok, plan} = Migration.generate_migration_plan()

      assert Map.has_key?(plan, :phases)
      assert is_list(plan.phases)
      assert !Enum.empty?(plan.phases)
    end

    test "includes risk assessment" do
      {:ok, plan} = Migration.generate_migration_plan()

      assert Map.has_key?(plan, :risk_assessment)
      assert Map.has_key?(plan.risk_assessment, :level)
      assert Map.has_key?(plan.risk_assessment, :risks)
      assert Map.has_key?(plan.risk_assessment, :mitigations)
    end

    test "includes rollback strategy" do
      {:ok, plan} = Migration.generate_migration_plan()

      assert Map.has_key?(plan, :rollback_strategy)
      assert Map.has_key?(plan.rollback_strategy, :steps)
    end
  end

  describe "dual_write mode" do
    test "enable_dual_write returns :ok" do
      assert :ok = Migration.enable_dual_write()
      assert Migration.dual_write_enabled?()

      # Cleanup
      Migration.disable_dual_write()
    end

    test "disable_dual_write returns :ok" do
      Migration.enable_dual_write()
      assert :ok = Migration.disable_dual_write()
      refute Migration.dual_write_enabled?()
    end

    test "dual_write_enabled? returns false by default" do
      # Ensure clean state
      Migration.disable_dual_write()
      refute Migration.dual_write_enabled?()
    end
  end

  describe "get_unified_topic/1" do
    test "returns unified topic for known legacy topic" do
      assert {:ok, unified} = Migration.get_unified_topic("agents")
      assert String.starts_with?(unified, "mycelium:agents:")
    end

    test "returns unified topic for MCP legacy topic" do
      assert {:ok, unified} = Migration.get_unified_topic("mcp:events")
      assert unified == "mycelium:mcp:events"
    end

    test "returns error for unknown topic" do
      assert {:error, :no_mapping} = Migration.get_unified_topic("completely_unknown_topic")
    end
  end

  describe "get_legacy_topic/1" do
    test "returns legacy topic for known unified topic" do
      # Use "mycelium:mcp:events" which has a direct mapping
      assert {:ok, legacy} = Migration.get_legacy_topic("mycelium:mcp:events")
      assert legacy == "mcp:events"
    end

    test "returns error for unknown unified topic" do
      assert {:error, :no_mapping} = Migration.get_legacy_topic("mycelium:unknown:topic")
    end

    test "returns error for invalid unified topic format" do
      assert {:error, :invalid_unified_topic} = Migration.get_legacy_topic("not_mycelium_format")
    end
  end

  describe "verify_migration/0" do
    test "returns migration status" do
      {:ok, status} = Migration.verify_migration()

      assert Map.has_key?(status, :total_legacy_topics)
      assert Map.has_key?(status, :dual_write_enabled)
      assert Map.has_key?(status, :categories_available)
      assert Map.has_key?(status, :recommendations)
    end
  end

  describe "generate_code_examples/0" do
    test "returns code examples map" do
      examples = Migration.generate_code_examples()

      assert Map.has_key?(examples, :subscribe_migration)
      assert Map.has_key?(examples, :broadcast_migration)
      assert Map.has_key?(examples, :handler_migration)
    end

    test "examples contain before and after code" do
      examples = Migration.generate_code_examples()

      Enum.each(examples, fn {_key, example} ->
        assert Map.has_key?(example, :before)
        assert Map.has_key?(example, :after)
        assert is_binary(example.before)
        assert is_binary(example.after)
      end)
    end
  end
end
