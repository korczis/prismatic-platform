defmodule Sparkline.WorkspaceFixtures do
  @moduledoc """
  Fixtures for workspace-related test data.
  """


  @doc """
  Creates a workspace fixture for a user with optional attributes.
  """
  def workspace_fixture(user, attrs \\ %{}) do
    # Create truly unique ID with timestamp and random bytes
    unique_id =
      "#{System.unique_integer([:positive])}_#{:os.system_time(:microsecond)}_#{Base.url_encode64(:crypto.strong_rand_bytes(4), padding: false)}"

    default_attrs = %{
      name: "Test Workspace #{unique_id}",
      slug: "test-workspace-#{unique_id}",
      max_api_calls_per_month: 10_000,
      max_analyses_per_month: 1_000
    }

    merged_attrs = Map.merge(default_attrs, Map.new(attrs))

    # Use the proper Workspace.create_workspace function which creates membership
    {:ok, workspace} = Sparkline.Workspace.create_workspace(user, merged_attrs)
    workspace
  end

  @doc """
  Creates a workspace with credits already assigned.
  """
  def workspace_with_credits_fixture(user, credits \\ 100, attrs \\ %{}) do
    workspace = workspace_fixture(user, attrs)

    # Add credits to the workspace
    case Sparkline.Billing.CreditLedgerRepository.add_credit(
           workspace.id,
           credits,
           "Test fixture credits"
         ) do
      {:ok, _} -> workspace
      {:error, _} -> workspace
    end
  end
end
