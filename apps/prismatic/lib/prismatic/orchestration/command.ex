defmodule Prismatic.Orchestration.Command do
  @moduledoc """
  Behaviour for OSINT command implementations.

  All OSINT commands must implement this behaviour to ensure consistent
  parameter validation and execution patterns.

  ## Example Implementation

      defmodule MyCommand do
        @behaviour Prismatic.Orchestration.Command

        @impl true
        @spec execute(term()) :: term()
        def execute(params) do
          with {:ok, validated} <- validate_params(params),
               {:ok, case_record} <- create_case(validated),
               {:ok, run} <- start_run(case_record) do
            {:ok, %{job_id: run.id, session_id: case_record.id}}
          end
        end

        @impl true
        @spec validate_params(term()) :: :ok | {:error, term()}
        def validate_params(params) do
          # Validate command-specific parameters
          {:ok, validated_params}
        end
      end
  """

  @doc """
  Execute command with given parameters.

  Returns `{:ok, result}` with job_id and session_id, or `{:error, reason}`.
  """
  @callback execute(params :: map()) ::
              {:ok,
               %{
                 job_id: String.t(),
                 session_id: String.t(),
                 status: String.t(),
                 command: String.t(),
                 parameters: map()
               }}
              | {:error, term()}

  @doc """
  Validate command parameters before execution.

  Returns `{:ok, validated_params}` or `{:error, reason}`.
  """
  @callback validate_params(params :: map()) :: {:ok, map()} | {:error, term()}
end
