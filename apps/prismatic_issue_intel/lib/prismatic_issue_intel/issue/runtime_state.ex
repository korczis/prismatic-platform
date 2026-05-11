defmodule PrismaticIssueIntel.Issue.RuntimeState do
  @moduledoc """
  Runtime state matrix sub-schema.

  Captures behavior + risk for each canonical OTP runtime state.
  Especially useful for OTP systems where startup ordering, hot reload, and
  partial dependency outages produce subtle, hard-to-reproduce bugs.

  ## Example

      %PrismaticIssueIntel.Issue.RuntimeState{
        cold_startup: %{expected: "Deterministic rejection", risk: :low},
        hot_reload: %{expected: "State consistency preserved", risk: :medium},
        missing_config: %{expected: "Fail closed", risk: :high},
        partial_dependency_outage: %{expected: "Degraded behavior", risk: :high},
        supervision_tree_impact: ["PrismaticApi.Supervisor"],
        distributed_node_behavior: nil
      }
  """

  use TypedStruct

  @type risk_level_t :: :low | :medium | :high | :critical
  @type state_entry_t :: %{expected: String.t(), risk: risk_level_t()}

  typedstruct enforce: true do
    field :cold_startup, state_entry_t()
    field :hot_reload, state_entry_t()
    field :missing_config, state_entry_t()
    field :partial_dependency_outage, state_entry_t()
    field :supervision_tree_impact, [String.t()], default: []
    field :distributed_node_behavior, String.t() | nil, default: nil
  end

  @doc """
  Validates the runtime state matrix.

  Returns `:ok` when all four mandatory state entries have non-empty
  `:expected` strings. Returns `{:error, reasons}` otherwise.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{} = state) do
    fields = [:cold_startup, :hot_reload, :missing_config, :partial_dependency_outage]

    bad =
      Enum.flat_map(fields, fn field ->
        case Map.fetch!(state, field) do
          %{expected: expected} when is_binary(expected) and byte_size(expected) > 0 -> []
          _ -> ["#{field}.expected is missing or empty"]
        end
      end)

    case bad do
      [] -> :ok
      reasons -> {:error, reasons}
    end
  end
end
