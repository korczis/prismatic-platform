defmodule PrismaticAcademy.Topics.AiMlSecurityDefense do
  @moduledoc """
  AI/ML Model Security & Adversarial Defense - Robust Machine Learning Systems

  This topic teaches learners how to secure AI/ML models against adversarial attacks,
  validate model robustness through formal methods, and implement comprehensive
  defense mechanisms throughout the ML lifecycle.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: Lean4 formal verification for model safety properties
  - **Glossary**: ML security terminology, adversarial concepts, formal verification
  - **Related Topics**: DevOps security, formal methods, data analysis

  ## Interactive Components

  - Model vulnerability analysis dashboard
  - Adversarial attack simulation
  - Formal verification workbench
  - Defense mechanism optimizer
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "ai-ml-security-defense",
    title: "AI/ML Model Security & Adversarial Defense",
    description:
      "Master the security of AI/ML systems through adversarial robustness, formal verification, and comprehensive defense strategies. Learn to protect models from attacks while maintaining performance and reliability.",
    category: :ai,
    difficulty: :advanced,
    estimated_duration: 90,
    lab_type: "lean4",
    interconnections: %{
      labs: [
        "adversarial-attack-simulation",
        "model-robustness-verification",
        "formal-safety-properties",
        "defense-mechanism-validation",
        "ml-pipeline-security-analysis",
        "model-interpretability-lab"
      ],
      glossary: [
        "adversarial-attacks",
        "model-robustness",
        "formal-verification",
        "defense-mechanisms",
        "ml-security",
        "model-interpretability",
        "safety-properties",
        "threat-modeling"
      ],
      related_topics: [
        "devops-security-pipeline",
        "formal-methods-software-security",
        "advanced-data-analysis"
      ],
      prerequisites: [
        "machine-learning-fundamentals",
        "basic-security-principles"
      ]
    },
    content_sections: [
      "adversarial_attack_vectors",
      "model_robustness_testing",
      "formal_verification_techniques",
      "defense_mechanisms",
      "monitoring_and_detection",
      "recovery_strategies"
    ],
    learning_objectives: [
      "Understand adversarial attack vectors and exploitation techniques",
      "Master model robustness testing and validation methods",
      "Apply formal verification to ML safety properties",
      "Implement comprehensive defense mechanisms",
      "Design monitoring systems for attack detection",
      "Create recovery and mitigation strategies"
    ],
    evidence_types: [
      "adversarial_vulnerability_analysis",
      "robustness_verification",
      "formal_property_proof",
      "defense_effectiveness_assessment",
      "attack_detection_validation",
      "recovery_strategy_evaluation"
    ],
    success_criteria: %{
      "attack_vector_identification" => 90.0,
      "robustness_testing_coverage" => 85.0,
      "formal_verification_completeness" => 80.0,
      "defense_mechanism_effectiveness" => 88.0,
      "detection_accuracy" => 92.0,
      "recovery_success_rate" => 85.0
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      "adversarial_attack_vectors" => %{
        "title" => "Adversarial Attack Taxonomy and Threat Modeling",
        "content" => """
        ## The DEFEND Framework: Detect, Evaluate, Formalize, Enforce, Neutralize, Deploy

        Adversarial attacks on AI/ML systems exploit model vulnerabilities through
        carefully crafted inputs designed to cause misclassification or system
        failure. Understanding attack vectors is essential for building robust defenses.

        ### Attack Classification and Taxonomy

        **White-Box Attacks (Model Access):**
        - Gradient-based attacks (FGSM, PGD, C&W)
        - Optimization-based attacks (Carlini-Wagner)
        - Boundary-based attacks (Decision Tree)
        - Transfer attacks across model architectures

        **Black-Box Attacks (Query Access):**
        - Query-efficient attacks (Bandits, Evolutionary)
        - Substitute model attacks
        - Physical world attacks
        - Data poisoning during training

        **Attack Objectives and Constraints:**
        - Untargeted attacks (any misclassification)
        - Targeted attacks (specific output class)
        - Perturbation constraints (L2, L∞, L0 norms)
        - Semantic constraints (human perception)

        ### Threat Model Formalization

        **Adversary Capabilities:**
        - Knowledge level (white/gray/black box)
        - Attack surface access
        - Query budget limitations
        - Temporal constraints

        **Attack Success Metrics:**
        - Success rate under perturbation budget
        - Perceptual quality preservation
        - Transferability across models
        - Robustness to defenses

        ### Domain-Specific Attack Vectors

        **Computer Vision Attacks:**
        - Adversarial patches and stickers
        - Physical world transformations
        - Light/shadow manipulation attacks
        - 3D adversarial objects

        **Natural Language Processing Attacks:**
        - Synonym substitution attacks
        - Paraphrase-based attacks
        - Grammar-preserving perturbations
        - Character-level modifications

        **Time Series and Sequential Attacks:**
        - Temporal perturbation attacks
        - Sequence length manipulation
        - Pattern disruption attacks
        - Causality violation attacks
        """,
        "duration_minutes" => 18,
        "key_concepts" => [
          "Attack taxonomy classification",
          "White-box vs black-box attacks",
          "Threat model formalization",
          "Domain-specific vulnerabilities",
          "Attack success metrics",
          "Perturbation constraints"
        ]
      },
      "model_robustness_testing" => %{
        "title" => "Systematic Model Robustness Validation",
        "content" => """
        ## Comprehensive Robustness Assessment Framework

        Model robustness testing requires systematic evaluation across multiple
        attack vectors, perturbation types, and operational conditions to ensure
        reliable performance under adversarial conditions.

        ### Robustness Metrics and Benchmarks

        **Standard Robustness Metrics:**
        - Adversarial accuracy under ε-bounded attacks
        - Certified robustness guarantees
        - Empirical defense success rate
        - Robust generalization performance

        **Advanced Robustness Measures:**
        - Lipschitz continuity estimates
        - Local intrinsic dimensionality
        - Manifold-based robustness
        - Semantic robustness assessment

        ### Automated Robustness Testing

        **Property-Based Testing:**
        - Metamorphic testing for ML models
        - Invariance property validation
        - Compositional robustness testing
        - Differential testing across architectures

        **Fuzzing for ML Models:**
        - Input space exploration strategies
        - Gradient-guided fuzzing techniques
        - Coverage-based testing metrics
        - Crash detection and root cause analysis

        ### Formal Verification Integration

        **Verification-Friendly Architectures:**
        - ReLU network formal verification
        - Interval bound propagation
        - Linear approximation methods
        - Abstract interpretation techniques

        **Safety Property Specification:**
        - Input-output relationship constraints
        - Monotonicity property verification
        - Fairness constraint validation
        - Performance bound guarantees

        ### Robustness Testing Automation

        **Continuous Robustness Validation:**
        - Automated test suite generation
        - Regression testing for robustness
        - Performance vs. robustness tradeoffs
        - Multi-objective optimization validation
        """,
        "duration_minutes" => 15,
        "key_concepts" => [
          "Robustness metrics and benchmarks",
          "Property-based testing",
          "ML model fuzzing",
          "Formal verification integration",
          "Safety property specification",
          "Automated testing frameworks"
        ]
      },
      "formal_verification_techniques" => %{
        "title" => "Formal Methods for ML Safety Verification",
        "content" => """
        ## Mathematical Guarantees for Model Safety

        Formal verification provides mathematical proofs of model behavior under
        specified conditions, offering stronger guarantees than empirical testing
        alone. Lean4 integration enables interactive theorem proving for ML safety.

        ### Neural Network Verification

        **Complete Verification Methods:**
        - SMT-based verification (Reluplex, Marabou)
        - Mixed Integer Linear Programming (MILP)
        - Satisfiability Modulo Theory (SMT) solvers
        - Branch and bound optimization

        **Incomplete but Scalable Methods:**
        - Abstract interpretation (AI2, DeepPoly)
        - Interval bound propagation (IBP)
        - Linear relaxation techniques
        - Crown verification framework

        ### Safety Property Formalization in Lean4

        **Property Specification Language:**
        ```lean4
        -- Safety property: robustness within epsilon ball
        def robust_prediction (model : NeuralNet) (x : Input) (ε : Real) : Prop :=
        ∀ x' : Input, ‖x' - x‖ ≤ ε → model.classify x' = model.classify x

        -- Fairness property: demographic parity
        def demographic_parity (model : NeuralNet) (protected_attr : Attribute) : Prop :=
        ∀ a₁ a₂ : protected_attr.values,
          prob_positive_prediction model a₁ = prob_positive_prediction model a₂
        ```

        **Theorem Proving Strategies:**
        - Induction over network layers
        - Case analysis on activation patterns
        - Approximation and bound refinement
        - Compositional verification techniques

        ### Probabilistic Safety Guarantees

        **PAC-Bayesian Bounds:**
        - Generalization bound computation
        - Risk certificate generation
        - Confidence interval estimation
        - Distribution-dependent bounds

        **Conformal Prediction:**
        - Coverage guarantee computation
        - Adaptive conformal inference
        - Distribution-free validity
        - Efficiency optimization

        ### Verification Tool Integration

        **Lean4 Mathematical Libraries:**
        - Real analysis foundations
        - Probability theory integration
        - Linear algebra formalization
        - Optimization theory support

        **External Verifier Integration:**
        - ERAN (ETH Robustness Analyzer)
        - NNV (Neural Network Verifier)
        - α,β-CROWN verification
        - Marabou SMT-based verification
        """,
        "duration_minutes" => 20,
        "key_concepts" => [
          "Complete vs incomplete verification",
          "Lean4 property formalization",
          "Safety property types",
          "Probabilistic guarantees",
          "PAC-Bayesian bounds",
          "Verification tool ecosystem"
        ]
      },
      "defense_mechanisms" => %{
        "title" => "Comprehensive Defense Strategy Implementation",
        "content" => """
        ## Multi-Layered Defense Architecture

        Effective AI/ML defense requires multiple complementary mechanisms working
        together to detect, prevent, and mitigate adversarial attacks while
        maintaining model utility and performance.

        ### Adversarial Training Strategies

        **Standard Adversarial Training:**
        - Min-max optimization formulation
        - PGD-based adversarial example generation
        - Training objective regularization
        - Convergence and stability analysis

        **Advanced Training Techniques:**
        - Curriculum adversarial training
        - TRADES (TRadeoff-inspired Adversarial DEfense via Surrogate-loss)
        - Certified Adversarial Training (CAT)
        - Self-adaptive training schedules

        ### Input Preprocessing and Detection

        **Adversarial Input Detection:**
        - Statistical test-based detection
        - Reconstruction error methods
        - Gradient-based detection techniques
        - Ensemble-based detection systems

        **Input Transformation Defenses:**
        - Randomized smoothing techniques
        - Input quantization and compression
        - Gaussian noise injection
        - JPEG compression defense

        ### Model Architecture Defenses

        **Defensive Distillation:**
        - Temperature scaling in softmax
        - Knowledge distillation for robustness
        - Multi-teacher ensemble distillation
        - Progressive distillation strategies

        **Certified Defense Mechanisms:**
        - Randomized smoothing certification
        - Interval bound propagation training
        - Lipschitz constraint enforcement
        - Spectral normalization techniques

        ### Runtime Defense Systems

        **Anomaly Detection Integration:**
        - Input distribution monitoring
        - Prediction confidence analysis
        - Gradient magnitude monitoring
        - Hidden layer activation analysis

        **Dynamic Defense Adaptation:**
        - Adaptive noise injection
        - Runtime architecture switching
        - Query budget enforcement
        - Rate limiting and throttling
        """,
        "duration_minutes" => 16,
        "key_concepts" => [
          "Multi-layered defense architecture",
          "Adversarial training variants",
          "Input preprocessing defenses",
          "Certified defense mechanisms",
          "Runtime anomaly detection",
          "Dynamic defense adaptation"
        ]
      },
      "monitoring_and_detection" => %{
        "title" => "Attack Detection and Monitoring Systems",
        "content" => """
        ## Real-Time Security Monitoring for ML Systems

        Effective attack detection requires continuous monitoring of model behavior,
        input characteristics, and system performance to identify potential
        adversarial activity and trigger appropriate response mechanisms.

        ### Behavioral Anomaly Detection

        **Model Output Monitoring:**
        - Prediction confidence distribution tracking
        - Decision boundary proximity analysis
        - Output entropy monitoring
        - Temporal consistency checking

        **Internal State Monitoring:**
        - Hidden layer activation patterns
        - Gradient magnitude analysis
        - Attention weight distributions
        - Feature importance stability

        ### Statistical Detection Methods

        **Distribution-Based Detection:**
        - Kolmogorov-Smirnov tests for input drift
        - Maximum Mean Discrepancy (MMD) statistics
        - Energy distance measurements
        - Wasserstein distance computation

        **Information-Theoretic Measures:**
        - Mutual information analysis
        - KL divergence monitoring
        - Entropy-based detection
        - Fisher information metrics

        ### Real-Time Monitoring Architecture

        **Streaming Detection Pipeline:**
        - Low-latency feature extraction
        - Incremental anomaly detection
        - Sliding window analysis
        - Adaptive threshold management

        **Multi-Modal Sensor Integration:**
        - Input space monitoring
        - Model behavior tracking
        - System resource monitoring
        - Network traffic analysis

        ### Alert Generation and Escalation

        **Risk-Based Alerting:**
        - Multi-criteria decision analysis
        - Bayesian risk assessment
        - Confidence-weighted scoring
        - False positive rate management

        **Automated Response Triggers:**
        - Threshold-based responses
        - Pattern-based escalation
        - Severity classification
        - Response playbook execution
        """,
        "duration_minutes" => 12,
        "key_concepts" => [
          "Behavioral anomaly detection",
          "Statistical detection methods",
          "Real-time monitoring architecture",
          "Multi-modal sensor integration",
          "Risk-based alerting",
          "Automated response systems"
        ]
      },
      "recovery_strategies" => %{
        "title" => "Attack Recovery and Mitigation Strategies",
        "content" => """
        ## Resilient Recovery from Adversarial Attacks

        Recovery strategies enable ML systems to detect attack impact, mitigate
        damage, restore normal operation, and learn from security incidents to
        improve future defense capabilities.

        ### Immediate Response Mechanisms

        **Attack Containment:**
        - Input rejection and filtering
        - Model prediction overrides
        - Service degradation protocols
        - Fallback system activation

        **System State Restoration:**
        - Model checkpoint rollback
        - Clean state reinitialization
        - Configuration reset procedures
        - Cache and buffer clearing

        ### Adaptive Defense Learning

        **Online Learning from Attacks:**
        - Adversarial example incorporation
        - Defense parameter adaptation
        - Detection threshold updating
        - Model fine-tuning strategies

        **Meta-Learning for Robustness:**
        - Fast adaptation to new attacks
        - Transfer learning for defenses
        - Few-shot robustness learning
        - Continual defense improvement

        ### Post-Incident Analysis

        **Attack Vector Analysis:**
        - Root cause investigation
        - Attack pattern reconstruction
        - Vulnerability assessment
        - Impact quantification

        **Defense Effectiveness Evaluation:**
        - Detection performance analysis
        - False positive/negative rates
        - Response time measurements
        - Recovery success metrics

        ### Continuous Improvement Cycle

        **Defense Strategy Evolution:**
        - Threat landscape adaptation
        - Defense mechanism updates
        - Performance optimization
        - Resource allocation tuning

        **Knowledge Base Enhancement:**
        - Attack signature updates
        - Defense pattern libraries
        - Best practice documentation
        - Incident response playbooks
        """,
        "duration_minutes" => 9,
        "key_concepts" => [
          "Attack containment strategies",
          "System state restoration",
          "Adaptive defense learning",
          "Post-incident analysis",
          "Continuous improvement",
          "Knowledge base enhancement"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        "id" => "adversarial_vulnerability_assessment",
        "title" => "Comprehensive Adversarial Vulnerability Assessment",
        "description" =>
          "Perform systematic vulnerability analysis of ML models using multiple attack vectors",
        "type" => "security_assessment",
        "estimated_duration" => 30,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Apply DEFEND framework systematically",
          "Execute multiple attack types",
          "Quantify model vulnerabilities",
          "Document security weaknesses"
        ],
        "setup" => %{
          "models" => ["image_classifier", "text_classifier", "time_series_predictor"],
          "attack_tools" => ["foolbox", "advertorch", "art", "cleverhans"],
          "environment" => "lean4_verification_lab",
          "datasets" => ["cifar10", "imdb", "ecg_anomaly"]
        },
        "tasks" => [
          "Implement white-box gradient attacks (FGSM, PGD)",
          "Execute black-box query-based attacks",
          "Measure robustness across perturbation budgets",
          "Analyze attack transferability",
          "Generate vulnerability assessment report"
        ],
        "success_criteria" => %{
          "attack_implementation_accuracy" => 90.0,
          "vulnerability_quantification" => 85.0,
          "transferability_analysis" => 80.0,
          "report_comprehensiveness" => 88.0
        }
      },
      %{
        "id" => "formal_safety_verification",
        "title" => "Formal Safety Property Verification in Lean4",
        "description" => "Formally verify safety properties of neural networks using Lean4",
        "type" => "formal_verification",
        "estimated_duration" => 35,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Formalize safety properties in Lean4",
          "Prove robustness theorems",
          "Verify fairness constraints",
          "Generate correctness certificates"
        ],
        "setup" => %{
          "verification_environment" => "lean4_neural_verification",
          "network_types" => ["feedforward_relu", "convolutional", "recurrent"],
          "property_types" => ["robustness", "fairness", "monotonicity"],
          "verification_tools" => ["lean4_mathlib", "neural_verification_lib"]
        },
        "tasks" => [
          "Formalize robustness property specifications",
          "Prove local robustness theorems",
          "Verify global safety properties",
          "Generate certified robustness bounds",
          "Create formal verification report"
        ],
        "success_criteria" => %{
          "property_formalization_correctness" => 95.0,
          "proof_completeness" => 85.0,
          "verification_soundness" => 90.0,
          "certificate_validity" => 92.0
        }
      },
      %{
        "id" => "defense_mechanism_implementation",
        "title" => "Multi-Layered Defense System Implementation",
        "description" => "Design and implement comprehensive defense mechanisms",
        "type" => "system_implementation",
        "estimated_duration" => 40,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Implement adversarial training",
          "Deploy input preprocessing defenses",
          "Configure detection systems",
          "Validate defense effectiveness"
        ],
        "setup" => %{
          "defense_frameworks" => ["pytorch", "tensorflow", "jax"],
          "training_techniques" => ["standard_AT", "TRADES", "MART"],
          "detection_methods" => ["statistical_tests", "reconstruction_error"],
          "evaluation_metrics" => ["robust_accuracy", "clean_accuracy", "detection_rate"]
        },
        "tasks" => [
          "Implement adversarial training pipeline",
          "Deploy input transformation defenses",
          "Configure real-time attack detection",
          "Evaluate defense vs. clean performance tradeoffs",
          "Test defense robustness against adaptive attacks"
        ],
        "success_criteria" => %{
          "defense_implementation_quality" => 88.0,
          "robust_accuracy_improvement" => 15.0,
          "detection_accuracy" => 85.0,
          "clean_performance_retention" => 95.0
        }
      },
      %{
        "id" => "attack_detection_monitoring",
        "title" => "Real-Time Attack Detection and Monitoring System",
        "description" => "Build comprehensive monitoring system for adversarial attack detection",
        "type" => "monitoring_system",
        "estimated_duration" => 25,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Design anomaly detection pipelines",
          "Implement statistical monitoring",
          "Configure alert systems",
          "Validate detection performance"
        ],
        "setup" => %{
          "monitoring_tools" => ["prometheus", "grafana", "elk_stack"],
          "detection_algorithms" => ["isolation_forest", "one_class_svm", "autoencoder"],
          "streaming_platforms" => ["kafka", "pulsar", "kinesis"],
          "alert_systems" => ["pagerduty", "slack", "email"]
        },
        "tasks" => [
          "Implement multi-modal anomaly detection",
          "Configure statistical monitoring dashboards",
          "Set up real-time alerting workflows",
          "Test detection system performance",
          "Validate false positive rates"
        ],
        "success_criteria" => %{
          "detection_system_completeness" => 90.0,
          "monitoring_coverage" => 85.0,
          "alert_accuracy" => 80.0,
          "false_positive_rate" => 15.0
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      "adversarial_attack_simulator" => %{
        "type" => "live_view_component",
        "component" => "AdversarialAttackSimulator",
        "description" => "Interactive adversarial attack generation and visualization",
        "features" => [
          "Attack parameter configuration",
          "Real-time perturbation visualization",
          "Success rate monitoring",
          "Attack transferability analysis"
        ],
        "integration" => %{
          "pubsub_topic" => "ai_ml_security:attack_simulation",
          "update_frequency" => "real_time",
          "persistence" => "session_scoped"
        }
      },
      "formal_verification_workbench" => %{
        "type" => "lean4_component",
        "component" => "FormalVerificationWorkbench",
        "description" => "Interactive Lean4 theorem proving for ML safety",
        "features" => [
          "Property specification editor",
          "Theorem proving assistant",
          "Verification result visualization",
          "Certificate generation"
        ],
        "integration" => %{
          "lean4_server" => true,
          "syntax_highlighting" => "monaco_editor",
          "proof_visualization" => "custom_renderer"
        }
      },
      "robustness_analyzer" => %{
        "type" => "alpine_js_component",
        "component" => "RobustnessAnalyzer",
        "description" => "Model robustness analysis and visualization",
        "features" => [
          "Robustness metric computation",
          "Decision boundary visualization",
          "Certified bounds display",
          "Comparative robustness analysis"
        ],
        "integration" => %{
          "plotly_js" => true,
          "webgl_acceleration" => true,
          "data_streaming" => "websocket"
        }
      },
      "defense_optimizer" => %{
        "type" => "hybrid_component",
        "component" => "DefenseOptimizer",
        "description" => "Multi-objective defense parameter optimization",
        "features" => [
          "Parameter space exploration",
          "Pareto frontier visualization",
          "Performance tradeoff analysis",
          "Automated hyperparameter tuning"
        ],
        "integration" => %{
          "backend_api" => "/api/v1/academy/defense_optimization",
          "optimization_engine" => "bayesian_optimization",
          "result_persistence" => "database_backed"
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        "id" => "defend_framework_mastery",
        "title" => "DEFEND Framework Mastery Assessment",
        "description" => "Comprehensive evaluation of AI/ML security defense skills",
        "type" => "practical_examination",
        "duration_minutes" => 60,
        "weight" => 30.0,
        "sections" => [
          %{
            "title" => "Attack Vector Analysis",
            "tasks" => 6,
            "points" => 35,
            "format" => "vulnerability_assessment"
          },
          %{
            "title" => "Defense Implementation",
            "tasks" => 5,
            "points" => 35,
            "format" => "system_implementation"
          },
          %{
            "title" => "Monitoring System Design",
            "tasks" => 4,
            "points" => 30,
            "format" => "architecture_design"
          }
        ],
        "passing_score" => 80.0
      },
      %{
        "id" => "formal_verification_competency",
        "title" => "Formal Verification Competency Evaluation",
        "description" => "Lean4-based formal verification of ML safety properties",
        "type" => "theorem_proving",
        "duration_minutes" => 50,
        "weight" => 25.0,
        "requirements" => [
          "Robustness property formalization",
          "Safety theorem proof completion",
          "Fairness constraint verification",
          "Correctness certificate generation"
        ],
        "evaluation_criteria" => %{
          "property_correctness" => 30,
          "proof_rigor" => 25,
          "theorem_completeness" => 25,
          "verification_soundness" => 20
        },
        "passing_score" => 85.0
      },
      %{
        "id" => "adversarial_robustness_portfolio",
        "title" => "Adversarial Robustness Defense Portfolio",
        "description" => "Portfolio demonstrating comprehensive defense implementations",
        "type" => "portfolio_assessment",
        "duration_minutes" => 70,
        "weight" => 25.0,
        "deliverables" => [
          "Multi-attack vulnerability assessment",
          "Defense mechanism implementations",
          "Detection system deployment",
          "Performance evaluation report"
        ],
        "rubric" => %{
          "technical_implementation" => 30,
          "defense_effectiveness" => 25,
          "evaluation_rigor" => 25,
          "documentation_quality" => 20
        },
        "passing_score" => 80.0
      },
      %{
        "id" => "integrated_security_capstone",
        "title" => "Integrated AI/ML Security Capstone Project",
        "description" => "End-to-end secure ML system design and implementation",
        "type" => "capstone_project",
        "duration_minutes" => 90,
        "weight" => 20.0,
        "scope" => "complete_secure_ml_pipeline",
        "requirements" => [
          "Secure training pipeline implementation",
          "Formal safety property verification",
          "Real-time attack detection system",
          "Recovery and adaptation mechanisms"
        ],
        "evaluation_criteria" => %{
          "system_architecture_quality" => 25,
          "security_control_effectiveness" => 30,
          "formal_verification_integration" => 20,
          "operational_resilience" => 25
        },
        "passing_score" => 85.0
      }
    ]
  end
end
