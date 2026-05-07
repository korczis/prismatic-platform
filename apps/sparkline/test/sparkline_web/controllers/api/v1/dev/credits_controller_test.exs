defmodule SparklineWeb.Api.V1.Dev.CreditsControllerTest do
  use SparklineWeb.ConnCase, async: true
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  alias Sparkline.Billing.CreditLedgerRepository

  describe "POST /api/v1/dev/credits/grant" do
    setup do
      # Create user and workspace
      user = user_fixture()
      workspace = workspace_fixture(user)

      # Create workspace membership so LoadWorkspace can find it
      {:ok, _membership} =
        Sparkline.Workspace.create_membership(workspace, user, "owner")

      # Generate JWT token
      {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

      %{user: user, workspace: workspace, token: token}
    end

    test "successfully grants credits in test environment", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Get initial balance
      {:ok, initial_balance} = CreditLedgerRepository.get_balance(workspace.id)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{
          "amount" => 100,
          "note" => "Test credits for testing"
        })

      assert json_response(conn, 200) == %{
               "data" => %{
                 "granted" => 100,
                 "balance" => Decimal.to_integer(Decimal.add(initial_balance, 100)),
                 "workspace_id" => workspace.id,
                 "message" => "Test credits granted successfully"
               }
             }

      # Verify credits were actually added
      {:ok, new_balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.compare(new_balance, initial_balance) == :gt

      assert Decimal.to_integer(new_balance) ==
               Decimal.to_integer(Decimal.add(initial_balance, 100))
    end

    test "handles string amounts correctly", %{conn: conn, token: token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{
          "amount" => "50",
          "note" => "String amount test"
        })

      assert %{"data" => %{"granted" => 50}} = json_response(conn, 200)
    end

    test "rejects invalid amounts", %{conn: conn, token: token} do
      # Test negative amount
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{
          "amount" => -100
        })

      assert %{"error" => %{"code" => "invalid_amount"}} = json_response(conn, 400)

      # Test non-numeric amount
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{
          "amount" => "not_a_number"
        })

      assert %{"error" => %{"code" => "invalid_amount"}} = json_response(conn, 400)
    end

    test "enforces amount boundaries", %{conn: conn, token: token} do
      # Test amount < 1
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{
          "amount" => 0
        })

      assert %{"error" => %{"code" => "invalid_amount", "message" => message}} =
               json_response(conn, 400)

      assert message =~ "between 1 and 10,000"

      # Test amount > 10000
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{
          "amount" => 10_001
        })

      assert %{"error" => %{"code" => "invalid_amount", "message" => message}} =
               json_response(conn, 400)

      assert message =~ "between 1 and 10,000"

      # Test boundary values that should work
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{
          "amount" => 1
        })

      assert %{"data" => %{"granted" => 1}} = json_response(conn, 200)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{
          "amount" => 10_000
        })

      assert %{"data" => %{"granted" => 10_000}} = json_response(conn, 200)
    end

    test "requires authentication", %{conn: conn} do
      conn = post(conn, "/api/v1/dev/credits/grant", %{"amount" => 100})

      response = json_response(conn, 401)
      assert response["error"]["code"] == "unauthorized"
      assert response["error"]["message"] == "Authentication required"
    end

    test "requires amount parameter", %{conn: conn, token: token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{})

      assert %{"error" => %{"code" => "missing_amount"}} = json_response(conn, 400)
    end

    test "includes optional note in transaction", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      custom_note = "Testing vision analysis workflow"

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{
          "amount" => 200,
          "note" => custom_note
        })

      assert json_response(conn, 200)

      # Verify the transaction has the custom note
      {:ok, transactions} = CreditLedgerRepository.get_transactions(workspace.id, limit: 1)
      assert [transaction | _] = transactions
      assert transaction.description == custom_note
    end

    test "multiple grants accumulate correctly", %{conn: conn, workspace: workspace, token: token} do
      {:ok, initial_balance} = CreditLedgerRepository.get_balance(workspace.id)

      # First grant
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/api/v1/dev/credits/grant", %{"amount" => 100})

      # Second grant
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> post("/api/v1/dev/credits/grant", %{"amount" => 50})

      response = json_response(conn, 200)

      # Verify total balance
      expected_balance = Decimal.to_integer(Decimal.add(initial_balance, 150))
      assert response["data"]["balance"] == expected_balance

      {:ok, final_balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.to_integer(final_balance) == expected_balance
    end
  end

  describe "environment safety" do
    test "endpoint is blocked in production environment", %{conn: conn} do
      # This test verifies that the controller-level safety works
      # In production, the router won't even route to this endpoint,
      # but we test the controller safety as a backup measure

      # Mock production environment
      original_env = Application.get_env(:sparkline, :environment)
      Application.put_env(:sparkline, :environment, :production)

      try do
        user = user_fixture()
        workspace = workspace_fixture(user)
        {:ok, _membership} = Sparkline.Workspace.create_membership(workspace, user, "owner")
        {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

        conn =
          conn
          |> put_req_header("authorization", "Bearer #{token}")
          |> post("/api/v1/dev/credits/grant", %{"amount" => 100})

        response = json_response(conn, 403)

        assert response["error"]["code"] == "production_protection"
        assert response["error"]["message"] =~ "not available in production"
      after
        # Restore original environment
        Application.put_env(:sparkline, :environment, original_env)
      end
    end
  end
end
