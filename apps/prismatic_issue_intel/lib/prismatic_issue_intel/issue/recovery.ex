defmodule PrismaticIssueIntel.Issue.Recovery do
  @moduledoc """
  Recovery playbook sub-schema.

  Captures executable revert steps + verification commands for failed
  deployments. Mandatory for ≥P2 issues.

  ## Example

      %PrismaticIssueIntel.Issue.Recovery{
        failure_mode:
          "Deploying the fix causes new authorization rejections that were " <>
          "previously silently accepted.",
        revert_steps: [
          "git revert <fix_commit>",
          "git push origin main",
          "Verify production via curl -H 'Authorization: malformed' ..."
        ],
        verification_commands: [
          "flyctl status -a prismatic-api",
          "mix telemetry.tail :auth_decision --last 5m"
        ],
        estimated_recovery_minutes: 8,
        requires_manual_intervention: false
      }
  """

  use TypedStruct

  typedstruct enforce: true do
    field :failure_mode, String.t()
    field :revert_steps, [String.t()], default: []
    field :verification_commands, [String.t()], default: []
    field :estimated_recovery_minutes, pos_integer()
    field :requires_manual_intervention, boolean(), default: false
  end

  @doc """
  Validates the recovery playbook.

  Returns `:ok` when failure_mode is non-empty AND revert_steps has ≥1 item
  AND estimated_recovery_minutes > 0. Returns `{:error, reasons}` otherwise.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{} = recovery) do
    reasons =
      []
      |> maybe_add_reason(
        recovery.failure_mode == nil or recovery.failure_mode == "",
        "failure_mode is required"
      )
      |> maybe_add_reason(recovery.revert_steps == [], "revert_steps must contain ≥1 step")
      |> maybe_add_reason(
        not is_integer(recovery.estimated_recovery_minutes) or
          recovery.estimated_recovery_minutes <= 0,
        "estimated_recovery_minutes must be a positive integer"
      )

    case reasons do
      [] -> :ok
      _ -> {:error, reasons}
    end
  end

  defp maybe_add_reason(reasons, true, msg), do: [msg | reasons]
  defp maybe_add_reason(reasons, false, _), do: reasons
end
