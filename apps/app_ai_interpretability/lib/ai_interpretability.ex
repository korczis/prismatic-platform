defmodule AppAiInterpretability do
  @moduledoc """
  Model Interpretability Analysis for AI systems.

  Analyzes and explains AI model decisions using SHAP values,
  LIME approximations, feature importance ranking, and decision
  path tracing. Implements Alignable, Interpretable, Mycelializable,
  Measurable, and Observable traits from PrismaticAiAlignmentCore.

  ## Usage

      # Explain a model decision
      {:ok, explanation} = AppAiInterpretability.explain(
        model_output,
        method: :shap
      )

      # Get feature importance
      {:ok, features} = AppAiInterpretability.feature_importance(
        model_output,
        top_k: 10
      )

      # Generate counterfactuals
      {:ok, counterfactuals} = AppAiInterpretability.counterfactuals(
        model_output,
        target: :different_outcome
      )

  """

  alias AppAiInterpretability.{
    Analyzer,
    DecisionPaths,
    FeatureImportance,
    LIME,
    MycelialBridge,
    SHAP
  }

  # Explanation

  @doc """
  Explains a model decision using the specified method.

  The `subject` should be a map with `:features` (map of name => value)
  and `:output` (number). The `:method` option selects the explanation
  algorithm: `:shap`, `:lime`, or `:auto` (default).

  ## Options

    - `:method` - Explanation method (`:shap` | `:lime` | `:auto`, default: `:auto`)
    - `:top_k` - Limit number of features in explanation

  ## Examples

      subject = %{features: %{"age" => 35, "income" => 50000}, output: 0.8}
      {:ok, explanation} = AppAiInterpretability.explain(subject, method: :shap)

  """
  @spec explain(term(), keyword()) :: {:ok, map()} | {:error, term()}
  def explain(subject, opts \\ []) do
    method = Keyword.get(opts, :method, :auto)

    case method do
      :shap ->
        case SHAP.compute(subject, opts) do
          {:ok, shap_result} ->
            {:ok,
             %{
               method: :shap,
               contributions: shap_result.contributions,
               baseline: shap_result.baseline,
               subject: subject,
               timestamp: DateTime.utc_now()
             }}

          {:error, _} = error ->
            error
        end

      :lime ->
        case LIME.explain(subject, opts) do
          {:ok, lime_result} ->
            {:ok,
             %{
               method: :lime,
               coefficients: lime_result.coefficients,
               intercept: lime_result.intercept,
               r_squared: lime_result.r_squared,
               subject: subject,
               timestamp: DateTime.utc_now()
             }}

          {:error, _} = error ->
            error
        end

      :auto ->
        explain(subject, Keyword.put(opts, :method, :shap))

      _ ->
        {:error, :unknown_method}
    end
  end

  # Feature Importance

  @doc """
  Computes feature importance rankings for a model output.

  Returns a sorted list of feature importance maps, each containing
  `:feature`, `:importance`, and `:rank` keys.

  ## Options

    - `:method` - Ranking method (`:absolute` | `:relative` | `:permutation`, default: `:absolute`)
    - `:top_k` - Return only top K features

  ## Examples

      subject = %{features: %{"age" => 35, "income" => 50000}, output: 0.8}
      {:ok, rankings} = AppAiInterpretability.feature_importance(subject, top_k: 5)

  """
  @spec feature_importance(term(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def feature_importance(subject, opts \\ []) do
    with {:ok, shap_result} <- SHAP.compute(subject, opts),
         {:ok, ranked} <- FeatureImportance.rank(shap_result.contributions, opts) do
      top_k = Keyword.get(opts, :top_k)

      if top_k do
        {:ok, FeatureImportance.top_k(ranked, top_k, opts)}
      else
        {:ok, ranked}
      end
    end
  end

  # Counterfactuals

  @doc """
  Generates counterfactual explanations showing what changes would
  produce a different outcome.

  ## Options

    - `:target` - Target outcome (default: `:different_outcome`)
    - `:count` - Number of counterfactuals to generate (default: 3)
    - `:max_changes` - Maximum feature changes per counterfactual (default: 3)

  ## Examples

      subject = %{features: %{"age" => 35, "income" => 50000}, output: 0.8}
      {:ok, counterfactuals} = AppAiInterpretability.counterfactuals(subject)

  """
  @spec counterfactuals(term(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def counterfactuals(subject, opts \\ []) do
    Analyzer.counterfactuals(subject, opts)
  end

  # Decision Path

  @doc """
  Traces the decision path through feature evaluations for a model output.

  Returns a map containing the traced path nodes and a summary.

  ## Options

    - `:threshold` - Minimum contribution threshold for inclusion

  ## Examples

      subject = %{features: %{"age" => 35, "income" => 50000}, output: 0.8}
      {:ok, path} = AppAiInterpretability.decision_path(subject)

  """
  @spec decision_path(term(), keyword()) :: {:ok, map()} | {:error, term()}
  def decision_path(subject, opts \\ []) do
    with {:ok, shap_result} <- SHAP.compute(subject, opts),
         {:ok, path_nodes} <- DecisionPaths.trace(shap_result, opts) do
      {:ok,
       %{
         path: path_nodes,
         summary: DecisionPaths.summarize(path_nodes),
         subject: subject,
         timestamp: DateTime.utc_now()
       }}
    end
  end

  # Mycelial Propagation

  @doc """
  Propagates an explanation result through the mycelial knowledge network.
  """
  @spec propagate(map()) :: :ok | {:error, term()}
  def propagate(explanation), do: MycelialBridge.propagate(explanation)

  @doc """
  Creates a knowledge state for mycelial synchronization.
  """
  @spec create_knowledge(atom(), map()) :: {:ok, map()} | {:error, term()}
  def create_knowledge(domain, data), do: MycelialBridge.create_knowledge(domain, data)
end
