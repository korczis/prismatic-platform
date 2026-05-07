defmodule SparklineWeb.Api.V1.StagingRegistrationGateTest do
  @moduledoc """
  Tests for STAGING environment registration HARD GATE.

  Requirements:
  - STAGING environment ONLY allows @futuretics.com emails to register
  - Production and other environments remain unrestricted
  - Returns HTTP 403 with specific error format for non-futuretics emails on staging
  """
  use SparklineWeb.ConnCase, async: true

  alias Sparkline.Auth.User
  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace

  @valid_futuretics_email "test@futuretics.com"
  @valid_futuretics_email_caps "TEST@FUTURETICS.COM"
  @invalid_email "test@example.com"
  @invalid_gmail "user@gmail.com"
  @valid_password "ValidPassword123!"

  describe "STAGING environment registration gate" do
    setup do
      # Clean up in proper order to respect foreign keys
      Repo.delete_all("credit_transactions")
      Repo.delete_all(Workspace)
      Repo.delete_all(User)
      :ok
    end

    test "allows @futuretics.com emails to register on STAGING", %{conn: conn} do
      # Mock STAGING environment
      System.put_env("ENVIRONMENT", "staging")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "user" => %{
              "email" => @valid_futuretics_email,
              "password" => @valid_password
            }
          })

        assert json_response(conn, 201)
        response = json_response(conn, 201)
        assert response["data"]["user"]["email"] == @valid_futuretics_email
        assert response["data"]["tokens"]["access_token"]
        assert response["data"]["tokens"]["refresh_token"]
      after
        # Clean up environment variable
        System.delete_env("ENVIRONMENT")
      end
    end

    test "allows @futuretics.com emails (case-insensitive) on STAGING", %{conn: conn} do
      # Mock STAGING environment
      System.put_env("ENVIRONMENT", "staging")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "user" => %{
              "email" => @valid_futuretics_email_caps,
              "password" => @valid_password
            }
          })

        assert json_response(conn, 201)
        response = json_response(conn, 201)

        assert String.downcase(response["data"]["user"]["email"]) ==
                 String.downcase(@valid_futuretics_email_caps)
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "blocks non-futuretics emails on STAGING with 403 error", %{conn: conn} do
      # Mock STAGING environment
      System.put_env("ENVIRONMENT", "staging")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "user" => %{
              "email" => @invalid_email,
              "password" => @valid_password
            }
          })

        assert json_response(conn, 403)
        response = json_response(conn, 403)

        # Verify exact error format
        assert response["error"]["code"] == "registration_not_allowed"

        assert response["error"]["message"] ==
                 "Registration is restricted on this environment. Only @futuretics.com email addresses are allowed."
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "blocks Gmail addresses on STAGING", %{conn: conn} do
      # Mock STAGING environment
      System.put_env("ENVIRONMENT", "staging")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "user" => %{
              "email" => @invalid_gmail,
              "password" => @valid_password
            }
          })

        assert json_response(conn, 403)
        response = json_response(conn, 403)
        assert response["error"]["code"] == "registration_not_allowed"
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "supports MIX_ENV=staging detection", %{conn: conn} do
      # Mock STAGING via MIX_ENV
      System.put_env("MIX_ENV", "staging")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "user" => %{
              "email" => @invalid_email,
              "password" => @valid_password
            }
          })

        assert json_response(conn, 403)
        response = json_response(conn, 403)
        assert response["error"]["code"] == "registration_not_allowed"
      after
        System.delete_env("MIX_ENV")
      end
    end

    test "blocks registration in flat format on STAGING", %{conn: conn} do
      # Mock STAGING environment
      System.put_env("ENVIRONMENT", "staging")

      try do
        # Test flat format (Lovable compatibility)
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "email" => @invalid_email,
            "password" => @valid_password
          })

        assert json_response(conn, 403)
        response = json_response(conn, 403)
        assert response["error"]["code"] == "registration_not_allowed"
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "allows flat format with futuretics email on STAGING", %{conn: conn} do
      # Mock STAGING environment
      System.put_env("ENVIRONMENT", "staging")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "email" => @valid_futuretics_email,
            "password" => @valid_password
          })

        assert json_response(conn, 201)
        response = json_response(conn, 201)
        assert response["data"]["user"]["email"] == @valid_futuretics_email
      after
        System.delete_env("ENVIRONMENT")
      end
    end
  end

  describe "Production environment (unrestricted)" do
    setup do
      # Clean up in proper order to respect foreign keys
      Repo.delete_all("credit_transactions")
      Repo.delete_all(Workspace)
      Repo.delete_all(User)
      :ok
    end

    test "allows any email to register when NOT in staging", %{conn: conn} do
      # Ensure we're NOT in staging
      System.delete_env("ENVIRONMENT")
      System.delete_env("MIX_ENV")

      conn =
        conn
        |> post(~p"/api/v1/auth/register", %{
          "user" => %{
            "email" => @invalid_email,
            "password" => @valid_password
          }
        })

      assert json_response(conn, 201)
      response = json_response(conn, 201)
      assert response["data"]["user"]["email"] == @invalid_email
      assert response["data"]["tokens"]["access_token"]
      assert response["data"]["tokens"]["refresh_token"]
    end

    test "allows Gmail addresses when NOT in staging", %{conn: conn} do
      # Ensure we're NOT in staging
      System.delete_env("ENVIRONMENT")
      System.delete_env("MIX_ENV")

      conn =
        conn
        |> post(~p"/api/v1/auth/register", %{
          "user" => %{
            "email" => @invalid_gmail,
            "password" => @valid_password
          }
        })

      assert json_response(conn, 201)
      response = json_response(conn, 201)
      assert response["data"]["user"]["email"] == @invalid_gmail
    end

    test "production environment explicitly allows all emails", %{conn: conn} do
      # Mock production environment
      System.put_env("ENVIRONMENT", "production")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "user" => %{
              "email" => @invalid_email,
              "password" => @valid_password
            }
          })

        assert json_response(conn, 201)
        response = json_response(conn, 201)
        assert response["data"]["user"]["email"] == @invalid_email
      after
        System.delete_env("ENVIRONMENT")
      end
    end
  end

  describe "Edge cases and validation" do
    test "handles missing email gracefully", %{conn: conn} do
      System.put_env("ENVIRONMENT", "staging")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "user" => %{
              "password" => @valid_password
            }
          })

        # Should get validation error, not registration gate error
        response = json_response(conn, 422)
        assert response["error"]["code"] == "validation_error"
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "handles malformed email on staging", %{conn: conn} do
      System.put_env("ENVIRONMENT", "staging")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "user" => %{
              "email" => "not-an-email",
              "password" => @valid_password
            }
          })

        # Should block because it's not @futuretics.com
        response = json_response(conn, 403)
        assert response["error"]["code"] == "registration_not_allowed"
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "handles email with no domain on staging", %{conn: conn} do
      System.put_env("ENVIRONMENT", "staging")

      try do
        conn =
          conn
          |> post(~p"/api/v1/auth/register", %{
            "user" => %{
              "email" => "justname",
              "password" => @valid_password
            }
          })

        # Should block because it's not @futuretics.com
        response = json_response(conn, 403)
        assert response["error"]["code"] == "registration_not_allowed"
      after
        System.delete_env("ENVIRONMENT")
      end
    end
  end
end
