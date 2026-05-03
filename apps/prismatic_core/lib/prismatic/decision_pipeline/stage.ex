defmodule Prismatic.DecisionPipeline.Stage do
  @moduledoc """
  Behaviour every pipeline stage must implement.

  Stages are pure functions over `%Prismatic.Decision{}` — they take a
  decision in, enrich one slot, and return either `{:ok, decision}` or
  `{:error, decision, reason}`.

  ## Contract

    * Stages MUST be replaceable. Two stages with the same `name/0` and
      compatible input/output slots are interchangeable.
    * Stages MUST NOT mutate slots populated by previous stages. They may
      append to `:metadata` and `:errors` but never to `:input` or to a
      slot belonging to another stage.
    * Stages SHOULD be pure — given the same input decision and opts they
      must produce the same output. Telemetry side effects are permitted.
    * Stages MUST be deterministic in their `name/0`.

  ## Implementing a stage

      defmodule MyApp.MyStage do
        @behaviour Prismatic.DecisionPipeline.Stage

        @impl true
        def name, do: :my_stage

        @impl true
        def run(decision, _opts) do
          {:ok, %{decision | features: extract(decision.normalized)}}
        end

        defp extract(_), do: %{}
      end
  """

  alias Prismatic.Decision

  @doc """
  The canonical atomic name of the stage. Used in telemetry metadata and
  pipeline configuration. Must be unique across stages of a pipeline.
  """
  @callback name() :: atom()

  @doc """
  Execute the stage. Receive the decision struct and the pipeline-wide
  options keyword list. Return either an enriched decision or an error
  tuple that halts the pipeline.
  """
  @callback run(decision :: Decision.t(), opts :: keyword()) ::
              {:ok, Decision.t()} | {:error, Decision.t(), term()}
end
