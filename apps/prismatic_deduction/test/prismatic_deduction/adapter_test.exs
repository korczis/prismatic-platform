defmodule PrismaticDeduction.AdapterTest do
  @moduledoc """
  Comprehensive test suite for PrismaticDeduction.Adapter module.

  Covers:
  - Main conversion function with adapter delegation
  - Adapter registration and retrieval (process dictionary)
  - __using__/1 macro default behavior implementations
  - Edge cases: unregistered adapters, invalid data, error paths
  - Batch conversion functionality
  - Integration with Graph/Claim/Relation types
  """

  use ExUnit.Case, async: true

  alias PrismaticDeduction.{Adapter, Claim, Graph, Relation}

  # ============================================================================
  # Test Adapters
  # ============================================================================

  defmodule SimpleTestAdapter do
    @moduledoc "Simple test adapter for basic validation scenarios."
    use PrismaticDeduction.Adapter

    @impl true
    def to_claim(%{id: id, subject: subject, predicate: predicate, object: object} = data) do
      confidence = Map.get(data, :confidence, 1.0)
      scope = Map.get(data, :scope, :global)

      Claim.new(%{
        id: id,
        subject: subject,
        predicate: predicate,
        object: object,
        confidence: confidence,
        scope: scope
      })
    end

    def to_claim(_invalid), do: {:error, :missing_required_fields}

    @impl true
    def to_relations(%{relations: relations}, _graph) when is_list(relations) do
      Enum.map(relations, fn rel ->
        {:ok, relation} =
          Relation.new(%{
            from_id: rel.from_id,
            to_id: rel.to_id,
            type: rel.type,
            weight: Map.get(rel, :weight, 1.0)
          })

        relation
      end)
    end

    def to_relations(_data, _graph), do: []
  end

  defmodule ComplexTestAdapter do
    @moduledoc "Complex test adapter for real-world scenarios."
    use PrismaticDeduction.Adapter

    @impl true
    def to_claim(%{entity: entity, property: property, value: value} = data) do
      id = Map.get(data, :id, "auto_#{:erlang.unique_integer([:positive])}")
      confidence = Map.get(data, :confidence, 0.8)

      Claim.new(%{
        id: id,
        subject: entity,
        predicate: property,
        object: value,
        confidence: confidence
      })
    end

    def to_claim(_invalid), do: {:error, :invalid_entity_format}

    @impl true
    def to_relations(%{dependencies: deps} = data, graph) when is_list(deps) do
      source_id = Map.get(data, :id)

      deps
      |> Enum.filter(fn dep ->
        Graph.has_claim?(graph, dep.target_id)
      end)
      |> Enum.map(fn dep ->
        {:ok, relation} =
          Relation.new(%{
            from_id: source_id,
            to_id: dep.target_id,
            type: Map.get(dep, :type, :requires),
            weight: Map.get(dep, :strength, 1.0)
          })

        relation
      end)
    end

    def to_relations(_data, _graph), do: []

    @impl true
    def validate_config(%{api_key: key}) when is_binary(key) and byte_size(key) > 0, do: :ok
    def validate_config(%{api_key: _}), do: {:error, :invalid_api_key}
    def validate_config(_), do: {:error, :missing_api_key}

    @impl true
    def adapter_info do
      %{
        name: __MODULE__,
        version: "2.0.0",
        supported_formats: [:entity_format, :legacy_format],
        capabilities: [:batch_conversion, :dependency_extraction, :validation]
      }
    end
  end

  defmodule FailingTestAdapter do
    @moduledoc "Adapter that always fails for error testing."
    use PrismaticDeduction.Adapter

    @impl true
    def to_claim(_data), do: {:error, :conversion_failed}

    @impl true
    def to_relations(_data, _graph), do: []
  end

  defmodule PartialFailAdapter do
    @moduledoc "Adapter that fails on specific items for batch testing."
    use PrismaticDeduction.Adapter

    @impl true
    def to_claim(%{id: id, should_fail: true}), do: {:error, {:item_failed, id}}

    def to_claim(%{id: id, subject: subject, predicate: predicate, object: object}) do
      Claim.new(%{
        id: id,
        subject: subject,
        predicate: predicate,
        object: object
      })
    end

    def to_claim(_), do: {:error, :invalid_format}

    @impl true
    def to_relations(_data, _graph), do: []
  end

  defmodule InvalidRelationAdapter do
    @moduledoc "Adapter that generates relations referencing non-existent claims."
    use PrismaticDeduction.Adapter

    @impl true
    def to_claim(%{id: id, subject: subject, predicate: predicate, object: object}) do
      Claim.new(%{
        id: id,
        subject: subject,
        predicate: predicate,
        object: object
      })
    end

    def to_claim(_), do: {:error, :invalid_format}

    @impl true
    def to_relations(%{id: id, invalid_relations: targets}, _graph) when is_list(targets) do
      # Intentionally create relations to non-existent claims
      # This will trigger the error path in batch_convert and convert
      Enum.map(targets, fn target_id ->
        # Create a relation struct directly (bypassing validation that would fail)
        %Relation{
          from_id: id,
          to_id: target_id,
          type: :implies,
          weight: 1.0,
          meta: %{}
        }
      end)
    end

    def to_relations(_data, _graph), do: []
  end

  defmodule RelationGeneratingAdapter do
    @moduledoc "Adapter that generates relations between claims."
    use PrismaticDeduction.Adapter

    @impl true
    def to_claim(%{id: id, subject: subject, predicate: predicate, object: object}) do
      Claim.new(%{
        id: id,
        subject: subject,
        predicate: predicate,
        object: object
      })
    end

    def to_claim(_), do: {:error, :invalid_format}

    @impl true
    def to_relations(%{id: id, implies: target_ids}, graph) when is_list(target_ids) do
      target_ids
      |> Enum.filter(&Graph.has_claim?(graph, &1))
      |> Enum.map(fn target_id ->
        {:ok, relation} =
          Relation.new(%{
            from_id: id,
            to_id: target_id,
            type: :implies,
            weight: 0.9
          })

        relation
      end)
    end

    def to_relations(_data, _graph), do: []
  end

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  setup do
    # Clear adapter registry before each test
    Process.get()
    |> Enum.filter(fn
      {{:adapter_registry, _}, _} -> true
      _ -> false
    end)
    |> Enum.each(fn {{:adapter_registry, name}, _} ->
      Process.delete({:adapter_registry, name})
    end)

    # Create test data
    {:ok, claim1} = Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
    {:ok, claim2} = Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})
    {:ok, claim3} = Claim.new(%{id: "c3", subject: :carol, predicate: :age, object: 35})

    graph =
      Graph.new()
      |> Graph.put_claim(claim1)
      |> Graph.put_claim(claim2)
      |> Graph.put_claim(claim3)

    %{
      empty_graph: Graph.new(),
      graph: graph,
      claims: [claim1, claim2, claim3]
    }
  end

  # ============================================================================
  # convert/3 Tests
  # ============================================================================

  describe "convert/3" do
    test "successfully converts valid data with simple adapter", %{empty_graph: graph} do
      data = %{
        id: "new_claim",
        subject: :test_subject,
        predicate: :test_predicate,
        object: "test_value"
      }

      assert {:ok, {updated_graph, relations}} =
               Adapter.convert(SimpleTestAdapter, data, graph)

      assert Graph.has_claim?(updated_graph, "new_claim")
      assert {:ok, claim} = Graph.get_claim(updated_graph, "new_claim")
      assert claim.subject == :test_subject
      assert claim.predicate == :test_predicate
      assert claim.object == "test_value"
      assert relations == []
    end

    test "successfully converts data with relations", %{empty_graph: empty_graph} do
      # First add a target claim
      {:ok, target_claim} =
        Claim.new(%{id: "target", subject: :target, predicate: :exists, object: true})

      graph = Graph.put_claim(empty_graph, target_claim)

      data = %{
        id: "source",
        subject: :source,
        predicate: :points_to,
        object: :target,
        relations: [
          %{from_id: "source", to_id: "target", type: :implies}
        ]
      }

      assert {:ok, {updated_graph, relations}} =
               Adapter.convert(SimpleTestAdapter, data, graph)

      assert Graph.has_claim?(updated_graph, "source")
      assert length(relations) == 1
      assert hd(relations).from_id == "source"
      assert hd(relations).to_id == "target"
      assert hd(relations).type == :implies
    end

    test "handles conversion error gracefully", %{empty_graph: graph} do
      invalid_data = %{invalid: "data"}

      assert {:error, :missing_required_fields} =
               Adapter.convert(SimpleTestAdapter, invalid_data, graph)
    end

    test "failing adapter returns error", %{empty_graph: graph} do
      data = %{any: "data"}

      assert {:error, :conversion_failed} =
               Adapter.convert(FailingTestAdapter, data, graph)
    end

    test "converts with complex adapter entity format", %{empty_graph: graph} do
      data = %{
        id: "entity_1",
        entity: :user,
        property: :status,
        value: :active,
        confidence: 0.95
      }

      assert {:ok, {updated_graph, _relations}} =
               Adapter.convert(ComplexTestAdapter, data, graph)

      assert Graph.has_claim?(updated_graph, "entity_1")
      {:ok, claim} = Graph.get_claim(updated_graph, "entity_1")
      assert claim.confidence == 0.95
    end

    test "handles relations with missing target claims", %{empty_graph: graph} do
      data = %{
        id: "orphan",
        subject: :orphan,
        predicate: :alone,
        object: true,
        implies: ["nonexistent_1", "nonexistent_2"]
      }

      assert {:ok, {updated_graph, relations}} =
               Adapter.convert(RelationGeneratingAdapter, data, graph)

      assert Graph.has_claim?(updated_graph, "orphan")
      # No relations created because targets don't exist
      assert relations == []
    end

    test "creates relations only for existing target claims", %{graph: graph} do
      data = %{
        id: "connector",
        subject: :connector,
        predicate: :connects,
        object: true,
        implies: ["c1", "c2", "nonexistent"]
      }

      assert {:ok, {updated_graph, relations}} =
               Adapter.convert(RelationGeneratingAdapter, data, graph)

      assert Graph.has_claim?(updated_graph, "connector")
      # Only 2 relations created (c1 and c2 exist, nonexistent doesn't)
      assert length(relations) == 2
      assert Enum.all?(relations, fn r -> r.to_id in ["c1", "c2"] end)
    end

    test "handles invalid relation gracefully", %{empty_graph: empty_graph} do
      # Create a scenario where relation creation might fail
      {:ok, claim} =
        Claim.new(%{id: "single", subject: :single, predicate: :alone, object: true})

      graph = Graph.put_claim(empty_graph, claim)

      data = %{
        id: "self_ref",
        subject: :test,
        predicate: :test,
        object: true,
        # This would create a self-referential relation if to_id matched from_id
        relations: []
      }

      assert {:ok, {_updated_graph, _relations}} =
               Adapter.convert(SimpleTestAdapter, data, graph)
    end

    test "handles relations to non-existent claims gracefully", %{empty_graph: graph} do
      data = %{
        id: "source_claim",
        subject: :source,
        predicate: :points,
        object: :nowhere,
        invalid_relations: ["nonexistent_target_1", "nonexistent_target_2"]
      }

      # This should succeed but skip the invalid relations
      assert {:ok, {updated_graph, relations}} =
               Adapter.convert(InvalidRelationAdapter, data, graph)

      # Claim was added
      assert Graph.has_claim?(updated_graph, "source_claim")
      # Relations were generated but not added to graph (they reference non-existent claims)
      assert length(relations) == 2
      # Graph has no relations (they failed to add)
      assert Graph.relation_count(updated_graph) == 0
    end
  end

  # ============================================================================
  # register_adapter/2 Tests
  # ============================================================================

  describe "register_adapter/2" do
    test "registers adapter successfully" do
      assert :ok = Adapter.register_adapter(:simple, SimpleTestAdapter)
      assert {:ok, SimpleTestAdapter} = Adapter.get_adapter(:simple)
    end

    test "registers multiple adapters" do
      assert :ok = Adapter.register_adapter(:simple, SimpleTestAdapter)
      assert :ok = Adapter.register_adapter(:complex, ComplexTestAdapter)
      assert :ok = Adapter.register_adapter(:failing, FailingTestAdapter)

      assert {:ok, SimpleTestAdapter} = Adapter.get_adapter(:simple)
      assert {:ok, ComplexTestAdapter} = Adapter.get_adapter(:complex)
      assert {:ok, FailingTestAdapter} = Adapter.get_adapter(:failing)
    end

    test "overwrites existing adapter with same name" do
      assert :ok = Adapter.register_adapter(:test, SimpleTestAdapter)
      assert {:ok, SimpleTestAdapter} = Adapter.get_adapter(:test)

      assert :ok = Adapter.register_adapter(:test, ComplexTestAdapter)
      assert {:ok, ComplexTestAdapter} = Adapter.get_adapter(:test)
    end

    test "accepts atom adapter names" do
      assert :ok = Adapter.register_adapter(:my_adapter, SimpleTestAdapter)
      assert {:ok, SimpleTestAdapter} = Adapter.get_adapter(:my_adapter)
    end
  end

  # ============================================================================
  # get_adapter/1 Tests
  # ============================================================================

  describe "get_adapter/1" do
    test "returns registered adapter" do
      Adapter.register_adapter(:registered, SimpleTestAdapter)
      assert {:ok, SimpleTestAdapter} = Adapter.get_adapter(:registered)
    end

    test "returns error for unregistered adapter" do
      assert {:error, :not_found} = Adapter.get_adapter(:nonexistent)
    end

    test "returns error for never registered adapter" do
      assert {:error, :not_found} = Adapter.get_adapter(:never_registered)
    end
  end

  # ============================================================================
  # list_adapters/0 Tests
  # ============================================================================

  describe "list_adapters/0" do
    test "returns empty list when no adapters registered" do
      assert Adapter.list_adapters() == []
    end

    test "returns all registered adapter names" do
      Adapter.register_adapter(:adapter_a, SimpleTestAdapter)
      Adapter.register_adapter(:adapter_b, ComplexTestAdapter)
      Adapter.register_adapter(:adapter_c, FailingTestAdapter)

      adapters = Adapter.list_adapters()
      assert length(adapters) == 3
      assert :adapter_a in adapters
      assert :adapter_b in adapters
      assert :adapter_c in adapters
    end

    test "returns adapter names after overwrite" do
      Adapter.register_adapter(:same, SimpleTestAdapter)
      Adapter.register_adapter(:same, ComplexTestAdapter)

      adapters = Adapter.list_adapters()
      assert length(adapters) == 1
      assert :same in adapters
    end
  end

  # ============================================================================
  # __using__/1 Macro Default Implementations Tests
  # ============================================================================

  describe "__using__/1 macro - batch_convert/2 default" do
    test "batch converts multiple valid items", %{empty_graph: graph} do
      items = [
        %{id: "b1", subject: :alice, predicate: :name, object: "Alice"},
        %{id: "b2", subject: :bob, predicate: :name, object: "Bob"},
        %{id: "b3", subject: :carol, predicate: :name, object: "Carol"}
      ]

      assert {:ok, {updated_graph, relations}} = SimpleTestAdapter.batch_convert(items, graph)

      assert Graph.claim_count(updated_graph) == 3
      assert Graph.has_claim?(updated_graph, "b1")
      assert Graph.has_claim?(updated_graph, "b2")
      assert Graph.has_claim?(updated_graph, "b3")
      assert relations == []
    end

    test "skips invalid items in batch processing", %{empty_graph: graph} do
      items = [
        %{id: "valid1", subject: :a, predicate: :p, object: 1},
        %{invalid: "data"},
        %{id: "valid2", subject: :b, predicate: :q, object: 2},
        %{also: "invalid"},
        %{id: "valid3", subject: :c, predicate: :r, object: 3}
      ]

      assert {:ok, {updated_graph, _relations}} = SimpleTestAdapter.batch_convert(items, graph)

      # Only valid items should be added
      assert Graph.claim_count(updated_graph) == 3
      assert Graph.has_claim?(updated_graph, "valid1")
      assert Graph.has_claim?(updated_graph, "valid2")
      assert Graph.has_claim?(updated_graph, "valid3")
    end

    test "batch convert with partial failures", %{empty_graph: graph} do
      items = [
        %{id: "ok1", subject: :a, predicate: :p, object: 1},
        %{id: "fail1", subject: :b, predicate: :q, object: 2, should_fail: true},
        %{id: "ok2", subject: :c, predicate: :r, object: 3},
        %{id: "fail2", subject: :d, predicate: :s, object: 4, should_fail: true},
        %{id: "ok3", subject: :e, predicate: :t, object: 5}
      ]

      assert {:ok, {updated_graph, _relations}} = PartialFailAdapter.batch_convert(items, graph)

      # Only non-failing items should be added
      assert Graph.claim_count(updated_graph) == 3
      assert Graph.has_claim?(updated_graph, "ok1")
      assert Graph.has_claim?(updated_graph, "ok2")
      assert Graph.has_claim?(updated_graph, "ok3")
      refute Graph.has_claim?(updated_graph, "fail1")
      refute Graph.has_claim?(updated_graph, "fail2")
    end

    test "batch convert with relations between items", %{empty_graph: graph} do
      # First item (no relations, target doesn't exist yet)
      # Second item creates relation to first
      items = [
        %{id: "first", subject: :first, predicate: :order, object: 1, implies: []},
        %{id: "second", subject: :second, predicate: :order, object: 2, implies: ["first"]}
      ]

      assert {:ok, {updated_graph, relations}} =
               RelationGeneratingAdapter.batch_convert(items, graph)

      assert Graph.claim_count(updated_graph) == 2
      # One relation from second to first
      assert length(relations) == 1
      assert hd(relations).from_id == "second"
      assert hd(relations).to_id == "first"
    end

    test "batch convert empty list", %{empty_graph: graph} do
      assert {:ok, {updated_graph, relations}} = SimpleTestAdapter.batch_convert([], graph)
      assert updated_graph == graph
      assert relations == []
    end

    test "batch convert preserves existing graph claims", %{graph: graph} do
      items = [
        %{id: "new1", subject: :new, predicate: :item, object: 1}
      ]

      assert {:ok, {updated_graph, _relations}} = SimpleTestAdapter.batch_convert(items, graph)

      # Original claims still exist
      assert Graph.has_claim?(updated_graph, "c1")
      assert Graph.has_claim?(updated_graph, "c2")
      assert Graph.has_claim?(updated_graph, "c3")
      # New claim added
      assert Graph.has_claim?(updated_graph, "new1")
      assert Graph.claim_count(updated_graph) == 4
    end

    test "batch convert handles invalid relations gracefully", %{empty_graph: graph} do
      # Items that generate relations to non-existent claims
      items = [
        %{id: "item1", subject: :a, predicate: :p, object: 1, invalid_relations: ["nonexistent"]},
        %{
          id: "item2",
          subject: :b,
          predicate: :q,
          object: 2,
          invalid_relations: ["also_nonexistent"]
        }
      ]

      {:ok, {updated_graph, relations}} = InvalidRelationAdapter.batch_convert(items, graph)

      # Claims were added
      assert Graph.has_claim?(updated_graph, "item1")
      assert Graph.has_claim?(updated_graph, "item2")
      # Relations were generated
      assert length(relations) == 2
      # But not added to graph (target claims don't exist)
      assert Graph.relation_count(updated_graph) == 0
    end
  end

  describe "__using__/1 macro - validate_config/1 default" do
    test "default validate_config accepts any configuration" do
      assert :ok = SimpleTestAdapter.validate_config(%{})
      assert :ok = SimpleTestAdapter.validate_config(%{any: "config"})
      assert :ok = SimpleTestAdapter.validate_config(%{nested: %{config: true}})
      assert :ok = SimpleTestAdapter.validate_config(nil)
    end

    test "overridden validate_config enforces custom rules" do
      assert :ok = ComplexTestAdapter.validate_config(%{api_key: "valid_key"})
      assert {:error, :invalid_api_key} = ComplexTestAdapter.validate_config(%{api_key: ""})
      assert {:error, :missing_api_key} = ComplexTestAdapter.validate_config(%{})
      assert {:error, :missing_api_key} = ComplexTestAdapter.validate_config(%{other: "field"})
    end
  end

  describe "__using__/1 macro - adapter_info/0 default" do
    test "default adapter_info returns module info" do
      info = SimpleTestAdapter.adapter_info()

      assert info.name == SimpleTestAdapter
      assert info.version == "1.0.0"
      assert info.supported_formats == [:generic]
      assert info.capabilities == [:basic_conversion]
    end

    test "overridden adapter_info returns custom info" do
      info = ComplexTestAdapter.adapter_info()

      assert info.name == ComplexTestAdapter
      assert info.version == "2.0.0"
      assert info.supported_formats == [:entity_format, :legacy_format]
      assert :batch_conversion in info.capabilities
      assert :dependency_extraction in info.capabilities
      assert :validation in info.capabilities
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration scenarios" do
    test "full workflow: register, convert, retrieve", %{empty_graph: graph} do
      # Register adapter
      assert :ok = Adapter.register_adapter(:workflow_adapter, SimpleTestAdapter)

      # Get registered adapter
      assert {:ok, adapter} = Adapter.get_adapter(:workflow_adapter)

      # Convert data using adapter
      data = %{id: "workflow_1", subject: :test, predicate: :flow, object: :complete}
      assert {:ok, {updated_graph, _relations}} = Adapter.convert(adapter, data, graph)

      # Verify result
      assert Graph.has_claim?(updated_graph, "workflow_1")
    end

    test "adapter chain: multiple adapters process different data types", %{empty_graph: graph} do
      # Register multiple adapters
      Adapter.register_adapter(:simple, SimpleTestAdapter)
      Adapter.register_adapter(:complex, ComplexTestAdapter)

      # Process simple data
      simple_data = %{id: "s1", subject: :simple, predicate: :type, object: :basic}
      {:ok, adapter1} = Adapter.get_adapter(:simple)
      {:ok, {graph, _}} = Adapter.convert(adapter1, simple_data, graph)

      # Process complex data
      complex_data = %{id: "c1", entity: :complex, property: :type, value: :advanced}
      {:ok, adapter2} = Adapter.get_adapter(:complex)
      {:ok, {final_graph, _}} = Adapter.convert(adapter2, complex_data, graph)

      # Both claims exist
      assert Graph.has_claim?(final_graph, "s1")
      assert Graph.has_claim?(final_graph, "c1")
    end

    test "batch processing with relations spanning items", %{empty_graph: graph} do
      items = [
        %{id: "root", subject: :root, predicate: :level, object: 0, implies: []},
        %{id: "child1", subject: :child1, predicate: :level, object: 1, implies: ["root"]},
        %{id: "child2", subject: :child2, predicate: :level, object: 1, implies: ["root"]},
        %{
          id: "grandchild",
          subject: :grandchild,
          predicate: :level,
          object: 2,
          implies: ["child1", "child2"]
        }
      ]

      {:ok, {final_graph, relations}} = RelationGeneratingAdapter.batch_convert(items, graph)

      assert Graph.claim_count(final_graph) == 4
      # child1 -> root, child2 -> root, grandchild -> child1, grandchild -> child2
      assert length(relations) == 4
    end

    test "error recovery in batch processing", %{empty_graph: graph} do
      # Mix of valid and invalid items
      items = [
        %{id: "v1", subject: :a, predicate: :p, object: 1},
        %{invalid: true},
        %{id: "v2", subject: :b, predicate: :q, object: 2},
        nil,
        %{id: "v3", subject: :c, predicate: :r, object: 3}
      ]

      {:ok, {final_graph, _relations}} = SimpleTestAdapter.batch_convert(items, graph)

      # Only valid items processed
      assert Graph.claim_count(final_graph) == 3
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "convert with nil data", %{empty_graph: graph} do
      assert {:error, :missing_required_fields} =
               Adapter.convert(SimpleTestAdapter, nil, graph)
    end

    test "convert with empty map", %{empty_graph: graph} do
      assert {:error, :missing_required_fields} =
               Adapter.convert(SimpleTestAdapter, %{}, graph)
    end

    test "adapter with no relations ever", %{empty_graph: graph} do
      items = [
        %{id: "lonely1", subject: :alone, predicate: :is, object: true},
        %{id: "lonely2", subject: :alone, predicate: :is, object: true}
      ]

      {:ok, {final_graph, relations}} = FailingTestAdapter.batch_convert(items, graph)

      # FailingTestAdapter always fails to_claim, so nothing added
      assert Graph.claim_count(final_graph) == 0
      assert relations == []
    end

    test "claim with special characters in id", %{empty_graph: graph} do
      data = %{
        id: "claim:with:special-chars_and.dots",
        subject: :test,
        predicate: :id_test,
        object: true
      }

      {:ok, {updated_graph, _}} = Adapter.convert(SimpleTestAdapter, data, graph)
      assert Graph.has_claim?(updated_graph, "claim:with:special-chars_and.dots")
    end

    test "claim with unicode content", %{empty_graph: graph} do
      data = %{
        id: "unicode_test",
        subject: "Kolik",
        predicate: :says,
        object: "Hello World"
      }

      {:ok, {updated_graph, _}} = Adapter.convert(SimpleTestAdapter, data, graph)

      {:ok, claim} = Graph.get_claim(updated_graph, "unicode_test")
      assert claim.subject == "Kolik"
      assert claim.object == "Hello World"
    end

    test "claim with very long values", %{empty_graph: graph} do
      long_string = String.duplicate("a", 10_000)

      data = %{
        id: "long_value_test",
        subject: long_string,
        predicate: :has_long,
        object: long_string
      }

      {:ok, {updated_graph, _}} = Adapter.convert(SimpleTestAdapter, data, graph)

      {:ok, claim} = Graph.get_claim(updated_graph, "long_value_test")
      assert String.length(claim.subject) == 10_000
    end

    test "batch convert with single item", %{empty_graph: graph} do
      items = [%{id: "single", subject: :one, predicate: :only, object: true}]

      {:ok, {updated_graph, relations}} = SimpleTestAdapter.batch_convert(items, graph)

      assert Graph.claim_count(updated_graph) == 1
      assert relations == []
    end

    test "batch convert with all failing items", %{empty_graph: graph} do
      items = [
        %{id: "f1", should_fail: true, subject: :a, predicate: :p, object: 1},
        %{id: "f2", should_fail: true, subject: :b, predicate: :q, object: 2}
      ]

      {:ok, {updated_graph, relations}} = PartialFailAdapter.batch_convert(items, graph)

      assert Graph.claim_count(updated_graph) == 0
      assert relations == []
    end

    test "registry isolation between processes" do
      # Register in current process
      Adapter.register_adapter(:isolated, SimpleTestAdapter)

      # Verify registered
      assert {:ok, SimpleTestAdapter} = Adapter.get_adapter(:isolated)

      # In a different process, it should not be found
      result =
        Task.async(fn ->
          Adapter.get_adapter(:isolated)
        end)
        |> Task.await()

      assert result == {:error, :not_found}
    end
  end

  # ============================================================================
  # Behavior Compliance Tests
  # ============================================================================

  describe "behavior compliance" do
    test "SimpleTestAdapter implements all required callbacks" do
      # to_claim/1
      assert {:ok, _claim} =
               SimpleTestAdapter.to_claim(%{
                 id: "test",
                 subject: :s,
                 predicate: :p,
                 object: :o
               })

      # to_relations/2
      assert [] = SimpleTestAdapter.to_relations(%{}, Graph.new())

      # batch_convert/2 (default)
      assert {:ok, {_, _}} = SimpleTestAdapter.batch_convert([], Graph.new())

      # validate_config/1 (default)
      assert :ok = SimpleTestAdapter.validate_config(%{})

      # adapter_info/0 (default)
      assert %{name: _, version: _, supported_formats: _, capabilities: _} =
               SimpleTestAdapter.adapter_info()
    end

    test "ComplexTestAdapter overrides optional callbacks" do
      # Custom validate_config
      assert {:error, :missing_api_key} = ComplexTestAdapter.validate_config(%{})
      assert :ok = ComplexTestAdapter.validate_config(%{api_key: "key"})

      # Custom adapter_info
      info = ComplexTestAdapter.adapter_info()
      assert info.version == "2.0.0"
      assert length(info.capabilities) > 1
    end
  end
end
