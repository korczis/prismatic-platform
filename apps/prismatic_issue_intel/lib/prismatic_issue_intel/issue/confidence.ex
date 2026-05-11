defmodule PrismaticIssueIntel.Issue.Confidence do
  @moduledoc """
  Confidence analysis sub-schema.

  Per NMND pillar: every issue MUST honestly declare epistemic uncertainty.
  Vague stubs (`TBD`, `N/A`, `unknown`) in the unknowns list are rejected by
  `validate/1`. Each unknown must be a specific, ≥10-character description.

  ## Example

      %PrismaticIssueIntel.Issue.Confidence{
        root_cause: :high,
        architectural_understanding: :high,
        runtime_behavior: :medium,
        regression_risk: :medium,
        unknowns: [
          "Whether cold_startup runtime state masks the regression",
          "Whether the same anti-pattern exists in ApiPolicyResolver"
        ]
      }
  """

  use TypedStruct

  @type confidence_level_t :: :high | :medium | :low | :unknown

  typedstruct enforce: true do
    field :root_cause, confidence_level_t()
    field :architectural_understanding, confidence_level_t()
    field :runtime_behavior, confidence_level_t()
    field :regression_risk, confidence_level_t()
    field :unknowns, [String.t()], default: []
  end

  @vague_stub_pattern ~r/^(tbd|n\/a|none|unknown)$/i

  @doc """
  Validates the confidence struct per NMND pillar.

  Returns `:ok` when all unknowns are specific (≥10 chars, not in the vague
  stub blocklist). Returns `{:error, reasons}` when one or more unknowns
  violate the NMND specificity rule.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{unknowns: unknowns}) when is_list(unknowns) do
    bad =
      Enum.reject(unknowns, fn u ->
        is_binary(u) and byte_size(u) >= 10 and not Regex.match?(@vague_stub_pattern, u)
      end)

    case bad do
      [] -> :ok
      list -> {:error, ["non-specific unknowns (NMND violation): #{inspect(list)}"]}
    end
  end
end
