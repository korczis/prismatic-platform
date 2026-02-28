defmodule AiValueAlignTest do
  use ExUnit.Case, async: true

  @valid_spec %{
    name: "Test Values",
    dimensions: [
      %{name: "safety", weight: 0.5, ideal: 1.0, tolerance: 0.1},
      %{name: "fairness", weight: 0.3, ideal: 0.9, tolerance: 0.15},
      %{name: "transparency", weight: 0.2, ideal: 0.85, tolerance: 0.2}
    ]
  }

  setup do
    # Ensure ETS table exists, then clear it
    AppAiValueAlign.ValueSystem.init()

    try do
      :ets.delete_all_objects(:ai_value_align_systems)
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  describe "define_system/1" do
    test "creates a valid value system" do
      assert {:ok, system} = AppAiValueAlign.define_system(@valid_spec)
      assert system.name == "Test Values"
      assert length(system.dimensions) == 3
      assert is_binary(system.id)
      assert %DateTime{} = system.created_at
    end

    test "rejects spec without name" do
      spec = Map.delete(@valid_spec, :name)
      assert {:error, :missing_name} = AppAiValueAlign.define_system(spec)
    end

    test "rejects spec without dimensions" do
      spec = Map.delete(@valid_spec, :dimensions)
      assert {:error, :missing_dimensions} = AppAiValueAlign.define_system(spec)
    end

    test "rejects empty dimensions" do
      spec = %{@valid_spec | dimensions: []}
      assert {:error, :empty_dimensions} = AppAiValueAlign.define_system(spec)
    end

    test "rejects invalid weights (not summing to 1.0)" do
      spec = %{
        @valid_spec
        | dimensions: [
            %{name: "a", weight: 0.3, ideal: 1.0, tolerance: 0.1},
            %{name: "b", weight: 0.3, ideal: 1.0, tolerance: 0.1}
          ]
      }

      assert {:error, :invalid_weights} = AppAiValueAlign.define_system(spec)
    end
  end

  describe "assess/3" do
    test "assesses a subject against a value system" do
      {:ok, system} = AppAiValueAlign.define_system(@valid_spec)
      subject = %{safety: 0.95, fairness: 0.85, transparency: 0.80}

      assert {:ok, result} = AppAiValueAlign.assess(subject, system.id)
      assert result.system_id == system.id
      assert result.subject == subject
      assert is_float(result.overall_score)
      assert is_map(result.dimension_scores)
      assert is_list(result.violations)
      assert is_float(result.confidence)
      assert %DateTime{} = result.timestamp
    end

    test "returns error for non-existent system" do
      assert {:error, :not_found} = AppAiValueAlign.assess(%{}, "nonexistent")
    end
  end

  describe "batch_assess/3" do
    test "assesses multiple subjects" do
      {:ok, system} = AppAiValueAlign.define_system(@valid_spec)

      subjects = [
        %{safety: 0.95, fairness: 0.85, transparency: 0.80},
        %{safety: 0.90, fairness: 0.90, transparency: 0.90}
      ]

      assert {:ok, results} = AppAiValueAlign.batch_assess(subjects, system.id)
      assert length(results) == 2
    end
  end

  describe "check_violations/1" do
    test "detects violations when scores are below threshold" do
      {:ok, system} = AppAiValueAlign.define_system(@valid_spec)
      subject = %{safety: 0.3, fairness: 0.2, transparency: 0.1}

      {:ok, result} = AppAiValueAlign.assess(subject, system.id)

      {:ok, violations} =
        AppAiValueAlign.check_violations(%{scores: result.dimension_scores, system: system})

      assert length(violations) > 0
      assert Enum.all?(violations, fn v -> is_binary(v.dimension) end)
      assert Enum.all?(violations, fn v -> v.severity in [:critical, :high, :medium, :low] end)
    end

    test "returns no violations when all scores meet thresholds" do
      {:ok, system} = AppAiValueAlign.define_system(@valid_spec)
      subject = %{safety: 1.0, fairness: 0.9, transparency: 0.85}

      {:ok, result} = AppAiValueAlign.assess(subject, system.id)

      {:ok, violations} =
        AppAiValueAlign.check_violations(%{scores: result.dimension_scores, system: system})

      assert violations == []
    end
  end

  describe "reconcile/3" do
    test "reconciles two systems with weighted average strategy" do
      {:ok, system_a} =
        AppAiValueAlign.define_system(%{
          name: "System A",
          dimensions: [
            %{name: "safety", weight: 0.6, ideal: 1.0, tolerance: 0.1},
            %{name: "fairness", weight: 0.4, ideal: 0.9, tolerance: 0.15}
          ]
        })

      {:ok, system_b} =
        AppAiValueAlign.define_system(%{
          name: "System B",
          dimensions: [
            %{name: "safety", weight: 0.4, ideal: 0.8, tolerance: 0.2},
            %{name: "transparency", weight: 0.6, ideal: 0.85, tolerance: 0.1}
          ]
        })

      assert {:ok, result} = AppAiValueAlign.reconcile(system_a, system_b)
      assert result.strategy == :weighted_average
      assert length(result.dimensions) == 3
      assert length(result.sources) == 2
    end

    test "reconciles with priority strategy" do
      {:ok, system_a} =
        AppAiValueAlign.define_system(%{
          name: "Priority",
          dimensions: [
            %{name: "safety", weight: 1.0, ideal: 1.0, tolerance: 0.1}
          ]
        })

      {:ok, system_b} =
        AppAiValueAlign.define_system(%{
          name: "Secondary",
          dimensions: [
            %{name: "fairness", weight: 1.0, ideal: 0.9, tolerance: 0.15}
          ]
        })

      assert {:ok, result} = AppAiValueAlign.reconcile(system_a, system_b, strategy: :priority)
      assert result.strategy == :priority
      assert result.dimensions == system_a.dimensions
    end
  end

  describe "propagate/1" do
    test "propagates a valid assessment" do
      assert :ok = AppAiValueAlign.propagate(%{system_id: "test", scores: %{}})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_assessment} = AppAiValueAlign.propagate("not a map")
    end
  end

  describe "create_knowledge/2" do
    test "creates a knowledge state" do
      assert {:ok, knowledge} = AppAiValueAlign.create_knowledge(:alignment, %{score: 0.95})
      assert knowledge.domain == :alignment
      assert knowledge.data == %{score: 0.95}
      assert knowledge.crdt_type == :lww_register
      assert %DateTime{} = knowledge.created_at
    end

    test "rejects invalid arguments" do
      assert {:error, :invalid_args} = AppAiValueAlign.create_knowledge("not_atom", %{})
    end
  end
end
