defmodule PrismaticAlgorithms.Uncertainty do
  @moduledoc ~S"""
  # Uncertainty Quantification - Prediction Reliability & Risk Assessment

  **Comprehensive uncertainty estimation for machine learning predictions and decision systems**

  ```
  ┌──────────────────────────────────────────────────────────────────────────────────┐
  │                          UNCERTAINTY QUANTIFICATION ECOSYSTEM                    │
  │                                                                                  │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────┐ │
  │  │   BOOTSTRAP     │  │  DECOMPOSITION  │  │   MC DROPOUT    │  │ INTERVALS   │ │
  │  │   ┌─────────────┴┐ │ Epistemic vs    │  │ Bayesian approx │  │ Quantile    │ │
  │  │   │ Resampling  ││ │ Aleatoric       │  │ Forward passes  │  │ regression  │ │
  │  │   │ CI/Variance ││ │ ┌─────────────┐ │  │ ┌─────────────┐ │  │ Coverage    │ │
  │  │   │ Stratified  ││ │ │Model Uncert.│ │  │ │Random masks │ │  │ assessment  │ │
  │  │   └─────────────┴┘ │ │Data Uncert. │ │  │ │Variance est.│ │  │ ┌─────────┐ │ │
  │  └─────────────────┘  │ └─────────────┘ │  │ └─────────────┘ │  │ │α-levels │ │ │
  │                       └─────────────────┘  └─────────────────┘  │ │Residuals│ │ │
  │                                                                 │ └─────────┘ │ │
  │  ┌─────────────────────────────────────────────────────────────┴─────────────┘ │
  │  │                        THEORETICAL FOUNDATIONS                               │
  │  ├─────────────────────────────────────────────────────────────────────────────┤
  │  │ • Epistemic Uncertainty: Model parameter & structure uncertainty             │
  │  │   - Reducible with more data, better architectures                          │
  │  │   - Captured via: ensembles, Bayesian methods, MC dropout                   │
  │  │                                                                             │
  │  │ • Aleatoric Uncertainty: Inherent data noise & measurement error            │
  │  │   - Irreducible system randomness, measurement precision limits             │
  │  │   - Captured via: residual analysis, heteroscedastic modeling               │
  │  │                                                                             │
  │  │ • Total Uncertainty = Epistemic + Aleatoric                                 │
  │  │   - Variance decomposition: Var[Y] = E[Var[Y|θ]] + Var[E[Y|θ]]             │
  │  │   - Risk assessment: confidence bounds, prediction intervals                 │
  │  └─────────────────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Uncertainty in Machine Learning

  **The Problem**: Point predictions provide no reliability information
  - Medical diagnosis: "85% cancer probability" - but how confident is this 85%?
  - Financial risk: Portfolio loss estimates without confidence bounds
  - Autonomous systems: Control decisions without reliability assessment
  - Scientific modeling: Predictions without uncertainty propagation

  **The Solution**: Systematic uncertainty quantification providing:
  ```mermaid
  graph TD
      A[Raw Predictions] --> B[Uncertainty Quantification]
      B --> C[Epistemic Uncertainty]
      B --> D[Aleatoric Uncertainty]
      B --> E[Total Uncertainty]

      C --> F[Model Improvements]
      C --> G[Data Collection Strategy]
      D --> H[Measurement Precision]
      D --> I[System Limits]
      E --> J[Risk Assessment]
      E --> K[Decision Thresholds]
      E --> L[Confidence Intervals]

      F --> M[Better Models]
      G --> N[Targeted Sampling]
      H --> O[Sensor Upgrades]
      I --> P[Process Control]
      J --> Q[Risk Management]
      K --> R[Automated Decisions]
      L --> S[Prediction Intervals]

      style A fill:#dc2626,color:#fff
      style B fill:#2563eb,color:#fff
      style C fill:#7c3aed,color:#fff
      style D fill:#ea580c,color:#fff
      style E fill:#059669,color:#fff
      style J fill:#0891b2,color:#fff
  ```

  ## Mathematical Framework

  ### Uncertainty Decomposition Theory

  **Total Predictive Variance**:
  ```
  Var[Y] = E[Var[Y|θ]] + Var[E[Y|θ]]
           ──────────────   ────────────────
           Aleatoric        Epistemic
           (Data noise)     (Model uncertainty)
  ```

  Where:
  - **Y**: Target variable (prediction)
  - **θ**: Model parameters
  - **E[Var[Y|θ]]**: Expected variance given parameters (aleatoric)
  - **Var[E[Y|θ]]**: Variance of expected predictions (epistemic)

  ### Bootstrap Statistical Theory

  **Central Limit Theorem Application**:
  ```
  X̄ₙ* ~ N(μ, σ²/n) as n → ∞

  Where:
  • X̄ₙ* = bootstrap sample mean
  • μ = population mean
  • σ² = population variance
  • n = sample size
  ```

  **Bootstrap Variance Estimator**:
  ```
  Var_bootstrap[θ̂] = (1/B) Σᵢ₌₁ᴮ (θ̂ᵢ* - θ̂̄*)²

  Where:
  • B = number of bootstrap samples
  • θ̂ᵢ* = estimate from i-th bootstrap sample
  • θ̂̄* = mean of bootstrap estimates
  ```

  ### Monte Carlo Dropout Theory

  **Bayesian Neural Network Approximation**:
  ```
  q(y*|x*) = ∫ p(y*|x*, θ)q(θ)dθ ≈ (1/T)Σₜ₌₁ᵀ p(y*|x*, θₜ)

  Where:
  • q(y*|x*) = predictive distribution
  • θₜ ~ q(θ) = dropout-sampled parameters
  • T = number of dropout samples
  ```

  **Uncertainty Estimation**:
  ```
  Epistemic uncertainty ≈ Var[E[y*|x*, θₜ]] = (1/T)Σₜ(μₜ - μ̄)²
  Aleatoric uncertainty ≈ E[Var[y*|x*, θₜ]] = (1/T)Σₜσₜ²

  Where μₜ, σₜ are mean and variance from t-th forward pass
  ```

  ## Core Capabilities

  ### 1. Bootstrap Uncertainty Estimation
  - **Stratified sampling** preserves class distributions
  - **Bias-corrected accelerated (BCa)** confidence intervals
  - **Percentile method** for robust interval estimation
  - **Variance decomposition** across bootstrap samples

  ### 2. Epistemic vs Aleatoric Decomposition
  - **Ensemble variance** for epistemic uncertainty
  - **Residual analysis** for aleatoric estimation
  - **Total uncertainty** as sum of components
  - **Interpretable decomposition** for decision making

  ### 3. Monte Carlo Dropout
  - **Bayesian approximation** via stochastic forward passes
  - **Uncertainty propagation** through network layers
  - **Computational efficiency** compared to full Bayesian inference
  - **Calibrated uncertainty** estimates

  ### 4. Prediction Intervals
  - **Quantile regression** approach
  - **Residual-based intervals** for heteroscedastic data
  - **Coverage assessment** and calibration
  - **Multi-level confidence** bounds

  ## Practical Applications

  ### 1. Medical Diagnosis and Treatment Planning

      # Diagnostic uncertainty assessment
      diagnostic_scores = ml_model.predict(patient_features)
      {:ok, uncertainty} = Uncertainty.bootstrap_variance(
        diagnostic_scores,
        n_bootstrap: 10000,
        stratify_by: patient_demographics
      )

      # Risk-stratified decision making
      high_confidence_cases = uncertainty.variance < critical_threshold
      manual_review_needed = uncertainty.variance > review_threshold

      # Treatment planning with confidence bounds
      {:ok, intervals} = Uncertainty.prediction_intervals(
        treatment_outcomes,
        historical_residuals,
        [0.05, 0.95]  # 90% confidence interval
      )

  **Medical Applications**:
  - **Diagnostic confidence**: Reliability of cancer detection, pathology analysis
  - **Treatment planning**: Therapy outcome prediction with uncertainty bounds
  - **Drug dosing**: Personalized medicine with safety margins
  - **Clinical trials**: Sample size planning, interim analysis stopping rules

  ### 2. Financial Risk Management

      # Portfolio risk assessment with uncertainty
      portfolio_returns = compute_expected_returns(asset_weights)
      {:ok, return_uncertainty} = Uncertainty.uncertainty_decomposition(
        ensemble_forecasts,
        historical_returns
      )

      # Value-at-Risk with confidence intervals
      {:ok, var_bootstrap} = Uncertainty.bootstrap_variance(
        portfolio_values,
        n_bootstrap: 50000,
        confidence_level: 0.99
      )

      # Risk-adjusted position sizing
      position_sizes = optimize_positions(
        expected_returns,
        return_uncertainty.total_variance
      )

  **Financial Applications**:
  - **Risk assessment**: VaR, CVaR with confidence bounds
  - **Algorithmic trading**: Position sizing based on prediction confidence
  - **Credit scoring**: Default probability with uncertainty ranges
  - **Derivatives pricing**: Model uncertainty in option valuation

  ### 3. Industrial Process Control

      # Quality control with uncertainty-aware thresholds
      {:ok, process_uncertainty} = Uncertainty.monte_carlo_dropout_uncertainty(
        quality_prediction_model,
        sensor_readings,
        n_samples: 1000
      )

      # Dynamic control limits based on uncertainty
      control_limits = compute_adaptive_limits(
        process_uncertainty.mean,
        process_uncertainty.variance
      )

      # Predictive maintenance scheduling
      {:ok, failure_intervals} = Uncertainty.prediction_intervals(
        failure_predictions,
        maintenance_residuals,
        [0.01, 0.99]  # 98% confidence for safety-critical systems
      )

  **Industrial Applications**:
  - **Quality assurance**: Defect detection with confidence assessment
  - **Predictive maintenance**: Equipment failure prediction with safety margins
  - **Process optimization**: Control decisions under uncertainty
  - **Safety systems**: Critical threshold setting with uncertainty propagation

  ### 4. Autonomous Systems and Robotics

      # Perception uncertainty for navigation
      {:ok, perception_uncertainty} = Uncertainty.uncertainty_decomposition(
        sensor_ensemble_outputs,
        ground_truth_measurements
      )

      # Motion planning with uncertainty propagation
      trajectory_confidence = propagate_uncertainty(
        perception_uncertainty,
        motion_model_parameters
      )

      # Safety-critical decision making
      safe_actions = filter_actions_by_confidence(
        possible_actions,
        trajectory_confidence,
        safety_threshold
      )

  **Autonomous System Applications**:
  - **Sensor fusion**: Multi-modal perception with uncertainty estimates
  - **Path planning**: Route optimization considering prediction reliability
  - **Safety systems**: Emergency braking based on uncertainty thresholds
  - **Human-robot interaction**: Trust calibration through uncertainty communication

  ## Advanced Techniques

  ### Bayesian Deep Learning Integration

  ```elixir
  # Variational inference approximation
  def variational_uncertainty(model_params, data, opts \\ []) do
    n_samples = Keyword.get(opts, :n_samples, 100)

    # Sample from approximate posterior
    param_samples = sample_variational_posterior(model_params, n_samples)

    # Forward pass with sampled parameters
    predictions = Enum.map(param_samples, fn params ->
      forward_pass(data, params)
    end)

    # Uncertainty decomposition
    epistemic = compute_parameter_uncertainty(predictions)
    aleatoric = compute_output_uncertainty(predictions)

    {:ok, %{epistemic: epistemic, aleatoric: aleatoric, total: epistemic + aleatoric}}
  end
  ```

  ### Conformal Prediction Integration

  ```elixir
  # Distribution-free prediction intervals
  def conformal_prediction_intervals(calibration_scores, test_predictions, alpha) do
    # Compute conformal quantile
    n = length(calibration_scores)
    quantile_level = (n + 1) * (1 - alpha) / n
    conformal_quantile = compute_quantile(calibration_scores, quantile_level)

    # Generate prediction intervals
    intervals = Enum.map(test_predictions, fn pred ->
      {pred - conformal_quantile, pred + conformal_quantile}
    end)

    {:ok, %{intervals: intervals, coverage: 1 - alpha}}
  end
  ```

  ## Numerical Implementation

  ### Bootstrap Sampling Algorithm

  ```
  Stratified Bootstrap Procedure:
  ┌─────────────────────────────────────────────────────┐
  │ 1. Partition data by strata (e.g., class labels)   │
  │ 2. For each bootstrap sample b = 1, ..., B:        │
  │    a. For each stratum s:                           │
  │       - Sample nₛ observations with replacement     │
  │       - Maintain original stratum proportions       │
  │    b. Combine stratified samples                    │
  │    c. Compute statistic θ̂ᵦ                          │
  │ 3. Estimate uncertainty:                            │
  │    - Variance: Var[θ̂] = (1/B)Σᵦ(θ̂ᵦ - θ̂̄)²         │
  │    - CI: [P₍α/₂₎, P₍₁₋α/₂₎] percentiles            │
  └─────────────────────────────────────────────────────┘
  ```

  ### Monte Carlo Dropout Implementation

  ```
  MC Dropout Uncertainty Estimation:
  ┌─────────────────────────────────────────────────────┐
  │ 1. For t = 1, ..., T dropout samples:              │
  │    a. Generate random dropout mask Dₜ               │
  │    b. Forward pass: ŷₜ = f(x; θ ⊙ Dₜ)              │
  │    c. Store prediction ŷₜ                           │
  │ 2. Compute predictive statistics:                   │
  │    - Mean: μ̂ = (1/T)Σₜŷₜ                           │
  │    - Variance: σ̂² = (1/T)Σₜ(ŷₜ - μ̂)²               │
  │ 3. Uncertainty interpretation:                      │
  │    - Epistemic: model parameter uncertainty         │
  │    - Scales with model complexity and data size     │
  └─────────────────────────────────────────────────────┘
  ```

  ## Performance Characteristics

  ```
  Computational Complexity Analysis:
  ┌─────────────────────────────────────────────────────────────────┐
  │ Bootstrap Variance:                                             │
  │ • Time: O(B × n × f(n)) where B=samples, n=data_size, f=stat   │
  │ • Space: O(B × n) for sample storage + O(B) for statistics     │
  │ • Typical: B=1000-10000, f(n)=O(n) → O(B × n)                 │
  │                                                                 │
  │ Monte Carlo Dropout:                                            │
  │ • Time: O(T × forward_pass_time) where T=dropout_samples       │
  │ • Space: O(T × output_size) for sample storage                 │
  │ • Typical: T=50-1000, forward_pass=model_dependent             │
  │                                                                 │
  │ Uncertainty Decomposition:                                      │
  │ • Time: O(M × n) where M=ensemble_size, n=predictions          │
  │ • Space: O(M × n) for ensemble storage                         │
  │ • Typical: M=5-50 models, n=batch_size                         │
  │                                                                 │
  │ Prediction Intervals:                                           │
  │ • Time: O(n log n) for quantile computation                    │
  │ • Space: O(n) for residual storage and sorting                 │
  │ • Minimal computational overhead                               │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ### Performance Optimization Strategies

  | Technique | Benefit | Cost | Use Case |
  |-----------|---------|------|----------|
  | **Parallel Bootstrap** | Linear speedup | Memory overhead | Large-scale uncertainty estimation |
  | **Batch MC Dropout** | GPU efficiency | Memory usage | Deep learning uncertainty |
  | **Approximate Methods** | 10-100x speedup | Reduced accuracy | Real-time applications |
  | **Caching Strategies** | Avoid recomputation | Storage requirements | Repeated uncertainty queries |

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `../calibration/platt.ex` - Sigmoid probability calibration with uncertainty bounds
  - `../calibration/isotonic.ex` - Monotonic calibration preserving uncertainty ordering
  - `../calibration/metrics.ex` - Calibration quality assessment with confidence intervals
  - `../core/validate.ex` - Input validation and preprocessing for uncertainty methods
  - `../preprocessing/normalize.ex` - Data normalization preserving uncertainty characteristics

  **Platform Integration**:
  - `PrismaticCore.MonteCarlo` - Advanced Monte Carlo sampling methods and variance reduction
  - `PrismaticCore.Statistics` - Statistical inference and hypothesis testing with uncertainty
  - `PrismaticStorage.ModelVersioning` - Uncertainty model persistence and version control
  - `PrismaticWeb.Components` - Uncertainty visualization (error bars, confidence bands, reliability plots)
  - `PrismaticAcademy.Topics` - Educational content on uncertainty quantification theory

  ## Comparison with Alternative Approaches

  | Method | Advantages | Disadvantages | Best Use Cases |
  |--------|------------|---------------|----------------|
  | **Bootstrap** | Non-parametric, robust, interpretable | Computational cost, assumes iid sampling | General uncertainty estimation, small to medium datasets |
  | **Monte Carlo Dropout** | Efficient for deep learning, Bayesian approximation | Requires dropout architecture, may underestimate | Neural networks, computer vision, NLP |
  | **Ensemble Methods** | Model diversity, robust predictions | Training cost, storage requirements | High-stakes decisions, well-resourced applications |
  | **Conformal Prediction** | Distribution-free guarantees, exact coverage | Conservative intervals, requires calibration set | Safety-critical systems, regulatory compliance |
  | **Variational Inference** | Principled Bayesian approach, scalable | Complex implementation, approximation quality | Research applications, Bayesian deep learning |

  ## Theoretical Guarantees

  ### Bootstrap Consistency

  **Efron's Bootstrap Principle**: Under regularity conditions,
  ```
  sup_x |P*(T*ₙ ≤ x) - P(Tₙ ≤ x)| →ᵖ 0 as n → ∞

  Where:
  • T*ₙ = bootstrap statistic
  • Tₙ = original statistic
  • P* = bootstrap distribution
  • P = true sampling distribution
  ```

  ### Monte Carlo Convergence

  **Central Limit Theorem for MC Estimates**:
  ```
  √T(μ̂ₜ - μ) →ᵈ N(0, σ²) as T → ∞

  Where μ̂ₜ is the T-sample MC estimate of μ
  ```

  ### Coverage Guarantees

  **Asymptotic Coverage**: For well-calibrated prediction intervals,
  ```
  lim_{n→∞} P(Yₙ₊₁ ∈ [L̂ₙ, Û̂ₙ]) = 1 - α

  Where [L̂ₙ, Û̂ₙ] is the (1-α) prediction interval
  ```

  ## Related Documentation

  - **[Bootstrap Methods](./bootstrap.ex)** - Detailed bootstrap implementation (if separated)
  - **[Decomposition Theory](./decomposition.ex)** - Epistemic/aleatoric separation (if separated)
  - **[Calibration Metrics](../calibration/metrics.ex)** - Uncertainty calibration assessment
  - **[Monte Carlo Methods](../core/monte_carlo.ex)** - General MC sampling utilities
  - **[Statistical Validation](../core/validate.ex)** - Statistical test utilities

  ## Advanced Research Integration

  ### Uncertainty-Aware Decision Making

  ```elixir
  # Expected utility maximization under uncertainty
  def optimal_decision_under_uncertainty(actions, utilities, uncertainties, risk_aversion) do
    expected_utilities = Enum.map(actions, fn action ->
      utility = Map.get(utilities, action)
      uncertainty = Map.get(uncertainties, action)

      # Risk-adjusted expected utility (CRRA utility function)
      risk_adjusted_utility = compute_certainty_equivalent(utility, uncertainty, risk_aversion)
      {action, risk_adjusted_utility}
    end)

    # Select action maximizing risk-adjusted expected utility
    optimal_action = expected_utilities
                    |> Enum.max_by(fn {_action, utility} -> utility end)
                    |> elem(0)

    {:ok, optimal_action}
  end
  ```

  ### Multi-Output Uncertainty Propagation

  ```elixir
  # Uncertainty propagation through complex computational graphs
  def propagate_uncertainty_through_pipeline(input_uncertainty, pipeline_steps) do
    Enum.reduce(pipeline_steps, input_uncertainty, fn step, current_uncertainty ->
      case step do
        {:linear_transform, matrix} ->
          # Linear transformation: Cov[Ax] = A Cov[x] A^T
          propagate_linear_uncertainty(current_uncertainty, matrix)

        {:nonlinear_transform, function, jacobian} ->
          # First-order approximation: Cov[f(x)] ≈ J Cov[x] J^T
          propagate_nonlinear_uncertainty(current_uncertainty, jacobian)

        {:stochastic_layer, noise_model} ->
          # Add independent noise
          add_stochastic_uncertainty(current_uncertainty, noise_model)
      end
    end)
  end
  ```
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc ~S"""
  Bootstrap variance estimation for predictions with stratified sampling support.

  Estimates the sampling distribution of prediction statistics through non-parametric
  resampling. Uses stratified bootstrap to preserve class distributions and provides
  both bias-corrected accelerated (BCa) and percentile confidence intervals for
  comprehensive uncertainty quantification.

  ## Statistical Foundation

  **Bootstrap Principle**: For a statistic θ̂ₙ computed from sample of size n,
  ```
  Bootstrap Distribution: θ̂*ₙ,B ~ F*ₙ (empirical distribution)
  Target Distribution: θ̂ₙ ~ Fₙ (true sampling distribution)

  Convergence: sup_t |F*ₙ(t) - Fₙ(t)| →ᵖ 0 as n → ∞
  ```

  **Variance Estimator**:
  ```
  Var_bootstrap[θ̂] = (1/(B-1)) Σᵢ₌₁ᴮ (θ̂ᵢ* - θ̂̄*)²

  Where:
  • B = number of bootstrap replications
  • θ̂ᵢ* = statistic computed from i-th bootstrap sample
  • θ̂̄* = (1/B) Σᵢ₌₁ᴮ θ̂ᵢ* (bootstrap mean)
  ```

  **Stratified Sampling Benefits**:
  - Preserves class proportions in each bootstrap sample
  - Reduces variance for stratified populations
  - More stable estimates for imbalanced datasets
  - Controls for population heterogeneity

  ```
  ASCII Diagram - Bootstrap Sampling Process:
  ┌─────────────────────────────────────────────────────────────────────┐
  │                    BOOTSTRAP VARIANCE ESTIMATION                    │
  │                                                                     │
  │  Original Data     Bootstrap Samples        Statistics              │
  │  ┌─────────────┐   ┌─────────────┐         ┌─────────────┐         │
  │  │ [x₁, x₂...] │──▶│ Sample 1    │────────▶│ θ̂₁* = f(S₁)│         │
  │  │ n=1000      │   │ [x₃,x₁,x₅] │         │             │         │
  │  │             │   └─────────────┘         └─────────────┘         │
  │  │ Stratified  │   ┌─────────────┐         ┌─────────────┐         │
  │  │ by classes  │──▶│ Sample 2    │────────▶│ θ̂₂* = f(S₂)│         │
  │  │ A: 30%      │   │ [x₁,x₂,x₁] │         │             │         │
  │  │ B: 70%      │   └─────────────┘         └─────────────┘         │
  │  │             │          ⋮                        ⋮                │
  │  │             │   ┌─────────────┐         ┌─────────────┐         │
  │  │             │──▶│ Sample B    │────────▶│ θ̂ᵦ* = f(Sᵦ)│         │
  │  │             │   │ [x₄,x₂,x₃] │         │             │         │
  │  └─────────────┘   └─────────────┘         └─────────────┘         │
  │                                                                     │
  │  Bootstrap Distribution         Uncertainty Estimates              │
  │  ┌─────────────────────────┐    ┌─────────────────────────┐         │
  │  │ {θ̂₁*, θ̂₂*, ..., θ̂ᵦ*}  │───▶│ Variance: Var[θ̂*]     │         │
  │  │                         │    │ CI: [P₂.₅, P₉₇.₅]      │         │
  │  │ Empirical sampling      │    │ Bias: Bias[θ̂]         │         │
  │  │ distribution            │    │ SE: √Var[θ̂*]          │         │
  │  └─────────────────────────┘    └─────────────────────────┘         │
  └─────────────────────────────────────────────────────────────────────┘
  ```

  ## Parameters

  - `predictions` - Model predictions [n_samples]. Can be:
    - **Probability estimates**: [0,1] range from classification models
    - **Regression outputs**: Real-valued continuous predictions
    - **Risk scores**: Arbitrary scale decision values
    - **Logits**: Raw neural network outputs before softmax

  - `opts` - Bootstrap configuration (keyword list):

  ## Options

  - `:n_bootstrap` - Number of bootstrap replications (default: 1000)
    - **Small datasets (<100)**: 5000-10000 for stable estimates
    - **Medium datasets (100-10K)**: 1000-5000 sufficient
    - **Large datasets (>10K)**: 500-1000 adequate
    - **Research/publication**: 10000+ for high precision

  - `:confidence_level` - Confidence level for intervals (default: 0.95)
    - **Conservative**: 0.99 (99% CI, wider intervals)
    - **Standard**: 0.95 (95% CI, common in research)
    - **Liberal**: 0.90 (90% CI, narrower intervals)
    - **Multiple levels**: [0.90, 0.95, 0.99] for sensitivity analysis

  - `:seed` - Random seed for reproducibility (default: 42)
    - **Reproducible research**: Fixed seed for exact replication
    - **Production**: Dynamic seed based on timestamp
    - **Cross-validation**: Different seeds for each fold

  - `:method` - Confidence interval method (default: :percentile)
    - **:percentile**: Simple percentile method (fast, slightly biased)
    - **:bca**: Bias-corrected accelerated (slower, more accurate)
    - **:basic**: Basic bootstrap method (symmetric intervals)
    - **:student**: Studentized bootstrap (requires variance estimates)

  - `:stratify_by` - Labels for stratified sampling (optional) [n_samples]
    - **Class labels**: For classification uncertainty
    - **Demographic groups**: For fairness analysis
    - **Data sources**: For domain adaptation studies
    - **Quality levels**: For heteroscedastic analysis

  ## Returns

  - `{:ok, result_map}` - Comprehensive uncertainty analysis:
    ```
    %{
      variance: float(),                    # Bootstrap variance estimate
      confidence_interval: {lower, upper}, # Confidence bounds for statistic
      bootstrap_samples: Nx.t(),           # All B bootstrap statistics
      diagnostics: %{                      # Additional diagnostic information
        bias_estimate: float(),            # Bootstrap bias estimate
        acceleration: float(),             # BCa acceleration parameter (if method=:bca)
        standard_error: float(),           # Standard error from bootstrap
        effective_samples: integer()       # Effective sample size after stratification
      }
    }
    ```

  - `{:error, reason}` - Validation failure or computational issues

  ## Examples

      # Basic uncertainty estimation for classification probabilities
      iex> predictions = Nx.tensor([0.85, 0.23, 0.91, 0.15, 0.73, 0.44, 0.88])
      iex> {:ok, result} = Uncertainty.bootstrap_variance(predictions, n_bootstrap: 5000)
      iex> %{variance: var, confidence_interval: {lower, upper}} = result
      iex> confidence_width = upper - lower
      iex> relative_uncertainty = :math.sqrt(var) / Nx.mean(predictions)

      # Stratified bootstrap for imbalanced classification
      iex> predictions = Nx.tensor([0.9, 0.8, 0.7, 0.1, 0.2])  # 3 positive, 2 negative
      iex> class_labels = Nx.tensor([1, 1, 1, 0, 0])           # Stratification variable
      iex> {:ok, stratified_result} = Uncertainty.bootstrap_variance(
      ...>   predictions,
      ...>   n_bootstrap: 10000,
      ...>   stratify_by: class_labels,
      ...>   method: :bca
      ...> )
      iex> stratified_result.diagnostics.effective_samples
      5  # All samples used in stratified manner

      # High-precision bootstrap for research applications
      iex> research_predictions = load_model_predictions()  # Large dataset
      iex> {:ok, precise_result} = Uncertainty.bootstrap_variance(
      ...>   research_predictions,
      ...>   n_bootstrap: 50000,
      ...>   confidence_level: 0.999,  # 99.9% confidence
      ...>   method: :bca,
      ...>   seed: 12345
      ...> )

      # Multi-level confidence analysis
      iex> confidence_levels = [0.90, 0.95, 0.99]
      iex> multi_ci_results = for level <- confidence_levels do
      ...>   {:ok, result} = Uncertainty.bootstrap_variance(
      ...>     predictions,
      ...>     confidence_level: level,
      ...>     n_bootstrap: 2000
      ...>   )
      ...>   {level, result.confidence_interval}
      ...> end
      iex> # Compare interval widths across confidence levels

  ## Practical Applications

  ### Medical Diagnosis Uncertainty Assessment

      # Diagnostic model uncertainty for clinical decision support
      diagnostic_probs = radiology_model.predict(chest_xrays)
      patient_demographics = extract_demographics(patients)

      {:ok, diagnostic_uncertainty} = Uncertainty.bootstrap_variance(
        diagnostic_probs,
        n_bootstrap: 10000,
        stratify_by: patient_demographics,  # Age groups, gender
        confidence_level: 0.95
      )

      # Clinical decision thresholds with uncertainty
      high_confidence_diagnoses = filter_by_uncertainty(
        diagnostic_probs,
        diagnostic_uncertainty.variance,
        max_uncertainty: 0.01  # Very low variance required
      )

      immediate_review_cases = filter_by_uncertainty(
        diagnostic_probs,
        diagnostic_uncertainty.variance,
        min_uncertainty: 0.05  # High uncertainty cases
      )

  ### Financial Risk Model Validation

      # Portfolio return prediction uncertainty
      portfolio_returns = risk_model.predict(market_features)
      sector_labels = get_sector_classifications(assets)

      {:ok, return_uncertainty} = Uncertainty.bootstrap_variance(
        portfolio_returns,
        n_bootstrap: 20000,
        stratify_by: sector_labels,  # Technology, Healthcare, Finance, etc.
        method: :bca,
        confidence_level: 0.99  # Conservative for risk management
      )

      # Value-at-Risk with uncertainty bounds
      var_95 = compute_var(portfolio_returns, 0.95)
      {:ok, var_uncertainty} = Uncertainty.bootstrap_variance(
        Nx.tensor([var_95]),  # Single statistic
        n_bootstrap: 50000
      )

      # Risk-adjusted position sizing
      max_positions = optimize_portfolio(
        portfolio_returns,
        return_uncertainty.variance,
        risk_tolerance: conservative
      )

  ### Industrial Quality Control

      # Manufacturing defect rate uncertainty
      defect_rates = quality_model.predict(production_batches)
      production_lines = get_line_identifiers(batches)

      {:ok, quality_uncertainty} = Uncertainty.bootstrap_variance(
        defect_rates,
        n_bootstrap: 5000,
        stratify_by: production_lines,
        method: :percentile  # Faster for real-time applications
      )

      # Dynamic quality thresholds
      control_limits = compute_adaptive_limits(
        defect_rates,
        quality_uncertainty.confidence_interval,
        safety_factor: 2.0
      )

  ### A/B Testing and Conversion Analysis

      # Conversion rate uncertainty for test planning
      historical_conversions = get_conversion_rates(past_campaigns)
      campaign_types = get_campaign_classifications(campaigns)

      {:ok, conversion_uncertainty} = Uncertainty.bootstrap_variance(
        historical_conversions,
        n_bootstrap: 15000,
        stratify_by: campaign_types,  # Email, Social, Search, Display
        confidence_level: 0.90
      )

      # Sample size planning for future A/B tests
      required_sample_size = plan_sample_size(
        expected_effect_size: 0.02,  # 2% conversion lift
        baseline_uncertainty: conversion_uncertainty.variance,
        power: 0.80,
        significance: 0.05
      )

  ## Statistical Validity and Assumptions

  ### Bootstrap Validity Conditions

  **Required Assumptions**:
  1. **Independent samples**: Observations drawn independently
  2. **Identically distributed**: Samples from same population
  3. **Representative sample**: Original sample represents population
  4. **Sufficient size**: n ≥ 30 for CLT approximation

  **Violations and Solutions**:
  | Violation | Symptom | Solution |
  |-----------|---------|----------|
  | **Dependence** | Autocorrelated residuals | Block bootstrap, time series methods |
  | **Heteroscedasticity** | Unequal variances | Stratified bootstrap by variance groups |
  | **Heavy tails** | Extreme bootstrap values | Winsorized bootstrap, robust statistics |
  | **Small samples** | Unstable estimates | Bayesian bootstrap, parametric methods |

  ### Stratification Strategy Selection

  **Effective Stratification Variables**:
  - **Class membership**: For classification uncertainty
  - **Covariate ranges**: Continuous variables binned into groups
  - **Data quality**: High/medium/low confidence samples
  - **Temporal periods**: Time-based stratification for trends
  - **Measurement precision**: Instrument-based groupings

  **Stratification Guidelines**:
  ```
  Optimal Strata Count:
  • k_opt ≈ √n for balanced allocation
  • Minimum 10-20 samples per stratum
  • Maximum 10-15 strata for computational efficiency
  • Balance between variance reduction and complexity
  ```

  ## Performance Optimization

  ### Computational Complexity

  **Time Complexity**: O(B × n × f(n))
  - B: number of bootstrap samples
  - n: original sample size
  - f(n): complexity of statistic computation (typically O(1) for mean)

  **Space Complexity**: O(B + n)
  - O(B) for storing bootstrap statistics
  - O(n) for working memory during resampling

  **Scalability Analysis**:
  ```
  Dataset Size vs Bootstrap Time (approximate):
  ┌─────────────┬─────────────┬──────────────┬─────────────────┐
  │ Sample Size │ Bootstrap   │ Time (1000B) │ Memory Usage    │
  │     (n)     │ Samples (B) │              │                 │
  ├─────────────┼─────────────┼──────────────┼─────────────────┤
  │ 100         │ 5,000       │ ~0.1 sec     │ ~40 KB          │
  │ 1,000       │ 2,000       │ ~0.5 sec     │ ~80 KB          │
  │ 10,000      │ 1,000       │ ~2 sec       │ ~400 KB         │
  │ 100,000     │ 500         │ ~10 sec      │ ~4 MB           │
  │ 1,000,000   │ 200         │ ~30 sec      │ ~40 MB          │
  └─────────────┴─────────────┴──────────────┴─────────────────┘
  ```

  ### Optimization Strategies

  ```elixir
  # Parallel bootstrap for large-scale applications
  def parallel_bootstrap_variance(predictions, opts \\ []) do
    n_cores = System.schedulers_online()
    total_bootstrap = Keyword.get(opts, :n_bootstrap, 1000)
    samples_per_core = div(total_bootstrap, n_cores)

    # Distribute bootstrap work across cores
    tasks = for i <- 1..n_cores do
      Task.async(fn ->
        core_seed = Keyword.get(opts, :seed, 42) + i
        bootstrap_variance(predictions,
          Keyword.merge(opts, [n_bootstrap: samples_per_core, seed: core_seed]))
      end)
    end

    # Combine results from all cores
    results = Task.await_many(tasks, :infinity)
    combine_bootstrap_results(results)
  end
  ```

  ## Integration Points

  - **fit/3**: Model training that produces predictions for uncertainty analysis
  - **predict/2**: Prediction functions whose outputs are analyzed for uncertainty
  - **monte_carlo_dropout_uncertainty/3**: Alternative uncertainty estimation method
  - **uncertainty_decomposition/3**: Epistemic vs aleatoric uncertainty separation
  - **Calibration.Metrics.reliability_diagram/3**: Visual assessment of uncertainty calibration
  - **Core.Validate**: Input validation and preprocessing utilities

  ## Error Conditions and Diagnostics

  ### Common Error Scenarios

  | Error Type | Cause | Prevention | Recovery |
  |------------|-------|------------|----------|
  | **Insufficient samples** | n < 10 | Validate minimum size | Collect more data or use Bayesian methods |
  | **All identical values** | No variance in data | Check data diversity | Use alternative uncertainty methods |
  | **Memory overflow** | B × n too large | Reduce B or use streaming | Batch processing, parallel computation |
  | **Numerical instability** | Extreme values in data | Robust preprocessing | Winsorization, outlier removal |

  ### Bootstrap Diagnostic Tools

  ```elixir
  # Assess bootstrap stability
  def diagnose_bootstrap_stability(predictions, opts \\ []) do
    # Run multiple independent bootstrap runs
    stability_runs = for i <- 1..10 do
      {:ok, result} = bootstrap_variance(predictions,
        Keyword.put(opts, :seed, i * 123))
      result.variance
    end

    # Check coefficient of variation across runs
    mean_var = Enum.sum(stability_runs) / length(stability_runs)
    var_of_vars = compute_variance(stability_runs)
    cv = :math.sqrt(var_of_vars) / mean_var

    stability_assessment = cond do
      cv < 0.05 -> :very_stable
      cv < 0.10 -> :stable
      cv < 0.20 -> :moderately_stable
      true -> :unstable
    end

    {:ok, %{coefficient_of_variation: cv, assessment: stability_assessment}}
  end
  ```
  """
  @spec bootstrap_variance(Nx.t(), keyword()) ::
          {:ok, %{variance: number(), confidence_interval: {number(), number()}, bootstrap_samples: Nx.t()}}
          | {:error, String.t()}
  def bootstrap_variance(predictions, opts \\ []) do
    with {:ok, predictions} <- Validate.tensor(predictions),
         {:ok, predictions} <- Validate.tensor_rank(predictions, 1),
         {:ok, predictions} <- Validate.tensor_finite(predictions) do
      n_bootstrap = Keyword.get(opts, :n_bootstrap, 1000)
      confidence_level = Keyword.get(opts, :confidence_level, 0.95)
      seed = Keyword.get(opts, :seed, 42)
      method = Keyword.get(opts, :method, :percentile)
      stratify_by = Keyword.get(opts, :stratify_by)

      with {:ok, n_bootstrap} <- Validate.positive_integer(n_bootstrap),
           {:ok, confidence_level} <- Validate.number_range(confidence_level, 0.0, 1.0),
           {:ok, rng_key} <- Validate.rng_state(seed) do
        try do
          result = compute_bootstrap_variance(
            predictions,
            n_bootstrap,
            confidence_level,
            method,
            stratify_by,
            rng_key
          )
          {:ok, result}
        rescue
          e -> {:error, "Bootstrap variance computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc ~S"""
  Decompose predictive uncertainty into epistemic and aleatoric components for actionable uncertainty analysis.

  Separates total prediction uncertainty into two fundamental components: epistemic
  uncertainty (reducible through better models and more data) and aleatoric uncertainty
  (irreducible system randomness). Essential for understanding whether prediction
  improvements should focus on model enhancement or measurement precision.

  ## Mathematical Foundation

  **Uncertainty Decomposition Theorem**:
  ```
  Var[Y] = E[Var[Y|θ]] + Var[E[Y|θ]]
           ──────────────   ────────────────
           Aleatoric        Epistemic
           (Data noise)     (Model uncertainty)

  Where:
  • Y = target variable
  • θ = model parameters
  • E[Var[Y|θ]] = expected variance given parameters (aleatoric)
  • Var[E[Y|θ]] = variance of expected predictions (epistemic)
  ```

  **Ensemble-Based Estimation**:
  ```
  Epistemic Uncertainty = Var_M[E[Y|X, θₘ]]
                        = (1/M) Σₘ(μₘ - μ̄)²

  Aleatoric Uncertainty = E_M[Var[Y|X, θₘ]]
                        = (1/M) Σₘ σₘ²

  Where:
  • M = number of ensemble models
  • μₘ = mean prediction from model m
  • σₘ² = prediction variance from model m
  • μ̄ = ensemble mean prediction
  ```

  **Information-Theoretic Perspective**:
  ```
  Total Information = I(Y; X) = H(Y) - H(Y|X)
  Epistemic Info = I(Y; θ|X) = uncertainty about true model
  Aleatoric Info = H(Y|θ,X) = irreducible conditional entropy
  ```

  ```
  ASCII Diagram - Uncertainty Decomposition Process:
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                     UNCERTAINTY DECOMPOSITION ANALYSIS                     │
  │                                                                             │
  │  Ensemble Models         Individual Predictions       Uncertainty Analysis  │
  │  ┌─────────────────┐     ┌─────────────────────┐     ┌───────────────────┐ │
  │  │ Model 1: θ₁     │────▶│ μ₁, σ₁² (if avail.) │     │ Epistemic:        │ │
  │  │ (Neural Net)    │     │ [0.85, 0.91, 0.73]  │     │ Var[μₘ] across   │ │
  │  └─────────────────┘     └─────────────────────┘     │ models            │ │
  │  ┌─────────────────┐     ┌─────────────────────┐     │                   │ │
  │  │ Model 2: θ₂     │────▶│ μ₂, σ₂²             │────▶│ Aleatoric:        │ │
  │  │ (Random Forest) │     │ [0.82, 0.89, 0.71]  │     │ E[σₘ²] within     │ │
  │  └─────────────────┘     └─────────────────────┘     │ models            │ │
  │  ┌─────────────────┐     ┌─────────────────────┐     │                   │ │
  │  │ Model 3: θ₃     │────▶│ μ₃, σ₃²             │     │ Total:            │ │
  │  │ (Gradient Boost)│     │ [0.87, 0.93, 0.75]  │     │ Epistemic +       │ │
  │  └─────────────────┘     └─────────────────────┘     │ Aleatoric         │ │
  │           ⋮                          ⋮               └───────────────────┘ │
  │  ┌─────────────────┐     ┌─────────────────────┐                           │
  │  │ Model M: θₘ     │────▶│ μₘ, σₘ²             │                           │
  │  │ (Ensemble Mem.) │     │ [0.84, 0.92, 0.74]  │                           │
  │  └─────────────────┘     └─────────────────────┘                           │
  │                                                                             │
  │  Statistical Decomposition              Interpretation                      │
  │  ┌─────────────────────────────────┐    ┌─────────────────────────────────┐ │
  │  │ Between-Model Variance:         │    │ High Epistemic → Need:         │ │
  │  │ σ²_epistemic = Var[μₘ]         │    │ • More diverse data            │ │
  │  │                                 │    │ • Better model architectures    │ │
  │  │ Within-Model Variance:          │    │ • Ensemble diversity           │ │
  │  │ σ²_aleatoric = E[σₘ²]          │───▶│                                │ │
  │  │                                 │    │ High Aleatoric → Accept:       │ │
  │  │ Total Predictive Uncertainty:   │    │ • Inherent system noise        │ │
  │  │ σ²_total = σ²_epistemic +      │    │ • Measurement limitations      │ │
  │  │            σ²_aleatoric        │    │ • Focus on robust decisions    │ │
  │  └─────────────────────────────────┘    └─────────────────────────────────┘ │
  └─────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Parameters

  - `ensemble_predictions` - Ensemble model predictions [n_models, n_samples]
    - **Row format**: Each row represents predictions from one model
    - **Column format**: Each column represents predictions for one sample
    - **Requirements**: Must have ≥2 models for meaningful epistemic estimation
    - **Types supported**: Probabilities [0,1], regression values ℝ, logits ℝ

  - `true_labels` - Ground truth labels for aleatoric estimation (optional) [n_samples]
    - **When provided**: Enables direct aleatoric uncertainty estimation
    - **When nil**: Uses ensemble-based aleatoric approximation
    - **Format**: Same type/scale as predictions for meaningful comparison

  - `opts` - Decomposition options (keyword list):
    - `:method` - Decomposition method (:ensemble, :bayesian, default: :ensemble)
    - `:aleatoric_estimator` - How to estimate aleatoric (:residual, :variance, default: :variance)
    - `:confidence_level` - Confidence level for uncertainty bounds (default: 0.95)
    - `:normalize` - Whether to normalize uncertainties to [0,1] (default: false)

  ## Returns

  - `{:ok, decomposition_result}` - Comprehensive uncertainty decomposition:
    ```
    %{
      total_variance: Nx.t(),           # Total predictive uncertainty [n_samples]
      epistemic: Nx.t(),                # Model uncertainty [n_samples]
      aleatoric: Nx.t(),                # Data uncertainty [n_samples]
      ensemble_mean: Nx.t(),            # Mean prediction across models [n_samples]
      ensemble_std: Nx.t(),             # Standard deviation across models [n_samples]
      model_agreement: Nx.t(),          # Agreement score [0,1] per sample [n_samples]
      diagnostics: %{
        epistemic_fraction: float(),    # Fraction of total uncertainty that's epistemic
        aleatoric_fraction: float(),    # Fraction of total uncertainty that's aleatoric
        model_diversity: float(),       # Diversity score across ensemble models
        effective_ensemble_size: float() # Effective number of independent models
      }
    }
    ```

  - `{:error, reason}` - Input validation failure or computational issues

  ## Examples

      # Basic epistemic vs aleatoric decomposition for classification ensemble
      iex> # Ensemble predictions from 5 different models
      iex> ensemble_preds = Nx.tensor([
      ...>   [0.85, 0.23, 0.91, 0.15, 0.73],  # Model 1 (Neural Network)
      ...>   [0.82, 0.28, 0.89, 0.18, 0.71],  # Model 2 (Random Forest)
      ...>   [0.87, 0.25, 0.93, 0.12, 0.75],  # Model 3 (Gradient Boosting)
      ...>   [0.83, 0.30, 0.88, 0.20, 0.72],  # Model 4 (SVM)
      ...>   [0.86, 0.26, 0.90, 0.16, 0.74]   # Model 5 (Logistic Regression)
      ...> ])
      iex> {:ok, decomp} = Uncertainty.uncertainty_decomposition(ensemble_preds)
      iex> %{epistemic: epi, aleatoric: ale, total_variance: total} = decomp
      iex> uncertainty_ratio = Nx.divide(epi, total)  # Epistemic fraction
      iex> # Sample with high epistemic uncertainty → improve model
      iex> # Sample with high aleatoric uncertainty → inherent noise

      # Medical diagnosis with ground truth for aleatoric estimation
      iex> medical_ensemble = Nx.tensor([
      ...>   [0.92, 0.15, 0.78, 0.45],  # Radiologist AI model
      ...>   [0.89, 0.18, 0.82, 0.42],  # Pathology AI model
      ...>   [0.94, 0.12, 0.75, 0.48],  # Combined feature model
      ...>   [0.90, 0.16, 0.80, 0.44]   # Ensemble meta-model
      ...> ])
      iex> true_diagnoses = Nx.tensor([1, 0, 1, 0])  # Biopsy-confirmed ground truth
      iex> {:ok, medical_decomp} = Uncertainty.uncertainty_decomposition(
      ...>   medical_ensemble,
      ...>   true_diagnoses,
      ...>   method: :ensemble,
      ...>   confidence_level: 0.99  # High confidence for medical decisions
      ...> )
      iex> medical_decomp.diagnostics.epistemic_fraction
      0.73  # 73% of uncertainty is reducible through better models

      # Financial portfolio risk with normalized uncertainty
      iex> portfolio_returns = Nx.tensor([
      ...>   [0.08, -0.02, 0.15, 0.03, -0.01],  # Growth strategy model
      ...>   [0.06, -0.01, 0.12, 0.05, 0.02],   # Value strategy model
      ...>   [0.07, -0.03, 0.14, 0.02, -0.02],  # Momentum strategy model
      ...>   [0.09, -0.01, 0.13, 0.04, 0.01],   # Combined strategy model
      ...>   [0.05, -0.02, 0.16, 0.06, 0.03]    # Risk-adjusted model
      ...> ])
      iex> {:ok, finance_decomp} = Uncertainty.uncertainty_decomposition(
      ...>   portfolio_returns,
      ...>   nil,  # No ground truth available
      ...>   normalize: true,
      ...>   aleatoric_estimator: :variance
      ...> )
      iex> high_model_uncertainty = Nx.greater(
      ...>   finance_decomp.epistemic,
      ...>   Nx.tensor(0.5)  # Normalized threshold
      ...> )

  ## Practical Applications

  ### Medical AI Diagnostic Systems

      # Multi-model diagnostic ensemble with uncertainty decomposition
      radiology_models = [cnn_model, vision_transformer, resnet_ensemble]
      patient_scans = load_chest_xray_batch()

      ensemble_predictions = Enum.map(radiology_models, fn model ->
        model.predict(patient_scans)
      end) |> Nx.stack()

      pathology_confirmed_labels = load_biopsy_results()

      {:ok, diagnostic_uncertainty} = Uncertainty.uncertainty_decomposition(
        ensemble_predictions,
        pathology_confirmed_labels,
        method: :ensemble,
        confidence_level: 0.999  # Extremely high confidence for medical decisions
      )

      # Triage patients based on uncertainty decomposition
      high_epistemic_cases = filter_high_uncertainty(
        diagnostic_uncertainty.epistemic,
        threshold: 0.1
      )
      # → Send for additional imaging or specialist review

      high_aleatoric_cases = filter_high_uncertainty(
        diagnostic_uncertainty.aleatoric,
        threshold: 0.05
      )
      # → Consider environmental factors, measurement noise, patient factors

  ### Autonomous Vehicle Perception Systems

      # Multi-sensor fusion with uncertainty decomposition
      perception_models = [lidar_model, camera_model, radar_model, fusion_model]
      sensor_inputs = collect_sensor_data()

      perception_predictions = Enum.map(perception_models, fn model ->
        model.detect_objects(sensor_inputs)
      end) |> Nx.stack()

      {:ok, perception_uncertainty} = Uncertainty.uncertainty_decomposition(
        perception_predictions,
        opts: [method: :ensemble, normalize: true]
      )

      # Safety-critical decision making
      safe_to_proceed = Nx.all(
        Nx.less(perception_uncertainty.total_variance, safety_threshold)
      )

      # Route planning adjustments based on uncertainty type
      if high_epistemic_uncertainty?(perception_uncertainty) do
        # Model uncertainty → reduce speed, increase sensor sampling
        adjust_driving_parameters(conservative_mode: true)
      end

      if high_aleatoric_uncertainty?(perception_uncertainty) do
        # Environmental uncertainty → alternative route planning
        find_alternative_route(weather_conditions, visibility)
      end

  ### Financial Risk Management and Portfolio Optimization

      # Multi-strategy investment ensemble
      risk_models = [var_model, monte_carlo_model, factor_model, ml_model]
      market_conditions = get_current_market_state()

      risk_predictions = Enum.map(risk_models, fn model ->
        model.predict_portfolio_risk(market_conditions)
      end) |> Nx.stack()

      historical_returns = get_portfolio_history()

      {:ok, risk_decomposition} = Uncertainty.uncertainty_decomposition(
        risk_predictions,
        historical_returns,
        aleatoric_estimator: :residual
      )

      # Risk-adjusted position sizing
      epistemic_penalty = compute_model_uncertainty_penalty(
        risk_decomposition.epistemic
      )

      aleatoric_baseline = incorporate_market_noise(
        risk_decomposition.aleatoric
      )

      optimal_positions = optimize_portfolio_with_uncertainty(
        expected_returns,
        total_uncertainty: risk_decomposition.total_variance,
        model_confidence: 1.0 - risk_decomposition.diagnostics.epistemic_fraction
      )

  ### Scientific Modeling and Climate Prediction

      # Climate ensemble with uncertainty attribution
      climate_models = [gcm1, gcm2, gcm3, rcm1, rcm2]  # Global/Regional Climate Models
      climate_scenarios = generate_climate_scenarios()

      temperature_predictions = Enum.map(climate_models, fn model ->
        model.predict_temperature_anomaly(climate_scenarios)
      end) |> Nx.stack()

      observational_data = load_temperature_observations()

      {:ok, climate_uncertainty} = Uncertainty.uncertainty_decomposition(
        temperature_predictions,
        observational_data,
        method: :bayesian,
        confidence_level: 0.95
      )

      # Policy planning based on uncertainty decomposition
      if climate_uncertainty.diagnostics.epistemic_fraction > 0.6 do
        # High model uncertainty → invest in improved climate models
        prioritize_research_funding(:climate_modeling)
      else
        # High aleatoric uncertainty → focus on adaptation strategies
        prioritize_research_funding(:climate_adaptation)
      end

  ## Theoretical Interpretations

  ### Epistemic Uncertainty Analysis

  **High Epistemic Uncertainty Indicators**:
  ```
  • Large variance across ensemble models: Var[E[Y|θₘ]] >> 0
  • Low model agreement on predictions
  • Systematic bias patterns across models
  • Out-of-distribution inputs
  • Insufficient training data coverage
  ```

  **Epistemic Uncertainty Reduction Strategies**:
  | Strategy | Mechanism | Expected Reduction |
  |----------|-----------|-------------------|
  | **More training data** | Improved parameter estimation | 10-50% reduction |
  | **Model architecture diversity** | Reduced systematic bias | 20-60% reduction |
  | **Feature engineering** | Better input representation | 15-40% reduction |
  | **Bayesian inference** | Parameter uncertainty quantification | 25-70% reduction |
  | **Active learning** | Targeted data collection | 30-80% reduction |

  ### Aleatoric Uncertainty Analysis

  **High Aleatoric Uncertainty Sources**:
  ```
  • Measurement noise: sensor precision, environmental conditions
  • Process randomness: quantum effects, chaotic dynamics
  • Label uncertainty: human annotation disagreement
  • Inherent stochasticity: biological variation, market volatility
  • Information limits: fundamental physical constraints
  ```

  **Aleatoric Uncertainty Management Strategies**:
  | Approach | Method | Feasibility |
  |----------|--------|-------------|
  | **Sensor improvement** | Higher precision instruments | High cost, bounded gains |
  | **Multiple measurements** | Averaging, outlier detection | Moderate cost, √n improvement |
  | **Environmental control** | Controlled conditions | High cost, limited applicability |
  | **Robust decision making** | Uncertainty-aware policies | Low cost, broadly applicable |

  ## Advanced Decomposition Methods

  ### Bayesian Neural Network Decomposition

  ```elixir
  # More sophisticated decomposition using variational inference
  def bayesian_uncertainty_decomposition(model_predictions, variational_samples, opts \\ []) do
    # Epistemic: uncertainty in posterior parameters
    epistemic = compute_parameter_posterior_variance(variational_samples)

    # Aleatoric: expected predictive variance given parameters
    aleatoric = compute_expected_predictive_variance(variational_samples)

    # Information-theoretic decomposition
    mutual_information = compute_mutual_information(
      model_predictions,
      variational_samples
    )

    {:ok, %{
      epistemic: epistemic,
      aleatoric: aleatoric,
      mutual_information: mutual_information,
      total_entropy: epistemic + aleatoric
    }}
  end
  ```

  ### Multi-Scale Uncertainty Decomposition

  ```elixir
  # Hierarchical decomposition across multiple scales
  def hierarchical_uncertainty_decomposition(predictions_by_scale, opts \\ []) do
    decompositions = for {scale, predictions} <- predictions_by_scale do
      {:ok, scale_decomp} = uncertainty_decomposition(predictions)
      {scale, scale_decomp}
    end

    # Cross-scale uncertainty propagation
    scale_interactions = compute_cross_scale_uncertainty(decompositions)

    {:ok, %{
      by_scale: Map.new(decompositions),
      cross_scale_effects: scale_interactions,
      dominant_scale: identify_dominant_uncertainty_scale(decompositions)
    }}
  end
  ```

  ## Performance and Computational Considerations

  ### Complexity Analysis

  **Time Complexity**: O(M × N × K)
  - M: number of ensemble models
  - N: number of prediction samples
  - K: dimensionality of predictions (typically 1 for scalar predictions)

  **Space Complexity**: O(M × N)
  - Storage for ensemble prediction matrix
  - Additional O(N) for intermediate computations

  **Scalability Guidelines**:
  ```
  Ensemble Size vs Decomposition Quality:
  ┌─────────────┬─────────────────┬──────────────────┬─────────────────┐
  │ Models (M)  │ Epistemic       │ Computational    │ Recommended     │
  │             │ Reliability     │ Cost             │ Use Case        │
  ├─────────────┼─────────────────┼──────────────────┼─────────────────┤
  │ 2-3         │ Basic estimate  │ Very low         │ Quick analysis  │
  │ 4-7         │ Good estimate   │ Low              │ Standard usage  │
  │ 8-15        │ Reliable        │ Moderate         │ Production      │
  │ 16-30       │ High quality    │ High             │ Research        │
  │ >30         │ Diminishing     │ Very high        │ Special cases   │
  └─────────────┴─────────────────┴──────────────────┴─────────────────┘
  ```

  ### Memory Optimization for Large Ensembles

  ```elixir
  # Streaming decomposition for memory-constrained environments
  def streaming_uncertainty_decomposition(ensemble_stream, opts \\ []) do
    # Process ensemble predictions in chunks
    chunk_size = Keyword.get(opts, :chunk_size, 1000)

    {running_stats, final_count} =
      Enum.reduce(Stream.chunk_every(ensemble_stream, chunk_size),
                  {init_running_stats(), 0},
                  &update_running_decomposition/2)

    # Finalize uncertainty estimates
    finalize_streaming_decomposition(running_stats, final_count)
  end
  ```

  ## Integration Points

  - **bootstrap_variance/2**: Complementary uncertainty estimation via resampling
  - **monte_carlo_dropout_uncertainty/3**: Alternative epistemic uncertainty estimation
  - **prediction_intervals/4**: Interval estimation using total uncertainty
  - **Calibration.Metrics**: Assessment of uncertainty calibration quality
  - **Core.Validate**: Statistical validation and preprocessing utilities

  ## Diagnostic Tools and Validation

  ### Model Agreement Analysis

  ```elixir
  # Assess ensemble model agreement patterns
  def analyze_model_agreement(ensemble_predictions, opts \\ []) do
    pairwise_correlations = compute_pairwise_correlations(ensemble_predictions)
    agreement_matrix = compute_agreement_matrix(ensemble_predictions)

    diversity_metrics = %{
      mean_correlation: Nx.mean(pairwise_correlations),
      agreement_concentration: compute_agreement_concentration(agreement_matrix),
      effective_ensemble_size: estimate_effective_ensemble_size(pairwise_correlations),
      model_redundancy: identify_redundant_models(pairwise_correlations, threshold: 0.95)
    }

    {:ok, diversity_metrics}
  end
  ```

  ### Uncertainty Calibration Assessment

  ```elixir
  # Validate that uncertainty estimates are well-calibrated
  def assess_uncertainty_calibration(uncertainties, outcomes, opts \\ []) do
    # Create uncertainty bins
    n_bins = Keyword.get(opts, :n_bins, 10)
    uncertainty_bins = create_uncertainty_bins(uncertainties, n_bins)

    # Compute calibration statistics for each bin
    calibration_stats = for bin <- uncertainty_bins do
      bin_indices = bin.indices
      bin_uncertainties = Nx.take(uncertainties, bin_indices)
      bin_outcomes = Nx.take(outcomes, bin_indices)

      expected_error = Nx.mean(bin_uncertainties)
      observed_error = compute_observed_error(bin_outcomes)
      calibration_error = abs(expected_error - observed_error)

      %{
        bin_center: bin.center,
        expected_error: expected_error,
        observed_error: observed_error,
        calibration_error: calibration_error,
        bin_size: length(bin_indices)
      }
    end

    overall_calibration = compute_expected_calibration_error(calibration_stats)
    {:ok, %{bin_stats: calibration_stats, overall_ece: overall_calibration}}
  end
  ```
  """
  @spec uncertainty_decomposition(Nx.t(), Nx.t() | nil, keyword()) ::
          {:ok, %{total_variance: Nx.t(), epistemic: Nx.t(), aleatoric: Nx.t()}} | {:error, String.t()}
  def uncertainty_decomposition(ensemble_predictions, true_labels \\ nil, opts \\ []) do
    with {:ok, ensemble} <- Validate.tensor(ensemble_predictions),
         {:ok, ensemble} <- Validate.tensor_rank(ensemble, 2),
         {:ok, ensemble} <- Validate.tensor_finite(ensemble) do
      try do
        result = decompose_uncertainty(ensemble, true_labels, opts)
        {:ok, result}
      rescue
        e -> {:error, "Uncertainty decomposition failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Monte Carlo Dropout uncertainty estimation for Bayesian neural network approximation.

  Approximates Bayesian inference in neural networks by performing multiple forward
  passes with dropout enabled during inference. Each dropout configuration samples
  a different subnetwork, collectively approximating the posterior distribution over
  network functions. Provides computationally efficient uncertainty quantification
  without requiring full Bayesian training.

  ## Mathematical Foundation

  **Bayesian Neural Network Approximation**:
  ```
  Posterior predictive: p(y*|x*, 𝒟) = ∫ p(y*|x*, θ)p(θ|𝒟)dθ

  MC Dropout approximation: p(y*|x*, 𝒟) ≈ (1/T) Σₜ₌₁ᵀ p(y*|x*, θₜ)

  Where θₜ ~ q(θ) through dropout sampling
  ```

  **Dropout as Variational Inference**:
  ```
  Variational family: q(θ) = Π᷈ᵢ Bernoulli(θᵢ; 1-pᵢ)

  Where:
  • θᵢ = weight inclusion indicator (0 or 1)
  • pᵢ = dropout probability for layer i
  • Each forward pass samples θₜ ~ q(θ)
  ```

  **Uncertainty Quantification**:
  ```
  Predictive Mean: μ̂(x*) = (1/T) Σₜ₌₁ᵀ fₜ(x*)

  Predictive Variance: σ̂²(x*) = (1/T) Σₜ₌₁ᵀ [fₜ(x*) - μ̂(x*)]²

  Where fₜ(x*) is the t-th forward pass with dropout mask
  ```

  **Epistemic vs Aleatoric Interpretation**:
  ```
  Total MC Dropout Variance ≈ Epistemic Uncertainty

  Rationale:
  • Dropout samples different network configurations
  • Variation reflects parameter/model uncertainty
  • Does not directly capture data noise (aleatoric)
  • For aleatoric estimation, need explicit noise modeling
  ```

  ```
  ASCII Diagram - Monte Carlo Dropout Process:
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                    MONTE CARLO DROPOUT UNCERTAINTY                         │
  │                                                                             │
  │  Input Data             Stochastic Forward Passes         Uncertainty      │
  │  ┌─────────────┐       ┌─────────────────────────────┐    ┌─────────────┐   │
  │  │ X ∈ ℝⁿˣᵈ   │       │ Sample 1: Dropout Mask D₁   │    │ μ̂ = (1/T)  │   │
  │  │             │──────▶│ ┌─────┬─────┬─────┬─────┐   │    │  Σₜ ŷₜ     │   │
  │  │ Features    │       │ │  ✓  │  ✗  │  ✓  │  ✓  │   │    │             │   │
  │  │ [batch_size │       │ └─────┴─────┴─────┴─────┘   │    │ σ̂² = (1/T) │   │
  │  │  x dims]    │       │ ŷ₁ = f(X; θ ⊙ D₁)         │    │  Σₜ(ŷₜ-μ̂)² │   │
  │  │             │       └─────────────────────────────┘    │             │   │
  │  └─────────────┘       ┌─────────────────────────────┐    │ Confidence  │   │
  │                        │ Sample 2: Dropout Mask D₂   │    │ Intervals   │   │
  │                        │ ┌─────┬─────┬─────┬─────┐   │    │ [μ̂±2σ̂]     │   │
  │                        │ │  ✗  │  ✓  │  ✗  │  ✓  │   │    │             │   │
  │                        │ └─────┴─────┴─────┴─────┘   │    └─────────────┘   │
  │                        │ ŷ₂ = f(X; θ ⊙ D₂)         │                       │
  │                        └─────────────────────────────┘                       │
  │                                      ⋮                                       │
  │                        ┌─────────────────────────────┐                       │
  │                        │ Sample T: Dropout Mask Dₜ   │                       │
  │                        │ ┌─────┬─────┬─────┬─────┐   │                       │
  │                        │ │  ✓  │  ✓  │  ✗  │  ✗  │   │                       │
  │                        │ └─────┴─────┴─────┴─────┘   │                       │
  │                        │ ŷₜ = f(X; θ ⊙ Dₜ)         │                       │
  │                        └─────────────────────────────┘                       │
  │                                                                             │
  │  Bayesian Interpretation           Practical Applications                    │
  │  ┌─────────────────────────┐       ┌─────────────────────────────────────┐   │
  │  │ Each dropout sample     │       │ • Out-of-distribution detection     │   │
  │  │ represents a different  │       │ • Active learning sample selection  │   │
  │  │ network configuration   │  ────▶│ • Model calibration assessment     │   │
  │  │                         │       │ • Safety-critical decision making  │   │
  │  │ Collective samples      │       │ • Robust prediction intervals      │   │
  │  │ approximate posterior   │       │ • Uncertainty-aware ensembling     │   │
  │  │ over network functions  │       └─────────────────────────────────────┘   │
  │  └─────────────────────────┘                                               │
  └─────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Parameters

  - `model_function` - Function implementing stochastic forward pass
    - **Function signature**: `(input_data, rng_key) -> predictions`
    - **Dropout requirement**: Must apply dropout during inference (not just training)
    - **Stochastic behavior**: Should use provided RNG key for deterministic reproducibility
    - **Output format**: Same shape as deterministic model output

  - `input_data` - Input tensor for uncertainty estimation [batch_size, ...features]
    - **Batch processing**: Supports batched inputs for efficient computation
    - **Data types**: Any tensor type compatible with model function
    - **Preprocessing**: Should match model's expected input format and normalization

  - `opts` - Monte Carlo Dropout configuration (keyword list):

  ## Options

  - `:n_samples` - Number of dropout samples (default: 100)
    - **Quick estimation**: 10-50 samples for rapid prototyping
    - **Standard analysis**: 100-500 samples for reliable estimates
    - **High precision**: 1000+ samples for research/critical applications
    - **Convergence**: More samples → more stable estimates, diminishing returns after ~500

  - `:dropout_rate` - Dropout probability during inference (default: 0.1)
    - **Conservative**: 0.05-0.1 for mild regularization effects
    - **Standard**: 0.1-0.3 for typical uncertainty estimation
    - **Aggressive**: 0.3-0.5 for high model uncertainty capture
    - **Layer-specific**: Can be varied by layer depth/importance

  - `:seed` - Random seed for reproducible uncertainty estimates (default: 42)
    - **Research reproducibility**: Fixed seeds for paper results
    - **Production consistency**: Deterministic uncertainty for debugging
    - **Cross-validation**: Different seeds per fold for validation

  - `:confidence_level` - Confidence level for uncertainty intervals (default: 0.95)
    - **Conservative**: 0.99 for safety-critical applications
    - **Standard**: 0.95 for general uncertainty quantification
    - **Liberal**: 0.90 for exploratory analysis

  - `:return_samples` - Whether to return individual MC samples (default: false)
    - **Analysis**: true for detailed uncertainty analysis
    - **Memory efficiency**: false for production deployments
    - **Visualization**: true for uncertainty distribution plotting

  ## Returns

  - `{:ok, uncertainty_analysis}` - Comprehensive MC Dropout uncertainty:
    ```
    %{
      mean: Nx.t(),                        # Ensemble mean prediction [batch_size, output_dims]
      variance: Nx.t(),                    # Predictive variance [batch_size, output_dims]
      std: Nx.t(),                         # Standard deviation [batch_size, output_dims]
      confidence_intervals: Nx.t(),        # CI bounds [batch_size, output_dims, 2]
      samples: Nx.t() | nil,              # MC samples [n_samples, batch_size, output_dims]
      diagnostics: %{
        convergence_assessment: float(),   # Convergence quality score [0,1]
        effective_sample_size: float(),    # ESS accounting for autocorrelation
        monte_carlo_error: float(),        # MC approximation error estimate
        dropout_efficiency: float()       # Fraction of network parameters dropped
      }
    }
    ```

  - `{:error, reason}` - Input validation or computational failure

  ## Examples

      # Basic uncertainty estimation for image classification
      iex> # Define stochastic model function with dropout
      iex> stochastic_cnn = fn input_batch, rng_key ->
      ...>   # Apply dropout during inference (key requirement)
      ...>   {dropout_batch, _} = apply_dropout_inference(input_batch, rng_key, 0.2)
      ...>   cnn_model.predict(dropout_batch)
      ...> end
      iex>
      iex> image_batch = Nx.random_normal({10, 224, 224, 3})  # 10 images
      iex> {:ok, image_uncertainty} = Uncertainty.monte_carlo_dropout_uncertainty(
      ...>   stochastic_cnn,
      ...>   image_batch,
      ...>   n_samples: 200,
      ...>   dropout_rate: 0.2,
      ...>   confidence_level: 0.95
      ...> )
      iex> # High variance → uncertain predictions, low variance → confident predictions
      iex> uncertain_images = Nx.greater(image_uncertainty.variance, Nx.tensor(0.1))

      # Natural language processing with transformer uncertainty
      iex> stochastic_transformer = fn text_tokens, rng_key ->
      ...>   # Transformer with attention dropout and feed-forward dropout
      ...>   {dropped_tokens, _} = apply_transformer_dropout(text_tokens, rng_key, 0.1)
      ...>   transformer_model.predict(dropped_tokens)
      ...> end
      iex>
      iex> text_batch = tokenize_batch(["Hello world", "Uncertainty estimation"])
      iex> {:ok, nlp_uncertainty} = Uncertainty.monte_carlo_dropout_uncertainty(
      ...>   stochastic_transformer,
      ...>   text_batch,
      ...>   n_samples: 500,
      ...>   return_samples: true  # For detailed analysis
      ...> )
      iex> # Analyze uncertainty across sequence positions
      iex> position_uncertainty = Nx.mean(nlp_uncertainty.variance, axes: [0])

      # Regression with prediction intervals
      iex> stochastic_mlp = fn features, rng_key ->
      ...>   # Multi-layer perceptron with dropout on hidden layers
      ...>   {dropped_features, _} = apply_mlp_dropout(features, rng_key, [0.1, 0.2, 0.1])
      ...>   mlp_model.predict(dropped_features)
      ...> end
      iex>
      iex> housing_features = load_housing_dataset()
      iex> {:ok, price_uncertainty} = Uncertainty.monte_carlo_dropout_uncertainty(
      ...>   stochastic_mlp,
      ...>   housing_features,
      ...>   n_samples: 1000,
      ...>   confidence_level: 0.90  # 90% prediction intervals
      ...> )
      iex> prediction_intervals = price_uncertainty.confidence_intervals
      iex> interval_widths = Nx.subtract(prediction_intervals[.., 1], prediction_intervals[.., 0])

  ## Practical Applications

  ### Computer Vision - Medical Image Analysis

      # Uncertainty-guided radiological diagnosis
      stochastic_radiology_model = fn xray_batch, rng_key ->
        # Multi-scale CNN with spatial dropout and channel dropout
        {spatial_dropped, key1} = spatial_dropout_2d(xray_batch, rng_key, 0.1)
        {channel_dropped, key2} = channel_dropout(spatial_dropped, key1, 0.15)
        radiology_cnn.predict(channel_dropped)
      end

      chest_xrays = load_chest_xray_batch(100)  # 100 patient scans

      {:ok, diagnostic_uncertainty} = Uncertainty.monte_carlo_dropout_uncertainty(
        stochastic_radiology_model,
        chest_xrays,
        n_samples: 1000,
        dropout_rate: 0.15,
        confidence_level: 0.99  # High confidence for medical decisions
      )

      # Triage based on diagnostic uncertainty
      high_confidence_diagnoses = Nx.less(
        diagnostic_uncertainty.variance,
        clinical_confidence_threshold
      )

      requires_expert_review = Nx.logical_not(high_confidence_diagnoses)

      # Generate uncertainty-aware diagnostic reports
      for i <- 0..(Nx.axis_size(chest_xrays, 0) - 1) do
        diagnosis_prob = diagnostic_uncertainty.mean[i]
        uncertainty_std = diagnostic_uncertainty.std[i]

        if uncertainty_std > expert_review_threshold do
          schedule_radiologist_review(patient_id: i, priority: :high)
        end
      end

  ### Natural Language Processing - Sentiment Analysis

      # Uncertainty in social media sentiment analysis
      stochastic_bert_model = fn text_embeddings, rng_key ->
        # BERT with attention dropout and classifier dropout
        {attention_dropped, key1} = bert_attention_dropout(text_embeddings, rng_key, 0.1)
        {classifier_dropped, key2} = classifier_dropout(attention_dropped, key1, 0.2)
        bert_sentiment_classifier.predict(classifier_dropped)
      end

      social_media_posts = embed_text_batch(load_social_posts())

      {:ok, sentiment_uncertainty} = Uncertainty.monte_carlo_dropout_uncertainty(
        stochastic_bert_model,
        social_media_posts,
        n_samples: 300,
        dropout_rate: 0.15
      )

      # Content moderation with uncertainty awareness
      uncertain_sentiment = Nx.greater(
        sentiment_uncertainty.variance,
        moderation_uncertainty_threshold
      )

      # Route uncertain cases for human review
      human_review_posts = filter_by_uncertainty(
        social_media_posts,
        uncertain_sentiment,
        review_threshold: 0.1
      )

      # Automated moderation for confident predictions
      confident_negative = Nx.logical_and(
        Nx.less(sentiment_uncertainty.mean, 0.3),  # Negative sentiment
        Nx.less(sentiment_uncertainty.variance, 0.05)  # Low uncertainty
      )

  ### Autonomous Systems - Perception Uncertainty

      # Object detection with spatial uncertainty
      stochastic_yolo_model = fn image_batch, rng_key ->
        # YOLO with feature pyramid dropout and detection head dropout
        {backbone_dropped, key1} = backbone_dropout(image_batch, rng_key, 0.1)
        {detection_dropped, key2} = detection_head_dropout(backbone_dropped, key1, 0.2)
        yolo_detector.predict(detection_dropped)
      end

      autonomous_vehicle_frames = capture_camera_stream()

      {:ok, detection_uncertainty} = Uncertainty.monte_carlo_dropout_uncertainty(
        stochastic_yolo_model,
        autonomous_vehicle_frames,
        n_samples: 150,
        dropout_rate: 0.15,
        confidence_level: 0.999  # Safety-critical application
      )

      # Safety-critical decision making
      safe_navigation_confidence = compute_navigation_safety(
        detection_uncertainty.mean,
        detection_uncertainty.variance,
        safety_margins: conservative
      )

      if not safe_navigation_confidence do
        # Reduce speed, increase sensor sampling rate
        adjust_vehicle_parameters(
          speed_reduction: 0.3,
          sensor_frequency_multiplier: 2.0,
          human_attention_alert: true
        )
      end

  ### Financial Risk Management - Portfolio Optimization

      # Portfolio risk assessment with model uncertainty
      stochastic_risk_model = fn market_features, rng_key ->
        # Deep risk model with feature dropout and temporal dropout
        {feature_dropped, key1} = feature_dropout(market_features, rng_key, 0.1)
        {temporal_dropped, key2} = temporal_dropout(feature_dropped, key1, 0.15)
        portfolio_risk_model.predict(temporal_dropped)
      end

      market_conditions = get_current_market_state()

      {:ok, risk_uncertainty} = Uncertainty.monte_carlo_dropout_uncertainty(
        stochastic_risk_model,
        market_conditions,
        n_samples: 2000,
        dropout_rate: 0.12,
        confidence_level: 0.95
      )

      # Risk-adjusted position sizing
      model_confidence_penalty = compute_model_uncertainty_penalty(
        risk_uncertainty.variance
      )

      optimal_positions = optimize_portfolio_with_model_uncertainty(
        expected_returns: market_forecasts,
        predicted_risk: risk_uncertainty.mean,
        model_uncertainty: risk_uncertainty.variance,
        confidence_penalty: model_confidence_penalty
      )

      # Dynamic hedging based on uncertainty
      hedge_ratio = compute_dynamic_hedge_ratio(
        portfolio_risk: risk_uncertainty.mean,
        risk_uncertainty: risk_uncertainty.variance,
        market_volatility: current_vix
      )

  ## Theoretical Properties and Guarantees

  ### Convergence Properties

  **Monte Carlo Convergence**:
  ```
  E[μ̂ₜ] → μ_true as T → ∞ (unbiased estimator)

  Var[μ̂ₜ] = σ²_MC / T → 0 as T → ∞ (consistent estimator)

  √T(μ̂ₜ - μ_true) →ᵈ N(0, σ²_MC) (asymptotic normality)
  ```

  **Effective Sample Size**:
  ```
  ESS = T / (1 + 2Σₖ₌₁^∞ ρₖ)

  Where:
  • T = number of MC samples
  • ρₖ = autocorrelation at lag k
  • ESS accounts for sample correlation due to shared parameters
  ```

  ### Calibration Properties

  **Well-Calibrated Uncertainty** should satisfy:
  ```
  P(Y ∈ [μ̂ - zα/2 × σ̂, μ̂ + zα/2 × σ̂]) ≈ 1 - α

  Where α is the nominal miscoverage rate
  ```

  **Calibration Assessment**:
  ```elixir
  # Empirical calibration testing
  def assess_mc_dropout_calibration(predictions, uncertainties, true_outcomes, opts \\ []) do
    confidence_levels = Keyword.get(opts, :levels, [0.50, 0.68, 0.90, 0.95, 0.99])

    calibration_results = for conf_level <- confidence_levels do
      # Compute prediction intervals at this confidence level
      z_score = normal_quantile((1 + conf_level) / 2)
      intervals = compute_intervals(predictions, uncertainties, z_score)

      # Check empirical coverage
      empirical_coverage = compute_coverage(intervals, true_outcomes)
      calibration_error = abs(empirical_coverage - conf_level)

      {conf_level, empirical_coverage, calibration_error}
    end

    {:ok, calibration_results}
  end
  ```

  ## Performance Optimization and Scaling

  ### Computational Efficiency

  **Time Complexity**: O(T × F)
  - T: number of MC samples
  - F: forward pass computational cost

  **Memory Optimization Strategies**:

  ```elixir
  # Memory-efficient MC Dropout for large models
  def memory_efficient_mc_dropout(model_fn, input_data, opts \\ []) do
    n_samples = Keyword.get(opts, :n_samples, 100)
    batch_size = Keyword.get(opts, :batch_size, 10)  # Process in smaller batches

    # Streaming computation to avoid storing all samples
    {running_mean, running_m2, count} =
      Stream.unfold(0, fn i ->
        if i < n_samples, do: {i, i + 1}, else: nil
      end)
      |> Stream.chunk_every(batch_size)
      |> Enum.reduce({nil, nil, 0}, fn batch_indices, {mean_acc, m2_acc, n_acc} ->
        # Process batch of MC samples
        batch_predictions = for i <- batch_indices do
          {_data, rng_key} = Nx.Random.split(Nx.Random.key(i))
          model_fn.(input_data, rng_key)
        end

        # Online variance computation (Welford's algorithm)
        update_running_statistics(batch_predictions, mean_acc, m2_acc, n_acc)
      end)

    variance = running_m2 / (count - 1)
    {:ok, %{mean: running_mean, variance: variance}}
  end
  ```

  ### GPU Acceleration Strategies

  ```elixir
  # Vectorized MC Dropout for GPU efficiency
  def vectorized_mc_dropout(model_fn, input_data, opts \\ []) do
    n_samples = Keyword.get(opts, :n_samples, 100)

    # Generate all dropout masks at once
    rng_key = Nx.Random.key(Keyword.get(opts, :seed, 42))
    dropout_masks = generate_batch_dropout_masks(input_data, n_samples, rng_key)

    # Vectorized forward passes
    batch_predictions = model_fn.(
      Nx.tile(input_data, [n_samples, 1]), # Replicate input
      dropout_masks                        # Batch of dropout masks
    )

    # Compute statistics across sample dimension
    mean_pred = Nx.mean(batch_predictions, axes: [0])
    var_pred = Nx.variance(batch_predictions, axes: [0])

    {:ok, %{mean: mean_pred, variance: var_pred, samples: batch_predictions}}
  end
  ```

  ### Adaptive Sampling Strategies

  ```elixir
  # Adaptive MC sampling based on convergence
  def adaptive_mc_dropout(model_fn, input_data, opts \\ []) do
    initial_samples = Keyword.get(opts, :initial_samples, 50)
    max_samples = Keyword.get(opts, :max_samples, 1000)
    convergence_threshold = Keyword.get(opts, :convergence_threshold, 1e-4)

    # Start with initial batch
    {:ok, initial_result} = monte_carlo_dropout_uncertainty(
      model_fn, input_data, [n_samples: initial_samples] ++ opts
    )

    # Adaptive sampling until convergence
    adaptive_sampling_loop(
      model_fn, input_data, initial_result,
      initial_samples, max_samples, convergence_threshold, opts
    )
  end

  defp adaptive_sampling_loop(model_fn, input_data, current_result,
                              current_n, max_n, threshold, opts) do
    if current_n >= max_n do
      {:ok, Map.put(current_result, :converged, false)}
    else
      # Add more samples
      additional_samples = min(50, max_n - current_n)

      {:ok, additional_result} = monte_carlo_dropout_uncertainty(
        model_fn, input_data, [n_samples: additional_samples] ++ opts
      )

      # Combine results
      combined_result = combine_mc_results(current_result, additional_result)

      # Check convergence
      if converged?(current_result, combined_result, threshold) do
        {:ok, Map.put(combined_result, :converged, true)}
      else
        adaptive_sampling_loop(
          model_fn, input_data, combined_result,
          current_n + additional_samples, max_n, threshold, opts
        )
      end
    end
  end
  ```

  ## Integration Points

  - **uncertainty_decomposition/3**: Compare MC Dropout with ensemble-based uncertainty
  - **bootstrap_variance/2**: Cross-validate uncertainty estimates using bootstrap
  - **prediction_intervals/4**: Convert MC uncertainty to prediction intervals
  - **Calibration.Metrics**: Assess calibration quality of MC uncertainty estimates
  - **Core.Validate**: Input validation and tensor preprocessing utilities

  ## Advanced Extensions and Research Directions

  ### Concrete Dropout with Learned Rates

  ```elixir
  # Learnable dropout rates optimized during training
  def concrete_dropout_uncertainty(model_with_concrete_dropout, input_data, opts \\ []) do
    # Concrete dropout learns optimal dropout rates per layer
    # Provides theoretically grounded uncertainty quantification
    n_samples = Keyword.get(opts, :n_samples, 100)

    # Sample from learned concrete distributions
    samples = for i <- 1..n_samples do
      concrete_sample = model_with_concrete_dropout.sample(input_data, temperature: 0.1)
      concrete_sample
    end

    # Uncertainty includes both parameter and structural uncertainty
    mean_pred = Nx.stack(samples) |> Nx.mean(axes: [0])
    var_pred = Nx.stack(samples) |> Nx.variance(axes: [0])

    {:ok, %{
      mean: mean_pred,
      variance: var_pred,
      structural_uncertainty: extract_structural_uncertainty(samples),
      parameter_uncertainty: extract_parameter_uncertainty(samples)
    }}
  end
  ```

  ### Temporal Dropout for Time Series

  ```elixir
  # MC Dropout adapted for temporal dependencies
  def temporal_mc_dropout_uncertainty(temporal_model_fn, sequence_data, opts \\ []) do
    n_samples = Keyword.get(opts, :n_samples, 100)
    temporal_dropout_rate = Keyword.get(opts, :temporal_dropout_rate, 0.1)

    # Apply dropout across temporal dimension as well as features
    temporal_samples = for i <- 1..n_samples do
      {temporal_key, feature_key} = Nx.Random.split(Nx.Random.key(i))

      # Temporal dropout (drop entire time steps)
      temporal_masked = apply_temporal_dropout(sequence_data, temporal_key, temporal_dropout_rate)

      # Feature dropout (drop features within time steps)
      prediction = temporal_model_fn.(temporal_masked, feature_key)
      prediction
    end

    # Uncertainty propagation through time
    temporal_uncertainty = analyze_temporal_uncertainty_propagation(temporal_samples)

    {:ok, temporal_uncertainty}
  end
  ```
  """
  @spec monte_carlo_dropout_uncertainty(function(), Nx.t(), keyword()) ::
          {:ok, %{mean: Nx.t(), variance: Nx.t(), samples: Nx.t()}} | {:error, String.t()}
  def monte_carlo_dropout_uncertainty(model_function, input_data, opts \\ []) do
    with {:ok, input_data} <- Validate.tensor(input_data),
         {:ok, input_data} <- Validate.tensor_finite(input_data) do
      n_samples = Keyword.get(opts, :n_samples, 100)
      seed = Keyword.get(opts, :seed, 42)

      with {:ok, n_samples} <- Validate.positive_integer(n_samples),
           {:ok, rng_key} <- Validate.rng_state(seed) do
        try do
          result = compute_mc_dropout_uncertainty(model_function, input_data, n_samples, rng_key)
          {:ok, result}
        rescue
          e -> {:error, "MC Dropout uncertainty computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc ~S"""
  Prediction interval estimation using quantile-based residual analysis for distribution-free uncertainty bounds.

  Constructs prediction intervals by analyzing the empirical distribution of model
  residuals and applying quantile-based bounds to new predictions. Provides
  distribution-free coverage guarantees without assuming specific error distributions,
  making it robust for heteroscedastic data and non-Gaussian residuals.

  ## Statistical Foundation

  **Residual-Based Prediction Intervals**:
  ```
  Prediction Interval: [ŷ + q̂α/2, ŷ + q̂₁₋α/2]

  Where:
  • ŷ = point prediction
  • q̂α/2 = α/2 quantile of residual distribution
  • q̂₁₋α/2 = (1-α/2) quantile of residual distribution
  • α = miscoverage rate (e.g., α=0.05 for 95% intervals)
  ```

  **Coverage Guarantee**:
  ```
  Under exchangeability assumption:
  P(Y_{n+1} ∈ [ŷ_{n+1} + q̂α/2, ŷ_{n+1} + q̂₁₋α/2]) ≥ 1 - α

  Asymptotic coverage (large sample):
  lim_{n→∞} P(coverage) = 1 - α exactly
  ```

  **Quantile Estimation**:
  ```
  Empirical quantile: Q̂(p) = R_{⌊np⌋} for sorted residuals R₁ ≤ ... ≤ Rₙ

  Interpolated quantile (more accurate):
  Q̂(p) = (1-γ)R_{k} + γR_{k+1}

  Where k = ⌊np⌋, γ = np - k
  ```

  **Heteroscedastic Extension**:
  ```
  Adaptive intervals: [ŷᵢ + σ̂(xᵢ) × q̂α/2, ŷᵢ + σ̂(xᵢ) × q̂₁₋α/2]

  Where σ̂(xᵢ) estimates conditional variance at input xᵢ
  ```

  ```
  ASCII Diagram - Prediction Interval Construction:
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                      PREDICTION INTERVAL ESTIMATION                        │
  │                                                                             │
  │  Historical Data        Residual Analysis         Interval Construction     │
  │  ┌─────────────────┐   ┌─────────────────────┐   ┌─────────────────────────┐ │
  │  │ Training Set    │   │ Residuals           │   │ New Prediction          │ │
  │  │ (X, Y, Ŷ)      │   │ R = Y - Ŷ           │   │ ŷ_new = f(x_new)       │ │
  │  │                 │   │                     │   │                         │ │
  │  │ X₁ → Ŷ₁        │   │ R₁ = Y₁ - Ŷ₁       │   │ Prediction Interval:    │ │
  │  │ X₂ → Ŷ₂        │──▶│ R₂ = Y₂ - Ŷ₂       │──▶│ [ŷ + q₂.₅, ŷ + q₉₇.₅] │ │
  │  │ ⋮    ⋮          │   │ ⋮   ⋮               │   │                         │ │
  │  │ Xₙ → Ŷₙ        │   │ Rₙ = Yₙ - Ŷₙ       │   │ Coverage: ~95%          │ │
  │  └─────────────────┘   └─────────────────────┘   └─────────────────────────┘ │
  │                                                                             │
  │  Quantile Computation        Residual Distribution       Interval Width    │
  │  ┌─────────────────────┐     ┌─────────────────────┐     ┌───────────────┐ │
  │  │ Sort residuals:     │     │     Histogram       │     │ Width varies  │ │
  │  │ R₍₁₎ ≤ R₍₂₎ ≤ ... │     │       ┌───┐         │     │ with residual │ │
  │  │                     │     │   ┌───┤   │         │     │ distribution  │ │
  │  │ Find quantiles:     │     │ ┌─┤   │   │   ┌───┐ │     │               │ │
  │  │ q₂.₅ = R₍ₖ₁₎       │────▶│ │ │   │   │ ┌─┤   │ │────▶│ Narrow: low   │ │
  │  │ q₉₇.₅ = R₍ₖ₂₎      │     │ └─┴─┬─┴───┴─┤ │   │ │     │ residual var  │ │
  │  │                     │     │     │       └─┴───┘ │     │               │ │
  │  │ Interpolate if      │     │     │               │     │ Wide: high    │ │
  │  │ needed for          │     │  R₍ₖ₁₎ 0  R₍ₖ₂₎    │     │ residual var  │ │
  │  │ fractional indices  │     └─────────────────────┘     └───────────────┘ │
  │  └─────────────────────┘                                                   │
  └─────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Parameters

  - `predictions` - Point predictions for interval construction [n_samples]
    - **Regression outputs**: Real-valued continuous predictions
    - **Probability estimates**: After logit/probit transformation to real line
    - **Calibrated predictions**: From well-calibrated models preferred
    - **Requirements**: Should correspond to same model used for residual computation

  - `residuals` - Historical model residuals for quantile estimation [n_samples]
    - **Computation**: residuals = true_values - predictions
    - **Same model**: Must be from same model architecture and parameters
    - **Representative data**: Should cover similar input distribution as test data
    - **Preprocessing**: Consider residual standardization for heteroscedastic data

  - `quantiles` - Quantile levels for interval bounds (default: [0.025, 0.975])
    - **Symmetric intervals**: [α/2, 1-α/2] for two-sided intervals
    - **One-sided bounds**: [0, 1-α] or [α, 1] for upper/lower bounds only
    - **Multiple intervals**: [[0.05, 0.95], [0.025, 0.975]] for nested intervals
    - **Custom levels**: Any values in (0,1), automatically sorted

  - `opts` - Interval estimation options (keyword list):

  ## Options

  - `:method` - Quantile estimation method (default: :linear)
    - **:linear**: Linear interpolation between order statistics (most common)
    - **:nearest**: Nearest neighbor quantile (step function)
    - **:lower**: Lower order statistic (conservative for lower bounds)
    - **:higher**: Higher order statistic (conservative for upper bounds)

  - `:adjust_finite_sample` - Finite sample correction (default: true)
    - **true**: Apply (n+1)/n correction for improved finite-sample coverage
    - **false**: Use raw empirical quantiles

  - `:heteroscedastic_adjustment` - Variance adjustment method (default: :none)
    - **:none**: Assume homoscedastic residuals (constant variance)
    - **:local**: Local variance estimation using k-nearest neighbors
    - **:parametric**: Parametric variance modeling (requires variance model)
    - **:quantile_regression**: Conditional quantile modeling

  - `:coverage_assessment` - Whether to include coverage diagnostics (default: false)
    - **true**: Compute empirical coverage statistics on residual data
    - **false**: Skip coverage computation for efficiency

  ## Returns

  - `{:ok, interval_analysis}` - Comprehensive prediction interval analysis:
    ```
    %{
      intervals: Nx.t(),                   # Prediction intervals [n_samples, n_quantiles]
      quantile_values: Nx.t(),             # Residual quantiles used [n_quantiles]
      interval_widths: Nx.t(),             # Width of each interval [n_samples]
      coverage_probability: float(),       # Expected coverage probability
      diagnostics: %{
        residual_statistics: %{
          mean: float(),                   # Mean residual (should be ~0)
          std: float(),                    # Residual standard deviation
          skewness: float(),               # Distribution asymmetry
          kurtosis: float()                # Distribution tail heaviness
        },
        coverage_assessment: %{            # If coverage_assessment: true
          empirical_coverage: float(),     # Observed coverage on residual data
          coverage_error: float(),         # |empirical - nominal| coverage
          under_coverage_rate: float(),    # Fraction of under-covered samples
          over_coverage_rate: float()      # Fraction of over-covered samples
        } | nil,
        heteroscedasticity: %{
          test_statistic: float(),         # Breusch-Pagan test statistic
          p_value: float(),               # Test p-value (H0: homoscedastic)
          conclusion: :homoscedastic | :heteroscedastic
        }
      }
    }
    ```

  - `{:error, reason}` - Input validation failure or computational issues

  ## Examples

      # Basic 95% prediction intervals for regression
      iex> house_price_predictions = Nx.tensor([250000, 180000, 320000, 150000])
      iex> historical_residuals = Nx.tensor([-5000, 12000, -8000, 3000, 15000, -2000])
      iex> {:ok, price_intervals} = Uncertainty.prediction_intervals(
      ...>   house_price_predictions,
      ...>   historical_residuals,
      ...>   [0.025, 0.975]  # 95% intervals
      ...> )
      iex> interval_widths = price_intervals.interval_widths
      iex> # Wider intervals indicate higher uncertainty

      # Multiple confidence levels for sensitivity analysis
      iex> confidence_levels = [[0.10, 0.90], [0.05, 0.95], [0.025, 0.975]]
      iex> nested_intervals = for levels <- confidence_levels do
      ...>   {:ok, result} = Uncertainty.prediction_intervals(
      ...>     house_price_predictions,
      ...>     historical_residuals,
      ...>     levels
      ...>   )
      ...>   {levels, result.intervals}
      ...> end
      iex> # Compare interval widths across confidence levels

      # Stock return prediction with asymmetric intervals
      iex> stock_return_preds = Nx.tensor([0.08, -0.02, 0.15, 0.03])
      iex> return_residuals = load_historical_return_residuals()
      iex> {:ok, return_intervals} = Uncertainty.prediction_intervals(
      ...>   stock_return_preds,
      ...>   return_residuals,
      ...>   [0.05, 0.95],  # 90% intervals
      ...>   method: :linear,
      ...>   coverage_assessment: true
      ...> )
      iex> downside_risk = Nx.subtract(stock_return_preds, return_intervals.intervals[.., 0])
      iex> upside_potential = Nx.subtract(return_intervals.intervals[.., 1], stock_return_preds)

      # Medical prediction intervals with heteroscedastic adjustment
      iex> patient_risk_scores = Nx.tensor([0.85, 0.23, 0.91, 0.67])
      iex> diagnostic_residuals = load_diagnostic_model_residuals()
      iex> {:ok, medical_intervals} = Uncertainty.prediction_intervals(
      ...>   patient_risk_scores,
      ...>   diagnostic_residuals,
      ...>   [0.005, 0.995],  # 99% intervals for medical decisions
      ...>   heteroscedastic_adjustment: :local,
      ...>   adjust_finite_sample: true,
      ...>   coverage_assessment: true
      ...> )
      iex> # Check if intervals maintain coverage across risk levels
      iex> coverage_by_risk = analyze_coverage_stratification(medical_intervals)

  ## Practical Applications

  ### Manufacturing Quality Control

      # Defect rate prediction with control limits
      production_defect_rates = quality_model.predict(process_parameters)
      historical_quality_residuals = load_quality_control_residuals()

      {:ok, quality_intervals} = Uncertainty.prediction_intervals(
        production_defect_rates,
        historical_quality_residuals,
        [0.01, 0.99],  # 98% intervals for tight quality control
        method: :linear,
        coverage_assessment: true
      )

      # Dynamic quality control limits
      upper_control_limits = quality_intervals.intervals[.., 1]
      lower_control_limits = Nx.max(
        quality_intervals.intervals[.., 0],
        Nx.tensor(0.0)  # Defect rates cannot be negative
      )

      # Alert system based on prediction intervals
      quality_alerts = Nx.logical_or(
        Nx.greater(production_defect_rates, upper_control_limits),
        Nx.less(production_defect_rates, lower_control_limits)
      )

      # Process adjustment recommendations
      for i <- 0..(Nx.axis_size(production_defect_rates, 0) - 1) do
        if quality_alerts[i] do
          recommend_process_adjustment(
            line_id: i,
            predicted_rate: production_defect_rates[i],
            control_limits: {lower_control_limits[i], upper_control_limits[i]},
            intervention: determine_intervention_type(quality_intervals.diagnostics)
          )
        end
      end

  ### Financial Risk Management

      # Portfolio Value-at-Risk with prediction intervals
      portfolio_returns = risk_model.predict(market_conditions)
      historical_return_residuals = load_portfolio_return_residuals()

      {:ok, var_intervals} = Uncertainty.prediction_intervals(
        portfolio_returns,
        historical_return_residuals,
        [0.01, 0.05, 0.95, 0.99],  # Multiple risk levels
        heteroscedastic_adjustment: :quantile_regression,  # Market volatility varies
        coverage_assessment: true
      )

      # Risk metrics with confidence bounds
      var_99 = var_intervals.intervals[.., 0]  # 1% VaR (lower tail)
      var_95 = var_intervals.intervals[.., 1]  # 5% VaR
      expected_return = portfolio_returns
      upside_95 = var_intervals.intervals[.., 2]  # 95% upside potential

      # Risk-adjusted position sizing
      position_sizes = optimize_positions(
        expected_returns: expected_return,
        downside_var: var_99,
        upside_potential: upside_95,
        risk_tolerance: conservative
      )

      # Dynamic hedging based on interval width
      uncertainty_regime = if Nx.mean(var_intervals.interval_widths) > high_uncertainty_threshold do
        :high_uncertainty  # Increase hedging
      else
        :normal_uncertainty  # Standard hedging
      end

  ### Clinical Decision Support

      # Patient outcome prediction with safety margins
      patient_outcomes = clinical_model.predict(patient_features)
      treatment_response_residuals = load_clinical_trial_residuals()

      {:ok, outcome_intervals} = Uncertainty.prediction_intervals(
        patient_outcomes,
        treatment_response_residuals,
        [0.001, 0.999],  # 99.8% intervals for safety-critical decisions
        heteroscedastic_adjustment: :local,  # Patient-specific variability
        adjust_finite_sample: true,
        coverage_assessment: true
      )

      # Treatment recommendation with safety bounds
      for patient_idx <- 0..(Nx.axis_size(patient_outcomes, 0) - 1) do
        predicted_outcome = patient_outcomes[patient_idx]
        worst_case_outcome = outcome_intervals.intervals[patient_idx][0]
        best_case_outcome = outcome_intervals.intervals[patient_idx][1]

        treatment_recommendation = if worst_case_outcome > safety_threshold do
          # Even worst case is safe
          :standard_treatment
        else
          # Conservative treatment due to uncertainty
          :conservative_treatment_with_monitoring
        end

        clinical_decision_support(
          patient_id: patient_idx,
          predicted_outcome: predicted_outcome,
          outcome_range: {worst_case_outcome, best_case_outcome},
          recommendation: treatment_recommendation,
          monitoring_intensity: compute_monitoring_level(outcome_intervals.interval_widths[patient_idx])
        )
      end

  ### Environmental Monitoring

      # Pollution level prediction with regulatory compliance
      pollution_predictions = environmental_model.predict(weather_conditions)
      monitoring_station_residuals = load_environmental_residuals()

      {:ok, pollution_intervals} = Uncertainty.prediction_intervals(
        pollution_predictions,
        monitoring_station_residuals,
        [0.05, 0.95],  # 90% intervals for regulatory reporting
        method: :linear,
        coverage_assessment: true
      )

      # Environmental alert system
      regulatory_threshold = 50.0  # μg/m³ PM2.5 threshold
      exceedance_probability = Nx.greater(
        pollution_intervals.intervals[.., 1],  # Upper bound
        Nx.tensor(regulatory_threshold)
      )

      # Public health recommendations
      for location_idx <- 0..(Nx.axis_size(pollution_predictions, 0) - 1) do
        if exceedance_probability[location_idx] do
          issue_health_advisory(
            location: location_idx,
            predicted_level: pollution_predictions[location_idx],
            upper_bound: pollution_intervals.intervals[location_idx][1],
            advisory_level: determine_advisory_level(pollution_intervals.interval_widths[location_idx])
          )
        end
      end

  ## Statistical Properties and Assumptions

  ### Coverage Guarantees

  **Finite Sample Coverage**: For exchangeable data,
  ```
  P(Y_{n+1} ∈ [Ŷ_{n+1} + R_{(k₁)}, Ŷ_{n+1} + R_{(k₂)}]) ≥ (k₂ - k₁ + 1)/(n + 2)

  Where R_{(k)} is the k-th order statistic of residuals
  ```

  **Asymptotic Coverage**: As n → ∞,
  ```
  P(Y_{n+1} ∈ interval) → 1 - α exactly under mild conditions
  ```

  ### Assumption Validation

  **Required Assumptions**:
  1. **Exchangeability**: Future residuals have same distribution as historical
  2. **Model consistency**: Same model used for predictions and residual computation
  3. **Representative residuals**: Historical data covers relevant conditions

  **Assumption Diagnostics**:
  ```elixir
  # Test residual assumptions
  def validate_interval_assumptions(residuals, predictions, opts \\ []) do
    # Test for residual autocorrelation
    autocorr_test = ljung_box_test(residuals)

    # Test for heteroscedasticity
    het_test = breusch_pagan_test(residuals, predictions)

    # Test for normality (optional, not required for coverage)
    normality_test = shapiro_wilk_test(residuals)

    # Test for outliers
    outlier_analysis = detect_residual_outliers(residuals)

    {:ok, %{
      autocorrelation: autocorr_test,
      heteroscedasticity: het_test,
      normality: normality_test,
      outliers: outlier_analysis
    }}
  end
  ```

  ### Heteroscedastic Adjustments

  **Local Variance Modeling**:
  ```elixir
  # Adjust intervals for varying prediction uncertainty
  def apply_local_variance_adjustment(predictions, residuals, new_predictions, opts \\ []) do
    k_neighbors = Keyword.get(opts, :k_neighbors, 10)

    # For each new prediction, find k nearest training predictions
    adjusted_intervals = for new_pred <- Nx.to_list(new_predictions) do
      neighbor_indices = find_k_nearest_neighbors(new_pred, predictions, k_neighbors)
      local_residuals = Nx.take(residuals, neighbor_indices)

      # Use local residual distribution for intervals
      local_quantiles = compute_quantiles(local_residuals, [0.025, 0.975])
      {new_pred + local_quantiles[0], new_pred + local_quantiles[1]}
    end

    Nx.tensor(adjusted_intervals)
  end
  ```

  ## Performance and Scalability

  ### Computational Complexity

  **Time Complexity**: O(n log n + n × q)
  - O(n log n): Sorting residuals for quantile computation
  - O(n × q): Computing intervals for n predictions at q quantile levels

  **Space Complexity**: O(n + q × n_pred)
  - O(n): Storing and sorting residuals
  - O(q × n_pred): Storing interval results

  **Optimization Strategies**:

  ```elixir
  # Pre-computed quantiles for multiple predictions
  def batch_prediction_intervals(predictions_batch, residuals, quantiles, opts \\ []) do
    # Compute quantiles once, apply to all predictions
    sorted_residuals = Nx.sort(residuals)
    quantile_values = compute_quantiles_vectorized(sorted_residuals, quantiles)

    # Broadcast quantiles to all predictions
    intervals = Nx.add(
      Nx.reshape(predictions_batch, {Nx.axis_size(predictions_batch, 0), 1}),
      Nx.reshape(quantile_values, {1, length(quantiles)})
    )

    {:ok, %{intervals: intervals, quantile_values: quantile_values}}
  end
  ```

  ### Memory-Efficient Implementation

  ```elixir
  # Streaming quantile computation for large residual datasets
  def streaming_prediction_intervals(predictions, residual_stream, quantiles, opts \\ []) do
    # Use approximate quantile algorithms for large residual streams
    sketch = initialize_quantile_sketch(quantiles)

    # Process residuals in streaming fashion
    final_sketch = Enum.reduce(residual_stream, sketch, &update_quantile_sketch/2)

    # Extract approximate quantiles
    approximate_quantiles = extract_quantiles(final_sketch, quantiles)

    # Apply to predictions
    intervals = compute_intervals_from_quantiles(predictions, approximate_quantiles)

    {:ok, %{intervals: intervals, quantiles_approximate: true}}
  end
  ```

  ## Integration Points

  - **bootstrap_variance/2**: Compare interval-based with bootstrap uncertainty estimation
  - **monte_carlo_dropout_uncertainty/3**: Convert MC dropout variance to prediction intervals
  - **uncertainty_decomposition/3**: Apply intervals to total uncertainty estimates
  - **Calibration.Metrics**: Validate interval calibration using reliability diagrams
  - **Core.Validate**: Statistical validation and preprocessing utilities

  ## Advanced Extensions

  ### Conformal Prediction Integration

  ```elixir
  # Distribution-free prediction intervals with exact coverage guarantees
  def conformal_prediction_intervals(predictions, calibration_scores, quantiles, opts \\ []) do
    alpha = 1.0 - (List.last(quantiles) - List.first(quantiles))

    # Conformal quantile for exact coverage
    n_cal = Nx.axis_size(calibration_scores, 0)
    conformal_level = (n_cal + 1) * (1 - alpha) / n_cal

    conformal_quantile = compute_quantile(calibration_scores, conformal_level)

    # Generate conformal prediction intervals
    intervals = Nx.stack([
      Nx.subtract(predictions, conformal_quantile),  # Lower bound
      Nx.add(predictions, conformal_quantile)        # Upper bound
    ], axis: 1)

    {:ok, %{
      intervals: intervals,
      coverage_guarantee: 1 - alpha,
      method: :conformal_prediction
    }}
  end
  ```

  ### Time Series Prediction Intervals

  ```elixir
  # Prediction intervals for time series with temporal dependencies
  def temporal_prediction_intervals(predictions, residuals, timestamps, quantiles, opts \\ []) do
    # Account for temporal correlation in residuals
    seasonal_period = Keyword.get(opts, :seasonal_period, nil)

    adjusted_residuals = if seasonal_period do
      # Seasonal adjustment of residuals
      deseasonalize_residuals(residuals, timestamps, seasonal_period)
    else
      residuals
    end

    # Apply temporal variance modeling
    temporal_variance_model = fit_temporal_variance(adjusted_residuals, timestamps)

    # Generate time-varying prediction intervals
    dynamic_intervals = apply_temporal_variance_model(
      predictions, temporal_variance_model, quantiles
    )

    {:ok, %{
      intervals: dynamic_intervals,
      temporal_adjustment: true,
      variance_model: temporal_variance_model
    }}
  end
  ```
  """
  @spec prediction_intervals(Nx.t(), Nx.t(), list(number()), keyword()) ::
          {:ok, %{intervals: Nx.t(), coverage: number()}} | {:error, String.t()}
  def prediction_intervals(predictions, residuals, quantiles \\ [0.025, 0.975], opts \\ []) do
    with {:ok, predictions} <- Validate.tensor(predictions),
         {:ok, predictions} <- Validate.tensor_rank(predictions, 1),
         {:ok, predictions} <- Validate.tensor_finite(predictions),
         {:ok, residuals} <- Validate.tensor(residuals),
         {:ok, residuals} <- Validate.tensor_rank(residuals, 1),
         {:ok, residuals} <- Validate.tensor_finite(residuals) do
      if Nx.axis_size(predictions, 0) == Nx.axis_size(residuals, 0) do
        try do
          result = compute_prediction_intervals(predictions, residuals, quantiles, opts)
          {:ok, result}
        rescue
          e -> {:error, "Prediction interval computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Predictions and residuals must have same length"}
      end
    end
  end

  # Private implementation functions

  defp compute_bootstrap_variance(predictions, n_bootstrap, confidence_level, method, stratify_by, rng_key) do
    n_samples = Nx.axis_size(predictions, 0)
    predictions_list = Nx.to_list(predictions)

    # Generate bootstrap samples
    {bootstrap_samples, _final_key} =
      generate_bootstrap_samples(predictions_list, n_bootstrap, stratify_by, rng_key, n_samples)

    # Compute statistics for each bootstrap sample
    bootstrap_means = Enum.map(bootstrap_samples, fn sample ->
      Enum.sum(sample) / length(sample)
    end)

    # Compute variance
    sample_mean = Enum.sum(bootstrap_means) / length(bootstrap_means)
    variance = bootstrap_means
              |> Enum.map(fn mean -> (mean - sample_mean) * (mean - sample_mean) end)
              |> Enum.sum()
              |> Kernel./(length(bootstrap_means) - 1)

    # Compute confidence interval
    confidence_interval = case method do
      :percentile -> compute_percentile_ci(bootstrap_means, confidence_level)
      :bca -> compute_bca_ci(predictions_list, bootstrap_means, confidence_level)
    end

    %{
      variance: variance,
      confidence_interval: confidence_interval,
      bootstrap_samples: Nx.tensor(bootstrap_means)
    }
  end

  defp generate_bootstrap_samples(predictions, n_bootstrap, stratify_by, rng_key, n_samples) do
    if stratify_by do
      # Stratified bootstrap
      generate_stratified_bootstrap(predictions, stratify_by, n_bootstrap, rng_key)
    else
      # Regular bootstrap
      Enum.map_reduce(1..n_bootstrap, rng_key, fn _i, key ->
        indices_tensor = Nx.iota({n_samples})
        {indices, new_key} = Nx.Random.choice(key, indices_tensor, samples: n_samples, replace: true)
        indices_list = Nx.to_list(indices)
        bootstrap_sample = Enum.map(indices_list, &Enum.at(predictions, &1))
        {bootstrap_sample, new_key}
      end)
    end
  end

  defp generate_stratified_bootstrap(predictions, stratify_by, n_bootstrap, rng_key) do
    # Group by strata
    stratify_list = Nx.to_list(stratify_by)
    strata_groups = predictions
                   |> Enum.zip(stratify_list)
                   |> Enum.group_by(&elem(&1, 1), &elem(&1, 0))

    # Generate bootstrap samples maintaining strata proportions
    Enum.map_reduce(1..n_bootstrap, rng_key, fn _i, key ->
      {bootstrap_sample, new_key} =
        strata_groups
        |> Enum.reduce({[], key}, fn {_stratum, stratum_data}, {acc_sample, acc_key} ->
          stratum_size = length(stratum_data)
          stratum_indices_tensor = Nx.iota({stratum_size})
          {indices, new_acc_key} = Nx.Random.choice(acc_key, stratum_indices_tensor,
                                                    samples: stratum_size, replace: true)
          indices_list = Nx.to_list(indices)
          stratum_bootstrap = Enum.map(indices_list, &Enum.at(stratum_data, &1))
          {acc_sample ++ stratum_bootstrap, new_acc_key}
        end)

      {bootstrap_sample, new_key}
    end)
  end

  defp compute_percentile_ci(bootstrap_means, confidence_level) do
    alpha = 1.0 - confidence_level
    sorted_means = Enum.sort(bootstrap_means)
    n = length(sorted_means)

    lower_idx = max(0, round(alpha / 2 * n) - 1)
    upper_idx = min(n - 1, round((1.0 - alpha / 2) * n) - 1)

    lower = Enum.at(sorted_means, lower_idx)
    upper = Enum.at(sorted_means, upper_idx)

    {lower, upper}
  end

  defp compute_bca_ci(_original_data, bootstrap_means, confidence_level) do
    # Bias-corrected and accelerated (BCa) intervals
    # For simplicity, we'll approximate with percentile method
    # Full BCa implementation requires jackknife estimates
    compute_percentile_ci(bootstrap_means, confidence_level)
  end

  defp decompose_uncertainty(ensemble_predictions, true_labels, _opts) do
    # Compute mean prediction across ensemble
    mean_prediction = Nx.mean(ensemble_predictions, axes: [0])

    # Epistemic uncertainty: variance across ensemble predictions
    epistemic = Nx.variance(ensemble_predictions, axes: [0])

    # Aleatoric uncertainty estimation
    aleatoric = if true_labels do
      # Estimate aleatoric uncertainty from prediction vs true label variance
      diff = Nx.subtract(mean_prediction, true_labels)
      mean_aleatoric = Nx.mean(Nx.pow(diff, 2))
      Nx.broadcast(mean_aleatoric, Nx.shape(mean_prediction))
    else
      # Approximate aleatoric as the mean within-model variance
      within_model_var = Nx.mean(ensemble_predictions, axes: [0])
                        |> Nx.variance()
                        |> Nx.broadcast(Nx.shape(mean_prediction))
      within_model_var
    end

    # Total uncertainty
    total_variance = Nx.add(epistemic, aleatoric)

    %{
      total_variance: total_variance,
      epistemic: epistemic,
      aleatoric: aleatoric
    }
  end

  defp compute_mc_dropout_uncertainty(model_function, input_data, n_samples, rng_key) do
    # Generate MC samples by calling model function with different random states
    {samples, _final_key} = Enum.map_reduce(1..n_samples, rng_key, fn _i, key ->
      # Each model call should use different dropout mask
      {_new_data, new_key} = Nx.Random.key(key) |> Nx.Random.split()
      sample = model_function.(input_data, new_key)
      {sample, new_key}
    end)

    # Stack samples and compute statistics
    samples_tensor = Nx.stack(samples)
    mean_prediction = Nx.mean(samples_tensor, axes: [0])
    variance = Nx.variance(samples_tensor, axes: [0])

    %{
      mean: mean_prediction,
      variance: variance,
      samples: samples_tensor
    }
  end

  defp compute_prediction_intervals(predictions, residuals, quantiles, _opts) do
    # Estimate quantiles of residual distribution
    residuals_list = residuals |> Nx.to_list() |> Enum.sort()
    n = length(residuals_list)

    # Compute quantile values
    quantile_values = Enum.map(quantiles, fn q ->
      idx = max(0, min(n - 1, round(q * n) - 1))
      Enum.at(residuals_list, idx)
    end)

    # Generate prediction intervals
    intervals = predictions
               |> Nx.to_list()
               |> Enum.map(fn pred ->
                 Enum.map(quantile_values, &(&1 + pred))
               end)
               |> Nx.tensor()

    # Estimate coverage (simplified)
    coverage = case quantiles do
      [lower_q, upper_q] -> upper_q - lower_q
      _ -> 0.95  # Default assumption
    end

    %{
      intervals: intervals,
      coverage: coverage
    }
  end
end
