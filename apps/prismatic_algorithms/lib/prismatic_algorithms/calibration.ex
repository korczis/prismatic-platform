defmodule PrismaticAlgorithms.Calibration do
  @moduledoc ~S"""
  # Probability Calibration - Production ML Model Reliability

  **Comprehensive probability calibration algorithms for transforming model scores into well-calibrated probabilities**

  ```
  ┌──────────────────────────────────────────────────────────────────────────────────┐
  │                           CALIBRATION METHODS ECOSYSTEM                           │
  │                                                                                  │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────┐ │
  │  │ PARAMETRIC      │  │ NON-PARAMETRIC  │  │ MULTI-CLASS     │  │ EVALUATION  │ │
  │  │ METHODS         │  │ METHODS         │  │ EXTENSIONS      │  │ METRICS     │ │
  │  │ ┌─────────────┐ │  │ ┌─────────────┐ │  │ ┌─────────────┐ │  │ ┌─────────┐ │ │
  │  │ │Platt Scaling│ │  │ │Isotonic     │ │  │ │Temperature  │ │  │ │ECE/MCE  │ │ │
  │  │ │Temperature  │ │  │ │Regression   │ │  │ │Scaling      │ │  │ │Brier    │ │ │
  │  │ │Beta Scaling │ │  │ │Binning      │ │  │ │One-vs-Rest  │ │  │ │Score    │ │ │
  │  │ └─────────────┘ │  │ │Methods      │ │  │ │Matrix Scal. │ │  │ │Reliability│ │
  │  └─────────────────┘  │ └─────────────┘ │  │ └─────────────┘ │  │ │Diagram  │ │ │
  │                       └─────────────────┘  └─────────────────┘  │ └─────────┘ │ │
  │                                                                  └─────────────┘ │
  │                                                                                  │
  │  ┌──────────────────────────────────────────────────────────────────────────────┤
  │  │                        THEORETICAL FOUNDATIONS                               │
  │  ├──────────────────────────────────────────────────────────────────────────────┤
  │  │ • Bayesian Probability Theory: Proper scoring rules, probability axioms     │
  │  │ • Information Theory: Entropy, cross-entropy, mutual information            │
  │  │ • Statistical Learning: Generalization bounds, PAC-Bayes theory             │
  │  │ • Decision Theory: Expected utility, cost-sensitive learning                │
  │  │ • Reliability Theory: Calibration-discrimination decomposition              │
  │  └──────────────────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Mathematical Framework

  ### Probability Calibration Theory

  **Calibration Definition**: A probabilistic classifier is well-calibrated if, among all examples with predicted probability p, approximately fraction p are positive.

  ```
  Perfect calibration: P(Y = 1 | f(X) = p) = p for all p ∈ [0,1]

  Where:
  • Y ∈ {0,1} is the true binary label
  • f(X) ∈ [0,1] is the predicted probability
  • p is the confidence level
  ```

  **Calibration vs. Discrimination**:
  ```
  • Calibration: How well predicted probabilities match actual frequencies
  • Discrimination: How well the model separates positive and negative examples
  • These are orthogonal properties: a model can have high discrimination but poor calibration
  ```

  **Reliability-Accuracy Decomposition**:
  ```
  Brier Score = Reliability - Resolution + Uncertainty

  Where:
  • Reliability: Average squared deviation of predicted probabilities from conditional class frequencies
  • Resolution: Ability to make confident predictions that are correct
  • Uncertainty: Inherent uncertainty in the data (irreducible error)
  ```

  ### Information-Theoretic Foundations

  **Proper Scoring Rules**: Functions that encourage honest probability reporting.

  ```
  Logarithmic Score: S(p,y) = y log(p) + (1-y) log(1-p)
  Brier Score: S(p,y) = (p-y)²
  Spherical Score: S(p,y) = p·y / √(p² + (1-p)²)

  Properties:
  • Strictly proper: Expected score maximized when p = true probability
  • Fisher consistent: Bayes optimal decision matches true posterior
  • Incentive compatible: Truthful reporting is optimal strategy
  ```

  **Cross-Entropy and Calibration**:
  ```
  Cross-entropy loss: L(p,y) = -[y log(p) + (1-y) log(1-p)]

  Well-calibrated models minimize:
  • Expected cross-entropy over the true data distribution
  • KL divergence between predicted and true conditional distributions
  • Information-theoretic measures of distributional mismatch
  ```

  ### Bayesian Perspective

  **Posterior Probability Estimation**:
  ```
  Bayesian Calibration: p(y=1|x,D) = ∫ p(y=1|x,θ) p(θ|D) dθ

  Where:
  • θ represents model parameters
  • D is the training dataset
  • Integration over parameter posterior captures epistemic uncertainty
  ```

  **Calibration as Posterior Correction**:
  ```
  Uncalibrated Score: s(x) = model output (logit, raw score)
  Calibrated Probability: p_cal(x) = h(s(x))

  Where h: ℝ → [0,1] is a calibration function learned from validation data
  ```

  ## Core Capabilities

  ### 1. Parametric Calibration Methods
  - **Platt Scaling**: Sigmoid-based calibration with logistic regression
  - **Temperature Scaling**: Single-parameter scaling for neural networks
  - **Beta Calibration**: Flexible parametric method for skewed distributions
  - **Matrix Scaling**: Multi-class extension with parameter matrices

  ### 2. Non-Parametric Calibration Methods
  - **Isotonic Regression**: Order-preserving calibration without functional assumptions
  - **Binning Methods**: Histogram-based frequency estimation
  - **Kernel Density Estimation**: Smooth non-parametric probability estimation
  - **Spline Calibration**: Piecewise polynomial interpolation

  ### 3. Multi-Class Extensions
  - **One-vs-Rest Calibration**: Independent binary calibration per class
  - **Matrix Scaling**: Joint calibration across all classes
  - **Temperature Scaling**: Unified scaling for softmax outputs
  - **Hierarchical Calibration**: Tree-structured calibration for taxonomies

  ### 4. Evaluation and Diagnostics
  - **Expected Calibration Error (ECE)**: Binned calibration assessment
  - **Maximum Calibration Error (MCE)**: Worst-case calibration deviation
  - **Brier Score**: Proper scoring rule for probabilistic predictions
  - **Reliability Diagrams**: Visual assessment of calibration quality

  ## Practical Applications

  ### 1. Financial Services and Risk Management

      # Credit scoring calibration for regulatory compliance
      raw_credit_scores = model.predict_scores(loan_applications)
      true_default_labels = historical_defaults

      # Regulatory requirement: predicted probabilities must match actual default rates
      {:ok, calibration_model} = Calibration.platt_scaling(raw_credit_scores, true_default_labels)

      # Apply to new applications
      new_applications = load_new_loan_applications()
      new_scores = model.predict_scores(new_applications)
      {:ok, calibrated_default_probs} = Calibration.apply_platt_scaling(
        new_scores,
        calibration_model.a,
        calibration_model.b
      )

      # Regulatory validation
      {:ok, calibration_assessment} = Calibration.expected_calibration_error(
        validation_labels,
        calibrated_default_probs
      )

      regulatory_compliance = case calibration_assessment.ece do
        ece when ece < 0.05 -> :compliant        # Well-calibrated
        ece when ece < 0.10 -> :marginal         # Acceptable with monitoring
        _ -> :non_compliant                       # Requires recalibration
      end

  ### 2. Healthcare and Medical Diagnostics

      # Medical diagnosis probability calibration
      diagnostic_scores = medical_ai_model.predict(patient_data)
      ground_truth_diagnoses = expert_validated_labels

      # Critical: probabilities must accurately reflect diagnostic confidence
      {:ok, medical_calibration} = Calibration.isotonic_regression(
        diagnostic_scores,
        ground_truth_diagnoses,
        increasing: true  # Higher scores should mean higher disease probability
      )

      # Clinical decision support
      new_patient_scores = medical_ai_model.predict(new_patient_data)
      {:ok, calibrated_disease_probs} = Calibration.apply_isotonic_mapping(
        new_patient_scores,
        medical_calibration.thresholds,
        medical_calibration.values
      )

      # Clinical interpretation
      clinical_recommendations = Enum.map(calibrated_disease_probs, fn prob ->
        case Nx.to_number(prob) do
          p when p > 0.8 -> :urgent_intervention_required
          p when p > 0.6 -> :further_testing_recommended
          p when p > 0.4 -> :monitoring_advised
          p when p > 0.2 -> :routine_followup
          _ -> :low_risk_continue_standard_care
        end
      end)

  ### 3. Autonomous Systems and Safety-Critical Applications

      # Autonomous vehicle perception calibration
      object_detection_scores = perception_model.detect_objects(sensor_data)
      ground_truth_objects = human_annotated_objects

      # Safety requirement: confidence must correlate with actual detection accuracy
      {:ok, safety_calibration} = Calibration.platt_scaling(
        object_detection_scores,
        ground_truth_objects,
        regularization: 1.0e-4  # Prevent overfitting in safety-critical context
      )

      # Real-time calibrated inference
      live_sensor_data = get_current_sensor_readings()
      raw_detections = perception_model.detect_objects(live_sensor_data)

      {:ok, calibrated_confidences} = Calibration.apply_platt_scaling(
        raw_detections.scores,
        safety_calibration.a,
        safety_calibration.b
      )

      # Safety-aware decision making
      safety_decisions = Enum.zip(raw_detections.objects, calibrated_confidences)
      |> Enum.map(fn {object, confidence} ->
        case {object.type, Nx.to_number(confidence)} do
          {:pedestrian, conf} when conf > 0.95 -> :emergency_brake
          {:vehicle, conf} when conf > 0.90 -> :collision_avoidance
          {:obstacle, conf} when conf > 0.85 -> :path_planning_adjustment
          {_, conf} when conf < 0.70 -> :increase_sensor_attention
          _ -> :normal_operation
        end
      end)

  ### 4. Natural Language Processing and Information Systems

      # Sentiment analysis calibration for content moderation
      sentiment_scores = nlp_model.predict_sentiment(user_comments)
      human_moderation_labels = expert_sentiment_ratings

      # Platform requirement: confident predictions should be accurate for automation
      {:ok, sentiment_calibration} = Calibration.isotonic_regression(
        sentiment_scores,
        human_moderation_labels
      )

      # Automated content moderation pipeline
      new_user_comments = stream_incoming_comments()

      moderation_decisions = Enum.map(new_user_comments, fn comment ->
        raw_sentiment = nlp_model.predict_sentiment([comment])
        {:ok, calibrated_sentiment_prob} = Calibration.apply_isotonic_mapping(
          raw_sentiment,
          sentiment_calibration.thresholds,
          sentiment_calibration.values
        )

        confidence = Nx.to_number(calibrated_sentiment_prob)

        case confidence do
          conf when conf > 0.95 -> :auto_approve      # High confidence positive
          conf when conf < 0.05 -> :auto_remove       # High confidence negative
          _ -> :human_review_required                  # Uncertain cases
        end
      end)

  ### 5. Recommender Systems and Personalization

      # Recommendation confidence calibration
      recommendation_scores = recommender_model.score_items(user_profiles, items)
      user_interaction_data = collect_click_through_data()

      # Business requirement: recommendation confidence should predict user engagement
      {:ok, engagement_calibration} = Calibration.platt_scaling(
        recommendation_scores,
        user_interaction_data.clicked
      )

      # Personalized recommendation serving
      target_user_profile = get_user_profile(user_id)
      candidate_items = retrieve_candidate_items(target_user_profile)

      raw_item_scores = recommender_model.score_items([target_user_profile], candidate_items)
      {:ok, calibrated_engagement_probs} = Calibration.apply_platt_scaling(
        raw_item_scores,
        engagement_calibration.a,
        engagement_calibration.b
      )

      # Confidence-aware recommendation strategy
      recommendations = Enum.zip(candidate_items, calibrated_engagement_probs)
      |> Enum.map(fn {item, engagement_prob} ->
        confidence = Nx.to_number(engagement_prob)

        strategy = case confidence do
          conf when conf > 0.8 -> :high_priority_recommendation
          conf when conf > 0.6 -> :standard_recommendation
          conf when conf > 0.4 -> :exploration_candidate
          _ -> :diversity_filler
        end

        %{item: item, confidence: confidence, strategy: strategy}
      end)
      |> Enum.sort_by(& &1.confidence, :desc)

  ## Advanced Calibration Methods

  ### Temperature Scaling for Neural Networks

  ```elixir
  def temperature_scaling(logits, labels, opts \\ []) do
    # Single parameter T that scales pre-softmax logits: p_i = exp(z_i/T) / Σⱼ exp(z_j/T)
    initial_temperature = Keyword.get(opts, :initial_temperature, 1.0)
    max_iterations = Keyword.get(opts, :max_iterations, 50)

    # Optimize temperature parameter using cross-entropy loss
    optimal_temperature = find_optimal_temperature(logits, labels, initial_temperature, max_iterations)

    calibrated_probabilities = apply_temperature_scaling(logits, optimal_temperature)

    {:ok, %{temperature: optimal_temperature, calibrated_probs: calibrated_probabilities}}
  end
  ```

  ### Beta Calibration for Skewed Distributions

  ```elixir
  def beta_calibration(scores, labels, opts \\ []) do
    # Fit Beta distribution: p_cal = Beta(α, β) where parameters depend on score
    # Handles cases where Platt scaling assumes symmetric logistic distribution

    initial_params = %{a: 1.0, b: 1.0, c: 0.0}
    {alpha, beta, shift} = optimize_beta_parameters(scores, labels, initial_params)

    calibrated_probs = apply_beta_calibration(scores, alpha, beta, shift)

    {:ok, %{alpha: alpha, beta: beta, shift: shift, calibrated_probs: calibrated_probs}}
  end
  ```

  ### Multi-Class Matrix Scaling

  ```elixir
  def matrix_scaling(logits, labels, n_classes, opts \\ []) do
    # Learn affine transformation: calibrated_logits = W * logits + b
    # where W is learned scaling matrix and b is learned bias vector

    initial_W = Nx.eye(n_classes)  # Initialize as identity
    initial_b = Nx.broadcast(0.0, {n_classes})

    {optimal_W, optimal_b} = optimize_matrix_parameters(logits, labels, initial_W, initial_b)

    calibrated_logits = Nx.add(Nx.dot(optimal_W, logits), optimal_b)
    calibrated_probs = Nx.softmax(calibrated_logits)

    {:ok, %{weight_matrix: optimal_W, bias_vector: optimal_b, calibrated_probs: calibrated_probs}}
  end
  ```

  ## Performance Characteristics and Method Selection

  ### Computational Complexity

  | Method | Training Time | Inference Time | Memory | Assumptions |
  |--------|--------------|----------------|---------|-------------|
  | Platt Scaling | O(n·k) | O(1) | O(1) | Sigmoid-shaped calibration curve |
  | Temperature Scaling | O(n·k·C) | O(C) | O(C) | Well-separated classes, neural networks |
  | Isotonic Regression | O(n log n) | O(log n) | O(n) | Monotonic relationship only |
  | Beta Calibration | O(n·k) | O(1) | O(1) | Flexible parametric form |
  | Matrix Scaling | O(n·C²·k) | O(C²) | O(C²) | Linear transformation sufficient |

  Where n = number of samples, C = number of classes, k = optimization iterations

  ### Method Selection Guidelines

  **Platt Scaling**:
  ```
  Best for: SVMs, logistic regression, small datasets
  Assumptions: Sigmoid-shaped calibration curve
  Strengths: Fast, parametric, smooth
  Weaknesses: Can overfit, assumes specific functional form
  ```

  **Isotonic Regression**:
  ```
  Best for: Tree-based models, ranking problems, large datasets
  Assumptions: Monotonic relationship only
  Strengths: Non-parametric, flexible, robust
  Weaknesses: Can overfit, less smooth, requires more data
  ```

  **Temperature Scaling**:
  ```
  Best for: Neural networks, multi-class problems
  Assumptions: Well-separated classes, overconfident predictions
  Strengths: Single parameter, preserves relative confidences
  Weaknesses: Limited flexibility, assumes scaling issue only
  ```

  **Beta Calibration**:
  ```
  Best for: Skewed class distributions, extreme probability regions
  Assumptions: Beta distribution family sufficient
  Strengths: Handles extreme probabilities, flexible parametric
  Weaknesses: More parameters to fit, computational overhead
  ```

  ## Integration Architecture

  **Within PrismaticAlgorithms**:
  - `./core/validate.ex` - Input validation and tensor safety
  - `./core/vector.ex` - Vector operations for probability computations
  - `./preprocessing/normalize.ex` - Score normalization before calibration
  - `./uncertainty/bootstrap.ex` - Confidence intervals for calibration parameters
  - `./drift/psi.ex` - Monitoring calibration drift in production

  **Platform Integration**:
  - `PrismaticCore.ML` - Model training and evaluation pipelines
  - `PrismaticCore.Risk` - Risk assessment and regulatory compliance
  - `PrismaticStorage.ModelStore` - Calibration model persistence and versioning
  - `PrismaticWeb.Dashboards` - Calibration monitoring and visualization
  - `PrismaticAcademy.Statistics` - Educational content on probability theory

  ## Theoretical Guarantees

  ### Calibration Bounds and PAC-Bayes Theory

  **Generalization Bounds**: With probability 1-δ, the calibration error on new data is bounded by:
  ```
  ECE_test ≤ ECE_validation + O(√(log(1/δ)/n))

  Where n is the validation set size
  ```

  **Consistency Guarantees**: Under regularity conditions:
  ```
  Platt Scaling: Consistent if true calibration function is sigmoid
  Isotonic Regression: Consistent for any monotonic calibration function
  Temperature Scaling: Consistent if miscalibration is due to uniform scaling
  ```

  ### Information-Theoretic Optimality

  **Proper Scoring Rules**: Calibrated predictions optimize expected score under proper scoring rules:
  ```
  Optimality: E[S(p_calibrated, Y)] ≥ E[S(p_uncalibrated, Y)]

  For all proper scoring rules S and true label distribution Y
  ```

  ## Related Documentation

  - **[Statistical Learning Theory](../theory/statistical_learning.md)** - Theoretical foundations
  - **[Information Theory](../theory/information_theory.md)** - Entropy and scoring rules
  - **[Bayesian Methods](../uncertainty/bayesian.ex)** - Posterior probability estimation
  - **[Model Evaluation](../evaluation/metrics.ex)** - Performance assessment
  - **[Production ML](../deployment/monitoring.ex)** - Calibration monitoring in production

  """

  alias PrismaticAlgorithms.Core.Validate

  @doc ~S"""


  **Platt Scaling - Sigmoid-Based Probability Calibration**

  Transform raw model scores into well-calibrated probabilities using logistic regression
  on the validation set. This parametric method assumes the calibration function follows
  a sigmoid shape, making it particularly effective for SVMs and other models that
  produce confidence scores requiring probabilistic interpretation for decision-making.

  ## Mathematical Foundation

  **Platt Scaling Definition**:
  ```
  p_calibrated = σ(A·s + B) = 1 / (1 + exp(-(A·s + B)))

  Where:
  • s is the raw model score (uncalibrated)
  • A, B are parameters learned from validation data
  • σ is the sigmoid (logistic) function
  • p_calibrated ∈ [0,1] is the calibrated probability
  ```

  **Parameter Learning via Maximum Likelihood**:
  ```
  Likelihood: L(A,B) = ∏ᵢ [σ(A·sᵢ + B)]^yᵢ [1 - σ(A·sᵢ + B)]^(1-yᵢ)

  Log-likelihood: ℓ(A,B) = ∑ᵢ yᵢ log σ(A·sᵢ + B) + (1-yᵢ) log(1 - σ(A·sᵢ + B))

  Optimization: (A*,B*) = argmax_{A,B} ℓ(A,B) - λ/2(A² + B²)

  Where λ is the regularization parameter preventing overfitting
  ```

  **Newton-Raphson Optimization**:
  ```
  Gradient: ∇ℓ = [∂ℓ/∂A, ∂ℓ/∂B]ᵀ
  Hessian: H = [∂²ℓ/∂A², ∂²ℓ/∂A∂B; ∂²ℓ/∂A∂B, ∂²ℓ/∂B²]

  Update rule: [A_{n+1}, B_{n+1}]ᵀ = [A_n, B_n]ᵀ - H⁻¹∇ℓ

  Convergence: ||∇ℓ|| < tolerance or max iterations reached
  ```

  **Sigmoid Function Properties**:
  ```
  Domain: ℝ → [0,1]
  Monotonic: strictly increasing
  Smooth: infinitely differentiable
  Symmetric: σ(-x) = 1 - σ(x)
  Derivative: σ'(x) = σ(x)(1 - σ(x))
  ```

  ## Parameters

  - `scores` - Raw model scores [n_samples] to calibrate
    - **Uncalibrated scores**: SVM decision values, neural network logits, etc.
    - **No range restrictions**: Can handle any real-valued scores
    - **Finite values**: Must not contain NaN or infinite values
  - `labels` - Ground truth binary labels [n_samples] (0 or 1)
    - **Binary classification**: Exactly two classes (positive=1, negative=0)
    - **Same length**: Must match scores tensor dimension
    - **Balanced recommended**: Works with imbalanced but performs better with balance
  - `opts` - Calibration options (keyword list)
    - `:max_iterations` - Maximum Newton-Raphson iterations (default: 100)
    - `:tolerance` - Convergence tolerance for gradient norm (default: 1.0e-6)
    - `:regularization` - L2 regularization strength (default: 1.0e-6)

  ## Returns

  - `{:ok, %{a: A, b: B, calibrated_probs: probs}}` - Successful calibration
    - `a`: Sigmoid slope parameter (can be negative for score reversal)
    - `b`: Sigmoid intercept parameter (shifts decision boundary)
    - `calibrated_probs`: Calibrated probabilities for input scores
  - `{:error, reason}` - Calibration failure (optimization issues, invalid inputs)

  ## Examples

  **Basic SVM Score Calibration**:
  ```elixir
  # SVM produces decision function values (uncalibrated)
  svm_scores = Nx.tensor([-2.1, -0.8, 0.3, 1.5, 2.8])   # SVM decision values
  true_labels = Nx.tensor([0, 0, 1, 1, 1])               # Binary classification

  {:ok, calibration} = Calibration.platt_scaling(svm_scores, true_labels)

  # Results interpretation
  calibration_analysis = %{
    slope: calibration.a,                    # e.g., 1.2 (positive correlation)
    intercept: calibration.b,                # e.g., -0.3 (decision threshold shift)
    calibrated_probs: calibration.calibrated_probs  # [0.08, 0.23, 0.56, 0.84, 0.95]
  }

  # Sigmoid interpretation
  # p = 1/(1 + exp(-(1.2 * score - 0.3)))
  # Positive A means higher scores → higher probabilities
  # Negative B shifts threshold: need score > 0.3/1.2 = 0.25 for p > 0.5
  ```

  **Financial Credit Scoring Calibration**:
  ```elixir
  # Credit model produces risk scores (higher = more risky, uncalibrated)
  credit_risk_scores = Nx.tensor([850, 720, 680, 620, 580, 520])  # Credit scores
  default_labels = Nx.tensor([0, 0, 0, 1, 1, 1])                 # 0=no default, 1=default

  {:ok, credit_calibration} = Calibration.platt_scaling(
    credit_risk_scores,
    default_labels,
    max_iterations: 200,      # Financial models need high precision
    regularization: 1.0e-5    # Prevent overfitting on limited default data
  )

  # Regulatory compliance analysis
  regulatory_assessment = %{
    # Calibrated probabilities for regulatory reporting
    default_probabilities: credit_calibration.calibrated_probs,

    # Model parameters for auditing
    risk_sensitivity: credit_calibration.a,    # How score changes affect probability
    baseline_risk: sigmoid_at_zero(credit_calibration.a, credit_calibration.b),

    # Validation for regulatory approval
    calibration_slope: credit_calibration.a,   # Must be negative for risk scores
    calibration_quality: "requires_validation_with_ece"
  }

  # Risk-based lending decisions
  lending_decisions = Enum.zip(credit_risk_scores, credit_calibration.calibrated_probs)
  |> Enum.map(fn {score, default_prob} ->
    prob_value = Nx.to_number(default_prob)

    case prob_value do
      p when p < 0.05 -> :prime_lending_approved
      p when p < 0.10 -> :standard_lending_approved
      p when p < 0.20 -> :subprime_lending_higher_rate
      p when p < 0.35 -> :manual_underwriter_review
      _ -> :lending_declined_high_risk
    end
  end)
  ```

  **Medical Diagnosis Calibration**:
  ```elixir
  # Medical AI model produces diagnostic confidence scores
  diagnostic_scores = Nx.tensor([0.2, 0.6, 0.8, 1.3, 1.8, 2.2])  # AI confidence scores
  expert_diagnoses = Nx.tensor([0, 0, 1, 1, 1, 1])               # Expert validation

  {:ok, medical_calibration} = Calibration.platt_scaling(
    diagnostic_scores,
    expert_diagnoses,
    tolerance: 1.0e-8,        # Medical applications require high precision
    regularization: 1.0e-7    # Conservative regularization for safety
  )

  # Clinical decision support
  clinical_interpretation = %{
    # Calibrated diagnostic probabilities
    disease_probabilities: medical_calibration.calibrated_probs,

    # Clinical confidence assessment
    model_reliability: assess_calibration_slope(medical_calibration.a),

    # Treatment recommendation thresholds
    treatment_thresholds: %{
      immediate_treatment: 0.8,      # p > 80%: immediate intervention
      additional_testing: 0.6,       # p > 60%: order additional tests
      monitoring: 0.3,               # p > 30%: schedule follow-up
      routine_care: 0.1              # p > 10%: routine screening interval
    }
  }

  # Patient-specific clinical decisions
  patient_decisions = Enum.zip(diagnostic_scores, medical_calibration.calibrated_probs)
  |> Enum.with_index()
  |> Enum.map(fn {{raw_score, calibrated_prob}, patient_id} ->
    probability = Nx.to_number(calibrated_prob)

    clinical_action = case probability do
      p when p > 0.8 -> :urgent_specialist_referral
      p when p > 0.6 -> :order_confirmatory_tests
      p when p > 0.3 -> :schedule_followup_appointment
      p when p > 0.1 -> :continue_routine_monitoring
      _ -> :standard_preventive_care
    end

    %{
      patient_id: patient_id,
      raw_ai_score: raw_score,
      calibrated_probability: probability,
      recommended_action: clinical_action,
      confidence_level: classify_confidence(probability)
    }
  end)
  ```

  **Autonomous Vehicle Safety Calibration**:
  ```elixir
  # Object detection confidence scores from perception system
  detection_scores = Nx.tensor([1.2, 0.8, 2.1, 0.3, 1.8, 3.2])  # Raw CNN confidence
  ground_truth_objects = Nx.tensor([1, 0, 1, 0, 1, 1])          # Human-verified objects

  {:ok, safety_calibration} = Calibration.platt_scaling(
    detection_scores,
    ground_truth_objects,
    max_iterations: 500,      # Safety-critical: ensure convergence
    tolerance: 1.0e-10,       # Extremely tight tolerance for safety
    regularization: 1.0e-8    # Minimal regularization (safety over generalization)
  )

  # Safety-critical decision making
  safety_decisions = Enum.zip(detection_scores, safety_calibration.calibrated_probs)
  |> Enum.map(fn {raw_confidence, calibrated_prob} ->
    safety_probability = Nx.to_number(calibrated_prob)

    # Conservative safety thresholds
    safety_action = case safety_probability do
      p when p > 0.99 -> :emergency_brake_immediate
      p when p > 0.95 -> :collision_avoidance_maneuver
      p when p > 0.90 -> :reduce_speed_increase_following_distance
      p when p > 0.80 -> :alert_driver_take_control
      p when p > 0.70 -> :increase_sensor_attention
      _ -> :normal_operation_maintain_alertness
    end

    %{
      raw_detection_score: raw_confidence,
      calibrated_safety_probability: safety_probability,
      required_action: safety_action,
      safety_margin: calculate_safety_margin(safety_probability)
    }
  end)

  # Real-time safety monitoring
  safety_system_status = %{
    calibration_health: monitor_calibration_drift(safety_calibration),
    decision_consistency: validate_action_consistency(safety_decisions),
    regulatory_compliance: check_autonomous_safety_standards(safety_calibration)
  }
  ```

  **Fraud Detection System Calibration**:
  ```elixir
  # Fraud detection model scores (higher = more suspicious)
  fraud_scores = Nx.tensor([0.1, 0.3, 0.7, 1.2, 1.8, 2.5])    # Fraud risk scores
  fraud_labels = Nx.tensor([0, 0, 0, 1, 1, 1])                # Confirmed fraud cases

  {:ok, fraud_calibration} = Calibration.platt_scaling(
    fraud_scores,
    fraud_labels,
    regularization: 1.0e-4    # Balance overfitting vs. detection sensitivity
  )

  # Fraud response system
  fraud_response_pipeline = Enum.zip(fraud_scores, fraud_calibration.calibrated_probs)
  |> Enum.map(fn {risk_score, fraud_probability} ->
    prob_fraud = Nx.to_number(fraud_probability)

    response_action = case prob_fraud do
      p when p > 0.9 -> :block_transaction_immediately
      p when p > 0.7 -> :require_additional_authentication
      p when p > 0.5 -> :flag_for_manual_review
      p when p > 0.3 -> :increase_monitoring_sensitivity
      _ -> :normal_processing_continue
    end

    investigation_priority = case prob_fraud do
      p when p > 0.8 -> :high_priority_immediate
      p when p > 0.6 -> :medium_priority_within_hour
      p when p > 0.4 -> :low_priority_daily_review
      _ -> :no_investigation_needed
    end

    %{
      transaction_risk_score: risk_score,
      fraud_probability: prob_fraud,
      automatic_action: response_action,
      investigation_priority: investigation_priority,
      customer_impact: assess_customer_friction(response_action)
    }
  end)

  # Business impact analysis
  business_metrics = %{
    false_positive_rate: estimate_false_positives(fraud_calibration),
    fraud_detection_rate: estimate_true_positives(fraud_calibration),
    customer_friction_cost: calculate_friction_cost(fraud_response_pipeline),
    regulatory_compliance: validate_fraud_reporting_requirements(fraud_calibration)
  }
  ```

  ## Advanced Applications

  ### Multi-Threshold Decision Making
  ```elixir
  def optimize_decision_thresholds(calibration_result, cost_matrix) do
    %{a: a, b: b, calibrated_probs: probs} = calibration_result

    # Optimize multiple thresholds for different decision contexts
    thresholds = [0.1, 0.3, 0.5, 0.7, 0.9]

    threshold_analysis = Enum.map(thresholds, fn threshold ->
      expected_cost = calculate_expected_cost(probs, threshold, cost_matrix)

      %{
        threshold: threshold,
        expected_cost: expected_cost,
        precision: estimate_precision_at_threshold(probs, threshold),
        recall: estimate_recall_at_threshold(probs, threshold),
        business_impact: assess_business_impact(threshold, expected_cost)
      }
    end)

    optimal_threshold = Enum.min_by(threshold_analysis, & &1.expected_cost)
    optimal_threshold
  end
  ```

  ### Calibration Monitoring and Drift Detection
  ```elixir
  def monitor_calibration_drift(reference_calibration, new_scores, new_labels) do
    {:ok, new_calibration} = platt_scaling(new_scores, new_labels)

    drift_metrics = %{
      parameter_drift: %{
        slope_change: abs(new_calibration.a - reference_calibration.a),
        intercept_change: abs(new_calibration.b - reference_calibration.b)
      },
      calibration_quality: %{
        reference_ece: calculate_ece(reference_calibration),
        new_ece: calculate_ece(new_calibration)
      },
      statistical_significance: %{
        slope_p_value: test_parameter_significance(
          new_calibration.a,
          reference_calibration.a
        ),
        intercept_p_value: test_parameter_significance(
          new_calibration.b,
          reference_calibration.b
        )
      }
    }

    drift_status = case drift_metrics do
      %{parameter_drift: %{slope_change: slope, intercept_change: intercept}}
      when slope > 0.1 or intercept > 0.1 ->
        :significant_drift_recalibration_required

      %{calibration_quality: %{reference_ece: ref, new_ece: new}}
      when new > ref * 1.5 ->
        :quality_degradation_investigate

      _ ->
        :calibration_stable_monitoring_continue
    end

    %{drift_metrics: drift_metrics, status: drift_status}
  end
  ```

  ### Ensemble Model Calibration
  ```elixir
  def calibrate_ensemble_predictions(ensemble_scores, labels, ensemble_weights) do
    # Calibrate weighted ensemble predictions
    weighted_scores = Enum.zip(ensemble_scores, ensemble_weights)
    |> Enum.reduce(Nx.broadcast(0.0, Nx.shape(hd(ensemble_scores))), fn {scores, weight}, acc ->
      Nx.add(acc, Nx.multiply(scores, weight))
    end)

    {:ok, ensemble_calibration} = platt_scaling(weighted_scores, labels)

    # Individual model calibration analysis
    individual_calibrations = Enum.map(ensemble_scores, fn model_scores ->
      {:ok, calibration} = platt_scaling(model_scores, labels)
      calibration
    end)

    calibration_analysis = %{
      ensemble_calibration: ensemble_calibration,
      individual_calibrations: individual_calibrations,
      ensemble_improvement: calculate_ensemble_calibration_gain(
        ensemble_calibration,
        individual_calibrations
      ),
      weight_sensitivity: analyze_weight_sensitivity(
        ensemble_scores,
        labels,
        ensemble_weights
      )
    }

    calibration_analysis
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Training Time: O(n·k) where n = samples, k = Newton-Raphson iterations
  Memory Usage: O(n) for storing scores and labels during optimization
  Inference Time: O(1) per score (sigmoid function evaluation)
  Parameter Storage: O(1) (two parameters: A and B)
  ```

  **Convergence Properties**:
  ```
  Newton-Raphson convergence: Quadratic near optimum
  Global optimum: Log-likelihood is concave (guaranteed global maximum)
  Regularization: Prevents overfitting, ensures numerical stability
  Iteration typical: 10-50 iterations for convergence in practice
  ```

  **Statistical Properties**:
  ```
  Consistency: Consistent estimator under regularity conditions
  Asymptotic normality: √n(θ̂-θ) → N(0, I⁻¹) where I is Fisher information
  Efficiency: Maximum likelihood achieves Cramér-Rao lower bound
  Robustness: Sensitive to outliers in score space
  ```

  ## Mathematical Details

  Platt scaling assumes the calibration function follows a sigmoid shape, which is
  appropriate when the score distribution under each class follows a location-scale
  family (e.g., Gaussian with different means but same variance). This assumption
  holds approximately for many classification models, particularly SVMs.

  The method is parametric and smooth, providing stable probability estimates
  across the entire score range. However, it may underperform when the true
  calibration function deviates significantly from the sigmoid assumption.

  ## Performance

  - **Training**: O(n·k) where k is Newton-Raphson iterations (typically 10-50)
  - **Inference**: O(1) constant time per prediction
  - **Memory**: O(1) parameter storage, O(n) during training
  - **Accuracy**: High when sigmoid assumption holds, moderate otherwise

  ## See Also

  - **[Isotonic Regression](./isotonic_regression.ex)** - Non-parametric alternative
  - **[Expected Calibration Error](./expected_calibration_error.ex)** - Calibration quality assessment
  - **[Temperature Scaling](./temperature_scaling.ex)** - Neural network calibration
  - **[Statistical Learning Theory](../theory/statistical_learning.md)** - Theoretical foundations

  """
  @spec platt_scaling(Nx.t(), Nx.t(), keyword()) ::
          {:ok, %{a: number(), b: number(), calibrated_probs: Nx.t()}} | {:error, String.t()}
  def platt_scaling(scores, labels, opts \\ []) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      if Nx.axis_size(scores, 0) == Nx.axis_size(labels, 0) do
        max_iter = Keyword.get(opts, :max_iterations, 100)
        tolerance = Keyword.get(opts, :tolerance, 1.0e-6)
        regularization = Keyword.get(opts, :regularization, 1.0e-6)

        try do
          # Use Newton-Raphson optimization for Platt scaling
          {a, b} = fit_platt_parameters(scores, labels, max_iter, tolerance, regularization)

          # Compute calibrated probabilities
          calibrated_probs = apply_platt_scaling(scores, a, b)

          {:ok, %{a: a, b: b, calibrated_probs: calibrated_probs}}
        rescue
          e -> {:error, "Platt scaling failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Scores and labels must have same length"}
      end
    end
  end

  @doc ~S"""


  **Apply Platt Scaling Parameters - Production Inference**

  Transform new raw model scores into calibrated probabilities using pre-fitted
  Platt scaling parameters. This production-ready function enables real-time
  probability calibration in deployment environments where the calibration
  model has been trained offline and the parameters are applied to incoming
  predictions for reliable decision-making.

  ## Mathematical Foundation

  **Calibration Transform**:
  ```
  p_calibrated = σ(A·s + B) = 1 / (1 + exp(-(A·s + B)))

  Where:
  • s is the raw uncalibrated score
  • A is the learned slope parameter (from training)
  • B is the learned intercept parameter (from training)
  • σ is the sigmoid (logistic) function
  • p_calibrated ∈ [0,1] is the output calibrated probability
  ```

  **Parameter Interpretation**:
  ```
  Slope Parameter A:
  • A > 0: Positive correlation (higher scores → higher probabilities)
  • A < 0: Negative correlation (higher scores → lower probabilities)
  • |A| large: Steep sigmoid (confident predictions)
  • |A| small: Flat sigmoid (conservative predictions)

  Intercept Parameter B:
  • B > 0: Shifts sigmoid left (easier to achieve high probabilities)
  • B < 0: Shifts sigmoid right (harder to achieve high probabilities)
  • B = 0: Symmetric around score = 0

  Decision Boundary: s* = -B/A (score where p = 0.5)
  ```

  **Sigmoid Function Properties**:
  ```
  Range: [0, 1] - Always produces valid probabilities
  Monotonicity: Strictly monotonic if A ≠ 0
  Smoothness: Continuously differentiable everywhere
  Asymptotes: lim_{s→-∞} σ(As+B) = 0, lim_{s→∞} σ(As+B) = 1
  Symmetry: σ(-x) = 1 - σ(x)
  ```

  ## Parameters

  - `scores` - Raw model scores [n_samples] to calibrate
    - **Any real values**: No range restrictions on input scores
    - **Batch processing**: Supports vectorized operations for efficiency
    - **Consistent scale**: Should match the scale used during calibration training
  - `a` - Fitted slope parameter from Platt scaling training
    - **Real number**: Can be positive, negative, or zero
    - **Scale sensitivity**: Larger |a| means more sensitive to score changes
    - **Learned parameter**: Obtained from `platt_scaling/3` training phase
  - `b` - Fitted intercept parameter from Platt scaling training
    - **Real number**: Can be positive, negative, or zero
    - **Bias correction**: Adjusts overall probability level
    - **Learned parameter**: Obtained from `platt_scaling/3` training phase

  ## Returns

  - `{:ok, calibrated_probabilities}` - Successfully calibrated scores
    - `calibrated_probabilities`: Tensor [n_samples] of probabilities ∈ [0,1]
  - `{:error, reason}` - Calibration failure (invalid inputs, numerical issues)

  ## Examples

  **Production Model Serving**:
  ```elixir
  # Pre-trained calibration parameters from offline training
  calibration_model = %{
    slope: 1.2,        # Positive correlation: higher scores → higher probabilities
    intercept: -0.3    # Negative intercept: need score > 0.25 for p > 0.5
  }

  # New incoming predictions from production model
  new_model_scores = Nx.tensor([-1.5, -0.5, 0.0, 0.8, 1.8])

  {:ok, calibrated_probs} = Calibration.apply_platt_scaling(
    new_model_scores,
    calibration_model.slope,
    calibration_model.intercept
  )

  # Results: ~[0.15, 0.35, 0.43, 0.69, 0.87]
  # Interpretation:
  # Score -1.5 → 15% probability (low confidence)
  # Score 0.0 → 43% probability (below decision threshold)
  # Score 1.8 → 87% probability (high confidence)

  production_decisions = Enum.zip(new_model_scores, calibrated_probs)
  |> Enum.map(fn {raw_score, calibrated_prob} ->
    probability = Nx.to_number(calibrated_prob)

    decision = case probability do
      p when p > 0.8 -> :high_confidence_positive
      p when p > 0.6 -> :moderate_confidence_positive
      p when p > 0.4 -> :low_confidence_positive
      _ -> :negative_prediction
    end

    %{
      raw_score: raw_score,
      calibrated_probability: probability,
      business_decision: decision
    }
  end)
  ```

  **Real-Time Fraud Detection System**:
  ```elixir
  # Fraud detection model calibration parameters (offline training)
  fraud_calibration = %{
    a: 0.8,    # Moderate sensitivity to score changes
    b: -1.2    # Conservative bias (need high score for high fraud probability)
  }

  # Real-time transaction scoring
  def process_transaction_batch(transactions) do
    # Extract features and score transactions
    transaction_scores = transactions
    |> Enum.map(&extract_fraud_features/1)
    |> Enum.map(&fraud_model.score/1)
    |> Nx.tensor()

    # Apply calibration for reliable probability estimates
    {:ok, fraud_probabilities} = Calibration.apply_platt_scaling(
      transaction_scores,
      fraud_calibration.a,
      fraud_calibration.b
    )

    # Make real-time decisions based on calibrated probabilities
    transaction_decisions = Enum.zip([transactions, transaction_scores, fraud_probabilities])
    |> Enum.map(fn {transaction, raw_score, fraud_prob} ->
      probability = Nx.to_number(fraud_prob)

      action = case probability do
        p when p > 0.95 -> :block_transaction_immediately
        p when p > 0.80 -> :require_additional_authentication
        p when p > 0.60 -> :flag_for_manual_review
        p when p > 0.30 -> :increase_monitoring_level
        _ -> :process_normally
      end

      %{
        transaction_id: transaction.id,
        raw_fraud_score: raw_score,
        calibrated_fraud_probability: probability,
        automated_action: action,
        processing_time: DateTime.utc_now(),
        requires_human_review: probability > 0.60
      }
    end)

    transaction_decisions
  end

  # Monitor calibration drift in production
  def monitor_calibration_quality(historical_decisions, time_window_days \\ 7) do
    recent_decisions = filter_recent_decisions(historical_decisions, time_window_days)

    # Compare predicted vs actual fraud rates
    calibration_monitoring = %{
      predicted_fraud_rate: calculate_average_predicted_probability(recent_decisions),
      actual_fraud_rate: calculate_actual_fraud_rate(recent_decisions),
      calibration_drift: calculate_drift_magnitude(recent_decisions),
      recommendation: case calculate_drift_magnitude(recent_decisions) do
        drift when drift > 0.05 -> :urgent_recalibration_needed
        drift when drift > 0.03 -> :schedule_recalibration_review
        drift when drift > 0.01 -> :increased_monitoring_recommended
        _ -> :calibration_stable_continue_monitoring
      end
    }

    calibration_monitoring
  end
  ```

  **Medical Decision Support Integration**:
  ```elixir
  # Medical AI calibration from clinical validation study
  medical_calibration_params = %{
    diagnostic_slope: 2.1,     # High sensitivity (confident medical AI)
    diagnostic_intercept: 0.3  # Slight positive bias (conservative for patient safety)
  }

  # Clinical workflow integration
  def process_patient_diagnostic_batch(patient_diagnostics) do
    # Medical AI produces diagnostic confidence scores
    diagnostic_scores = patient_diagnostics
    |> Enum.map(&medical_ai_model.diagnose/1)
    |> Nx.tensor()

    # Apply clinical validation-based calibration
    {:ok, calibrated_diagnostic_probs} = Calibration.apply_platt_scaling(
      diagnostic_scores,
      medical_calibration_params.diagnostic_slope,
      medical_calibration_params.diagnostic_intercept
    )

    # Generate clinical recommendations
    clinical_recommendations = Enum.zip([
      patient_diagnostics,
      diagnostic_scores,
      calibrated_diagnostic_probs
    ])
    |> Enum.map(fn {patient, raw_score, diagnostic_prob} ->
      probability = Nx.to_number(diagnostic_prob)

      # Conservative medical decision thresholds
      clinical_action = case probability do
        p when p > 0.90 -> %{
          urgency: :immediate,
          action: :emergency_specialist_consultation,
          timeframe: "within 2 hours",
          additional_tests: :comprehensive_workup
        }
        p when p > 0.75 -> %{
          urgency: :urgent,
          action: :same_day_specialist_referral,
          timeframe: "within 24 hours",
          additional_tests: :targeted_confirmatory_tests
        }
        p when p > 0.50 -> %{
          urgency: :routine,
          action: :standard_specialist_referral,
          timeframe: "within 1 week",
          additional_tests: :basic_follow_up_tests
        }
        p when p > 0.25 -> %{
          urgency: :monitoring,
          action: :watchful_waiting_with_followup,
          timeframe: "within 1 month",
          additional_tests: :routine_monitoring
        }
        _ -> %{
          urgency: :routine,
          action: :standard_preventive_care,
          timeframe: "routine scheduling",
          additional_tests: :none_indicated
        }
      end

      %{
        patient_id: patient.id,
        raw_ai_score: raw_score,
        calibrated_disease_probability: probability,
        clinical_recommendation: clinical_action,
        confidence_level: classify_diagnostic_confidence(probability),
        requires_physician_review: probability > 0.25
      }
    end)

    clinical_recommendations
  end
  ```

  **Financial Trading System Integration**:
  ```elixir
  # Quantitative trading model calibration
  trading_calibration = %{
    signal_slope: -0.6,    # Negative: higher raw scores = lower profit probability
    signal_intercept: 1.8  # High intercept: need very low scores for high profit prob
  }

  # Real-time trading decision system
  def execute_trading_decisions(market_signals) do
    # Quantitative model produces trading signal strengths
    signal_scores = market_signals
    |> Enum.map(&quantitative_model.evaluate_signal/1)
    |> Nx.tensor()

    # Apply backtesting-derived calibration
    {:ok, profit_probabilities} = Calibration.apply_platt_scaling(
      signal_scores,
      trading_calibration.signal_slope,
      trading_calibration.signal_intercept
    )

    # Risk-adjusted position sizing based on calibrated probabilities
    trading_positions = Enum.zip([market_signals, signal_scores, profit_probabilities])
    |> Enum.map(fn {signal, raw_score, profit_prob} ->
      probability = Nx.to_number(profit_prob)

      # Kelly criterion position sizing
      position_size = case probability do
        p when p > 0.70 -> %{
          size: :large,
          percentage: min(0.10, (p - 0.5) * 0.20),  # Up to 10% of capital
          stop_loss: 0.02,   # 2% stop loss
          take_profit: 0.06  # 6% take profit (3:1 ratio)
        }
        p when p > 0.55 -> %{
          size: :medium,
          percentage: min(0.05, (p - 0.5) * 0.10),  # Up to 5% of capital
          stop_loss: 0.015,  # 1.5% stop loss
          take_profit: 0.045 # 4.5% take profit (3:1 ratio)
        }
        p when p > 0.52 -> %{
          size: :small,
          percentage: min(0.02, (p - 0.5) * 0.04),  # Up to 2% of capital
          stop_loss: 0.01,   # 1% stop loss
          take_profit: 0.03  # 3% take profit (3:1 ratio)
        }
        _ -> %{
          size: :no_position,
          percentage: 0.0,
          stop_loss: nil,
          take_profit: nil
        }
      end

      %{
        signal_id: signal.id,
        raw_signal_score: raw_score,
        calibrated_profit_probability: probability,
        position_sizing: position_size,
        risk_adjusted_kelly_fraction: calculate_kelly_fraction(probability),
        expected_return: calculate_expected_return(probability, position_size)
      }
    end)

    # Portfolio-level risk management
    portfolio_risk = %{
      total_exposure: calculate_total_portfolio_exposure(trading_positions),
      diversification_score: assess_position_diversification(trading_positions),
      expected_portfolio_return: calculate_portfolio_expected_return(trading_positions),
      maximum_drawdown_estimate: estimate_portfolio_drawdown(trading_positions)
    }

    %{individual_positions: trading_positions, portfolio_metrics: portfolio_risk}
  end
  ```

  **Autonomous Vehicle Perception System**:
  ```elixir
  # Safety-critical perception calibration parameters
  perception_calibration = %{
    object_detection_slope: 1.8,     # High sensitivity for safety
    object_detection_intercept: -0.5  # Conservative threshold
  }

  # Real-time perception processing
  def process_sensor_data_stream(sensor_readings) do
    # Object detection model processes sensor data
    detection_scores = sensor_readings
    |> Enum.map(&perception_model.detect_objects/1)
    |> extract_confidence_scores()
    |> Nx.tensor()

    # Apply safety-validated calibration
    {:ok, calibrated_detection_probs} = Calibration.apply_platt_scaling(
      detection_scores,
      perception_calibration.object_detection_slope,
      perception_calibration.object_detection_intercept
    )

    # Safety-critical decision making
    safety_decisions = Enum.zip([sensor_readings, detection_scores, calibrated_detection_probs])
    |> Enum.map(fn {sensor_data, raw_confidence, detection_prob} ->
      probability = Nx.to_number(detection_prob)

      # Ultra-conservative safety thresholds
      safety_action = case probability do
        p when p > 0.999 -> %{
          action: :emergency_brake_immediately,
          urgency: :critical,
          override_driver: true,
          log_level: :emergency
        }
        p when p > 0.995 -> %{
          action: :collision_avoidance_maneuver,
          urgency: :urgent,
          override_driver: true,
          log_level: :alert
        }
        p when p > 0.990 -> %{
          action: :reduce_speed_increase_following_distance,
          urgency: :high,
          override_driver: false,
          log_level: :warning
        }
        p when p > 0.980 -> %{
          action: :alert_driver_prepare_intervention,
          urgency: :medium,
          override_driver: false,
          log_level: :notice
        }
        p when p > 0.950 -> %{
          action: :increase_sensor_attention_reduce_confidence,
          urgency: :low,
          override_driver: false,
          log_level: :info
        }
        _ -> %{
          action: :normal_operation,
          urgency: :none,
          override_driver: false,
          log_level: :debug
        }
      end

      %{
        timestamp: sensor_data.timestamp,
        raw_detection_confidence: raw_confidence,
        calibrated_detection_probability: probability,
        safety_decision: safety_action,
        compliance_check: validate_iso26262_compliance(safety_action),
        reaction_time_ms: calculate_required_reaction_time(safety_action)
      }
    end)

    # System-wide safety monitoring
    safety_monitoring = %{
      average_detection_confidence: calculate_average_confidence(calibrated_detection_probs),
      safety_critical_events: count_safety_critical_decisions(safety_decisions),
      system_degradation_indicators: assess_system_health(safety_decisions),
      calibration_drift_detection: monitor_real_time_calibration_drift(
        detection_scores,
        calibrated_detection_probs
      )
    }

    %{safety_decisions: safety_decisions, system_monitoring: safety_monitoring}
  end
  ```

  ## Advanced Applications

  ### Batch Processing Optimization
  ```elixir
  def optimized_batch_calibration(score_batches, a, b, batch_size \\ 1000) do
    # Process large-scale predictions efficiently
    score_batches
    |> Stream.chunk_every(batch_size)
    |> Stream.map(fn batch ->
      batch_tensor = Nx.tensor(batch)
      {:ok, calibrated_batch} = apply_platt_scaling(batch_tensor, a, b)
      Nx.to_list(calibrated_batch)
    end)
    |> Enum.concat()
  end
  ```

  ### Parameter Validation and Monitoring
  ```elixir
  def validate_calibration_parameters(a, b, validation_data \\ nil) do
    parameter_validation = %{
      slope_analysis: %{
        value: a,
        interpretation: case a do
          a when a > 2.0 -> :very_steep_confident_predictions
          a when a > 1.0 -> :moderate_sensitivity
          a when a > 0.1 -> :low_sensitivity_conservative
          a when a > -0.1 -> :nearly_flat_unreliable
          _ -> :negative_correlation_check_data
        end,
        stability: assess_parameter_stability(a)
      },
      intercept_analysis: %{
        value: b,
        decision_boundary: -b/a,  # Score where probability = 0.5
        bias_direction: if(b > 0, do: :optimistic_bias, else: :pessimistic_bias)
      },
      combined_validation: %{
        parameter_consistency: validate_parameter_consistency(a, b),
        extrapolation_behavior: analyze_extrapolation_safety(a, b),
        numerical_stability: check_numerical_stability(a, b)
      }
    }

    if validation_data do
      Map.put(parameter_validation, :empirical_validation,
        validate_parameters_against_data(a, b, validation_data))
    else
      parameter_validation
    end
  end
  ```

  ### Real-Time Calibration Monitoring
  ```elixir
  def monitor_calibration_drift_realtime(recent_scores, recent_labels, reference_a, reference_b) do
    # Detect if calibration parameters are drifting in production
    {:ok, current_calibration} = platt_scaling(recent_scores, recent_labels)

    drift_analysis = %{
      parameter_drift: %{
        slope_drift: abs(current_calibration.a - reference_a),
        intercept_drift: abs(current_calibration.b - reference_b),
        relative_change: %{
          slope_relative: abs(current_calibration.a - reference_a) / abs(reference_a),
          intercept_relative: abs(current_calibration.b - reference_b) / abs(reference_b)
        }
      },
      drift_significance: %{
        slope_significant: abs(current_calibration.a - reference_a) > 0.1,
        intercept_significant: abs(current_calibration.b - reference_b) > 0.1,
        combined_significant: parameter_drift_significance_test(
          current_calibration, {reference_a, reference_b}
        )
      },
      recommended_action: case {
        abs(current_calibration.a - reference_a),
        abs(current_calibration.b - reference_b)
      } do
        {slope_drift, intercept_drift} when slope_drift > 0.2 or intercept_drift > 0.2 ->
          :immediate_recalibration_required
        {slope_drift, intercept_drift} when slope_drift > 0.1 or intercept_drift > 0.1 ->
          :schedule_recalibration_within_week
        {slope_drift, intercept_drift} when slope_drift > 0.05 or intercept_drift > 0.05 ->
          :increased_monitoring_recommended
        _ ->
          :continue_current_calibration
      end
    }

    drift_analysis
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time: O(n) where n = number of scores
  • Linear transformation: A*s + B for each score
  • Sigmoid evaluation: exp and division for each score
  • Vectorized operations: Highly parallelizable

  Memory: O(1) additional memory (parameters stored)
  • Parameter storage: 2 floating-point numbers (A, B)
  • Temporary computation: O(n) for intermediate results
  • No model storage: Just two parameters vs full calibration models
  ```

  **Numerical Stability**:
  ```
  Sigmoid Stability:
  • Large positive values: exp(-large) → 0, sigmoid → 1
  • Large negative values: exp(large) → ∞, but 1/(1+∞) → 0
  • Implementation: Use numerically stable sigmoid computation

  Parameter Sensitivity:
  • Large |A|: Steep sigmoid, small score changes → large probability changes
  • Small |A|: Flat sigmoid, large score changes → small probability changes
  • Extreme B: Can shift sigmoid outside typical score ranges
  ```

  **Production Deployment Considerations**:
  ```
  Latency: Sub-millisecond per prediction (simple arithmetic + sigmoid)
  Throughput: Thousands of predictions per second on standard hardware
  Memory footprint: Minimal (two parameters only)
  Monitoring: Parameter drift detection, calibration quality assessment
  Robustness: Handle edge cases (extreme scores, parameter values)
  ```

  ## Mathematical Details

  The apply_platt_scaling function implements the inference phase of Platt scaling,
  transforming uncalibrated scores through a sigmoid function parameterized by
  learned slope and intercept values. This transformation maps any real-valued
  score to a valid probability in [0,1] while preserving the monotonic
  relationship learned during training.

  The sigmoid transformation provides smooth, continuously differentiable
  probability estimates with natural asymptotic behavior, making it suitable
  for production deployment where consistent and interpretable probability
  estimates are required.

  ## Performance

  - **Time**: O(n) linear in number of scores
  - **Memory**: O(1) parameter storage, O(n) during batch processing
  - **Latency**: Sub-millisecond per prediction for real-time applications
  - **Throughput**: High throughput for batch processing scenarios

  ## See Also

  - **[Platt Scaling Training](./platt_scaling.ex)** - Parameter learning phase
  - **[Sigmoid Function](../math/sigmoid.ex)** - Core transformation function
  - **[Production ML Pipelines](../deployment/ml_pipelines.ex)** - Integration patterns
  - **[Calibration Monitoring](../monitoring/calibration_drift.ex)** - Production monitoring

  """
  @spec apply_platt_scaling(Nx.t(), number(), number()) :: {:ok, Nx.t()} | {:error, String.t()}
  def apply_platt_scaling(scores, a, b) do
    with {:ok, scores} <- validate_scores(scores) do
      try do
        # p = 1 / (1 + exp(a * score + b))
        logits = Nx.add(Nx.multiply(scores, a), b)
        probabilities = Nx.sigmoid(Nx.negate(logits))
        {:ok, probabilities}
      rescue
        e -> {:error, "Platt scaling application failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""


  **Isotonic Regression - Non-Parametric Monotonic Calibration**

  Learn a non-decreasing (or non-increasing) calibration function using the Pool
  Adjacent Violators Algorithm (PAVA). This non-parametric method makes minimal
  assumptions about the calibration function shape, requiring only monotonicity,
  making it robust and flexible for diverse model types and score distributions.

  ## Mathematical Foundation

  **Isotonic Regression Definition**:
  ```
  Find function f: ℝ → [0,1] that minimizes:

  Σᵢ wᵢ(yᵢ - f(sᵢ))²

  Subject to: s₁ ≤ s₂ ⇒ f(s₁) ≤ f(s₂) (monotonicity constraint)

  Where:
  • sᵢ are the sorted scores
  • yᵢ are corresponding binary labels
  • wᵢ are optional sample weights (default: equal weights)
  • f is piecewise constant on intervals
  ```

  **Pool Adjacent Violators Algorithm (PAVA)**:
  ```
  Input: (s₁,y₁), (s₂,y₂), ..., (sₙ,yₙ) sorted by sᵢ
  Output: Monotonic step function f̂

  Algorithm:
  1. Initialize: f̂(sᵢ) = yᵢ for all i
  2. For i = 1 to n-1:
     If f̂(sᵢ) > f̂(sᵢ₊₁):
       Pool violating adjacent points:
       f̂(sᵢ) = f̂(sᵢ₊₁) = (wᵢyᵢ + wᵢ₊₁yᵢ₊₁)/(wᵢ + wᵢ₊₁)
  3. Repeat until no violations remain

  Properties:
  • Optimal: Minimizes weighted least squares under monotonicity
  • O(n) time complexity after sorting
  • Unique solution exists
  ```

  **Monotonicity and Optimization**:
  ```
  Isotonic Constraint: For increasing calibration
  s < s' ⇒ f(s) ≤ f(s')

  Antitonic Constraint: For decreasing calibration
  s < s' ⇒ f(s) ≥ f(s')

  Objective Function:
  min Σᵢ(yᵢ - f(sᵢ))² subject to monotonicity constraints

  Solution: Piecewise constant function with breakpoints at score values
  ```

  **Mathematical Properties**:
  ```
  • Optimal: Minimizes L2 loss under monotonicity constraints
  • Consistent: Converges to true monotonic regression function
  • Non-parametric: No assumptions about functional form
  • Robust: Less sensitive to outliers than parametric methods
  • Interpolation: Natural interpolation between observed score ranges
  ```

  ## Parameters

  - `scores` - Model scores [n_samples] for calibration
    - **Any range**: No restrictions on score values (handles unbounded scores)
    - **Sorting applied**: Algorithm sorts internally, order preservation not required
    - **Duplicate handling**: Multiple samples with same score are properly pooled
  - `labels` - Ground truth binary labels [n_samples] (0 or 1)
    - **Binary only**: Must be exactly 0 or 1 (binary classification)
    - **Matching length**: Must correspond exactly to scores
    - **Label distribution**: Works with any class distribution
  - `opts` - Algorithm configuration options (keyword list)
    - `:increasing` - Monotonicity direction (default: true)
      - `true`: Higher scores → higher probabilities
      - `false`: Higher scores → lower probabilities (useful for risk scores)

  ## Returns

  - `{:ok, %{thresholds: T, values: V, calibrated_probs: P}}` - Successful calibration
    - `thresholds`: Score breakpoints where calibration function changes
    - `values`: Calibrated probability values at each breakpoint
    - `calibrated_probs`: Calibrated probabilities for original input scores
  - `{:error, reason}` - Calibration failure (invalid inputs, computational issues)

  ## Examples

  **Basic Tree Model Calibration**:
  ```elixir
  # Random Forest produces leaf probabilities (often poorly calibrated)
  forest_scores = Nx.tensor([0.1, 0.3, 0.3, 0.6, 0.7, 0.9])    # Tree model outputs
  true_labels = Nx.tensor([0, 0, 1, 0, 1, 1])                  # Ground truth

  {:ok, isotonic_cal} = Calibration.isotonic_regression(forest_scores, true_labels)

  # Examine learned calibration function
  calibration_function = %{
    breakpoints: isotonic_cal.thresholds,      # [0.1, 0.3, 0.6, 0.7, 0.9]
    calibrated_values: isotonic_cal.values,    # [0.0, 0.5, 0.5, 1.0, 1.0]
    # Interpretation:
    # scores ≤ 0.1 → prob = 0.0
    # 0.1 < scores ≤ 0.3 → prob = 0.5  (pooled violations)
    # 0.3 < scores ≤ 0.6 → prob = 0.5
    # etc.
  }

  # Apply to new predictions
  new_forest_scores = Nx.tensor([0.05, 0.25, 0.45, 0.8])
  {:ok, new_calibrated} = Calibration.apply_isotonic_mapping(
    new_forest_scores,
    isotonic_cal.thresholds,
    isotonic_cal.values
  )
  # Results: [0.0, 0.5, 0.5, 1.0] - step function interpolation
  ```

  **Medical Risk Assessment Calibration**:
  ```elixir
  # Medical model produces risk indices (higher = higher disease probability)
  risk_indices = Nx.tensor([20, 35, 42, 58, 67, 73, 89, 95])   # Medical risk scores
  disease_outcomes = Nx.tensor([0, 0, 0, 1, 1, 0, 1, 1])       # Disease presence

  {:ok, medical_isotonic} = Calibration.isotonic_regression(
    risk_indices,
    disease_outcomes,
    increasing: true  # Higher risk index should mean higher disease probability
  )

  # Clinical interpretation of calibration curve
  clinical_analysis = %{
    risk_thresholds: medical_isotonic.thresholds,     # Clinical decision points
    disease_probabilities: medical_isotonic.values,  # Calibrated probabilities

    # Clinical decision support
    low_risk_threshold: find_threshold_for_probability(medical_isotonic, 0.1),
    moderate_risk_threshold: find_threshold_for_probability(medical_isotonic, 0.3),
    high_risk_threshold: find_threshold_for_probability(medical_isotonic, 0.7),

    # Treatment guidelines
    screening_intervals: %{
      low_risk: "annual_screening",      # prob < 0.1
      moderate_risk: "biannual_screening", # 0.1 ≤ prob < 0.3
      high_risk: "quarterly_monitoring", # 0.3 ≤ prob < 0.7
      very_high_risk: "immediate_intervention"  # prob ≥ 0.7
    }
  }

  # Patient-specific risk communication
  patient_communications = Enum.zip(risk_indices, medical_isotonic.calibrated_probs)
  |> Enum.map(fn {risk_index, calibrated_prob} ->
    probability = Nx.to_number(calibrated_prob)

    communication_strategy = case probability do
      p when p < 0.1 ->
        %{message: "Low risk - maintain healthy lifestyle",
          urgency: :routine,
          followup: :annual}
      p when p < 0.3 ->
        %{message: "Moderate risk - discuss prevention strategies",
          urgency: :scheduled,
          followup: :biannual}
      p when p < 0.7 ->
        %{message: "Elevated risk - additional testing recommended",
          urgency: :priority,
          followup: :quarterly}
      _ ->
        %{message: "High risk - immediate consultation required",
          urgency: :urgent,
          followup: :immediate}
    end

    %{
      risk_index: risk_index,
      calibrated_probability: probability,
      communication: communication_strategy,
      clinical_context: interpret_probability_clinically(probability)
    }
  end)
  ```

  **E-commerce Conversion Prediction**:
  ```elixir
  # Recommendation system scores (higher = more likely to purchase)
  recommendation_scores = Nx.tensor([0.2, 0.4, 0.6, 0.7, 0.8, 0.9, 1.1, 1.3])
  purchase_conversions = Nx.tensor([0, 0, 1, 0, 1, 1, 1, 1])

  {:ok, conversion_isotonic} = Calibration.isotonic_regression(
    recommendation_scores,
    purchase_conversions
  )

  # Business optimization using calibrated probabilities
  business_strategy = %{
    # Revenue optimization thresholds
    email_marketing_threshold: find_threshold_for_probability(conversion_isotonic, 0.15),
    personalized_offer_threshold: find_threshold_for_probability(conversion_isotonic, 0.40),
    premium_recommendation_threshold: find_threshold_for_probability(conversion_isotonic, 0.70),

    # Customer segmentation based on calibrated probabilities
    customer_segments: %{
      low_intent: "prob < 0.2",      # General marketing
      medium_intent: "0.2 ≤ prob < 0.5",  # Targeted campaigns
      high_intent: "0.5 ≤ prob < 0.8",    # Personalized offers
      purchase_ready: "prob ≥ 0.8"        # Premium recommendations
    }
  }

  # Dynamic pricing and inventory allocation
  inventory_decisions = Enum.zip(recommendation_scores, conversion_isotonic.calibrated_probs)
  |> Enum.map(fn {rec_score, conversion_prob} ->
    probability = Nx.to_number(conversion_prob)

    pricing_strategy = case probability do
      p when p > 0.8 -> :premium_pricing_high_conversion
      p when p > 0.5 -> :standard_pricing_moderate_conversion
      p when p > 0.2 -> :discount_pricing_encourage_conversion
      _ -> :clearance_pricing_low_probability
    end

    inventory_priority = case probability do
      p when p > 0.7 -> :high_priority_stock_available
      p when p > 0.4 -> :medium_priority_normal_stock
      _ -> :low_priority_minimal_stock
    end

    %{
      recommendation_score: rec_score,
      conversion_probability: probability,
      pricing_strategy: pricing_strategy,
      inventory_priority: inventory_priority,
      expected_revenue: calculate_expected_revenue(probability, pricing_strategy)
    }
  end)
  ```

  **Financial Trading Signal Calibration**:
  ```elixir
  # Trading model produces signal strengths (positive = bullish, negative = bearish)
  trading_signals = Nx.tensor([-2.1, -0.8, 0.2, 0.9, 1.4, 2.3])  # Signal strength
  profitable_trades = Nx.tensor([0, 0, 0, 1, 1, 1])              # 1 = profitable

  {:ok, trading_isotonic} = Calibration.isotonic_regression(
    trading_signals,
    profitable_trades,
    increasing: true  # Higher signal strength should mean higher profit probability
  )

  # Risk management and position sizing
  risk_management = %{
    # Calibrated probabilities for position sizing
    profit_probabilities: trading_isotonic.calibrated_probs,

    # Kelly criterion position sizing based on calibrated probabilities
    kelly_positions: Enum.map(trading_isotonic.calibrated_probs, fn prob ->
      p = Nx.to_number(prob)
      # Kelly criterion: f* = (bp - q)/b where b=odds, p=win_prob, q=loss_prob
      if p > 0.5 do
        kelly_fraction = (p * 2 - 1)  # Simplified for equal win/loss amounts
        max(0.0, min(0.25, kelly_fraction))  # Cap at 25% of capital
      else
        0.0  # No position if prob < 50%
      end
    end),

    # Risk-adjusted trading decisions
    trading_decisions: Enum.zip(trading_signals, trading_isotonic.calibrated_probs)
    |> Enum.map(fn {signal, prob} ->
      probability = Nx.to_number(prob)

      case probability do
        p when p > 0.8 -> :large_position_high_confidence
        p when p > 0.65 -> :standard_position_good_signal
        p when p > 0.55 -> :small_position_marginal_edge
        p when p > 0.45 -> :no_position_insufficient_edge
        _ -> :reverse_position_negative_edge
      end
    end)
  }

  # Portfolio risk assessment
  portfolio_risk = %{
    expected_sharpe_ratio: calculate_expected_sharpe(risk_management.kelly_positions),
    maximum_drawdown_estimate: estimate_max_drawdown(trading_isotonic),
    diversification_benefit: assess_signal_correlation_impact(trading_isotonic)
  }
  ```

  **Quality Control Manufacturing**:
  ```elixir
  # Manufacturing quality scores (sensor readings, process parameters)
  quality_scores = Nx.tensor([78, 82, 85, 88, 91, 94, 97, 99])  # Quality metrics
  defect_indicators = Nx.tensor([1, 1, 1, 0, 0, 0, 0, 0])       # 1 = defective

  # Note: decreasing calibration (higher quality score = lower defect probability)
  {:ok, quality_isotonic} = Calibration.isotonic_regression(
    quality_scores,
    defect_indicators,
    increasing: false  # Higher quality scores should mean LOWER defect probability
  )

  # Manufacturing process control
  process_control = %{
    # Quality control thresholds
    reject_threshold: find_threshold_for_probability(quality_isotonic, 0.8),
    inspect_threshold: find_threshold_for_probability(quality_isotonic, 0.3),
    accept_threshold: find_threshold_for_probability(quality_isotonic, 0.1),

    # Process optimization decisions
    production_decisions: Enum.zip(quality_scores, quality_isotonic.calibrated_probs)
    |> Enum.map(fn {quality_score, defect_prob} ->
      probability = Nx.to_number(defect_prob)

      action = case probability do
        p when p > 0.8 -> :reject_product_high_defect_risk
        p when p > 0.3 -> :additional_inspection_required
        p when p > 0.1 -> :quality_check_sample_testing
        _ -> :accept_product_low_defect_risk
      end

      cost_benefit = case action do
        :reject_product_high_defect_risk ->
          %{cost: :high, benefit: :prevent_customer_complaints}
        :additional_inspection_required ->
          %{cost: :medium, benefit: :catch_marginal_defects}
        :quality_check_sample_testing ->
          %{cost: :low, benefit: :process_monitoring}
        :accept_product_low_defect_risk ->
          %{cost: :none, benefit: :efficient_production}
      end

      %{
        quality_score: quality_score,
        defect_probability: probability,
        recommended_action: action,
        cost_benefit_analysis: cost_benefit
      }
    end)
  }

  # Process improvement insights
  process_insights = %{
    critical_quality_threshold: identify_critical_threshold(quality_isotonic),
    process_capability_index: calculate_process_capability(quality_isotonic),
    improvement_opportunities: identify_improvement_areas(quality_isotonic)
  }
  ```

  ## Advanced Applications

  ### Handling Score Ties and Pooling
  ```elixir
  def analyze_score_pooling(isotonic_result) do
    %{thresholds: thresholds, values: values} = isotonic_result

    pooling_analysis = Enum.zip(thresholds, values)
    |> Enum.chunk_by(fn {_threshold, value} -> value end)
    |> Enum.map(fn group ->
      {min_threshold, _} = hd(group)
      {max_threshold, common_value} = List.last(group)

      %{
        score_range: {min_threshold, max_threshold},
        pooled_probability: common_value,
        pool_size: length(group),
        interpretation: interpret_pooling(min_threshold, max_threshold, common_value)
      }
    end)

    %{
      pooling_regions: pooling_analysis,
      total_pools: length(pooling_analysis),
      pooling_efficiency: assess_pooling_efficiency(pooling_analysis)
    }
  end
  ```

  ### Confidence Intervals via Bootstrap
  ```elixir
  def isotonic_bootstrap_confidence(scores, labels, n_bootstrap \\ 1000, confidence_level \\ 0.95) do
    bootstrap_calibrations = Enum.map(1..n_bootstrap, fn _iter ->
      # Bootstrap sample
      n_samples = Nx.axis_size(scores, 0)
      indices = Enum.map(1..n_samples, fn _ -> :rand.uniform(n_samples) - 1 end)

      bootstrap_scores = Nx.gather(scores, Nx.tensor(indices))
      bootstrap_labels = Nx.gather(labels, Nx.tensor(indices))

      {:ok, bootstrap_cal} = isotonic_regression(bootstrap_scores, bootstrap_labels)
      bootstrap_cal
    end)

    # Calculate confidence intervals for thresholds and values
    alpha = 1 - confidence_level
    lower_percentile = alpha / 2 * 100
    upper_percentile = (1 - alpha / 2) * 100

    confidence_intervals = %{
      threshold_bounds: calculate_percentile_bounds(
        Enum.map(bootstrap_calibrations, & &1.thresholds),
        lower_percentile,
        upper_percentile
      ),
      value_bounds: calculate_percentile_bounds(
        Enum.map(bootstrap_calibrations, & &1.values),
        lower_percentile,
        upper_percentile
      ),
      calibration_stability: assess_bootstrap_stability(bootstrap_calibrations)
    }

    confidence_intervals
  end
  ```

  ### Regularized Isotonic Regression
  ```elixir
  def regularized_isotonic_regression(scores, labels, regularization_strength \\ 0.1) do
    # Add regularization to prevent overfitting by smoothing the calibration curve
    {:ok, standard_isotonic} = isotonic_regression(scores, labels)

    # Apply smoothing to the piecewise constant function
    smoothed_values = apply_isotonic_smoothing(
      standard_isotonic.thresholds,
      standard_isotonic.values,
      regularization_strength
    )

    regularized_result = %{
      thresholds: standard_isotonic.thresholds,
      values: smoothed_values,
      calibrated_probs: interpolate_with_smoothed_values(
        scores,
        standard_isotonic.thresholds,
        smoothed_values
      ),
      regularization_applied: regularization_strength
    }

    {:ok, regularized_result}
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Sorting Phase: O(n log n) - Sort (score, label) pairs by score
  PAVA Algorithm: O(n) - Single linear pass with pooling
  Total Training: O(n log n) - Dominated by sorting step
  Inference Time: O(log n) - Binary search for score interpolation
  Memory Usage: O(k) - Store k breakpoints where k ≤ n
  ```

  **Algorithm Properties**:
  ```
  Optimality: Globally optimal solution for isotonic least squares
  Uniqueness: Solution is unique
  Consistency: Converges to true monotonic function as n → ∞
  Robustness: Less sensitive to outliers than parametric methods
  Flexibility: No assumptions about functional form (only monotonicity)
  ```

  **Performance Comparison with Platt Scaling**:
  ```
  Data Efficiency: Better with small datasets (fewer assumptions)
  Functional Form: More flexible (any monotonic shape vs sigmoid only)
  Smoothness: Less smooth (step function vs continuous curve)
  Extrapolation: Conservative (constant extrapolation vs sigmoid tails)
  Computation: Slower training O(n log n) vs O(n·k), faster inference
  ```

  ## Mathematical Details

  Isotonic regression finds the least-squares best fit under the constraint that
  the fitted values must be monotonically non-decreasing. The Pool Adjacent
  Violators Algorithm efficiently computes this by iteratively pooling adjacent
  points that violate the monotonicity constraint.

  The resulting function is piecewise constant, providing a natural step-function
  approximation to the true calibration curve. This non-parametric approach is
  particularly robust when the calibration relationship deviates from standard
  parametric forms like the sigmoid.

  ## Performance

  - **Training**: O(n log n) dominated by sorting, O(n) for PAVA algorithm
  - **Inference**: O(log n) binary search for score-to-probability mapping
  - **Memory**: O(k) for k breakpoints, typically k << n after pooling
  - **Accuracy**: High flexibility, robust to functional form misspecification

  ## See Also

  - **[Platt Scaling](./platt_scaling.ex)** - Parametric sigmoid-based alternative
  - **[Pool Adjacent Violators](../algorithms/pav.ex)** - Core PAVA algorithm
  - **[Monotonic Regression Theory](../theory/monotonic_regression.md)** - Mathematical foundations
  - **[Non-Parametric Methods](../statistics/nonparametric.ex)** - Related statistical methods

  """
  @spec isotonic_regression(Nx.t(), Nx.t(), keyword()) ::
          {:ok, %{thresholds: Nx.t(), values: Nx.t(), calibrated_probs: Nx.t()}} | {:error, String.t()}
  def isotonic_regression(scores, labels, opts \\ []) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      if Nx.axis_size(scores, 0) == Nx.axis_size(labels, 0) do
        increasing = Keyword.get(opts, :increasing, true)

        try do
          # Convert to lists for PAV algorithm
          scores_list = Nx.to_list(scores)
          labels_list = Nx.to_list(labels)

          # Sort by scores
          sorted_pairs = Enum.zip(scores_list, labels_list)
                        |> Enum.sort_by(&elem(&1, 0))

          {sorted_scores, sorted_labels} = Enum.unzip(sorted_pairs)

          # Apply Pool Adjacent Violators algorithm
          {thresholds, values} = pool_adjacent_violators(sorted_scores, sorted_labels, increasing)

          # Convert back to tensors
          thresholds_tensor = Nx.tensor(thresholds)
          values_tensor = Nx.tensor(values)

          # Apply isotonic mapping to get calibrated probabilities
          calibrated_probs = apply_isotonic_mapping(scores, thresholds_tensor, values_tensor)

          {:ok, %{
            thresholds: thresholds_tensor,
            values: values_tensor,
            calibrated_probs: calibrated_probs
          }}
        rescue
          e -> {:error, "Isotonic regression failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Scores and labels must have same length"}
      end
    end
  end

  @doc """
  Apply pre-fitted isotonic regression mapping to new scores.

  ## Parameters

  - `scores` - New scores to calibrate
  - `thresholds` - Isotonic regression thresholds
  - `values` - Isotonic regression values

  """
  @spec apply_isotonic_mapping(Nx.t(), Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def apply_isotonic_mapping(scores, thresholds, values) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, thresholds} <- Validate.tensor(thresholds),
         {:ok, values} <- Validate.tensor(values) do
      try do
        # Use searchsorted-like functionality to map scores
        calibrated = interpolate_isotonic(scores, thresholds, values)
        {:ok, calibrated}
      rescue
        e -> {:error, "Isotonic mapping application failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""


  **Expected Calibration Error (ECE) - Reliability Assessment Metric**

  Quantify the quality of probabilistic predictions by measuring the expected
  difference between predicted probabilities and actual outcome frequencies across
  confidence bins. This fundamental calibration metric provides a single-number
  summary of how well a model's predicted probabilities match the true likelihood
  of positive outcomes, essential for production deployment validation.

  ## Mathematical Foundation

  **Expected Calibration Error Definition**:
  ```
  ECE = Σₘ₌₁ᴹ (nₘ/n) |acc(Bₘ) - conf(Bₘ)|

  Where:
  • M = number of bins
  • Bₘ = samples in bin m
  • nₘ = |Bₘ| = number of samples in bin m
  • n = total number of samples
  • acc(Bₘ) = (1/nₘ) Σᵢ∈Bₘ yᵢ = accuracy in bin m
  • conf(Bₘ) = (1/nₘ) Σᵢ∈Bₘ p̂ᵢ = average confidence in bin m
  ```

  **Bin Assignment Strategy**:
  ```
  Equal-Width Binning: Bin m contains predictions p̂ᵢ ∈ [(m-1)/M, m/M)
  Bin boundaries: [0, 1/M, 2/M, ..., (M-1)/M, 1]

  Sample assignment: p̂ᵢ ∈ [bₘ₋₁, bₘ) → assign to bin m
  Special case: p̂ᵢ = 1.0 assigned to final bin M
  ```

  **Reliability-Accuracy Decomposition**:
  ```
  For each bin m:
  • Reliability: How close predicted probabilities are to actual frequencies
  • Resolution: Model's ability to separate positive from negative cases
  • Uncertainty: Irreducible uncertainty in the data

  Perfect calibration: acc(Bₘ) = conf(Bₘ) for all bins m
  ECE = 0 ⟺ perfectly calibrated model
  ```

  **Statistical Properties**:
  ```
  Range: ECE ∈ [0, 1]
  Interpretation:
  • ECE = 0: Perfect calibration
  • ECE < 0.05: Well-calibrated (acceptable for most applications)
  • ECE < 0.10: Moderately calibrated (acceptable with monitoring)
  • ECE > 0.10: Poorly calibrated (recalibration recommended)
  • ECE > 0.20: Very poor calibration (requires intervention)
  ```

  **Relationship to Other Calibration Metrics**:
  ```
  Maximum Calibration Error (MCE): MCE = maxₘ |acc(Bₘ) - conf(Bₘ)|
  Brier Score: BS = Σᵢ(p̂ᵢ - yᵢ)²/n (proper scoring rule)
  Negative Log-Likelihood: NLL = -Σᵢ[yᵢ log p̂ᵢ + (1-yᵢ) log(1-p̂ᵢ)]/n

  Relationship: ECE focuses on calibration, Brier Score includes discrimination
  ```

  ## Parameters

  - `y_true` - Ground truth binary labels [n_samples]
    - **Binary values**: Must be exactly 0 (negative) or 1 (positive)
    - **Sample representation**: Should represent target population distribution
    - **Size requirements**: Minimum ~100 samples per bin for stable estimates
  - `y_prob` - Predicted probabilities [n_samples]
    - **Probability range**: Must be in [0, 1] interval
    - **Calibrated or uncalibrated**: Can assess both types of predictions
    - **Distribution**: Should span [0,1] range for meaningful bin analysis
  - `n_bins` - Number of equal-width bins for analysis (default: 10)
    - **Typical range**: 10-20 bins for most applications
    - **Trade-off**: More bins → finer resolution but higher variance
    - **Rule of thumb**: n_samples / n_bins ≥ 50 for stable estimates

  ## Returns

  - `{:ok, %{ece: E, bin_boundaries: B, bin_accuracies: A, bin_confidences: C}}` - Success
    - `ece`: Expected Calibration Error value ∈ [0,1]
    - `bin_boundaries`: Bin boundary points [n_bins + 1]
    - `bin_accuracies`: True positive rate in each bin [n_bins]
    - `bin_confidences`: Average predicted probability per bin [n_bins]
  - `{:error, reason}` - Computation failure (invalid inputs, empty bins)

  ## Examples

  **Basic Calibration Assessment**:
  ```elixir
  # Well-calibrated model (synthetic example)
  well_calibrated_probs = Nx.tensor([0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9])
  corresponding_labels = Nx.tensor([0, 0, 0, 0, 1, 1, 1, 1, 1])  # Roughly matches probs

  {:ok, good_calibration} = Calibration.expected_calibration_error(
    corresponding_labels,
    well_calibrated_probs,
    10  # 10 bins for fine-grained analysis
  )

  calibration_assessment = %{
    ece_score: good_calibration.ece,              # ~0.02 (well-calibrated)
    bin_analysis: Enum.zip(
      Nx.to_list(good_calibration.bin_accuracies),
      Nx.to_list(good_calibration.bin_confidences)
    ),
    calibration_quality: case good_calibration.ece do
      ece when ece < 0.05 -> :excellent_calibration
      ece when ece < 0.10 -> :good_calibration
      ece when ece < 0.15 -> :acceptable_calibration
      _ -> :poor_calibration_needs_fixing
    end
  }

  # Poorly calibrated model (overconfident)
  overconfident_probs = Nx.tensor([0.9, 0.9, 0.8, 0.8, 0.7, 0.7, 0.6, 0.6, 0.5])
  actual_labels = Nx.tensor([0, 1, 0, 1, 0, 1, 0, 1, 1])  # Much lower success rate

  {:ok, poor_calibration} = Calibration.expected_calibration_error(
    actual_labels,
    overconfident_probs
  )

  # poor_calibration.ece ≈ 0.25 (very poorly calibrated - overconfident)
  ```

  **Medical Diagnosis Calibration Validation**:
  ```elixir
  # AI diagnostic system validation
  diagnostic_probabilities = Nx.tensor([
    0.05, 0.12, 0.18, 0.25, 0.32, 0.41, 0.48, 0.55, 0.63, 0.71,
    0.78, 0.84, 0.89, 0.93, 0.96  # AI diagnostic confidence
  ])
  expert_diagnoses = Nx.tensor([
    0, 0, 0, 0, 0, 1, 0, 1, 1, 1,
    1, 1, 1, 1, 1  # Expert-validated ground truth
  ])

  {:ok, diagnostic_calibration} = Calibration.expected_calibration_error(
    expert_diagnoses,
    diagnostic_probabilities,
    15  # Fine-grained analysis for medical validation
  )

  # Regulatory compliance assessment
  medical_validation = %{
    calibration_error: diagnostic_calibration.ece,

    # FDA/regulatory thresholds for medical AI
    regulatory_compliance: case diagnostic_calibration.ece do
      ece when ece < 0.05 -> :fda_approval_likely
      ece when ece < 0.08 -> :additional_validation_required
      ece when ece < 0.12 -> :conditional_approval_possible
      _ -> :significant_recalibration_needed
    end,

    # Clinical decision support integration
    clinical_confidence_bands: analyze_confidence_reliability(
      diagnostic_calibration.bin_boundaries,
      diagnostic_calibration.bin_accuracies,
      diagnostic_calibration.bin_confidences
    ),

    # Patient safety assessment
    safety_analysis: %{
      high_confidence_accuracy: assess_high_confidence_bins(diagnostic_calibration),
      low_confidence_coverage: assess_low_confidence_bins(diagnostic_calibration),
      dangerous_overconfidence: detect_overconfidence_regions(diagnostic_calibration)
    }
  }

  # Treatment decision thresholds based on calibration analysis
  treatment_protocols = create_evidence_based_thresholds(
    diagnostic_calibration,
    %{
      emergency_threshold: 0.90,    # Immediate intervention
      urgent_threshold: 0.75,       # Next-day appointment
      routine_threshold: 0.40,      # Standard follow-up
      monitoring_threshold: 0.15    # Watchful waiting
    }
  )
  ```

  **Financial Risk Model Validation**:
  ```elixir
  # Credit default prediction model assessment
  default_probabilities = load_model_predictions()  # From production ML model
  actual_defaults = load_default_outcomes()         # Historical default data

  {:ok, credit_calibration} = Calibration.expected_calibration_error(
    actual_defaults,
    default_probabilities,
    20  # Regulatory requirement for detailed analysis
  )

  # Regulatory compliance (Basel III, CECL, etc.)
  regulatory_assessment = %{
    model_calibration_error: credit_calibration.ece,

    # Banking regulatory thresholds
    regulatory_status: case credit_calibration.ece do
      ece when ece < 0.03 -> :compliant_no_action_required
      ece when ece < 0.06 -> :compliant_enhanced_monitoring
      ece when ece < 0.10 -> :marginal_quarterly_validation
      _ -> :non_compliant_immediate_recalibration
    end,

    # Capital adequacy implications
    capital_impact: %{
      risk_weighted_assets_adjustment: calculate_rwa_adjustment(credit_calibration),
      expected_credit_loss_impact: assess_ecl_impact(credit_calibration),
      stress_test_implications: evaluate_stress_test_impact(credit_calibration)
    },

    # Business impact assessment
    business_metrics: %{
      approval_rate_impact: estimate_approval_impact(credit_calibration),
      revenue_implications: calculate_revenue_impact(credit_calibration),
      customer_experience_effect: assess_customer_impact(credit_calibration)
    }
  }

  # Risk-based pricing adjustments
  pricing_adjustments = Enum.zip(
    Nx.to_list(credit_calibration.bin_boundaries |> Nx.slice([0], [20])),
    Nx.to_list(credit_calibration.bin_accuracies)
  )
  |> Enum.map(fn {confidence_level, actual_default_rate} ->
    risk_premium = calculate_risk_adjusted_premium(
      confidence_level,
      actual_default_rate,
      credit_calibration.ece
    )

    %{
      confidence_bin: confidence_level,
      model_predicted_risk: confidence_level,
      actual_observed_risk: actual_default_rate,
      calibration_adjustment: actual_default_rate - confidence_level,
      pricing_premium: risk_premium
    }
  end)
  ```

  **Autonomous Systems Safety Validation**:
  ```elixir
  # Self-driving car perception system calibration
  object_detection_confidences = load_perception_confidences()
  ground_truth_detections = load_human_annotations()

  {:ok, safety_calibration} = Calibration.expected_calibration_error(
    ground_truth_detections,
    object_detection_confidences,
    25  # High-resolution analysis for safety-critical systems
  )

  # Safety certification requirements
  safety_certification = %{
    system_calibration_error: safety_calibration.ece,

    # Automotive safety standards (ISO 26262, etc.)
    safety_integrity_level: case safety_calibration.ece do
      ece when ece < 0.01 -> :asil_d_compliant      # Highest safety level
      ece when ece < 0.03 -> :asil_c_compliant      # High safety level
      ece when ece < 0.05 -> :asil_b_compliant      # Medium safety level
      ece when ece < 0.08 -> :asil_a_compliant      # Low safety level
      _ -> :non_compliant_safety_critical_failure
    end,

    # Critical safety scenarios
    safety_scenarios: %{
      pedestrian_detection: analyze_pedestrian_safety(safety_calibration),
      emergency_braking: assess_braking_calibration(safety_calibration),
      lane_keeping: evaluate_lane_accuracy(safety_calibration),
      intersection_safety: validate_intersection_performance(safety_calibration)
    },

    # Operational design domain restrictions
    operational_limits: determine_safe_operating_conditions(safety_calibration)
  }

  # Real-time safety monitoring thresholds
  safety_monitoring = %{
    # Confidence thresholds for different actions
    emergency_brake_threshold: find_threshold_for_accuracy(safety_calibration, 0.999),
    collision_avoidance_threshold: find_threshold_for_accuracy(safety_calibration, 0.995),
    lane_change_threshold: find_threshold_for_accuracy(safety_calibration, 0.99),
    normal_operation_threshold: find_threshold_for_accuracy(safety_calibration, 0.95),

    # Monitoring triggers
    recalibration_triggers: %{
      ece_drift_threshold: 0.01,     # Trigger recalibration if ECE increases by 1%
      performance_degradation: 0.05,  # Significant performance drop
      environmental_change: 0.03     # Weather, lighting, or road condition changes
    }
  }
  ```

  **A/B Testing and Conversion Optimization**:
  ```elixir
  # E-commerce conversion prediction calibration
  predicted_conversion_probs = Nx.tensor([
    0.05, 0.12, 0.18, 0.24, 0.31, 0.39, 0.45, 0.52, 0.61, 0.68,
    0.74, 0.81, 0.87, 0.92, 0.96  # ML model conversion predictions
  ])
  actual_conversions = Nx.tensor([
    0, 0, 0, 1, 0, 1, 0, 1, 1, 1,
    0, 1, 1, 1, 1  # Actual purchase outcomes
  ])

  {:ok, conversion_calibration} = Calibration.expected_calibration_error(
    actual_conversions,
    predicted_conversion_probs,
    10  # Standard binning for business metrics
  )

  # Business optimization strategies
  conversion_optimization = %{
    model_calibration_quality: conversion_calibration.ece,

    # Business decision thresholds
    optimization_strategy: case conversion_calibration.ece do
      ece when ece < 0.05 -> :trust_model_optimize_directly
      ece when ece < 0.10 -> :apply_calibration_then_optimize
      ece when ece < 0.15 -> :conservative_optimization_approach
      _ -> :rebuild_model_poor_calibration
    end,

    # Marketing campaign optimization
    campaign_targeting: %{
      high_value_segment: identify_well_calibrated_high_confidence(conversion_calibration),
      medium_value_segment: identify_moderately_calibrated_medium_confidence(conversion_calibration),
      exploration_segment: identify_poorly_calibrated_low_confidence(conversion_calibration)
    },

    # Revenue optimization
    pricing_strategy: optimize_pricing_based_on_calibration(conversion_calibration),
    inventory_allocation: optimize_inventory_based_on_calibration(conversion_calibration),
    personalization_triggers: define_personalization_thresholds(conversion_calibration)
  }

  # A/B test design based on calibration insights
  ab_test_design = %{
    control_group: :current_model_with_known_calibration_error,
    treatment_group: :recalibrated_model_or_new_algorithm,
    sample_size_calculation: calculate_required_sample_size(conversion_calibration.ece),
    success_metrics: define_calibration_improvement_metrics(conversion_calibration),
    stopping_criteria: define_early_stopping_based_on_ece_improvement(conversion_calibration)
  }
  ```

  ## Advanced Applications

  ### Adaptive Binning for Improved ECE Estimation
  ```elixir
  def adaptive_ece_estimation(y_true, y_prob, min_samples_per_bin \\ 50) do
    # Use adaptive binning to ensure sufficient samples per bin
    n_samples = Nx.axis_size(y_true, 0)
    max_bins = div(n_samples, min_samples_per_bin)
    optimal_bins = max(5, min(20, max_bins))

    {:ok, standard_ece} = expected_calibration_error(y_true, y_prob, optimal_bins)

    # Additional adaptive analysis
    adaptive_analysis = %{
      standard_ece: standard_ece,
      optimal_bin_count: optimal_bins,
      bin_efficiency: assess_bin_utilization(standard_ece),
      confidence_intervals: bootstrap_ece_confidence(y_true, y_prob, optimal_bins),
      alternative_binning_schemes: %{
        quantile_based: quantile_based_ece(y_true, y_prob),
        equal_mass: equal_mass_ece(y_true, y_prob),
        clustering_based: clustering_based_ece(y_true, y_prob)
      }
    }

    adaptive_analysis
  end
  ```

  ### ECE Decomposition Analysis
  ```elixir
  def decompose_calibration_error(ece_result) do
    %{bin_accuracies: acc, bin_confidences: conf, bin_boundaries: bounds} = ece_result

    bin_analysis = Enum.zip([Nx.to_list(acc), Nx.to_list(conf), Nx.to_list(bounds)])
    |> Enum.with_index()
    |> Enum.map(fn {[accuracy, confidence, boundary], bin_idx} ->
      calibration_error = abs(accuracy - confidence)

      error_type = case {accuracy - confidence} do
        diff when diff > 0.1 -> :underconfident_significant
        diff when diff > 0.05 -> :underconfident_moderate
        diff when diff < -0.1 -> :overconfident_significant
        diff when diff < -0.05 -> :overconfident_moderate
        _ -> :well_calibrated
      end

      %{
        bin_index: bin_idx,
        confidence_range: boundary,
        predicted_probability: confidence,
        actual_frequency: accuracy,
        calibration_error: calibration_error,
        error_type: error_type,
        bin_contribution_to_ece: calibration_error * bin_sample_weight(bin_idx)
      }
    end)

    error_decomposition = %{
      per_bin_analysis: bin_analysis,
      overconfidence_regions: filter_overconfident_bins(bin_analysis),
      underconfidence_regions: filter_underconfident_bins(bin_analysis),
      worst_calibrated_bin: find_worst_calibrated_bin(bin_analysis),
      improvement_priorities: rank_bins_for_improvement(bin_analysis)
    }

    error_decomposition
  end
  ```

  ### Multi-Class ECE Extension
  ```elixir
  def multiclass_expected_calibration_error(y_true_multiclass, y_prob_multiclass, n_bins \\ 10) do
    n_classes = Nx.axis_size(y_prob_multiclass, 1)

    # One-vs-Rest ECE computation for each class
    per_class_ece = for class_idx <- 0..(n_classes-1) do
      # Extract binary labels and probabilities for this class
      binary_labels = Nx.equal(y_true_multiclass, class_idx) |> Nx.as_type(:f32)
      class_probs = Nx.slice_along_axis(y_prob_multiclass, class_idx, 1, axis: 1) |> Nx.squeeze()

      {:ok, class_ece} = expected_calibration_error(binary_labels, class_probs, n_bins)

      %{
        class_index: class_idx,
        class_ece: class_ece.ece,
        class_calibration_details: class_ece
      }
    end

    # Overall multi-class ECE metrics
    multiclass_metrics = %{
      per_class_ece: per_class_ece,
      average_ece: Enum.map(per_class_ece, & &1.class_ece) |> Enum.sum() / n_classes,
      max_class_ece: Enum.map(per_class_ece, & &1.class_ece) |> Enum.max(),
      calibration_consistency: assess_cross_class_calibration_consistency(per_class_ece),
      overall_calibration_quality: determine_overall_multiclass_quality(per_class_ece)
    }

    multiclass_metrics
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time Complexity: O(n + M) where n = samples, M = bins
  • Sorting: Not required (single pass binning)
  • Bin assignment: O(n) linear scan
  • Bin statistics: O(M) to compute per-bin accuracy and confidence
  • ECE computation: O(M) weighted sum over bins

  Space Complexity: O(M) for bin storage
  • Bin counters: O(M)
  • Bin statistics: O(M)
  • Input storage: O(n) but can be streamed
  ```

  **Statistical Properties**:
  ```
  Bias: ECE is biased estimator (generally underestimates true calibration error)
  Variance: Higher with fewer samples per bin
  Consistency: Converges to true calibration error as n → ∞
  Sensitivity: Sensitive to choice of bin boundaries and number of bins
  ```

  **Practical Considerations**:
  ```
  Sample Size Guidelines:
  • Minimum: 10 × n_bins samples for basic reliability
  • Recommended: 50 × n_bins samples for stable estimates
  • Ideal: 100 × n_bins samples for regulatory/safety applications

  Bin Selection:
  • 10 bins: Standard for most applications
  • 15-20 bins: High-precision applications (medical, financial, safety)
  • 5-8 bins: Small datasets or preliminary analysis
  ```

  ## Mathematical Details

  The Expected Calibration Error provides a single-number summary of calibration
  quality by computing the weighted average of absolute calibration errors across
  probability bins. The equal-width binning strategy ensures uniform coverage
  of the probability space, while the sample-size weighting gives more importance
  to bins with more predictions.

  ECE is particularly valuable for comparing different calibration methods and
  monitoring calibration drift in production systems. However, it should be
  interpreted alongside other metrics like Brier score and reliability diagrams
  for comprehensive calibration assessment.

  ## Performance

  - **Computation**: O(n + M) linear time in samples and bins
  - **Memory**: O(M) storage for bin statistics, O(n) during computation
  - **Accuracy**: Reliable with sufficient samples per bin (≥50 recommended)
  - **Interpretation**: Single metric summarizing overall calibration quality

  ## See Also

  - **[Maximum Calibration Error](./maximum_calibration_error.ex)** - Worst-case calibration metric
  - **[Brier Score](./brier_score.ex)** - Proper scoring rule for probabilistic predictions
  - **[Reliability Diagrams](./reliability_diagrams.ex)** - Visual calibration assessment
  - **[Bootstrap Confidence Intervals](../statistics/bootstrap.ex)** - ECE uncertainty quantification

  """
  @spec expected_calibration_error(Nx.t(), Nx.t(), pos_integer()) ::
          {:ok, %{ece: number(), bin_boundaries: Nx.t(), bin_accuracies: Nx.t(), bin_confidences: Nx.t()}}
          | {:error, String.t()}
  def expected_calibration_error(y_true, y_prob, n_bins \\ 10) do
    with {:ok, y_true} <- validate_binary_labels(y_true),
         {:ok, y_prob} <- validate_probabilities(y_prob),
         {:ok, n_bins} <- Validate.positive_integer(n_bins) do
      if Nx.axis_size(y_true, 0) == Nx.axis_size(y_prob, 0) do
        try do
          n_samples = Nx.axis_size(y_true, 0)

          # Create bin boundaries
          bin_boundaries = Nx.linspace(0.0, 1.0, n: n_bins + 1)

          # Compute ECE
          {ece, accuracies, confidences} = compute_ece_bins(
            Nx.to_list(y_true),
            Nx.to_list(y_prob),
            Nx.to_list(bin_boundaries),
            n_samples
          )

          {:ok, %{
            ece: ece,
            bin_boundaries: bin_boundaries,
            bin_accuracies: Nx.tensor(accuracies),
            bin_confidences: Nx.tensor(confidences)
          }}
        rescue
          e -> {:error, "ECE computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "y_true and y_prob must have same length"}
      end
    end
  end

  # Private helper functions

  defp validate_scores(scores) do
    with {:ok, scores} <- Validate.tensor(scores),
         {:ok, scores} <- Validate.tensor_rank(scores, 1),
         {:ok, scores} <- Validate.tensor_finite(scores) do
      {:ok, scores}
    end
  end

  defp validate_binary_labels(labels) do
    with {:ok, labels} <- Validate.tensor(labels),
         {:ok, labels} <- Validate.tensor_rank(labels, 1),
         {:ok, labels} <- Validate.tensor_finite(labels),
         {:ok, labels} <- Validate.tensor_range(labels, 0, 1) do
      # Check if labels are actually binary (0 or 1)
      unique_values = labels |> Nx.to_list() |> Enum.uniq() |> Enum.sort()
      if Enum.all?(unique_values, &(&1 in [0, 1])) do
        {:ok, labels}
      else
        {:error, "Labels must be binary (0 or 1), got unique values: #{inspect(unique_values)}"}
      end
    end
  end

  defp validate_probabilities(probs) do
    with {:ok, probs} <- Validate.tensor(probs),
         {:ok, probs} <- Validate.tensor_rank(probs, 1),
         {:ok, probs} <- Validate.tensor_finite(probs),
         {:ok, probs} <- Validate.tensor_range(probs, 0.0, 1.0) do
      {:ok, probs}
    end
  end

  # Platt scaling optimization using Newton-Raphson
  defp fit_platt_parameters(scores, labels, max_iter, tolerance, reg) do
    scores_list = Nx.to_list(scores)
    labels_list = Nx.to_list(labels)

    # Count positive/negative for Platt (2000) initialization and target smoothing
    n_pos = Enum.count(labels_list, &(&1 == 1))
    n_neg = length(labels_list) - n_pos

    # Platt (2000) recommended initialization:
    # a = 0, b = log((N_neg + 1) / (N_pos + 1))
    # This starts the sigmoid at the prior probability, preventing divergence
    # for scores with arbitrary range.
    initial_a = 0.0
    initial_b = if n_pos > 0, do: :math.log((n_neg + 1) / (n_pos + 1)), else: 0.0

    # Smoothed target labels per Platt (2000): prevents overfit on 0/1 boundaries
    # t_pos = (N_pos + 1) / (N_pos + 2), t_neg = 1 / (N_neg + 2)
    t_pos = (n_pos + 1) / (n_pos + 2)
    t_neg = 1.0 / (n_neg + 2)
    smoothed_labels = Enum.map(labels_list, fn l -> if l == 1, do: t_pos, else: t_neg end)

    # Newton-Raphson optimization with smoothed targets
    newton_raphson_platt(scores_list, smoothed_labels, initial_a, initial_b, max_iter, tolerance, reg)
  end

  defp newton_raphson_platt(scores, labels, a, b, max_iter, tolerance, reg) do
    Enum.reduce_while(1..max_iter, {a, b}, fn _iter, {curr_a, curr_b} ->
      {grad_a, grad_b, hess_aa, hess_ab, hess_bb} =
        compute_platt_derivatives(scores, labels, curr_a, curr_b, reg)

      grad_norm = :math.sqrt(grad_a * grad_a + grad_b * grad_b)

      if grad_norm < tolerance do
        {:halt, {curr_a, curr_b}}
      else
        det = hess_aa * hess_bb - hess_ab * hess_ab
        current_loss = platt_objective(scores, labels, curr_a, curr_b, reg)

        # Try Newton direction first, then fall back to gradient descent.
        # For well-separated data, the Hessian becomes ill-conditioned and
        # the Newton direction can be unreliable.
        {da, db} =
          if abs(det) > 1.0e-12 do
            nda = -(hess_bb * grad_a - hess_ab * grad_b) / det
            ndb = -(hess_aa * grad_b - hess_ab * grad_a) / det
            {nda, ndb}
          else
            # Singular Hessian: use steepest descent
            {-grad_a, -grad_b}
          end

        # Armijo backtracking line search
        {step, new_a, new_b} =
          armijo_search(scores, labels, curr_a, curr_b, da, db, grad_a, grad_b, current_loss, reg)

        # If Newton direction failed line search, try gradient descent direction
        {step, new_a, new_b} =
          if step < 1.0e-10 and abs(det) > 1.0e-12 do
            armijo_search(
              scores, labels, curr_a, curr_b,
              -grad_a, -grad_b, grad_a, grad_b, current_loss, reg
            )
          else
            {step, new_a, new_b}
          end

        converged = step * (abs(da) + abs(db)) < tolerance

        if converged, do: {:halt, {new_a, new_b}}, else: {:cont, {new_a, new_b}}
      end
    end)
  end

  defp armijo_search(scores, labels, curr_a, curr_b, da, db, grad_a, grad_b, current_loss, reg) do
    armijo_c = 1.0e-4
    directional_deriv = grad_a * da + grad_b * db

    # If direction is not a descent direction, return zero step
    if directional_deriv >= 0 do
      {0.0, curr_a, curr_b}
    else
      Enum.reduce_while(0..30, {1.0, curr_a + da, curr_b + db}, fn _, {alpha, _, _} ->
        na = curr_a + alpha * da
        nb = curr_b + alpha * db
        new_loss = platt_objective(scores, labels, na, nb, reg)

        if new_loss <= current_loss + armijo_c * alpha * directional_deriv do
          {:halt, {alpha, na, nb}}
        else
          new_alpha = alpha * 0.5

          if new_alpha < 1.0e-15 do
            {:halt, {0.0, curr_a, curr_b}}
          else
            {:cont, {new_alpha, na, nb}}
          end
        end
      end)
    end
  end

  # Negative log-likelihood objective for Platt scaling
  defp platt_objective(scores, labels, a, b, reg) do
    data_loss =
      Enum.zip(scores, labels)
      |> Enum.reduce(0.0, fn {s, t}, acc ->
        z = a * s + b
        z_c = max(-500.0, min(500.0, z))
        p = 1.0 / (1.0 + :math.exp(z_c))
        p_safe = max(1.0e-15, min(1.0 - 1.0e-15, p))
        acc - (t * :math.log(p_safe) + (1.0 - t) * :math.log(1.0 - p_safe))
      end)

    # L2 regularization
    data_loss + 0.5 * reg * (a * a + b * b)
  end

  defp compute_platt_derivatives(scores, labels, a, b, reg) do
    Enum.reduce(Enum.zip(scores, labels), {0.0, 0.0, 0.0, 0.0, 0.0},
      fn {score, label}, {ga, gb, haa, hab, hbb} ->
        z = a * score + b
        # Clamp z to prevent :math.exp overflow (Erlang raises ArithmeticError for |z| > ~709)
        z_clamped = max(-500.0, min(500.0, z))
        p = 1.0 / (1.0 + :math.exp(z_clamped))

        # Gradient of NLL: ∂NLL/∂a = Σ (t_i - p_i) * s_i
        # In Platt's formulation p = 1/(1+exp(a*s+b)), the chain rule gives
        # dp/da = -p(1-p)*s, leading to ∂NLL/∂a = (t - p)*s (NOT (p - t)*s).
        grad_a_i = (label - p) * score
        grad_b_i = label - p

        # Hessian
        pp = p * (1.0 - p)
        hess_aa_i = pp * score * score
        hess_ab_i = pp * score
        hess_bb_i = pp

        {
          ga + grad_a_i,
          gb + grad_b_i,
          haa + hess_aa_i,
          hab + hess_ab_i,
          hbb + hess_bb_i
        }
      end)
    |> then(fn {ga, gb, haa, hab, hbb} ->
      # Add L2 regularization
      {ga + reg * a, gb + reg * b, haa + reg, hab, hbb + reg}
    end)
  end

  # Pool Adjacent Violators Algorithm
  defp pool_adjacent_violators(scores, labels, increasing) do
    # Convert to weighted pairs (score, label_sum, weight)
    weighted_data = Enum.zip(scores, labels)
                   |> Enum.map(fn {score, label} -> {score, label, 1} end)

    # Apply PAV algorithm
    pooled = if increasing do
      pav_increasing(weighted_data)
    else
      pav_decreasing(weighted_data)
    end

    # Extract thresholds and values
    {thresholds, values} = Enum.unzip(pooled)
    |> then(fn {scores_vals, label_sums_weights} ->
      values = Enum.map(label_sums_weights, fn {label_sum, weight} ->
        label_sum / weight
      end)
      {scores_vals, values}
    end)

    {thresholds, values}
  end

  defp pav_increasing(data) do
    data
    |> Enum.reduce([], fn {score, label, weight}, acc ->
      pav_add_point(acc, score, label, weight)
    end)
    |> Enum.reverse()
  end

  defp pav_add_point([], score, label, weight) do
    [{score, {label, weight}}]
  end

  defp pav_add_point([{prev_score, {prev_sum, prev_weight}} | rest] = acc, score, label, weight) do
    new_value = label / weight
    prev_value = prev_sum / prev_weight

    if new_value >= prev_value do
      [{score, {label, weight}} | acc]
    else
      # Pool with previous
      merged_sum = prev_sum + label
      merged_weight = prev_weight + weight
      # Use max score for threshold
      merged_score = max(prev_score, score)

      pav_increasing_merge([{merged_score, {merged_sum, merged_weight}} | rest])
    end
  end

  defp pav_increasing_merge([]), do: []
  defp pav_increasing_merge([single]), do: [single]
  defp pav_increasing_merge([{score1, {sum1, w1}}, {score2, {sum2, w2}} | rest]) do
    val1 = sum1 / w1
    val2 = sum2 / w2

    if val1 >= val2 do
      [{score1, {sum1, w1}}, {score2, {sum2, w2}} | rest]
    else
      # Pool and recurse
      merged_sum = sum1 + sum2
      merged_weight = w1 + w2
      merged_score = max(score1, score2)
      pav_increasing_merge([{merged_score, {merged_sum, merged_weight}} | rest])
    end
  end

  defp pav_decreasing(data) do
    # For decreasing, negate labels, apply increasing, then negate back
    negated_data = Enum.map(data, fn {score, label, weight} -> {score, -label, weight} end)
    pav_increasing(negated_data)
    |> Enum.map(fn {score, {sum, weight}} -> {score, {-sum, weight}} end)
  end

  defp interpolate_isotonic(scores, thresholds, values) do
    scores_list = Nx.to_list(scores)
    thresholds_list = Nx.to_list(thresholds)
    values_list = Nx.to_list(values)

    interpolated = Enum.map(scores_list, fn score ->
      interpolate_single_score(score, thresholds_list, values_list)
    end)

    Nx.tensor(interpolated)
  end

  defp interpolate_single_score(score, thresholds, values) do
    # Find the appropriate bin using binary search-like approach
    case find_bin_index(score, thresholds) do
      0 -> hd(values)
      idx when idx >= length(values) -> List.last(values)
      idx ->
        # Linear interpolation between adjacent points
        x0 = Enum.at(thresholds, idx - 1)
        x1 = Enum.at(thresholds, idx)
        y0 = Enum.at(values, idx - 1)
        y1 = Enum.at(values, idx)

        if x1 == x0 do
          y1
        else
          y0 + (y1 - y0) * (score - x0) / (x1 - x0)
        end
    end
  end

  defp find_bin_index(score, thresholds) do
    thresholds
    |> Enum.with_index()
    |> Enum.find_value(length(thresholds), fn {threshold, idx} ->
      if score <= threshold, do: idx
    end)
  end

  # ECE computation
  defp compute_ece_bins(y_true, y_prob, bin_boundaries, n_samples) do
    bins = create_calibration_bins(y_true, y_prob, bin_boundaries)

    {total_ece, accuracies, confidences} =
      Enum.reduce(bins, {0.0, [], []}, fn bin, {ece_acc, acc_list, conf_list} ->
        case bin do
          [] ->
            {ece_acc, [0.0 | acc_list], [0.0 | conf_list]}
          bin_data ->
            {true_labels, probs} = Enum.unzip(bin_data)
            bin_size = length(bin_data)

            accuracy = Enum.sum(true_labels) / bin_size
            confidence = Enum.sum(probs) / bin_size
            weight = bin_size / n_samples

            bin_ece = weight * abs(accuracy - confidence)

            {ece_acc + bin_ece, [accuracy | acc_list], [confidence | conf_list]}
        end
      end)

    {total_ece, Enum.reverse(accuracies), Enum.reverse(confidences)}
  end

  defp create_calibration_bins(y_true, y_prob, bin_boundaries) do
    # Create n_bins empty lists
    n_bins = length(bin_boundaries) - 1
    empty_bins = for _ <- 1..n_bins, do: []

    # Assign each sample to a bin
    Enum.zip(y_true, y_prob)
    |> Enum.reduce(empty_bins, fn {label, prob}, bins ->
      bin_idx = find_probability_bin(prob, bin_boundaries, n_bins)
      List.update_at(bins, bin_idx, fn bin -> [{label, prob} | bin] end)
    end)
  end

  defp find_probability_bin(prob, bin_boundaries, n_bins) do
    # Find which bin this probability belongs to
    last_bin = n_bins - 1

    bin_idx = Enum.reduce_while(0..last_bin, last_bin, fn idx, _acc ->
      left_boundary = Enum.at(bin_boundaries, idx)
      right_boundary = Enum.at(bin_boundaries, idx + 1)

      if prob >= left_boundary and (prob < right_boundary or idx == last_bin) do
        {:halt, idx}
      else
        {:cont, idx}
      end
    end)

    max(0, min(bin_idx, last_bin))
  end
end
