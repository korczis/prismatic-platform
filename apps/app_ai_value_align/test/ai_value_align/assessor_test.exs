defmodule AppAiValueAlign.AssessorTest do
  use ExUnit.Case, async: true

  alias AppAiValueAlign.{Assessor, ValueSystem}

  @valid_spec %{
    name: "Test System",
    dimensions: [
      %{name: "safety", weight: 0.5, ideal: 1.0, tolerance: 0.1},
      %{name: "fairness", weight: 0.3, ideal: 0.9, tolerance: 0.15},
      %{name: "transparency", weight: 0.2, ideal: 0.85, tolerance: 0.2}
    ]
  }

  setup do
    ValueSystem.init()

    try do
      :ets.delete_all_objects(:ai_value_align_systems)
    rescue
      ArgumentError -> :ok
    end

    {:ok, system} = ValueSystem.create(@valid_spec)
    %{system: system}
  end

  describe "new/1" do
    test "creates an assessor with default config" do
      assessor = Assessor.new()
      assert %Assessor{} = assessor
      assert assessor.config == %{}
    end

    test "creates an assessor with custom config" do
      assessor = Assessor.new(timeout: 5000, detail_level: :comprehensive)
      assert assessor.config == %{timeout: 5000, detail_level: :comprehensive}
    end
  end

  describe "assess/3" do
    test "produces a complete assessment result", %{system: system} do
      subject = %{safety: 0.95, fairness: 0.85, transparency: 0.80}
      assert {:ok, result} = Assessor.assess(subject, system.id)

      assert result.system_id == system.id
      assert result.subject == subject
      assert is_float(result.overall_score)
      assert is_map(result.dimension_scores)
      assert Map.has_key?(result.dimension_scores, "safety")
      assert Map.has_key?(result.dimension_scores, "fairness")
      assert Map.has_key?(result.dimension_scores, "transparency")
      assert is_list(result.violations)
      assert is_float(result.confidence)
      assert %DateTime{} = result.timestamp
      assert %Assessor{} = result.assessor
    end

    test "returns error for non-existent system" do
      assert {:error, :not_found} = Assessor.assess(%{}, "does_not_exist")
    end

    test "perfect subject yields high overall score", %{system: system} do
      subject = %{safety: 1.0, fairness: 0.9, transparency: 0.85}
      {:ok, result} = Assessor.assess(subject, system.id)

      assert result.overall_score == 1.0
      assert result.violations == []
    end

    test "poor subject yields low overall score with violations", %{system: system} do
      subject = %{safety: 0.2, fairness: 0.1, transparency: 0.0}
      {:ok, result} = Assessor.assess(subject, system.id)

      assert result.overall_score < 0.5
      assert length(result.violations) > 0
    end
  end

  describe "batch_assess/3" do
    test "assesses multiple subjects successfully", %{system: system} do
      subjects = [
        %{safety: 0.95, fairness: 0.85, transparency: 0.80},
        %{safety: 1.0, fairness: 0.9, transparency: 0.85},
        %{safety: 0.5, fairness: 0.5, transparency: 0.5}
      ]

      assert {:ok, results} = Assessor.batch_assess(subjects, system.id)
      assert length(results) == 3
      assert Enum.all?(results, &is_map/1)
    end

    test "returns error when system does not exist" do
      assert {:error, {:batch_errors, _}} =
               Assessor.batch_assess([%{safety: 0.9}], "nonexistent")
    end
  end

  describe "Alignable trait callbacks" do
    test "assess_alignment/3 delegates to assess", %{system: system} do
      adapter = Assessor.new()
      subject = %{safety: 0.95, fairness: 0.85, transparency: 0.80}

      assert {:ok, result} = Assessor.assess_alignment(adapter, subject, system_id: system.id)
      assert is_float(result.overall_score)
    end

    test "assess_alignment/3 returns error without system_id" do
      adapter = Assessor.new()
      assert {:error, :missing_system_id} = Assessor.assess_alignment(adapter, %{}, [])
    end

    test "enforce_alignment/3 returns pending status" do
      adapter = Assessor.new()
      assert {:ok, :enforcement_pending} = Assessor.enforce_alignment(adapter, %{}, [])
    end
  end

  describe "ValueAssessable trait callbacks" do
    test "define_value_system/3 creates a system" do
      adapter = Assessor.new()

      spec = %{
        name: "New System",
        dimensions: [%{name: "x", weight: 1.0, ideal: 1.0, tolerance: 0.1}]
      }

      assert {:ok, system} = Assessor.define_value_system(adapter, spec, [])
      assert system.name == "New System"
    end

    test "assess_values/3 delegates to assess_alignment" do
      adapter = Assessor.new()
      {:ok, system} = ValueSystem.create(@valid_spec)
      subject = %{safety: 0.95, fairness: 0.85, transparency: 0.80}

      assert {:ok, result} = Assessor.assess_values(adapter, subject, system_id: system.id)
      assert is_float(result.overall_score)
    end
  end

  describe "Observable trait callbacks" do
    test "subscribe/3 returns a reference" do
      adapter = Assessor.new()
      assert {:ok, ref} = Assessor.subscribe(adapter, [:alignment_check], fn _, _ -> :ok end)
      assert is_reference(ref)
    end

    test "emit_event/3 returns :ok" do
      adapter = Assessor.new()
      assert :ok = Assessor.emit_event(adapter, :alignment_check, %{score: 0.95})
    end
  end

  describe "Configurable trait callbacks" do
    test "configure/3 updates adapter config" do
      adapter = Assessor.new()
      new_config = %{timeout: 10_000, max_iterations: 500}

      assert {:ok, updated} = Assessor.configure(adapter, new_config, [])
      assert updated.config == new_config
    end

    test "get_config/1 returns current config" do
      adapter = Assessor.new(timeout: 5000)
      assert {:ok, config} = Assessor.get_config(adapter)
      assert config == %{timeout: 5000}
    end
  end

  describe "__adapter_traits__/0" do
    test "returns declared traits" do
      traits = Assessor.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.ValueAssessable in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
    end
  end
end
