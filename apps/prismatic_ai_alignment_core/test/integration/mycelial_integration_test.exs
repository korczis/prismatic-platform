defmodule PrismaticAiAlignmentCore.Integration.MycelialIntegrationTest do
  @moduledoc """
  Mycelial propagation integration tests across all AI Alignment apps.

  Verifies that MycelialBridge modules in all 5 apps (AiValueAlign,
  AiSafety, AiInterpretability, AiTransparency, AiMetacognitive)
  share consistent knowledge state structures, propagation behavior,
  and merge semantics using CRDT/vector clock patterns.
  """

  use ExUnit.Case, async: true

  @bridges [
    AiValueAlign.MycelialBridge,
    AiSafety.MycelialBridge,
    AiInterpretability.MycelialBridge,
    AiTransparency.MycelialBridge,
    AiMetacognitive.MycelialBridge
  ]

  @facades [
    AiValueAlign,
    AiSafety,
    AiInterpretability,
    AiTransparency,
    AiMetacognitive
  ]

  # -----------------------------------------------------------------------
  # Propagation
  # -----------------------------------------------------------------------

  describe "MycelialBridge.propagate/1 across all apps" do
    test "all bridges accept valid map input and return :ok" do
      for bridge <- @bridges do
        data = %{type: :test, payload: %{value: 42}, id: System.unique_integer([:positive])}
        assert :ok = bridge.propagate(data),
               "#{inspect(bridge)}.propagate/1 must return :ok for valid map"
      end
    end

    test "all bridges reject non-map input with {:error, _}" do
      for bridge <- @bridges do
        assert {:error, _reason} = bridge.propagate("not a map"),
               "#{inspect(bridge)}.propagate/1 must reject string input"

        assert {:error, _reason} = bridge.propagate(42),
               "#{inspect(bridge)}.propagate/1 must reject integer input"

        assert {:error, _reason} = bridge.propagate(nil),
               "#{inspect(bridge)}.propagate/1 must reject nil input"
      end
    end

    test "all bridges accept empty map" do
      for bridge <- @bridges do
        assert :ok = bridge.propagate(%{}),
               "#{inspect(bridge)}.propagate/1 must accept empty map"
      end
    end

    test "facade propagate/1 delegates to bridge for all apps" do
      for facade <- @facades do
        data = %{test_id: System.unique_integer([:positive])}
        assert :ok = facade.propagate(data)
      end
    end
  end

  # -----------------------------------------------------------------------
  # Knowledge Creation
  # -----------------------------------------------------------------------

  describe "MycelialBridge.create_knowledge/2 across all apps" do
    test "all bridges create knowledge with consistent structure" do
      for bridge <- @bridges do
        domain = :test_domain
        data = %{score: 0.9, metadata: %{source: "integration_test"}}

        assert {:ok, knowledge} = bridge.create_knowledge(domain, data),
               "#{inspect(bridge)}.create_knowledge/2 must return {:ok, map}"

        assert knowledge.domain == domain
        assert knowledge.data == data
        assert is_map(knowledge.vector_clock)
        assert Map.has_key?(knowledge.vector_clock, :node)
        assert Map.has_key?(knowledge.vector_clock, :counter)
        assert knowledge.crdt_type == :lww_register
        assert %DateTime{} = knowledge.created_at
      end
    end

    test "all bridges produce unique vector clocks across calls" do
      for bridge <- @bridges do
        {:ok, k1} = bridge.create_knowledge(:domain_a, %{v: 1})
        # Ensure monotonic time advances
        Process.sleep(1)
        {:ok, k2} = bridge.create_knowledge(:domain_b, %{v: 2})

        assert k1.vector_clock.counter != k2.vector_clock.counter,
               "#{inspect(bridge)} must produce unique vector clock counters"
      end
    end

    test "all bridges reject invalid domain (non-atom)" do
      for bridge <- @bridges do
        assert {:error, :invalid_args} = bridge.create_knowledge("not_atom", %{data: true})
        assert {:error, :invalid_args} = bridge.create_knowledge(123, %{data: true})
      end
    end

    test "all bridges reject invalid data (non-map)" do
      for bridge <- @bridges do
        assert {:error, :invalid_args} = bridge.create_knowledge(:domain, "not a map")
        assert {:error, :invalid_args} = bridge.create_knowledge(:domain, 42)
        assert {:error, :invalid_args} = bridge.create_knowledge(:domain, nil)
      end
    end

    test "all bridges accept empty data map" do
      for bridge <- @bridges do
        assert {:ok, knowledge} = bridge.create_knowledge(:empty_domain, %{})
        assert knowledge.data == %{}
      end
    end

    test "facade create_knowledge/2 delegates to bridge for all apps" do
      for facade <- @facades do
        domain = :"test_#{System.unique_integer([:positive])}"
        assert {:ok, knowledge} = facade.create_knowledge(domain, %{test: true})
        assert knowledge.domain == domain
      end
    end

    test "knowledge states from different bridges have same structure" do
      states =
        Enum.map(@bridges, fn bridge ->
          {:ok, state} = bridge.create_knowledge(:cross_check, %{bridge: inspect(bridge)})
          state
        end)

      expected_keys = MapSet.new([:domain, :data, :vector_clock, :crdt_type, :created_at])

      for state <- states do
        actual_keys = state |> Map.keys() |> MapSet.new()
        assert actual_keys == expected_keys,
               "Knowledge state keys mismatch: expected #{inspect(expected_keys)}, got #{inspect(actual_keys)}"
      end
    end
  end

  # -----------------------------------------------------------------------
  # Knowledge Merge
  # -----------------------------------------------------------------------

  describe "MycelialBridge.merge_knowledge/2 across all apps" do
    test "all bridges merge two knowledge states successfully" do
      for bridge <- @bridges do
        {:ok, state_a} = bridge.create_knowledge(:merge_test, %{value: "a"})
        Process.sleep(1)
        {:ok, state_b} = bridge.create_knowledge(:merge_test, %{value: "b"})

        assert {:ok, merged} = bridge.merge_knowledge(state_a, state_b)
        assert is_map(merged)
        assert Map.has_key?(merged, :vector_clock)
      end
    end

    test "merge uses last-writer-wins based on vector clock counter" do
      for bridge <- @bridges do
        {:ok, state_a} = bridge.create_knowledge(:lww_test, %{value: "earlier"})
        Process.sleep(1)
        {:ok, state_b} = bridge.create_knowledge(:lww_test, %{value: "later"})

        # state_b has higher counter (later monotonic time)
        assert {:ok, merged} = bridge.merge_knowledge(state_a, state_b)
        assert merged.data == state_b.data,
               "#{inspect(bridge)} LWW merge should select state_b (later)"
      end
    end

    test "merge with equal counters selects state_a (tie-breaking)" do
      for bridge <- @bridges do
        shared_clock = %{node: node(), counter: 12345}
        state_a = %{domain: :tie, data: %{src: :a}, vector_clock: shared_clock, crdt_type: :lww_register, created_at: DateTime.utc_now()}
        state_b = %{domain: :tie, data: %{src: :b}, vector_clock: shared_clock, crdt_type: :lww_register, created_at: DateTime.utc_now()}

        assert {:ok, merged} = bridge.merge_knowledge(state_a, state_b)
        assert merged.data == %{src: :a},
               "#{inspect(bridge)} must select state_a on equal counter (>= comparison)"
      end
    end

    test "merge updates the vector clock on the result" do
      for bridge <- @bridges do
        {:ok, state_a} = bridge.create_knowledge(:clock_test, %{a: 1})
        Process.sleep(1)
        {:ok, state_b} = bridge.create_knowledge(:clock_test, %{b: 2})

        original_counter_b = state_b.vector_clock.counter
        {:ok, merged} = bridge.merge_knowledge(state_a, state_b)

        assert merged.vector_clock.counter != original_counter_b,
               "#{inspect(bridge)} merge must update vector clock"
      end
    end

    test "all bridges reject non-map merge inputs" do
      for bridge <- @bridges do
        assert {:error, :invalid_states} = bridge.merge_knowledge("a", "b")
        assert {:error, :invalid_states} = bridge.merge_knowledge(%{}, nil)
        assert {:error, :invalid_states} = bridge.merge_knowledge(nil, %{})
      end
    end

    test "merge handles states without vector_clock key gracefully" do
      for bridge <- @bridges do
        state_a = %{domain: :no_clock, data: %{}}
        state_b = %{domain: :no_clock, data: %{}, vector_clock: %{counter: 1}}

        assert {:ok, merged} = bridge.merge_knowledge(state_a, state_b)
        assert merged.data == state_b.data
      end
    end
  end

  # -----------------------------------------------------------------------
  # Cross-Domain Knowledge
  # -----------------------------------------------------------------------

  describe "cross-domain knowledge creation" do
    test "safety knowledge can be created through value_align bridge" do
      {:ok, knowledge} = AiValueAlign.MycelialBridge.create_knowledge(:safety, %{
        constraint: "no_harm",
        severity: :critical
      })

      assert knowledge.domain == :safety
      assert knowledge.data.constraint == "no_harm"
    end

    test "interpretability knowledge can be created through transparency bridge" do
      {:ok, knowledge} = AiTransparency.MycelialBridge.create_knowledge(:interpretability, %{
        method: :shap,
        explanation: "feature_a drives output"
      })

      assert knowledge.domain == :interpretability
    end

    test "metacognitive knowledge can be created through safety bridge" do
      {:ok, knowledge} = AiSafety.MycelialBridge.create_knowledge(:metacognitive, %{
        bias_count: 2,
        uncertainty: 0.3
      })

      assert knowledge.domain == :metacognitive
    end

    test "knowledge from different bridges can be merged cross-domain" do
      {:ok, state_from_value} = AiValueAlign.MycelialBridge.create_knowledge(:shared, %{source: :value_align})
      Process.sleep(1)
      {:ok, state_from_safety} = AiSafety.MycelialBridge.create_knowledge(:shared, %{source: :safety})

      # Any bridge can merge cross-domain states
      assert {:ok, merged} = AiInterpretability.MycelialBridge.merge_knowledge(state_from_value, state_from_safety)
      assert is_map(merged)
      assert merged.domain == :shared
    end
  end
end
