defmodule SparklineWeb.SparklineApiTestHelpers do
  @moduledoc """
  Helper functions for testing Sparkline API endpoints with proper authentication.

  Provides a standardized way to set up authenticated requests for controller tests.
  """

  import Plug.Conn
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  alias Sparkline.Billing.LedgerIntegration

  @doc """
  Sets up an authenticated connection with API key for Sparkline API testing.

  Returns a connection with:
  - A user and workspace created
  - An API key generated for the workspace
  - Authorization header set with Bearer token
  - Optional initial credits

  ## Options
  - `:credits` - Number of initial credits (default: 100)
  - `:workspace_attrs` - Additional workspace attributes
  - `:user_attrs` - Additional user attributes

  ## Example

      conn = setup_authenticated_conn(conn)
      # conn now has Authorization header set

      conn = setup_authenticated_conn(conn, credits: 500)
      # conn with 500 credits in workspace
  """
  def setup_authenticated_conn(conn, opts \\ []) do
    credits = Keyword.get(opts, :credits, 100)
    workspace_attrs = Keyword.get(opts, :workspace_attrs, %{})
    user_attrs = Keyword.get(opts, :user_attrs, %{})

    # Create unique identifiers
    unique_suffix = :os.system_time(:nanosecond)

    # Create user
    user =
      user_fixture(
        Map.merge(
          %{
            email: "api_test_#{unique_suffix}@test.local"
          },
          user_attrs
        )
      )

    # Create workspace
    workspace =
      workspace_fixture(
        user,
        Map.merge(
          %{
            slug: "api-test-#{unique_suffix}",
            name: "API Test #{unique_suffix}"
          },
          workspace_attrs
        )
      )

    # Create workspace membership
    {:ok, _membership} = Sparkline.Workspace.create_membership(workspace, user, "owner")

    # Generate API key
    {:ok, _api_key, api_key_value} =
      Sparkline.Auth.create_api_key(workspace.id, %{
        "name" => "Test API Key"
      })

    # Initialize credits if requested
    if credits > 0 do
      payment_id = "test_credits_#{unique_suffix}"
      # Use basic plan as a base and add extra credits via adjustment if needed
      {:ok, _} =
        LedgerIntegration.credit_purchase!(
          workspace.id,
          :basic,
          payment_id,
          provider: "test"
        )

      # If more than 6 credits requested, add the difference as adjustment
      if credits > 6 do
        extra_credits = credits - 6

        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            extra_credits,
            "Test fixture credits"
          )
      end
    end

    # Return conn with Authorization header
    conn
    |> put_req_header("authorization", "Bearer #{api_key_value}")
  end

  @doc """
  Sets up a complete authenticated test environment.

  Returns a map with:
  - `:conn` - Connection with auth header
  - `:user` - Created user
  - `:workspace` - Created workspace
  - `:api_key_value` - The API key value

  This is useful when tests need access to the underlying entities.
  """
  def setup_authenticated_environment(conn, opts \\ []) do
    credits = Keyword.get(opts, :credits, 100)
    workspace_attrs = Keyword.get(opts, :workspace_attrs, %{})
    user_attrs = Keyword.get(opts, :user_attrs, %{})

    # Create unique identifiers
    unique_suffix = :os.system_time(:nanosecond)

    # Create user
    user =
      user_fixture(
        Map.merge(
          %{
            email: "api_test_#{unique_suffix}@test.local"
          },
          user_attrs
        )
      )

    # Create workspace
    workspace =
      workspace_fixture(
        user,
        Map.merge(
          %{
            slug: "api-test-#{unique_suffix}",
            name: "API Test #{unique_suffix}"
          },
          workspace_attrs
        )
      )

    # Create workspace membership
    {:ok, _membership} = Sparkline.Workspace.create_membership(workspace, user, "owner")

    # Generate API key
    {:ok, _api_key, api_key_value} =
      Sparkline.Auth.create_api_key(workspace.id, %{
        "name" => "Test API Key"
      })

    # Initialize credits if requested
    if credits > 0 do
      payment_id = "test_credits_#{unique_suffix}"
      # Use basic plan as a base and add extra credits via adjustment if needed
      {:ok, _} =
        LedgerIntegration.credit_purchase!(
          workspace.id,
          :basic,
          payment_id,
          provider: "test"
        )

      # If more than 6 credits requested, add the difference as adjustment
      if credits > 6 do
        extra_credits = credits - 6

        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            extra_credits,
            "Test fixture credits"
          )
      end
    end

    # Return map with all entities
    %{
      conn: put_req_header(conn, "authorization", "Bearer #{api_key_value}"),
      user: user,
      workspace: workspace,
      api_key_value: api_key_value
    }
  end
end
