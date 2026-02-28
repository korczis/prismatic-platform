defmodule PrismaticAcademy.Topics.AiMlSecurityDefenseTest do
  @moduledoc """
  Test suite for AI/ML Model Security & Adversarial Defense topic module.

  Validates topic registration, formal verification integration, Lean4 lab type,
  adversarial defense mechanisms, and comprehensive security assessment.
  """

  use ExUnit.Case, async: true

  alias PrismaticAcademy.Topics.AiMlSecurityDefense

  describe "topic behavior compliance" do
    test "implements all required callbacks" do
      assert function_exported?(AiMlSecurityDefense, :get_config, 0)
      assert function_exported?(AiMlSecurityDefense, :get_content, 0)
      assert function_exported?(AiMlSecurityDefense, :get_exercises, 0)
      assert function_exported?(AiMlSecurityDefense, :get_interactive_components, 0)
      assert function_exported?(AiMlSecurityDefense, :get_assessments, 0)
    end

    test "config returns proper structure for advanced AI/ML security topic" do
      config = AiMlSecurityDefense.get_config()

      assert config.slug == "ai-ml-security-defense"
      assert config.title == "AI/ML Model Security & Adversarial Defense"
      assert config.category == :ai
      assert config.difficulty == :advanced
      assert config.estimated_duration == 90
      assert config.lab_type == "lean4"

      assert is_list(config.content_sections)
      assert length(config.content_sections) == 6
      assert "adversarial_attack_vectors" in config.content_sections
      assert "formal_verification_techniques" in config.content_sections
      assert "defense_mechanisms" in config.content_sections

      assert is_list(config.learning_objectives)
      assert length(config.learning_objectives) == 6

      assert is_map(config.interconnections)
      assert is_list(config.interconnections.labs)
      assert length(config.interconnections.labs) == 6
      assert is_list(config.interconnections.glossary)
      assert length(config.interconnections.glossary) == 8
    end

    test "config validates AI/ML security-focused success criteria" do
      config = AiMlSecurityDefense.get_config()

      assert is_map(config.success_criteria)
      assert config.success_criteria["attack_vector_identification"] == 90.0
      assert config.success_criteria["robustness_testing_coverage"] == 85.0
      assert config.success_criteria["formal_verification_completeness"] == 80.0
      assert config.success_criteria["defense_mechanism_effectiveness"] == 88.0
      assert config.success_criteria["detection_accuracy"] == 92.0
      assert config.success_criteria["recovery_success_rate"] == 85.0
    end
  end

  describe "content structure validation" do
    test "returns complete AI/ML security-focused content sections" do
      content = AiMlSecurityDefense.get_content()

      assert is_map(content)
      assert map_size(content) == 6

      expected_sections = [
        "adversarial_attack_vectors",
        "model_robustness_testing",
        "formal_verification_techniques",
        "defense_mechanisms",
        "monitoring_and_detection",
        "recovery_strategies"
      ]

      for section <- expected_sections do
        assert Map.has_key?(content, section)
        section_content = content[section]

        assert is_map(section_content)
        assert is_binary(section_content["title"])
        assert is_binary(section_content["content"])
        assert is_integer(section_content["duration_minutes"])
        assert is_list(section_content["key_concepts"])
        assert length(section_content["key_concepts"]) >= 4
      end
    end

    test "content sections have proper DEFEND framework integration" do
      content = AiMlSecurityDefense.get_content()

      attack_vectors_section = content["adversarial_attack_vectors"]
      assert String.contains?(attack_vectors_section["content"], "DEFEND Framework")

      assert String.contains?(
               attack_vectors_section["content"],
               "Detect, Evaluate, Formalize, Enforce, Neutralize, Deploy"
             )

      key_concepts = attack_vectors_section["key_concepts"]
      assert "Attack taxonomy classification" in key_concepts
      assert "White-box vs black-box attacks" in key_concepts
      assert "Threat model formalization" in key_concepts
    end

    test "validates advanced AI/ML security topics coverage" do
      content = AiMlSecurityDefense.get_content()

      # Adversarial attack content
      attack_content = content["adversarial_attack_vectors"]["content"]
      assert String.contains?(attack_content, "Attack Classification and Taxonomy")
      assert String.contains?(attack_content, "White-Box Attacks")
      assert String.contains?(attack_content, "Black-Box Attacks")
      assert String.contains?(attack_content, "Physical world attacks")

      # Formal verification content
      verification_content = content["formal_verification_techniques"]["content"]
      assert String.contains?(verification_content, "Mathematical Guarantees")
      assert String.contains?(verification_content, "Neural Network Verification")
      assert String.contains?(verification_content, "Safety Property Formalization in Lean4")
      assert String.contains?(verification_content, "PAC-Bayesian Bounds")

      # Defense mechanisms content
      defense_content = content["defense_mechanisms"]["content"]
      assert String.contains?(defense_content, "Multi-Layered Defense Architecture")
      assert String.contains?(defense_content, "Adversarial Training")
      assert String.contains?(defense_content, "Certified Defense Mechanisms")
    end

    test "validates Lean4 formal verification integration" do
      content = AiMlSecurityDefense.get_content()

      verification_content = content["formal_verification_techniques"]["content"]

      # Check for Lean4-specific content
      assert String.contains?(verification_content, "Lean4")
      assert String.contains?(verification_content, "```lean4")
      assert String.contains?(verification_content, "robust_prediction")
      assert String.contains?(verification_content, "demographic_parity")
      assert String.contains?(verification_content, "Theorem Proving Strategies")
      assert String.contains?(verification_content, "Lean4 Mathematical Libraries")
    end
  end

  describe "exercise structure validation for formal verification" do
    test "returns proper exercise definitions with Lean4 integration" do
      exercises = AiMlSecurityDefense.get_exercises()

      assert is_list(exercises)
      assert length(exercises) == 4

      for exercise <- exercises do
        assert is_map(exercise)
        assert is_binary(exercise["id"])
        assert is_binary(exercise["title"])
        assert is_binary(exercise["description"])
        assert is_binary(exercise["type"])
        assert is_integer(exercise["estimated_duration"])
        assert is_atom(exercise["difficulty"])
        assert is_list(exercise["learning_objectives"])
        assert is_map(exercise["setup"])
        assert is_list(exercise["tasks"])
        assert is_map(exercise["success_criteria"])
      end
    end

    test "validates formal verification exercise with Lean4" do
      exercises = AiMlSecurityDefense.get_exercises()

      verification_exercise = Enum.find(exercises, &(&1["id"] == "formal_safety_verification"))

      assert verification_exercise["type"] == "formal_verification"
      assert verification_exercise["difficulty"] == :advanced
      assert verification_exercise["estimated_duration"] == 35

      setup = verification_exercise["setup"]
      assert setup["verification_environment"] == "lean4_neural_verification"

      network_types = setup["network_types"]
      assert "feedforward_relu" in network_types
      assert "convolutional" in network_types
      assert "recurrent" in network_types

      property_types = setup["property_types"]
      assert "robustness" in property_types
      assert "fairness" in property_types
      assert "monotonicity" in property_types

      verification_tools = setup["verification_tools"]
      assert "lean4_mathlib" in verification_tools
      assert "neural_verification_lib" in verification_tools

      success_criteria = verification_exercise["success_criteria"]
      assert success_criteria["property_formalization_correctness"] == 95.0
      assert success_criteria["proof_completeness"] == 85.0
      assert success_criteria["verification_soundness"] == 90.0
    end

    test "validates adversarial vulnerability assessment exercise" do
      exercises = AiMlSecurityDefense.get_exercises()

      vulnerability_exercise =
        Enum.find(exercises, &(&1["id"] == "adversarial_vulnerability_assessment"))

      assert vulnerability_exercise["type"] == "security_assessment"
      assert vulnerability_exercise["difficulty"] == :advanced

      setup = vulnerability_exercise["setup"]

      models = setup["models"]
      assert "image_classifier" in models
      assert "text_classifier" in models
      assert "time_series_predictor" in models

      attack_tools = setup["attack_tools"]
      assert "foolbox" in attack_tools
      assert "advertorch" in attack_tools
      assert "art" in attack_tools
      assert "cleverhans" in attack_tools

      assert setup["environment"] == "lean4_verification_lab"

      success_criteria = vulnerability_exercise["success_criteria"]
      assert success_criteria["attack_implementation_accuracy"] == 90.0
      assert success_criteria["vulnerability_quantification"] == 85.0
    end

    test "validates defense mechanism implementation exercise" do
      exercises = AiMlSecurityDefense.get_exercises()

      defense_exercise = Enum.find(exercises, &(&1["id"] == "defense_mechanism_implementation"))

      assert defense_exercise["type"] == "system_implementation"
      assert defense_exercise["estimated_duration"] == 40

      setup = defense_exercise["setup"]

      defense_frameworks = setup["defense_frameworks"]
      assert "pytorch" in defense_frameworks
      assert "tensorflow" in defense_frameworks
      assert "jax" in defense_frameworks

      training_techniques = setup["training_techniques"]
      assert "standard_AT" in training_techniques
      assert "TRADES" in training_techniques
      assert "MART" in training_techniques

      success_criteria = defense_exercise["success_criteria"]
      assert success_criteria["defense_implementation_quality"] == 88.0
      assert success_criteria["robust_accuracy_improvement"] == 15.0
      assert success_criteria["clean_performance_retention"] == 95.0
    end
  end

  describe "interactive components validation for AI/ML security" do
    test "returns proper component definitions with AI/ML security integration" do
      components = AiMlSecurityDefense.get_interactive_components()

      assert is_map(components)
      assert map_size(components) == 4

      expected_components = [
        "adversarial_attack_simulator",
        "formal_verification_workbench",
        "robustness_analyzer",
        "defense_optimizer"
      ]

      for component_key <- expected_components do
        assert Map.has_key?(components, component_key)
        component = components[component_key]

        assert is_map(component)
        assert is_binary(component["type"])
        assert is_binary(component["component"])
        assert is_binary(component["description"])
        assert is_list(component["features"])
        assert is_map(component["integration"])
      end
    end

    test "validates formal verification workbench component" do
      components = AiMlSecurityDefense.get_interactive_components()

      workbench = components["formal_verification_workbench"]

      assert workbench["type"] == "lean4_component"
      assert workbench["component"] == "FormalVerificationWorkbench"

      features = workbench["features"]
      assert "Property specification editor" in features
      assert "Theorem proving assistant" in features
      assert "Verification result visualization" in features
      assert "Certificate generation" in features

      integration = workbench["integration"]
      assert integration["lean4_server"] == true
      assert integration["syntax_highlighting"] == "monaco_editor"
      assert integration["proof_visualization"] == "custom_renderer"
    end

    test "validates adversarial attack simulator" do
      components = AiMlSecurityDefense.get_interactive_components()

      simulator = components["adversarial_attack_simulator"]

      assert simulator["type"] == "live_view_component"

      features = simulator["features"]
      assert "Attack parameter configuration" in features
      assert "Real-time perturbation visualization" in features
      assert "Success rate monitoring" in features
      assert "Attack transferability analysis" in features

      integration = simulator["integration"]
      assert integration["pubsub_topic"] == "ai_ml_security:attack_simulation"
      assert integration["update_frequency"] == "real_time"
    end

    test "validates defense optimizer component" do
      components = AiMlSecurityDefense.get_interactive_components()

      optimizer = components["defense_optimizer"]

      assert optimizer["type"] == "hybrid_component"

      features = optimizer["features"]
      assert "Parameter space exploration" in features
      assert "Pareto frontier visualization" in features
      assert "Performance tradeoff analysis" in features
      assert "Automated hyperparameter tuning" in features

      integration = optimizer["integration"]
      assert integration["backend_api"] == "/api/v1/academy/defense_optimization"
      assert integration["optimization_engine"] == "bayesian_optimization"
    end
  end

  describe "assessment structure validation for AI/ML security competency" do
    test "returns proper assessment definitions with high security standards" do
      assessments = AiMlSecurityDefense.get_assessments()

      assert is_list(assessments)
      assert length(assessments) == 4

      for assessment <- assessments do
        assert is_map(assessment)
        assert is_binary(assessment["id"])
        assert is_binary(assessment["title"])
        assert is_binary(assessment["description"])
        assert is_binary(assessment["type"])
        assert is_integer(assessment["duration_minutes"])
        assert is_float(assessment["weight"])
        assert is_float(assessment["passing_score"])

        # AI/ML security assessments should have high passing scores
        assert assessment["passing_score"] >= 80.0
        assert assessment["passing_score"] <= 85.0
      end
    end

    test "validates formal verification competency assessment" do
      assessments = AiMlSecurityDefense.get_assessments()

      verification_assessment =
        Enum.find(assessments, &(&1["id"] == "formal_verification_competency"))

      assert verification_assessment["type"] == "theorem_proving"
      assert verification_assessment["duration_minutes"] == 50
      assert verification_assessment["passing_score"] == 85.0

      requirements = verification_assessment["requirements"]
      assert "Robustness property formalization" in requirements
      assert "Safety theorem proof completion" in requirements
      assert "Fairness constraint verification" in requirements
      assert "Correctness certificate generation" in requirements

      criteria = verification_assessment["evaluation_criteria"]
      assert criteria["property_correctness"] == 30
      assert criteria["proof_rigor"] == 25
      assert criteria["theorem_completeness"] == 25
      assert criteria["verification_soundness"] == 20

      # Criteria should sum to 100
      total_criteria = criteria |> Map.values() |> Enum.sum()
      assert total_criteria == 100
    end

    test "validates adversarial robustness portfolio assessment" do
      assessments = AiMlSecurityDefense.get_assessments()

      portfolio_assessment =
        Enum.find(assessments, &(&1["id"] == "adversarial_robustness_portfolio"))

      assert portfolio_assessment["type"] == "portfolio_assessment"
      assert portfolio_assessment["duration_minutes"] == 70
      assert portfolio_assessment["weight"] == 25.0

      deliverables = portfolio_assessment["deliverables"]
      assert "Multi-attack vulnerability assessment" in deliverables
      assert "Defense mechanism implementations" in deliverables
      assert "Detection system deployment" in deliverables
      assert "Performance evaluation report" in deliverables

      rubric = portfolio_assessment["rubric"]
      assert rubric["technical_implementation"] == 30
      assert rubric["defense_effectiveness"] == 25
      assert rubric["evaluation_rigor"] == 25
      assert rubric["documentation_quality"] == 20
    end

    test "validates integrated security capstone project" do
      assessments = AiMlSecurityDefense.get_assessments()

      capstone = Enum.find(assessments, &(&1["type"] == "capstone_project"))

      assert capstone["scope"] == "complete_secure_ml_pipeline"
      assert capstone["passing_score"] == 85.0

      requirements = capstone["requirements"]
      assert "Secure training pipeline implementation" in requirements
      assert "Formal safety property verification" in requirements
      assert "Real-time attack detection system" in requirements
      assert "Recovery and adaptation mechanisms" in requirements

      criteria = capstone["evaluation_criteria"]
      assert criteria["system_architecture_quality"] == 25
      assert criteria["security_control_effectiveness"] == 30
      assert criteria["formal_verification_integration"] == 20
      assert criteria["operational_resilience"] == 25
    end
  end

  describe "AI/ML security framework integration" do
    test "DEFEND framework is properly integrated throughout content" do
      content = AiMlSecurityDefense.get_content()

      attack_content = content["adversarial_attack_vectors"]["content"]

      # Check for DEFEND framework components (listed in framework header)
      assert String.contains?(attack_content, "Detect")
      assert String.contains?(attack_content, "Evaluate")
      assert String.contains?(attack_content, "Formalize")
      assert String.contains?(attack_content, "Enforce")
      assert String.contains?(attack_content, "Neutralize")
      assert String.contains?(attack_content, "Deploy")
    end

    test "adversarial ML concepts are comprehensively covered" do
      content = AiMlSecurityDefense.get_content()

      # Attack taxonomy concepts
      attack_content = content["adversarial_attack_vectors"]["content"]
      assert String.contains?(attack_content, "Gradient-based attacks")
      assert String.contains?(attack_content, "FGSM")
      assert String.contains?(attack_content, "PGD")
      assert String.contains?(attack_content, "Carlini-Wagner")
      assert String.contains?(attack_content, "Transfer attacks")

      # Robustness testing concepts
      robustness_content = content["model_robustness_testing"]["content"]
      assert String.contains?(robustness_content, "Adversarial accuracy")
      assert String.contains?(robustness_content, "Certified robustness")
      assert String.contains?(robustness_content, "Metamorphic testing")
      assert String.contains?(robustness_content, "Property-Based Testing")

      # Defense mechanism concepts
      defense_content = content["defense_mechanisms"]["content"]
      assert String.contains?(defense_content, "Adversarial Training")
      assert String.contains?(defense_content, "Randomized smoothing")
      assert String.contains?(defense_content, "Defensive Distillation")
      assert String.contains?(defense_content, "Certified Defense")
    end

    test "formal verification concepts are properly integrated" do
      content = AiMlSecurityDefense.get_content()

      verification_content = content["formal_verification_techniques"]["content"]

      assert String.contains?(verification_content, "Complete Verification Methods")
      assert String.contains?(verification_content, "SMT-based verification")
      assert String.contains?(verification_content, "Reluplex")
      assert String.contains?(verification_content, "Abstract interpretation")
      assert String.contains?(verification_content, "Interval bound propagation")
      assert String.contains?(verification_content, "Conformal Prediction")
    end
  end

  describe "interconnection specification for AI/ML security ecosystem" do
    test "interconnections follow proper AI/ML security learning path structure" do
      config = AiMlSecurityDefense.get_config()
      interconnections = config.interconnections

      assert is_list(interconnections.labs)
      assert length(interconnections.labs) == 6

      labs = interconnections.labs
      assert "adversarial-attack-simulation" in labs
      assert "model-robustness-verification" in labs
      assert "formal-safety-properties" in labs
      assert "defense-mechanism-validation" in labs

      assert is_list(interconnections.glossary)
      assert length(interconnections.glossary) == 8

      glossary_terms = interconnections.glossary
      assert "adversarial-attacks" in glossary_terms
      assert "model-robustness" in glossary_terms
      assert "formal-verification" in glossary_terms
      assert "defense-mechanisms" in glossary_terms
      assert "safety-properties" in glossary_terms

      assert is_list(interconnections.related_topics)
      related_topics = interconnections.related_topics
      assert "devops-security-pipeline" in related_topics
      assert "formal-methods-software-security" in related_topics
      assert "advanced-data-analysis" in related_topics
    end

    test "prerequisites are appropriate for advanced AI/ML security topic" do
      config = AiMlSecurityDefense.get_config()
      prerequisites = config.interconnections.prerequisites

      assert is_list(prerequisites)
      assert length(prerequisites) == 2
      assert "machine-learning-fundamentals" in prerequisites
      assert "basic-security-principles" in prerequisites
    end
  end

  describe "Lean4 lab type compliance" do
    test "lab type is configured for Lean4 formal verification" do
      config = AiMlSecurityDefense.get_config()
      assert config.lab_type == "lean4"
    end

    test "exercises are designed for formal verification" do
      exercises = AiMlSecurityDefense.get_exercises()

      formal_verification_exercises =
        Enum.filter(exercises, fn exercise ->
          exercise["type"] == "formal_verification" or
            String.contains?(exercise["description"], "formal") or
            String.contains?(exercise["description"], "Lean4")
        end)

      assert length(formal_verification_exercises) >= 1
    end

    test "interactive components support Lean4 integration" do
      components = AiMlSecurityDefense.get_interactive_components()

      lean4_components =
        Enum.filter(components, fn {_key, component} ->
          component["type"] == "lean4_component" or
            (component["integration"] && component["integration"]["lean4_server"] == true)
        end)

      assert length(lean4_components) >= 1
    end
  end
end
