defmodule Mix.Tasks.Credits.Add do
  @moduledoc """
  Add credits to a workspace.

  Usage:
      mix credits.add WORKSPACE_ID AMOUNT [DESCRIPTION]

  Example:
      mix credits.add 3a43eae2-ed12-4b61-b404-b5b80c91ee95 1000 "Testing credits"
  """
  @shortdoc "Add credits to a workspace"

  use Mix.Task
  require Logger

  alias Sparkline.Billing.LedgerIntegration

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    case args do
      [workspace_id, amount_str | rest] ->
        amount = String.to_integer(amount_str)
        description = Enum.join(rest, " ") || "Manual credit addition"

        add_credits(workspace_id, amount, description)

      _ ->
        Mix.shell().error("Usage: mix credits.add WORKSPACE_ID AMOUNT [DESCRIPTION]")
        Mix.shell().error("Example: mix credits.add abc-123 1000 'Testing credits'")
    end
  end

  defp add_credits(workspace_id, amount, description) do
    alias Sparkline.Billing.LedgerIntegration
    alias Sparkline.Repo
    alias Sparkline.Accounts.Workspace

    case Repo.get(Workspace, workspace_id) do
      nil ->
        Mix.shell().error("❌ Workspace not found: #{workspace_id}")

      workspace ->
        Mix.shell().info("✅ Workspace found: #{workspace.name}")

        # Get current balance
        {:ok, current_balance} = LedgerIntegration.get_balance(workspace_id)
        Mix.shell().info("💰 Current balance: #{current_balance} credits")

        # Add credits using LedgerIntegration
        case LedgerIntegration.add_credits(workspace_id, amount, %{
               description: description,
               reason: "manual_addition",
               added_by: "mix_task",
               timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
             }) do
          {:ok, new_balance} ->
            Mix.shell().info("✅ Successfully added #{amount} credits")
            Mix.shell().info("💰 New balance: #{new_balance} credits")

          {:error, reason} ->
            Mix.shell().error("❌ Failed to add credits:")
            Mix.shell().error(inspect(reason))
        end
    end
  end
end
