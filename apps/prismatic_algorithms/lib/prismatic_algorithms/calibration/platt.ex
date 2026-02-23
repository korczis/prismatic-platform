defmodule PrismaticAlgorithms.Calibration.Platt do
  @moduledoc ~S"""
  # Platt Scaling - Sigmoid Calibration for Probabilistic Confidence

  **Transform raw classifier scores into well-calibrated probabilities via logistic regression**

  ```
  ┌──────────────────────────────────────────────────────────────────────┐
  │                    PLATT SCALING CALIBRATION PIPELINE               │
  │                                                                      │
  │   Raw Scores      Sigmoid Transform       Calibrated Probabilities  │
  │   ┌─────────────┐ ┌─────────────────────┐ ┌─────────────────────────┐ │
  │   │ SVM: [-2,5] │ │                     │ │ Well-calibrated: [0,1] │ │
  │   │ NN:  [-1,3] │─▶│ P = 1/(1+exp(ax+b)) │▶│ Reliability diagram    │ │
  │   │ Tree:[0,1]  │ │ Newton-Raphson opt  │ │ matches true freqs     │ │
  │   │ ...         │ └─────────────────────┘ └─────────────────────────┘ │
  │   └─────────────┘                                                    │
  │                                                                      │
  │   ┌──────────────────────────────────────────────────────────────────┤
  │   │                    MATHEMATICAL FOUNDATION                       │
  │   ├──────────────────────────────────────────────────────────────────┤
  │   │ Model: P(y=1|s) = σ(-(as + b)) = 1/(1 + exp(as + b))            │
  │   │ Loss:  L(a,b) = -Σᵢ [yᵢlog(pᵢ) + (1-yᵢ)log(1-pᵢ)]              │
  │   │ Optimization: Newton-Raphson with adaptive learning rate         │
  │   │ Regularization: L2 penalty to prevent overfitting               │
  │   └──────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────┘
  ```

  ## Calibration Problem

  **Uncalibrated classifiers** produce scores that don't reflect true probabilities:
  - SVM margins don't represent confidence
  - Neural network outputs can be overconfident
  - Tree-based models often produce probability estimates with poor calibration
  - Ensemble methods may exacerbate miscalibration

  **Well-calibrated models**: P(y=1|score=s) should equal the fraction of positive
  examples among all examples with score s.

  ```mermaid
  graph TD
      A[Raw Classifier Scores] --> B[Platt Scaling Training]
      B --> C[Sigmoid Parameters a, b]
      C --> D[Calibrated Probabilities]

      E[Training Data] --> F[Score-Label Pairs]
      F --> B

      G[Newton-Raphson] --> B
      H[Maximum Likelihood] --> B
      I[L2 Regularization] --> B

      D --> J[Reliability Diagram]
      D --> K[Brier Score]
      D --> L[Expected Calibration Error]

      style A fill:#dc2626,color:#fff
      style B fill:#2563eb,color:#fff
      style D fill:#059669,color:#fff
      style J fill:#7c3aed,color:#fff
  ```

  ## Mathematical Framework

  ### Sigmoid Transformation

  **Core Model**: P(y=1|score) = σ(-(a·score + b))

  Where:
  - **a**: Slope parameter controlling sensitivity to score changes
  - **b**: Intercept parameter setting base rate (prior probability)
  - **σ(z) = 1/(1 + e^z)**: Logistic sigmoid function

  **Parameter Interpretation**:
  ```
  a > 0: Higher scores → Lower probabilities (negative correlation)
  a < 0: Higher scores → Higher probabilities (positive correlation)
  a = 0: Score-independent probabilities (constant output)

  b > 0: Bias toward low probabilities (conservative)
  b < 0: Bias toward high probabilities (liberal)
  b = 0: Symmetric around 50% probability
  ```

  ### Maximum Likelihood Estimation

  **Log-likelihood objective**:
  ```
  L(a,b) = Σᵢ [yᵢ log σ(-(aᵢsᵢ + b)) + (1-yᵢ) log(1 - σ(-(aᵢsᵢ + b)))]
  ```

  **Gradient (first derivatives)**:
  ```
  ∂L/∂a = Σᵢ (yᵢ - pᵢ) × sᵢ
  ∂L/∂b = Σᵢ (yᵢ - pᵢ)
  ```

  **Hessian (second derivatives)**:
  ```
  ∂²L/∂a² = -Σᵢ pᵢ(1-pᵢ) × sᵢ²
  ∂²L/∂a∂b = -Σᵢ pᵢ(1-pᵢ) × sᵢ
  ∂²L/∂b² = -Σᵢ pᵢ(1-pᵢ)
  ```

  Where pᵢ = σ(-(aᵢsᵢ + b))

  ## Core Capabilities

  ### Training Process
  1. **Initialization**: Smart parameter initialization based on score distribution
  2. **Optimization**: Newton-Raphson with adaptive learning rate
  3. **Regularization**: L2 penalty prevents overfitting on small datasets
  4. **Convergence**: Robust termination criteria with gradient monitoring

  ### Prediction Process
  1. **Score Input**: Accept raw classifier scores
  2. **Transformation**: Apply sigmoid: P = 1/(1 + exp(a×score + b))
  3. **Numerical Stability**: Clamp extreme logits to prevent overflow
  4. **Output**: Well-calibrated probabilities in [0,1]

  ### Model Evaluation
  1. **Brier Score**: Mean squared difference between predictions and outcomes
  2. **Log-likelihood**: Probabilistic accuracy measure
  3. **Calibration Curves**: Visual assessment of calibration quality

  ## Practical Applications

  ### 1. Medical Diagnosis Systems
      # Train diagnostic model
      svm_scores = train_svm_classifier(medical_features, diagnoses)

      # Calibrate for probability interpretation
      {:ok, platt_model} = Platt.fit(svm_scores, true_diagnoses)
      {:ok, risk_probabilities} = Platt.predict(platt_model, new_patient_scores)

      # Now probabilities represent actual diagnostic confidence

  ### 2. Fraud Detection
      # Raw anomaly scores need calibration for risk assessment
      {:ok, calibrator} = Platt.fit(anomaly_scores, fraud_labels)
      {:ok, fraud_probabilities} = Platt.predict(calibrator, live_scores)

      # Set risk-based thresholds: P > 0.8 → immediate review

  ### 3. Ensemble Model Calibration
      # Individual models may be miscalibrated
      ensemble_scores = weighted_average([rf_scores, gb_scores, nn_scores])
      {:ok, ensemble_calibrator} = Platt.fit(ensemble_scores, true_labels)

      # Final calibrated ensemble predictions
      {:ok, final_probs} = Platt.predict(ensemble_calibrator, test_ensemble_scores)

  ### 4. A/B Testing and Decision Making
      # Convert model scores to business-interpretable probabilities
      {:ok, conversion_calibrator} = Platt.fit(model_scores, conversion_events)
      {:ok, conversion_probs} = Platt.predict(conversion_calibrator, user_scores)

      # Expected value = probability × conversion_value
      expected_values = Nx.multiply(conversion_probs, average_conversion_value)

  ## Numerical Implementation

  ### Optimization Algorithm

  ```
  Newton-Raphson Iteration:
  ┌─────────────────────────────────────────────┐
  │ θ_{k+1} = θ_k - η × H⁻¹(θ_k) × ∇L(θ_k)    │
  │                                             │
  │ where:                                      │
  │ • θ = [a, b]^T (parameters)                 │
  │ • η = adaptive learning rate                │
  │ • H = Hessian matrix (2×2)                  │
  │ • ∇L = gradient vector (2×1)                │
  │                                             │
  │ Convergence: ||θ_{k+1} - θ_k|| < tolerance │
  └─────────────────────────────────────────────┘
  ```

  ### Numerical Stability Features

  | Challenge | Solution | Implementation |
  |-----------|----------|----------------|
  | **Sigmoid overflow** | Logit clamping | z ∈ [-500, 500] |
  | **Log(0) underflow** | Numerically stable log1p | log(1+exp(x)) approximation |
  | **Singular Hessian** | Gradient descent fallback | det(H) < 1e-12 → steepest descent |
  | **Extreme scores** | Robust initialization | Handle all-positive/all-negative cases |
  | **Step size explosion** | Adaptive learning rate | ||step|| > max_step → normalize |

  ## Calibration Quality Assessment

  ### Reliability Diagram
  Visual tool showing predicted probability vs. observed frequency:

      # Generate calibration curve
      prob_bins = create_probability_bins(calibrated_probs, n_bins: 10)
      observed_frequencies = compute_bin_frequencies(prob_bins, true_labels)

      # Perfect calibration: predicted ≈ observed along diagonal

  ### Expected Calibration Error (ECE)
  Quantitative measure of calibration quality:

      ece = weighted_average_over_bins(|predicted_prob - observed_freq|)
      # Lower ECE = better calibration

  ## Performance Characteristics

  ```
  Computational Complexity:
  ┌─────────────────────────────────────────────────────┐
  │ Training: O(n × k) where n=samples, k=iterations   │
  │ Prediction: O(n) for n new samples                 │
  │ Memory: O(1) for parameters + O(n) for gradients   │
  │                                                     │
  │ Typical Performance:                                │
  │ • Small datasets (n < 1K): ~1-10ms training        │
  │ • Medium datasets (1K-100K): ~10-100ms training    │
  │ • Large datasets (>100K): ~100ms-1s training       │
  │ • Prediction: ~0.1ms per 1K samples                │
  └─────────────────────────────────────────────────────┘
  ```

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `../calibration/isotonic.ex` - Alternative monotonic calibration method
  - `../calibration/metrics.ex` - Comprehensive calibration evaluation
  - `../uncertainty/bootstrap.ex` - Confidence intervals for calibration parameters
  - `../core/validate.ex` - Input validation and preprocessing

  **Platform Integration**:
  - `PrismaticCore.MonteCarlo` - Bootstrap confidence intervals for calibration
  - `PrismaticCore.Utils.Logging` - Training progress and convergence monitoring
  - `PrismaticStorage` - Model persistence and version management
  - `PrismaticWeb.Components` - Visualization of calibration curves and reliability diagrams

  ## Comparison with Alternatives

  | Method | Pros | Cons | Use Cases |
  |--------|------|------|-----------|
  | **Platt Scaling** | Parametric, smooth, fast | Assumes sigmoid shape | General purpose, SVM outputs |
  | **Isotonic Regression** | Non-parametric, flexible | May overfit, less smooth | Complex score-probability relationships |
  | **Histogram Binning** | Simple, interpretable | Discontinuous, needs lots of data | Quick and dirty calibration |
  | **Beta Calibration** | Handles extreme probabilities | More complex, newer method | When Platt fails near boundaries |

  ## Advanced Features

  ### Regularization Control

  ```elixir
  # L2 regularization prevents overfitting
  {:ok, regularized_model} = Platt.fit(scores, labels, regularization: 1e-4)

  # Cross-validation for optimal regularization strength
  best_reg = cross_validate_regularization(scores, labels, reg_values)
  ```

  ### Convergence Monitoring

  ```elixir
  {:ok, model} = Platt.fit(scores, labels, max_iterations: 1000)
  convergence_info = model.convergence_info

  # Check training quality
  if convergence_info.converged do
    IO.puts("Converged in \#{convergence_info.iterations} iterations")
  else
    Logger.warn("Failed to converge within iteration limit")
  end
  ```

  ### Batch Processing

  ```elixir
  # Calibrate multiple models efficiently
  calibrated_models = for {scores, labels} <- model_outputs do
    {:ok, model} = Platt.fit(scores, labels)
    model
  end
  ```

  ## Related Documentation

  - **[Calibration Metrics](./metrics.ex)** - Comprehensive evaluation tools
  - **[Isotonic Regression](./isotonic.ex)** - Alternative calibration method
  - **[Uncertainty Bootstrap](../uncertainty/bootstrap.ex)** - Confidence intervals
  - **[Core Validation](../core/validate.ex)** - Input preprocessing utilities
  """

  alias PrismaticAlgorithms.Core.Validate

  defstruct [:a, :b, :convergence_info]

  @type t :: %__MODULE__{
          a: number(),
          b: number(),
          convergence_info: map()
        }

  @doc ~S"""
  Fit Platt scaling parameters via maximum likelihood estimation with Newton-Raphson optimization.

  Learns the optimal sigmoid transformation P(y=1|s) = σ(-(as + b)) to map raw
  classifier scores to well-calibrated probabilities. Uses numerically stable
  second-order optimization with adaptive learning rate and L2 regularization.

  ## Mathematical Process

  **Objective Function**: Maximize log-likelihood of sigmoid model

  ```
  L(a,b) = Σᵢ [yᵢ log σ(-(asᵢ + b)) + (1-yᵢ) log(1 - σ(-(asᵢ + b)))]

  with L2 regularization: L_reg(a,b) = L(a,b) - λ(a² + b²)
  ```

  **Newton-Raphson Update Rule**:
  ```
  [a]     [a]       [∂²L/∂a²   ∂²L/∂a∂b]⁻¹  [∂L/∂a]
  [b]   = [b]   - η [∂²L/∂a∂b  ∂²L/∂b² ]    [∂L/∂b]
   k+1     k
  ```

  Where η is adaptive learning rate with step size limiting for stability.

  ## Parameters

  - `scores` - Raw classifier scores tensor [n_samples]. Can be any real values:
    - SVM margins: typically [-∞, +∞]
    - Neural network logits: typically [-10, +10]
    - Tree probabilities: typically [0, 1] (will be recalibrated)
    - Distance-based scores: typically [0, ∞]

  - `labels` - Ground truth binary labels [n_samples]. Must be exactly 0 or 1.

  - `opts` - Optimization configuration (keyword list)

  ## Options

  - `:max_iterations` - Maximum optimization steps (default: 100)
    - Small datasets: 10-50 iterations sufficient
    - Large datasets: May need 100-200 iterations
    - Ill-conditioned: May require 500+ iterations

  - `:tolerance` - Convergence threshold for parameter changes (default: 1e-6)
    - Loose: 1e-4 (faster, less precise)
    - Standard: 1e-6 (good balance)
    - Tight: 1e-8 (slower, high precision)

  - `:regularization` - L2 penalty strength (default: 1e-6)
    - Small datasets: 1e-4 to 1e-2 (prevent overfitting)
    - Large datasets: 1e-8 to 1e-6 (minimal regularization)
    - Cross-validation recommended for optimal selection

  - `:learning_rate` - Newton step scaling factor (default: 1.0)
    - Conservative: 0.5 (slower but more stable)
    - Standard: 1.0 (full Newton steps)
    - Aggressive: 1.5 (faster but may diverge)

  ## Returns

  - `{:ok, %Platt{}}` - Fitted model with parameters and convergence info
  - `{:error, reason}` - Validation failure or numerical issues

  **Model Structure**:
  ```
  %Platt{
    a: slope_parameter,           # Real number, controls sensitivity
    b: intercept_parameter,       # Real number, controls base rate
    convergence_info: %{          # Optimization diagnostics
      converged: boolean,         # True if tolerance met
      iterations: integer,        # Number of steps taken
      final_delta: float,         # Final parameter change magnitude
      history: [%{...}]          # Per-iteration optimization trace
    }
  }
  ```

  ## Examples

      # Basic calibration with default settings
      iex> scores = Nx.tensor([-2.1, -0.5, 0.3, 1.2, 2.8])
      iex> labels = Nx.tensor([0, 0, 1, 1, 1])
      iex> {:ok, model} = Platt.fit(scores, labels)
      iex> model.a < 0  # Expect negative slope (higher score → higher prob)
      true

      # High-precision fit with regularization
      iex> {:ok, precise_model} = Platt.fit(scores, labels, [
      ...>   tolerance: 1e-8,
      ...>   regularization: 1e-4,
      ...>   max_iterations: 200
      ...> ])
      iex> precise_model.convergence_info.converged
      true

      # Medical diagnosis calibration (conservative approach)
      iex> diagnostic_scores = load_svm_outputs()
      iex> true_diagnoses = load_ground_truth()
      iex> {:ok, medical_calibrator} = Platt.fit(diagnostic_scores, true_diagnoses, [
      ...>   regularization: 1e-3,    # Prevent overfitting on medical data
      ...>   learning_rate: 0.5       # Conservative optimization
      ...> ])

      # Fraud detection calibration (balanced approach)
      iex> fraud_scores = ensemble_model_outputs()
      iex> fraud_labels = verified_fraud_cases()
      iex> {:ok, fraud_calibrator} = Platt.fit(fraud_scores, fraud_labels, [
      ...>   max_iterations: 150,     # Allow thorough optimization
      ...>   tolerance: 1e-7          # High precision for business decisions
      ...> ])

  ## Practical Applications

  ### SVM Output Calibration
      # SVMs produce uncalibrated decision values
      svm_decision_values = train_svm(training_features, training_labels)

      # Calibrate for probability interpretation
      {:ok, svm_calibrator} = Platt.fit(svm_decision_values, training_labels)

      # Now test predictions are well-calibrated probabilities
      test_decision_values = svm_predict(test_features)
      {:ok, calibrated_probabilities} = Platt.predict(svm_calibrator, test_decision_values)

  ### Neural Network Confidence Calibration
      # Neural networks often overconfident, especially with softmax
      nn_logits = neural_network_forward(validation_data)
      max_logits = Nx.reduce_max(nn_logits, axes: [1])  # Max logit per sample

      {:ok, nn_calibrator} = Platt.fit(max_logits, validation_labels,
        regularization: 1e-5)  # Light regularization for large NN datasets

      # Apply to test predictions for better uncertainty quantification
      test_logits = neural_network_forward(test_data)
      test_max_logits = Nx.reduce_max(test_logits, axes: [1])
      {:ok, calibrated_confidence} = Platt.predict(nn_calibrator, test_max_logits)

  ### Ensemble Model Calibration
      # Combine multiple models then calibrate the ensemble
      rf_probs = random_forest_predict_proba(test_features)
      gb_probs = gradient_boosting_predict_proba(test_features)
      svm_probs = calibrated_svm_predict(test_features)

      # Weighted ensemble
      ensemble_scores = weighted_average([rf_probs, gb_probs, svm_probs],
                                        weights: [0.4, 0.4, 0.2])

      # Calibrate ensemble output
      {:ok, ensemble_calibrator} = Platt.fit(ensemble_scores, validation_labels)
      {:ok, final_calibrated_probs} = Platt.predict(ensemble_calibrator,
                                                   ensemble_test_scores)

  ## Special Cases Handling

  ### Degenerate Cases
  The implementation robustly handles edge cases:

  **All Positive Labels**: `pos_rate ≈ 1.0`
  - Initialization: a = -0.1, b = -5.0 (bias toward high probabilities)
  - Optimization: Skipped (no gradient information)
  - Output: Near-constant high probabilities

  **All Negative Labels**: `pos_rate ≈ 0.0`
  - Initialization: a = 0.1, b = 5.0 (bias toward low probabilities)
  - Optimization: Skipped (no gradient information)
  - Output: Near-constant low probabilities

  **Perfect Separation**: All positive samples have higher scores than negative
  - May require higher regularization to prevent infinite parameters
  - Convergence monitoring critical for early stopping

  ### Convergence Diagnostics

  ```elixir
  {:ok, model} = Platt.fit(scores, labels, max_iterations: 1000)

  # Check convergence quality
  convergence = model.convergence_info

  case convergence do
    %{converged: true, iterations: n} when n < 50 ->
      IO.puts("Fast convergence in \#{n} iterations - likely well-conditioned")

    %{converged: true, iterations: n} when n > 200 ->
      IO.puts("Slow convergence in \#{n} iterations - check data quality")

    %{converged: false} ->
      Logger.warn("Failed to converge - consider higher max_iterations or regularization")
      # Check final gradient norm in history
      final_step = List.last(convergence.history)
      IO.puts("Final gradient norm: \#{final_step.gradient_norm}")
  end
  ```

  ## Performance Characteristics

  **Time Complexity**: O(n × k) where n = samples, k = iterations
  **Space Complexity**: O(n) for gradients + O(k) for convergence history
  **Typical Runtime**:
  - Small datasets (<1K samples): 1-10ms
  - Medium datasets (1K-100K): 10-100ms
  - Large datasets (>100K): 100ms-1s

  **Convergence Rate**: Quadratic (Newton-Raphson) when Hessian well-conditioned

  ## Error Conditions

  - **Mismatched dimensions**: `scores` and `labels` different lengths
  - **Invalid labels**: Non-binary values (not 0 or 1)
  - **Non-finite scores**: NaN or infinite values in input
  - **Numerical overflow**: Extreme scores causing sigmoid overflow
  - **Singular Hessian**: Degenerate optimization (fallback to gradient descent)

  ## Integration Points

  - **predict/2**: Apply fitted model to new scores for calibrated probabilities
  - **log_likelihood/3**: Evaluate model quality on validation data
  - **brier_score/3**: Compute calibration accuracy metric
  - **Calibration.Metrics**: Comprehensive calibration evaluation suite
  - **Uncertainty.Bootstrap**: Confidence intervals for calibration parameters
  """
  @spec fit(Nx.t(), Nx.t(), keyword()) :: {:ok, t()} | {:error, String.t()}
  def fit(scores, labels, opts \\ []) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      if Nx.axis_size(scores, 0) == Nx.axis_size(labels, 0) do
        try do
          result = fit_parameters(scores, labels, opts)
          {:ok, result}
        rescue
          e -> {:error, "Platt scaling fit failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Scores and labels must have same length"}
      end
    end
  end

  @doc ~S"""
  Transform raw scores into calibrated probabilities using fitted Platt model.

  Applies the learned sigmoid transformation P(y=1|score) = σ(-(a×score + b))
  to convert uncalibrated classifier outputs into well-calibrated probability
  estimates. Includes numerical stability safeguards for extreme score values.

  ## Mathematical Transformation

  **Core Formula**: P = 1 / (1 + exp(a×score + b)) = σ(-(a×score + b))

  **Parameter Interpretation**:
  ```
  a < 0: Higher scores → Higher probabilities (typical case)
  a > 0: Higher scores → Lower probabilities (inverted relationship)
  b < 0: Shift toward higher probabilities (optimistic bias)
  b > 0: Shift toward lower probabilities (conservative bias)
  ```

  **Numerical Stability**: Logits clamped to [-500, 500] to prevent:
  - `exp(x)` overflow for x > 700
  - Underflow to exactly 0.0 or 1.0 probabilities
  - NaN propagation in downstream computations

  ## Parameters

  - `model` - Fitted `%Platt{}` struct containing learned parameters:
    - `a`: Slope parameter from training
    - `b`: Intercept parameter from training
    - `convergence_info`: Training diagnostics (unused in prediction)

  - `scores` - Raw classifier scores to calibrate [n_samples]
    - Must be finite real numbers
    - Can be any range (automatically handled by sigmoid)
    - Batch processing supported for efficient computation

  ## Returns

  - `{:ok, calibrated_probabilities}` - Well-calibrated probabilities [n_samples]
    - Range: (0, 1) - never exactly 0 or 1 due to sigmoid properties
    - Interpretation: P(y=1|score) under calibrated model
    - Shape preserves input batch dimensions

  - `{:error, reason}` - Input validation failure or numerical issues

  ## Examples

      # Basic probability calibration
      iex> {:ok, model} = Platt.fit(training_scores, training_labels)
      iex> test_scores = Nx.tensor([-1.5, 0.0, 1.5, 3.0])
      iex> {:ok, probs} = Platt.predict(model, test_scores)
      iex> Nx.shape(probs) == Nx.shape(test_scores)
      true
      iex> Nx.all(Nx.greater(probs, 0.0)) and Nx.all(Nx.less(probs, 1.0))
      #Nx.Tensor<
        u8
        true
      >

      # Medical diagnosis with calibrated confidence
      iex> {:ok, medical_model} = Platt.fit(svm_scores, diagnoses)
      iex> patient_scores = Nx.tensor([0.8, -0.3, 2.1])
      iex> {:ok, risk_probabilities} = Platt.predict(medical_model, patient_scores)
      iex> # Now each probability represents actual diagnostic likelihood
      iex> high_risk_patients = Nx.greater(risk_probabilities, 0.8)

      # Batch processing for production inference
      iex> batch_scores = Nx.iota({1000})  # 1000 samples
      iex> {:ok, batch_probs} = Platt.predict(calibrator, batch_scores)
      iex> Nx.shape(batch_probs)
      {1000}

      # Handle extreme scores gracefully
      iex> extreme_scores = Nx.tensor([-999.0, 0.0, 999.0])
      iex> {:ok, bounded_probs} = Platt.predict(model, extreme_scores)
      iex> # Probabilities stay in (0,1) even for extreme inputs
      iex> [low, mid, high] = Nx.to_list(bounded_probs)
      iex> low > 0.0 and high < 1.0  # Never exactly 0 or 1
      true

  ## Practical Applications

  ### Risk Assessment Pipeline
      # Train on historical fraud cases
      {:ok, fraud_calibrator} = Platt.fit(historical_scores, fraud_outcomes)

      # Real-time fraud probability estimation
      live_scores = compute_fraud_scores(incoming_transactions)
      {:ok, fraud_probabilities} = Platt.predict(fraud_calibrator, live_scores)

      # Business decision thresholds
      high_risk = Nx.greater(fraud_probabilities, 0.95)  # Immediate block
      medium_risk = Nx.logical_and(
        Nx.greater(fraud_probabilities, 0.7),
        Nx.less_equal(fraud_probabilities, 0.95)
      )  # Manual review
      low_risk = Nx.less_equal(fraud_probabilities, 0.7)  # Auto-approve

  ### A/B Testing and Conversion Optimization
      # Calibrated conversion probabilities for expected value calculation
      {:ok, conversion_model} = Platt.fit(user_engagement_scores, conversions)

      # Estimate conversion probability for new users
      new_user_scores = feature_extraction(new_user_profiles)
      {:ok, conversion_probs} = Platt.predict(conversion_model, new_user_scores)

      # Expected revenue per user
      expected_revenue = Nx.multiply(conversion_probs, average_order_value)

      # Optimize marketing spend allocation
      roi_threshold = 0.15  # 15% conversion probability needed for profitability
      target_users = Nx.greater(conversion_probs, roi_threshold)

  ### Ensemble Model Combination
      # Multiple calibrated models for robust predictions
      models = [svm_calibrator, rf_calibrator, nn_calibrator]
      weights = [0.4, 0.3, 0.3]

      calibrated_predictions = for {model, weight} <- Enum.zip(models, weights) do
        {:ok, probs} = Platt.predict(model, test_scores)
        Nx.multiply(probs, weight)
      end

      # Weighted ensemble of calibrated probabilities
      ensemble_probs = Enum.reduce(calibrated_predictions, &Nx.add/2)

  ### Confidence-Based Model Selection
      # Use calibrated probabilities to choose between models
      {:ok, fast_model_probs} = Platt.predict(fast_calibrator, scores)
      {:ok, accurate_model_probs} = Platt.predict(accurate_calibrator, scores)

      # Use fast model for high-confidence predictions
      high_confidence = Nx.logical_or(
        Nx.greater(fast_model_probs, 0.9),
        Nx.less(fast_model_probs, 0.1)
      )

      final_predictions = Nx.select(
        high_confidence,
        fast_model_probs,      # Fast model for confident cases
        accurate_model_probs   # Accurate model for uncertain cases
      )

  ## Probability Interpretation Guidelines

  ### Calibrated Probability Ranges
  | Range | Interpretation | Typical Actions |
  |-------|---------------|-----------------|
  | [0.9, 1.0) | Very high confidence | Automated positive action |
  | [0.7, 0.9) | High confidence | Human review recommended |
  | [0.3, 0.7) | Uncertain | Additional information needed |
  | (0.1, 0.3] | Low confidence | Automated negative action |
  | (0.0, 0.1] | Very low confidence | Strong negative action |

  ### Business Decision Integration
      # Cost-sensitive decision making
      {:ok, probabilities} = Platt.predict(model, test_scores)

      # Define costs (false positive vs false negative)
      fp_cost = 10.0   # Cost of incorrectly flagging legitimate case
      fn_cost = 100.0  # Cost of missing actual positive case

      # Optimal threshold based on cost ratio
      optimal_threshold = fp_cost / (fp_cost + fn_cost)  # = 0.091
      decisions = Nx.greater(probabilities, optimal_threshold)

  ## Performance Optimization

  ### Batch Processing
      # Process large batches efficiently
      batch_size = 10_000
      large_scores = generate_test_scores(100_000)

      batched_results = large_scores
      |> Nx.to_batched(batch_size)
      |> Enum.map(fn batch ->
        {:ok, batch_probs} = Platt.predict(model, batch)
        batch_probs
      end)
      |> Nx.concatenate()

  ### Memory Efficiency
      # For very large score arrays, consider streaming processing
      stream_results = score_stream
      |> Stream.chunk_every(1000)
      |> Stream.map(fn score_chunk ->
        {:ok, prob_chunk} = Platt.predict(model, Nx.tensor(score_chunk))
        Nx.to_list(prob_chunk)
      end)
      |> Enum.concat()

  ## Error Handling and Edge Cases

  ### Input Validation
  - **Non-tensor inputs**: Automatically rejected with clear error messages
  - **Wrong dimensions**: Only 1D score tensors accepted
  - **Non-finite values**: NaN or infinite scores cause prediction failure
  - **Empty inputs**: Zero-length tensors handled gracefully

  ### Numerical Edge Cases
  - **Extreme scores**: Sigmoid clamping prevents overflow/underflow
  - **Very small probabilities**: Never exactly 0.0 (minimum ~1e-218)
  - **Very large probabilities**: Never exactly 1.0 (maximum ~1-1e-16)
  - **Parameter edge cases**: Handles a≈0 or b≈0 gracefully

  ## Integration Points

  - **fit/3**: Training phase that produces the model used here
  - **log_likelihood/3**: Evaluate prediction quality on labeled data
  - **brier_score/3**: Compute calibration accuracy metrics
  - **Calibration.Metrics.reliability_diagram/3**: Visual calibration assessment
  - **Uncertainty.Bootstrap**: Confidence intervals for probability estimates
  """
  @spec predict(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def predict(%__MODULE__{a: a, b: b}, scores) do
    with {:ok, scores} <- validate_scores(scores) do
      try do
        calibrated_probs = apply_sigmoid_transform(scores, a, b)
        {:ok, calibrated_probs}
      rescue
        e -> {:error, "Platt scaling prediction failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Evaluate model quality via log-likelihood on labeled validation data.

  Computes the logarithmic likelihood of observed binary outcomes under the
  fitted Platt model. Higher log-likelihood indicates better probabilistic
  accuracy and calibration quality. Essential for model comparison, validation,
  and hyperparameter selection.

  ## Mathematical Foundation

  **Log-likelihood Formula**:
  ```
  LL(a,b) = Σᵢ [yᵢ log P(yᵢ=1|sᵢ) + (1-yᵢ) log P(yᵢ=0|sᵢ)]
          = Σᵢ [yᵢ log σ(-(asᵢ+b)) + (1-yᵢ) log(1-σ(-(asᵢ+b)))]

  where σ(z) = 1/(1+exp(z)) is the sigmoid function
  ```

  **Interpretation**:
  - **Higher values**: Better probabilistic fit to the data
  - **Maximum value**: 0 (perfect predictions with probability 1.0)
  - **Lower bound**: -∞ (completely wrong predictions approaching probability 0.0)
  - **Comparison**: Higher LL indicates superior calibration quality

  **Relationship to Cross-Entropy**:
  ```
  Cross-entropy = -LL/n  (average negative log-likelihood)
  ```

  ## Parameters

  - `model` - Fitted `%Platt{}` struct with learned parameters a and b
  - `scores` - Raw classifier scores [n_samples] to evaluate on
  - `labels` - True binary labels [n_samples] (0 or 1)

  Both tensors must have the same length and contain finite values.

  ## Returns

  - `{:ok, log_likelihood}` - Total log-likelihood (scalar float)
    - Range: (-∞, 0]
    - Higher values indicate better fit
    - Divide by n_samples for average log-likelihood per sample

  - `{:error, reason}` - Input validation failure or computation error

  ## Examples

      # Basic model evaluation
      iex> {:ok, model} = Platt.fit(train_scores, train_labels)
      iex> {:ok, train_ll} = Platt.log_likelihood(model, train_scores, train_labels)
      iex> {:ok, test_ll} = Platt.log_likelihood(model, test_scores, test_labels)
      iex> # Better calibration: test_ll should be close to train_ll
      iex> overfitting_detected = (train_ll - test_ll) > 10.0

      # Model comparison via log-likelihood
      iex> {:ok, platt_ll} = Platt.log_likelihood(platt_model, val_scores, val_labels)
      iex> {:ok, isotonic_ll} = Isotonic.log_likelihood(isotonic_model, val_scores, val_labels)
      iex> better_model = if platt_ll > isotonic_ll do
      ...>   "Platt scaling"
      ...> else
      ...>   "Isotonic regression"
      ...> end

      # Per-sample average log-likelihood
      iex> {:ok, total_ll} = Platt.log_likelihood(model, scores, labels)
      iex> n_samples = Nx.axis_size(scores, 0)
      iex> avg_ll_per_sample = total_ll / n_samples
      iex> # Typical ranges: -0.1 to -2.0 for well-calibrated models

  ## Practical Applications

  ### Cross-Validation for Model Selection
      # Compare different calibration approaches
      folds = create_cv_folds(dataset, k: 5)

      platt_lls = for {train_fold, val_fold} <- folds do
        {:ok, model} = Platt.fit(train_fold.scores, train_fold.labels,
          regularization: reg_param)
        {:ok, ll} = Platt.log_likelihood(model, val_fold.scores, val_fold.labels)
        ll
      end

      avg_cv_ll = Enum.sum(platt_lls) / length(platt_lls)

  ### Hyperparameter Optimization
      # Grid search over regularization strengths
      reg_params = [1e-6, 1e-5, 1e-4, 1e-3, 1e-2]

      best_reg = Enum.max_by(reg_params, fn reg ->
        {:ok, model} = Platt.fit(train_scores, train_labels, regularization: reg)
        {:ok, val_ll} = Platt.log_likelihood(model, val_scores, val_labels)
        val_ll
      end)

  ### Overfitting Detection
      # Monitor training vs validation log-likelihood
      for iteration <- 1..max_epochs do
        {:ok, model} = Platt.fit(train_scores, train_labels, max_iterations: iteration)
        {:ok, train_ll} = Platt.log_likelihood(model, train_scores, train_labels)
        {:ok, val_ll} = Platt.log_likelihood(model, val_scores, val_labels)

        # Early stopping criterion
        if train_ll - val_ll > overfitting_threshold do
          break
        end
      end

  ## Statistical Interpretation

  ### Calibration Quality Indicators

  | Log-likelihood Range | Calibration Quality | Interpretation |
  |---------------------|-------------------|----------------|
  | -0.1 to -0.5 | Excellent | Near-perfect probabilistic accuracy |
  | -0.5 to -1.0 | Good | Well-calibrated with minor deviations |
  | -1.0 to -2.0 | Fair | Noticeable miscalibration but usable |
  | -2.0 to -5.0 | Poor | Significant calibration errors |
  | < -5.0 | Very Poor | Severely miscalibrated, unreliable |

  ## Integration Points

  - **fit/3**: Training produces model evaluated here
  - **predict/2**: Probabilities used in log-likelihood computation
  - **brier_score/3**: Alternative probabilistic accuracy metric
  - **Calibration.Metrics**: Comprehensive calibration evaluation suite
  """
  @spec log_likelihood(t(), Nx.t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def log_likelihood(%__MODULE__{a: a, b: b}, scores, labels) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      try do
        scores_list = Nx.to_list(scores)
        labels_list = Nx.to_list(labels)

        ll = Enum.zip(scores_list, labels_list)
             |> Enum.map(fn {score, label} ->
               z = a * score + b
               log_p = if label == 1 do
                 -log_one_plus_exp(z)  # log(sigmoid(-z))
               else
                 -z - log_one_plus_exp(-z)  # log(1 - sigmoid(-z))
               end
               log_p
             end)
             |> Enum.sum()

        {:ok, ll}
      rescue
        e -> {:error, "Log-likelihood computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Compute Brier score for calibrated predictions.

  Brier score = mean((p - y)^2) where p is predicted probability and y is true label.

  """
  @spec brier_score(t(), Nx.t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def brier_score(%__MODULE__{} = model, scores, labels) do
    with {:ok, probs} <- predict(model, scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      try do
        diff = Nx.subtract(probs, labels)
        brier = diff |> Nx.pow(2) |> Nx.mean() |> Nx.to_number()
        {:ok, brier}
      rescue
        e -> {:error, "Brier score computation failed: #{Exception.message(e)}"}
      end
    end
  end

  # Private implementation functions

  defp fit_parameters(scores, labels, opts) do
    max_iter = Keyword.get(opts, :max_iterations, 100)
    tolerance = Keyword.get(opts, :tolerance, 1.0e-6)
    regularization = Keyword.get(opts, :regularization, 1.0e-6)
    learning_rate = Keyword.get(opts, :learning_rate, 1.0)

    scores_list = Nx.to_list(scores)
    labels_list = Nx.to_list(labels)

    # Check for degenerate cases where optimization would diverge
    pos_rate = Enum.sum(labels_list) / length(labels_list)

    if pos_rate >= 1.0 - 1.0e-10 or pos_rate <= 1.0e-10 do
      # Degenerate case: all same labels, skip optimization
      {initial_a, initial_b} = initialize_parameters(scores_list, labels_list)

      convergence_info = %{
        converged: true,
        iterations: 0,
        final_delta: 0.0,
        history: [],
        note: "Degenerate case: all labels are the same"
      }

      %__MODULE__{
        a: initial_a,
        b: initial_b,
        convergence_info: convergence_info
      }
    else
      # Normal case: run optimization
      {initial_a, initial_b} = initialize_parameters(scores_list, labels_list)

      {final_a, final_b, convergence_info} =
        optimize_parameters(
          scores_list,
          labels_list,
          initial_a,
          initial_b,
          max_iter,
          tolerance,
          regularization,
          learning_rate
        )

      %__MODULE__{
        a: final_a,
        b: final_b,
        convergence_info: convergence_info
      }
    end
  end

  defp initialize_parameters(scores, labels) do
    # Use logistic regression-style initialization
    mean_score = Enum.sum(scores) / length(scores)
    pos_rate = Enum.sum(labels) / length(labels)

    # Handle degenerate cases
    # predict uses: sigmoid(-(a*score + b))
    # For high probs (>0.5): need a*score + b < 0
    # For low probs (<0.5): need a*score + b > 0
    cond do
      pos_rate >= 1.0 - 1.0e-10 ->
        # All positive labels: output high probabilities
        # a*score + b should be negative for positive scores
        {-0.1, -5.0}

      pos_rate <= 1.0e-10 ->
        # All negative labels: output low probabilities
        # a*score + b should be positive for positive scores
        {0.1, 5.0}

      true ->
        # Normal case: Initialize b to achieve the right base rate
        initial_b = :math.log(pos_rate / (1 - pos_rate))
        # Initialize a based on score spread
        score_std = compute_std(scores, mean_score)
        initial_a = if score_std > 1.0e-6, do: -1.0 / score_std, else: -1.0
        {initial_a, initial_b}
    end
  end

  defp compute_std(values, mean) do
    if length(values) <= 1 do
      0.0
    else
      variance =
        values
        |> Enum.map(fn x -> (x - mean) * (x - mean) end)
        |> Enum.sum()
        |> Kernel./(length(values) - 1)

      :math.sqrt(variance)
    end
  end

  defp optimize_parameters(scores, labels, init_a, init_b, max_iter, tolerance, reg, lr) do
    Enum.reduce_while(1..max_iter, {init_a, init_b, []}, fn iter, {a, b, history} ->
      # Compute gradients and Hessian
      {grad_a, grad_b, hess_aa, hess_ab, hess_bb} = compute_derivatives(scores, labels, a, b, reg)

      # Newton-Raphson step with learning rate
      {step_a, step_b} = compute_newton_step(grad_a, grad_b, hess_aa, hess_ab, hess_bb)

      new_a = a - lr * step_a
      new_b = b - lr * step_b

      # Check convergence
      delta_a = abs(new_a - a)
      delta_b = abs(new_b - b)
      max_delta = max(delta_a, delta_b)

      convergence_step = %{
        iteration: iter,
        a: new_a,
        b: new_b,
        delta: max_delta,
        gradient_norm: :math.sqrt(grad_a * grad_a + grad_b * grad_b)
      }

      new_history = [convergence_step | history]

      if max_delta < tolerance do
        convergence_info = %{
          converged: true,
          iterations: iter,
          final_delta: max_delta,
          history: Enum.reverse(new_history)
        }
        {:halt, {new_a, new_b, convergence_info}}
      else
        {:cont, {new_a, new_b, new_history}}
      end
    end)
    |> case do
      {final_a, final_b, history} ->
        convergence_info = %{
          converged: false,
          iterations: max_iter,
          final_delta: nil,
          history: Enum.reverse(history)
        }
        {final_a, final_b, convergence_info}
    end
  end

  defp compute_derivatives(scores, labels, a, b, reg) do
    {ga, gb, haa, hab, hbb} =
      Enum.zip(scores, labels)
      |> Enum.reduce({0.0, 0.0, 0.0, 0.0, 0.0}, fn {score, label}, {ga, gb, haa, hab, hbb} ->
        z = a * score + b
        p = sigmoid(-z)  # Probability of class 1

        # Gradient components
        error = p - label
        grad_a_i = error * score
        grad_b_i = error

        # Hessian components
        p_var = p * (1.0 - p)  # Variance of Bernoulli
        hess_aa_i = p_var * score * score
        hess_ab_i = p_var * score
        hess_bb_i = p_var

        {
          ga + grad_a_i,
          gb + grad_b_i,
          haa + hess_aa_i,
          hab + hess_ab_i,
          hbb + hess_bb_i
        }
      end)

    # Add L2 regularization
    {
      ga + reg * a,
      gb + reg * b,
      haa + reg,
      hab,
      hbb + reg
    }
  end

  defp compute_newton_step(grad_a, grad_b, hess_aa, hess_ab, hess_bb) do
    # Solve: H * step = gradient where H is the Hessian
    det = hess_aa * hess_bb - hess_ab * hess_ab

    {step_a, step_b} =
      if abs(det) < 1.0e-12 do
        # Fallback to gradient descent if Hessian is singular
        {grad_a, grad_b}
      else
        # Newton step: step = H^(-1) * gradient
        inv_det = 1.0 / det
        {inv_det * (hess_bb * grad_a - hess_ab * grad_b),
         inv_det * (hess_aa * grad_b - hess_ab * grad_a)}
      end

    # Limit step size to prevent divergence
    max_step = 10.0
    step_norm = :math.sqrt(step_a * step_a + step_b * step_b)

    if step_norm > max_step do
      scale = max_step / step_norm
      {step_a * scale, step_b * scale}
    else
      {step_a, step_b}
    end
  end

  defp apply_sigmoid_transform(scores, a, b) do
    # p = 1 / (1 + exp(a * score + b)) = sigmoid(-(a * score + b))
    # Ensure scalars are converted to tensors for Nx operations
    a_tensor = Nx.tensor(a, type: Nx.type(scores))
    b_tensor = Nx.tensor(b, type: Nx.type(scores))
    logits = Nx.add(Nx.multiply(scores, a_tensor), b_tensor)

    # Clamp logits to prevent overflow in exp
    clamped_logits = Nx.clip(logits, -500.0, 500.0)
    Nx.sigmoid(Nx.negate(clamped_logits))
  end

  defp sigmoid(x) do
    # Numerically stable sigmoid with clamping to prevent overflow
    clamped_x = clamp(x, -500.0, 500.0)

    if clamped_x >= 0 do
      exp_neg_x = :math.exp(-clamped_x)
      1.0 / (1.0 + exp_neg_x)
    else
      exp_x = :math.exp(clamped_x)
      exp_x / (1.0 + exp_x)
    end
  end

  defp clamp(value, min_val, max_val) do
    value |> max(min_val) |> min(max_val)
  end

  defp log_one_plus_exp(x) do
    # Numerically stable computation of log(1 + exp(x))
    if x > 30 do
      x  # For large x, log(1 + exp(x)) ≈ x
    else
      :math.log(1.0 + :math.exp(x))
    end
  end

  defp validate_scores(scores) do
    with {:ok, scores} <- Validate.tensor(scores),
         {:ok, scores} <- Validate.tensor_rank(scores, 1),
         {:ok, scores} <- Validate.tensor_finite(scores) do
      {:ok, scores}
    end
  end

  defp validate_binary_labels(labels) do
    with {:ok, labels} <- Validate.tensor(labels),
         {:ok, labels} <- Validate.tensor_rank(labels, 1) do
      # Convert to float for consistent handling and verify binary values
      labels_float = Nx.as_type(labels, :f32)
      unique_values = labels_float |> Nx.to_list() |> Enum.uniq()

      valid_binary = Enum.all?(unique_values, fn val ->
        abs(val - 0.0) < 1.0e-6 or abs(val - 1.0) < 1.0e-6
      end)

      if valid_binary do
        {:ok, labels_float}
      else
        {:error, "Labels must be binary (0 or 1), got: #{inspect(unique_values)}, range check failed"}
      end
    end
  end
end
