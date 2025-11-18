defmodule Prismatic.Agents.Traits.Analytical do
  @moduledoc """
  Protocol for agents with analytical capabilities.

  Agents implementing this trait can analyze data, identify patterns,
  generate insights, and provide recommendations.

  ## Capabilities

  - Data analysis and pattern recognition
  - Statistical computation
  - Insight generation
  - Trend analysis
  - Anomaly detection

  ## Usage

      defmodule MyApp.Agents.DataAnalyst do
        use Prismatic.Agents.Agent

        # Implement analytical trait
        defimpl Prismatic.Agents.Traits.Analytical do
          @spec analyze(term(), term(), term()) :: term()
          def analyze(agent_state, data, options) do
            # Perform analysis
            insights = compute_insights(data)
            {:ok, insights}
          end

          @spec capabilities(term()) :: term()
          def capabilities(agent_state) do
            [:statistical_analysis, :pattern_recognition, :forecasting]
          end
        end
      end

      # Use the analytical capabilities
      {:ok, insights} = Analytical.analyze(agent, dataset, method: :regression)

  """

  @type analysis_result :: map()
  @type analysis_options :: keyword()

  @doc """
  Analyzes provided data and returns insights.

  ## Arguments

  - `agent_state` - Current agent state
  - `data` - Data to analyze (any format)
  - `options` - Analysis options:
    - `:method` - Analysis method (:statistical, :ml, :pattern_matching)
    - `:depth` - Analysis depth (:shallow, :standard, :deep)
    - `:confidence_threshold` - Minimum confidence for insights (0.0-1.0)

  ## Returns

  - `{:ok, analysis_result}` - Analysis completed
  - `{:error, reason}` - Analysis failed

  """
  @callback analyze(agent_state :: map(), data :: term(), options :: analysis_options()) ::
              {:ok, analysis_result()} | {:error, term()}

  @doc """
  Returns list of analytical capabilities this agent provides.

  ## Returns

  List of capability atoms like:
  - `:statistical_analysis`
  - `:pattern_recognition`
  - `:trend_analysis`
  - `:forecasting`
  - `:anomaly_detection`

  """
  @callback capabilities(agent_state :: map()) :: [atom()]
end
