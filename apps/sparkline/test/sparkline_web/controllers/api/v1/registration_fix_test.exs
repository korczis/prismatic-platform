defmodule SparklineWeb.Api.V1.RegistrationFixTest do
  @moduledoc """
  Tests for registration endpoint subscription_plan validation fix.

  This test verifies that:
  1. Workspace validation accepts "free" subscription plan
  2. Registration works with both nested and flat param formats
  """
  use SparklineWeb.ConnCase, async: true

  describe "registration subscription_plan fix" do
    test "accepts nested format with user wrapper", %{conn: conn} do
      timestamp = System.unique_integer([:positive])

      params = %{
        "user" => %{
          "email" => "test-nested-#{timestamp}@example.com",
          "password" => "SecurePass123!"
        }
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/register", params)

      response = json_response(conn, 201)

      assert %{"data" => data} = response
      assert %{"user" => user, "workspace" => workspace, "tokens" => tokens} = data

      # Verify user created
      assert user["email"] == "test-nested-#{timestamp}@example.com"

      # Verify workspace has "free" plan (not "basic")
      assert workspace["subscription_plan"] == "free"

      # Verify tokens are present
      assert tokens["access_token"]
      assert tokens["refresh_token"]
    end

    test "accepts flat format without user wrapper", %{conn: conn} do
      timestamp = System.unique_integer([:positive])

      params = %{
        "email" => "test-flat-#{timestamp}@example.com",
        "password" => "SecurePass123!"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/register", params)

      response = json_response(conn, 201)

      assert %{"data" => data} = response
      assert %{"user" => user, "workspace" => workspace, "tokens" => tokens} = data

      # Verify user created
      assert user["email"] == "test-flat-#{timestamp}@example.com"

      # Verify workspace has "free" plan (not "basic")
      assert workspace["subscription_plan"] == "free"

      # Verify tokens are present
      assert tokens["access_token"]
      assert tokens["refresh_token"]
    end

    test "rejects registration without email or password", %{conn: conn} do
      params = %{
        "random_field" => "value"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/auth/register", params)

      response = json_response(conn, 422)

      assert %{"error" => error} = response
      assert error["code"] == "invalid_format"
      assert error["message"] == "Invalid request format"
    end

    test "workspace accepts all valid subscription plans", %{conn: conn} do
      # This test verifies the Workspace changeset directly
      alias Sparkline.Workspace.Workspace

      plans = ["free", "basic", "standard", "pro", "team", "enterprise"]

      for plan <- plans do
        changeset =
          Workspace.changeset(%Workspace{}, %{
            name: "Test Workspace",
            subscription_plan: plan
          })

        assert changeset.valid?,
               "Workspace should accept '#{plan}' as subscription_plan, but got errors: #{inspect(changeset.errors)}"
      end
    end

    test "workspace rejects invalid subscription plans", %{conn: conn} do
      alias Sparkline.Workspace.Workspace

      changeset =
        Workspace.changeset(%Workspace{}, %{
          name: "Test Workspace",
          subscription_plan: "invalid_plan"
        })

      refute changeset.valid?

      assert {:subscription_plan, {"is invalid", _}} =
               Enum.find(changeset.errors, fn {key, _} -> key == :subscription_plan end)
    end
  end
end
