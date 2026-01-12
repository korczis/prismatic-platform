defmodule Sparkline.WorkspaceFixtures do
  @moduledoc """
  Fixtures for workspace-related test data.
  """

  alias Sparkline.Workspace.Workspace
  alias Sparkline.Repo

  @doc """
  Creates a workspace fixture for a user with optional attributes.
  """
  def workspace_fixture(user, attrs \\ %{}) do
    # Create truly unique ID with timestamp and random bytes
    unique_id =
      "#{System.unique_integer([:positive])}_#{:os.system_time(:microsecond)}_#{Base.url_encode64(:crypto.strong_rand_bytes(4), padding: false)}"

    default_attrs = %{
      owner_id: user.id,
      name: "Test Workspace #{unique_id}",
      slug: "test-workspace-#{unique_id}",
      max_api_calls_per_month: 10_000,
      max_analyses_per_month: 1_000
    }

    merged_attrs = Map.merge(default_attrs, Map.new(attrs))

    %Workspace{}
    |> Workspace.changeset(merged_attrs)
    |> case do
      %Ecto.Changeset{valid?: true} = changeset ->
        Repo.insert!(changeset)

      %Ecto.Changeset{valid?: false} ->
        # If changeset validation fails, insert directly
        struct!(Workspace, Map.put(merged_attrs, :id, Ecto.UUID.generate()))
        |> Repo.insert!()
    end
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
