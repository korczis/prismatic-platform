defmodule PrismaticIssueIntel.Issue.BlastRadius do
  @moduledoc """
  Blast radius assessment sub-schema.

  Captures "what could shore" if this issue is left unfixed or if a fix is
  deployed without proper validation. Combines Source Cognition (transitive
  module count) with operational impact (external consumer impact, data at
  risk).

  ## Example

      %PrismaticIssueIntel.Issue.BlastRadius{
        potentially_affected_systems: [
          "API request lifecycle",
          "Authorization middleware pipeline",
          "Audit logging"
        ],
        worst_case_scenario:
          "Malformed authorization requests bypass deterministic rejection " <>
          "and reach downstream routes that assume the guard halted.",
        transitive_module_count: 11,
        external_consumer_impact: :degraded,
        data_at_risk: ["audit_trails", "session_tokens"]
      }
  """

  use TypedStruct

  @type external_consumer_impact_t :: :none | :degraded | :outage

  typedstruct enforce: true do
    field :potentially_affected_systems, [String.t()], default: []
    field :worst_case_scenario, String.t()
    field :transitive_module_count, non_neg_integer(), default: 0
    field :external_consumer_impact, external_consumer_impact_t(), default: :none
    field :data_at_risk, [String.t()], default: []
  end

  @worst_case_min_length 40

  @doc """
  Validates the blast radius struct.

  Returns `:ok` when worst_case_scenario is sufficiently specific
  (≥#{@worst_case_min_length} chars). Returns `{:error, reasons}` otherwise.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{worst_case_scenario: scenario}) when is_binary(scenario) do
    if byte_size(scenario) >= @worst_case_min_length do
      :ok
    else
      {:error,
       [
         "worst_case_scenario too short (#{byte_size(scenario)} chars; need ≥#{@worst_case_min_length})"
       ]}
    end
  end

  def validate(%__MODULE__{worst_case_scenario: nil}) do
    {:error, ["worst_case_scenario is required"]}
  end
end
