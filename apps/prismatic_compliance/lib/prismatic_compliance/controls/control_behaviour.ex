defmodule PrismaticCompliance.Controls.ControlBehaviour do
  @moduledoc """
  Behaviour definition for compliance control evaluators.

  All concrete control implementations must implement this behaviour
  to ensure consistent evaluation interface and result structure.

  ## Implementation

      defmodule MyControl do
        @behaviour PrismaticCompliance.Controls.ControlBehaviour

        @impl true
        def control_id, do: "MY-CTRL-001"

        @impl true
        def control_name, do: "My Control"

        @impl true
        def control_definition do
          Control.new(
            id: control_id(),
            name: control_name(),
            evidence_types: [:analysis],
            evidence_matchers: [...]
          )
        end

        @impl true
        def evaluate(evidence, opts) do
          # Evaluation logic
          {:ok, result}
        end

        @impl true
        def required_evidence_types do
          [:analysis, :osint_data]
        end
      end

  """

  alias PrismaticCompliance.Schema.{Control, Evidence}

  @type evaluation_result :: %{
          control_id: String.t(),
          control_name: String.t(),
          status: :compliant | :partial | :non_compliant | :not_assessed,
          score: float(),
          confidence: float(),
          evidence: [Evidence.t()],
          gaps: [String.t()],
          recommendations: [String.t()],
          details: map()
        }

  @doc """
  Returns the unique control identifier.
  """
  @callback control_id() :: String.t()

  @doc """
  Returns the human-readable control name.
  """
  @callback control_name() :: String.t()

  @doc """
  Returns the full control definition with matchers.
  """
  @callback control_definition() :: Control.t()

  @doc """
  Evaluates the control against provided evidence.

  Returns a detailed result map including status, score, gaps, and recommendations.
  """
  @callback evaluate([Evidence.t()], keyword()) :: {:ok, evaluation_result()} | {:error, term()}

  @doc """
  Returns the list of evidence types required for this control.
  """
  @callback required_evidence_types() :: [atom()]
end
