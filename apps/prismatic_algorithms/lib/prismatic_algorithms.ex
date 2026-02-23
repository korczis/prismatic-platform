defmodule PrismaticAlgorithms do
  @moduledoc """
  Prismatic Algorithms - Pure Functional Decision Algorithms

  A collection of deterministic, referentially transparent algorithms for:

  - Data preprocessing and normalization
  - Dimensionality reduction
  - Model calibration and uncertainty quantification
  - Sensitivity analysis and attribution
  - Counterfactual generation
  - Drift detection and integrity monitoring
  - Multi-criteria decision aggregation

  ## Design Philosophy

  All algorithms in this library follow lambda-calculus-like principles:

  - **Pure Functions**: Input → Output, no side effects
  - **Deterministic**: Same input always produces same output
  - **Referential Transparency**: Functions can be replaced with their output
  - **Explicit State**: No global state, all inputs/outputs explicit
  - **No I/O**: No database, network, or file operations
  - **Type Safety**: Comprehensive typespecs and validation

  ## Backend Support

  Algorithms use Nx tensors as the primary numerical substrate, with optional
  EXLA compilation for performance-critical operations.

  ## Usage

      # Preprocessing
      {:ok, normalized} = PrismaticAlgorithms.Preprocessing.normalize(data, :zscore)

      # Calibration
      {:ok, calibrated} = PrismaticAlgorithms.Calibration.platt_scaling(scores, labels)

      # Uncertainty
      {:ok, variance} = PrismaticAlgorithms.Uncertainty.bootstrap_variance(predictions)

      # Attribution
      {:ok, importance} = PrismaticAlgorithms.Attribution.leave_one_out(model_fn, input)

  """

  alias PrismaticAlgorithms.Backend

  @doc """
  Set the computational backend for algorithms.

  ## Backends

  - `:nx_only` - Pure Nx backend (default)
  - `:exla` - EXLA-compiled backend for performance

  ## Examples

      PrismaticAlgorithms.set_backend(:exla)
      PrismaticAlgorithms.set_backend(:nx_only)
  """
  @spec set_backend(:nx_only | :exla) :: :ok
  def set_backend(backend) when backend in [:nx_only, :exla] do
    Backend.set(backend)
  end

  @doc """
  Get the current computational backend.
  """
  @spec get_backend() :: :nx_only | :exla
  def get_backend do
    Backend.get()
  end

  @doc """
  Compile algorithms for the current backend if compilation is supported.

  This is a no-op for `:nx_only` backend and compiles functions for `:exla`.
  """
  @spec compile() :: :ok
  def compile do
    Backend.compile()
  end

  # Convenience imports for main domains
  defdelegate normalize(data, method), to: PrismaticAlgorithms.Preprocessing
  defdelegate normalize(data, method, opts), to: PrismaticAlgorithms.Preprocessing

  defdelegate svd_truncated(matrix, k), to: PrismaticAlgorithms.Reduction
  defdelegate pca_reduce(data, components), to: PrismaticAlgorithms.Reduction

  defdelegate platt_scaling(scores, labels), to: PrismaticAlgorithms.Calibration
  defdelegate isotonic_regression(scores, labels), to: PrismaticAlgorithms.Calibration
  defdelegate expected_calibration_error(y_true, y_prob), to: PrismaticAlgorithms.Calibration

  defdelegate bootstrap_variance(predictions, opts \\ []), to: PrismaticAlgorithms.Uncertainty

  defdelegate finite_diff_sensitivity(model_fn, input), to: PrismaticAlgorithms.Sensitivity

  defdelegate minimal_change_counterfactual(model_fn, input, target, constraints),
              to: PrismaticAlgorithms.Counterfactual

  defdelegate threshold_stability(score, threshold), to: PrismaticAlgorithms.Integrity
  defdelegate margin_to_threshold(score, threshold), to: PrismaticAlgorithms.Integrity

  defdelegate pareto_filter(criteria, minimize \\ []), to: PrismaticAlgorithms.Aggregation
  defdelegate veto_aggregate(criteria, thresholds), to: PrismaticAlgorithms.Aggregation

  defdelegate population_stability_index(expected, observed, opts \\ []), to: PrismaticAlgorithms.Drift
  defdelegate kl_divergence(p, q), to: PrismaticAlgorithms.Drift
  defdelegate exponential_decay_weights(n, decay_rate), to: PrismaticAlgorithms.Drift

  defdelegate leave_one_out_attribution(model_fn, input), to: PrismaticAlgorithms.Attribution
  defdelegate additive_attribution(features, weights), to: PrismaticAlgorithms.Attribution
end
