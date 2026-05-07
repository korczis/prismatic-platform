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

  defp add_credits(workspace_id, _amount, _description) do
    alias Sparkline.Accounts.Workspace
    alias Sparkline.Billing.LedgerIntegration
    alias Sparkline.Repo

    case Repo.get(Workspace, workspace_id) do
      nil ->
        Mix.shell().error("❌ Workspace not found: #{workspace_id}")

      workspace ->
        Mix.shell().info("✅ Workspace found: #{workspace.name}")

        # Get current balance
        {:ok, current_balance} = LedgerIntegration.get_balance(workspace_id)
        Mix.shell().info("💰 Current balance: #{current_balance} credits")

        # Add credits using LedgerIntegration (stub - function not implemented yet)
        Mix.shell().error("❌ LedgerIntegration.add_credits/3 not implemented yet")
        Mix.shell().error("TODO: Implement billing ledger integration")

        Mix.shell().error(
          "Current implementation is a stub - see apps/sparkline/lib/sparkline/billing/ledger_integration.ex"
        )
    end
  end
end
