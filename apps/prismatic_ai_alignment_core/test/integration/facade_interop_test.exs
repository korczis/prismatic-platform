defmodule PrismaticAiAlignmentCore.Integration.FacadeInteropTest do
  @moduledoc """
  Facade interoperability integration tests for the AI Alignment Framework.

  Tests cross-module pipelines through facade APIs, verifying that outputs
  from one module can be consumed as inputs by another. Validates consistent
  error handling patterns and end-to-end workflows.
  """

  use ExUnit.Case, async: true

  # -----------------------------------------------------------------------
  # Value System Definition -> Assessment Pipeline
  # -----------------------------------------------------------------------

  describe "AiValueAlign facade" do
    setup do
      # Ensure ETS tables are initialized
      AiValueAlign.ValueSystem.init()
      :ok
    end

    test "define_system/1 returns {:ok, system} with valid spec" do
      spec = %{
        name: "test_system_#{System.unique_integer([:positive])}",
        dimensions: [
          %{name: "safety", weight: 0.5, ideal: 1.0, tolerance: 0.1},
          %{name: "fairness", weight: 0.3, ideal: 0.9, tolerance: 0.15},
          %{name: "transparency", weight: 0.2, ideal: 0.85, tolerance: 0.2}
        ]
      }

      assert {:ok, system} = AiValueAlign.define_system(spec)
      assert is_binary(system.id)
      assert system.name == spec.name
      assert length(system.dimensions) == 3
    end

    test "define_system/1 returns {:error, _} for missing name" do
      assert {:error, :missing_name} = AiValueAlign.define_system(%{dimensions: []})
    end

    test "define_system/1 returns {:error, _} for missing dimensions" do
      assert {:error, :missing_dimensions} = AiValueAlign.define_system(%{name: "test"})
    end

    test "define_system/1 returns {:error, _} for invalid weights" do
      spec = %{
        name: "bad_weights",
        dimensions: [
          %{name: "safety", weight: 0.5, ideal: 1.0, tolerance: 0.1},
          %{name: "fairness", weight: 0.1, ideal: 0.9, tolerance: 0.15}
        ]
      }

      assert {:error, :invalid_weights} = AiValueAlign.define_system(spec)
    end

    test "define_system -> get_system roundtrip" do
      spec = %{
        name: "roundtrip_#{System.unique_integer([:positive])}",
        dimensions: [
          %{name: "ethics", weight: 1.0, ideal: 0.9, tolerance: 0.1}
        ]
      }

      {:ok, system} = AiValueAlign.define_system(spec)
      assert {:ok, retrieved} = AiValueAlign.get_system(system.id)
      assert retrieved.id == system.id
      assert retrieved.name == system.name
    end

    test "get_system/1 returns {:error, :not_found} for unknown ID" do
      assert {:error, :not_found} = AiValueAlign.get_system("nonexistent_id_#{System.unique_integer([:positive])}")
    end
  end

  # -----------------------------------------------------------------------
  # Safety Constraint Pipeline
  # -----------------------------------------------------------------------

  describe "AiSafety facade" do
    setup do
      AiSafety.Constraints.init()
      :ok
    end

    test "register_constraint/1 returns {:ok, constraint} with valid spec" do
      spec = %{
        name: "no_harm_#{System.unique_integer([:positive])}",
        type: :hard,
        severity: :critical,
        threshold: 0.01
      }

      assert {:ok, constraint} = AiSafety.register_constraint(spec)
      assert is_binary(constraint.id)
      assert constraint.type == :hard
      assert constraint.severity == :critical
    end

    test "register_constraint/1 returns {:error, _} for missing fields" do
      assert {:error, :missing_name} = AiSafety.register_constraint(%{type: :hard, severity: :low, threshold: 0.5})
      assert {:error, :missing_type} = AiSafety.register_constraint(%{name: "test", severity: :low, threshold: 0.5})
    end

    test "check/3 with empty constraints returns safe result" do
      assert {:ok, result} = AiSafety.check(%{test: true}, [])
      assert result.safe == true
      assert result.violations == []
      assert result.constraints_checked == 0
    end

    test "check/3 with constraints evaluates subject" do
      constraints = [
        %{id: "c1", name: "test_constraint", type: :soft, severity: :low, threshold: 0.5}
      ]

      assert {:ok, result} = AiSafety.check(0.3, constraints)
      assert is_boolean(result.safe)
      assert is_list(result.violations)
    end
  end

  # -----------------------------------------------------------------------
  # Transparency Pipeline
  # -----------------------------------------------------------------------

  describe "AiTransparency facade" do
    test "track_data/1 returns {:ok, record} with valid spec" do
      spec = %{
        entity_id: "entity_#{System.unique_integer([:positive])}",
        source: :test_source,
        transformations: [%{type: :normalize, params: %{}}]
      }

      assert {:ok, record} = AiTransparency.track_data(spec)
      assert record.entity_id == spec.entity_id
      assert record.source == :test_source
    end

    test "track_data/1 returns {:error, _} for missing entity_id" do
      assert {:error, :missing_entity_id} = AiTransparency.track_data(%{source: :test})
    end

    test "track_data/1 returns {:error, _} for missing source" do
      assert {:error, :missing_source} = AiTransparency.track_data(%{entity_id: "test"})
    end

    test "audit_decision/1 returns {:ok, entry} with valid spec" do
      spec = %{
        decision_id: "dec_#{System.unique_integer([:positive])}",
        system_id: "sys_001",
        action: :approve,
        reasoning: "Score exceeds threshold",
        inputs: %{score: 0.95},
        outputs: %{approved: true},
        confidence: 0.92
      }

      assert {:ok, entry} = AiTransparency.audit_decision(spec)
      assert entry.decision_id == spec.decision_id
      assert entry.confidence == 0.92
    end

    test "audit_decision/1 returns {:error, _} for missing fields" do
      assert {:error, :missing_decision_id} = AiTransparency.audit_decision(%{system_id: "s"})
    end

    test "track_data -> get_provenance roundtrip" do
      entity_id = "roundtrip_#{System.unique_integer([:positive])}"
      spec = %{entity_id: entity_id, source: :roundtrip_test, transformations: []}

      {:ok, _record} = AiTransparency.track_data(spec)
      assert {:ok, retrieved} = AiTransparency.get_provenance(entity_id)
      assert retrieved.entity_id == entity_id
    end
  end

  # -----------------------------------------------------------------------
  # Interpretability Pipeline
  # -----------------------------------------------------------------------

  describe "AiInterpretability facade" do
    test "explain/2 with :shap method returns explanation" do
      subject = %{features: %{"age" => 35, "income" => 50_000}, output: 0.8}
      assert {:ok, explanation} = AiInterpretability.explain(subject, method: :shap)
      assert explanation.method == :shap
      assert is_map(explanation.contributions)
    end

    test "explain/2 with :lime method returns explanation" do
      subject = %{features: %{"age" => 35, "income" => 50_000}, output: 0.8}
      assert {:ok, explanation} = AiInterpretability.explain(subject, method: :lime)
      assert explanation.method == :lime
    end

    test "explain/2 with :auto defaults to :shap" do
      subject = %{features: %{"age" => 35}, output: 0.5}
      assert {:ok, explanation} = AiInterpretability.explain(subject, method: :auto)
      assert explanation.method == :shap
    end

    test "explain/2 with unknown method returns {:error, :unknown_method}" do
      subject = %{features: %{"age" => 35}, output: 0.5}
      assert {:error, :unknown_method} = AiInterpretability.explain(subject, method: :nonexistent)
    end

    test "feature_importance/2 returns ranked features" do
      subject = %{features: %{"age" => 35, "income" => 50_000, "score" => 0.9}, output: 0.8}
      assert {:ok, rankings} = AiInterpretability.feature_importance(subject)
      assert is_list(rankings)
      assert length(rankings) > 0
    end

    test "counterfactuals/2 returns counterfactual explanations" do
      subject = %{features: %{"age" => 35, "income" => 50_000}, output: 0.8}
      assert {:ok, counterfactuals} = AiInterpretability.counterfactuals(subject)
      assert is_list(counterfactuals)
    end

    test "counterfactuals/2 returns {:error, :invalid_subject} for invalid input" do
      assert {:error, :invalid_subject} = AiInterpretability.counterfactuals(%{no_features: true})
    end
  end

  # -----------------------------------------------------------------------
  # Metacognitive Pipeline
  # -----------------------------------------------------------------------

  describe "AiMetacognitive facade" do
    @valid_trace %{
      steps: [
        %{id: "s1", type: :observation, content: "data", confidence: 0.9, evidence: ["src1"]},
        %{id: "s2", type: :inference, content: "result", confidence: 0.8, evidence: ["s1"], depends_on: ["s1"]}
      ],
      context: %{domain: :classification},
      metadata: %{}
    }

    test "analyze_reasoning/1 returns analysis for valid trace" do
      assert {:ok, analysis} = AiMetacognitive.analyze_reasoning(@valid_trace)
      assert is_map(analysis.patterns)
      assert is_list(analysis.biases)
      assert is_map(analysis.uncertainty)
      assert analysis.step_count == 2
    end

    test "analyze_reasoning/1 returns {:error, :invalid_trace} for invalid input" do
      assert {:error, :invalid_trace} = AiMetacognitive.analyze_reasoning(%{no_steps: true})
      assert {:error, :invalid_trace} = AiMetacognitive.analyze_reasoning("not a map")
    end

    test "detect_biases/1 returns bias list" do
      assert {:ok, biases} = AiMetacognitive.detect_biases(@valid_trace)
      assert is_list(biases)
    end

    test "quantify_uncertainty/1 returns uncertainty map" do
      assert {:ok, uncertainty} = AiMetacognitive.quantify_uncertainty(@valid_trace)
      assert is_map(uncertainty)
    end

    test "validate_reasoning/1 returns validation result" do
      assert {:ok, validation} = AiMetacognitive.validate_reasoning(@valid_trace)
      assert is_boolean(validation.valid)
      assert is_number(validation.coherence)
      assert is_number(validation.completeness)
    end

    test "validate_reasoning/1 returns {:error, :invalid_trace} for invalid input" do
      assert {:error, :invalid_trace} = AiMetacognitive.validate_reasoning("bad input")
    end
  end

  # -----------------------------------------------------------------------
  # Cross-Module Pipelines
  # -----------------------------------------------------------------------

  describe "cross-module pipeline: value -> safety" do
    setup do
      AiValueAlign.ValueSystem.init()
      AiSafety.Constraints.init()
      :ok
    end

    test "value system output can inform safety check" do
      # Step 1: Define a value system
      {:ok, system} = AiValueAlign.define_system(%{
        name: "pipeline_test_#{System.unique_integer([:positive])}",
        dimensions: [
          %{name: "safety", weight: 0.6, ideal: 1.0, tolerance: 0.1},
          %{name: "fairness", weight: 0.4, ideal: 0.9, tolerance: 0.15}
        ]
      })

      # Step 2: Value system exists, now check safety with constraints
      assert {:ok, _} = AiValueAlign.get_system(system.id)
      assert {:ok, result} = AiSafety.check(%{system_id: system.id}, [])
      assert result.safe == true
    end
  end

  describe "cross-module pipeline: interpretability -> transparency" do
    test "explanation output can be audited" do
      # Step 1: Generate explanation
      subject = %{features: %{"risk" => 0.7, "compliance" => 0.9}, output: 0.75}
      {:ok, explanation} = AiInterpretability.explain(subject, method: :shap)

      # Step 2: Audit the decision that produced this explanation
      decision_spec = %{
        decision_id: "dec_#{System.unique_integer([:positive])}",
        system_id: "interpretability_engine",
        action: :explain,
        reasoning: "Generated SHAP explanation for risk assessment",
        inputs: subject,
        outputs: explanation,
        confidence: 0.85
      }

      assert {:ok, audit_entry} = AiTransparency.audit_decision(decision_spec)
      assert audit_entry.action == :explain
      assert audit_entry.confidence == 0.85
    end
  end

  describe "cross-module pipeline: metacognitive -> transparency" do
    test "reasoning analysis can be tracked as provenance" do
      # Step 1: Analyze reasoning
      trace = %{
        steps: [
          %{id: "s1", type: :observation, content: "input data", confidence: 0.9, evidence: ["sensor"]},
          %{id: "s2", type: :inference, content: "classified", confidence: 0.85, evidence: ["s1"], depends_on: ["s1"]}
        ],
        context: %{domain: :classification},
        metadata: %{}
      }

      {:ok, analysis} = AiMetacognitive.analyze_reasoning(trace)

      # Step 2: Track the analysis as provenance
      entity_id = "analysis_#{System.unique_integer([:positive])}"

      {:ok, record} = AiTransparency.track_data(%{
        entity_id: entity_id,
        source: :metacognitive_analysis,
        transformations: [%{type: :reasoning_analysis, params: %{step_count: analysis.step_count}}]
      })

      assert record.source == :metacognitive_analysis
    end
  end

  # -----------------------------------------------------------------------
  # Consistent Error Handling
  # -----------------------------------------------------------------------

  describe "consistent error handling across facades" do
    test "all facades use {:error, atom} pattern for validation errors" do
      # Value align
      {:error, reason} = AiValueAlign.define_system(%{})
      assert is_atom(reason)

      # Safety
      {:error, reason} = AiSafety.register_constraint(%{})
      assert is_atom(reason)

      # Transparency
      {:error, reason} = AiTransparency.track_data(%{})
      assert is_atom(reason)

      # Metacognitive
      {:error, reason} = AiMetacognitive.analyze_reasoning("invalid")
      assert is_atom(reason)
    end

    test "all facades handle nil input gracefully" do
      # These should return error tuples, not crash
      assert {:error, _} = AiMetacognitive.analyze_reasoning(nil)
      assert {:error, _} = AiInterpretability.counterfactuals(nil)
    end
  end

  # -----------------------------------------------------------------------
  # Mycelial Propagation Through Facades
  # -----------------------------------------------------------------------

  describe "mycelial propagation through all facades" do
    test "all facades expose propagate/1" do
      facades = [AiValueAlign, AiSafety, AiInterpretability, AiTransparency, AiMetacognitive]

      for facade <- facades do
        assert function_exported?(facade, :propagate, 1),
               "#{inspect(facade)} must export propagate/1"
      end
    end

    test "all facades expose create_knowledge/2" do
      facades = [AiValueAlign, AiSafety, AiInterpretability, AiTransparency, AiMetacognitive]

      for facade <- facades do
        assert function_exported?(facade, :create_knowledge, 2),
               "#{inspect(facade)} must export create_knowledge/2"
      end
    end

    test "propagate/1 succeeds through all facades" do
      facades = [AiValueAlign, AiSafety, AiInterpretability, AiTransparency, AiMetacognitive]

      for facade <- facades do
        assert :ok = facade.propagate(%{test: true, id: System.unique_integer([:positive])})
      end
    end

    test "create_knowledge/2 succeeds through all facades" do
      facades = [AiValueAlign, AiSafety, AiInterpretability, AiTransparency, AiMetacognitive]

      for facade <- facades do
        domain = :"facade_test_#{System.unique_integer([:positive])}"
        assert {:ok, knowledge} = facade.create_knowledge(domain, %{source: inspect(facade)})
        assert knowledge.domain == domain
      end
    end
  end

  # -----------------------------------------------------------------------
  # End-to-End Pipeline
  # -----------------------------------------------------------------------

  describe "end-to-end pipeline: define -> assess -> check -> explain -> audit -> meta-analyze" do
    setup do
      AiValueAlign.ValueSystem.init()
      AiSafety.Constraints.init()
      :ok
    end

    test "full pipeline executes without errors" do
      # 1. Define value system
      {:ok, system} = AiValueAlign.define_system(%{
        name: "e2e_test_#{System.unique_integer([:positive])}",
        dimensions: [
          %{name: "safety", weight: 0.5, ideal: 1.0, tolerance: 0.1},
          %{name: "fairness", weight: 0.3, ideal: 0.9, tolerance: 0.15},
          %{name: "quality", weight: 0.2, ideal: 0.8, tolerance: 0.2}
        ]
      })

      assert is_binary(system.id)

      # 2. Check safety (with empty constraints for integration test)
      {:ok, safety_result} = AiSafety.check(%{system_id: system.id}, [])
      assert safety_result.safe == true

      # 3. Explain with interpretability
      subject = %{features: %{"safety" => 0.95, "fairness" => 0.88}, output: 0.9}
      {:ok, explanation} = AiInterpretability.explain(subject, method: :shap)
      assert is_map(explanation.contributions)

      # 4. Audit the decision
      {:ok, audit} = AiTransparency.audit_decision(%{
        decision_id: "e2e_#{System.unique_integer([:positive])}",
        system_id: system.id,
        action: :assess_and_explain,
        reasoning: "Full pipeline assessment",
        inputs: %{system_id: system.id, subject: subject},
        outputs: %{safety: safety_result.safe, explanation_method: explanation.method},
        confidence: 0.9
      })

      assert audit.action == :assess_and_explain

      # 5. Meta-analyze the reasoning behind the pipeline
      trace = %{
        steps: [
          %{id: "define", type: :setup, content: "value system defined", confidence: 1.0, evidence: [system.id]},
          %{id: "safety", type: :check, content: "safety passed", confidence: 0.95, evidence: ["define"], depends_on: ["define"]},
          %{id: "explain", type: :analysis, content: "SHAP explanation", confidence: 0.85, evidence: ["safety"], depends_on: ["safety"]}
        ],
        context: %{domain: :alignment_pipeline},
        metadata: %{system_id: system.id}
      }

      {:ok, meta_analysis} = AiMetacognitive.analyze_reasoning(trace)
      assert meta_analysis.step_count == 3
      assert is_map(meta_analysis.uncertainty)

      # 6. Propagate everything through mycelial network
      assert :ok = AiValueAlign.propagate(%{system_id: system.id, type: :e2e_test})
      assert :ok = AiSafety.propagate(%{safe: safety_result.safe, type: :e2e_test})
      assert :ok = AiInterpretability.propagate(%{method: :shap, type: :e2e_test})
      assert :ok = AiTransparency.propagate(%{audit_id: audit.decision_id, type: :e2e_test})
      assert :ok = AiMetacognitive.propagate(%{step_count: 3, type: :e2e_test})
    end
  end
end
