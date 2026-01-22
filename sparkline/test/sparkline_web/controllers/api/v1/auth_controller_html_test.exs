defmodule SparklineWeb.Api.V1.AuthControllerHTMLTest do
  use SparklineWeb.ConnCase

  alias Sparkline.Auth
  alias Sparkline.Auth.UserToken
  alias Sparkline.Repo

  describe "confirm_email HTML rendering" do
    setup do
      # Create a test user with a unique email
      unique_email = "test_#{System.unique_integer([:positive])}@example.com"

      {:ok, user} =
        Auth.register_user(%{
          email: unique_email,
          password: "Test123!@#$",
          name: "Test User"
        })

      # Create a valid confirmation token
      {encoded_token, user_token} = UserToken.build_email_token(user, "confirm")
      {:ok, _} = Repo.insert(user_token)

      {:ok, user: user, token: encoded_token}
    end

    test "renders HTML success page for valid token with browser Accept header", %{
      conn: conn,
      token: token
    } do
      conn =
        conn
        |> put_req_header("accept", "text/html,application/xhtml+xml")
        |> get("/api/v1/auth/confirm?token=#{token}")

      html_response = html_response(conn, 200)

      # Check for success indicators
      assert html_response =~ "Email Confirmed!"
      assert html_response =~ "Your email address has been successfully confirmed"
      assert html_response =~ "viral.expert"
      # Success icon background
      assert html_response =~ "bg-green-100"
    end

    test "renders HTML error page for invalid token with browser Accept header", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "text/html,application/xhtml+xml")
        |> get("/api/v1/auth/confirm?token=invalid-token")

      html_response = html_response(conn, 404)

      # Check for error indicators
      assert html_response =~ "Confirmation Failed"
      assert html_response =~ "This confirmation link is invalid or has expired"
      assert html_response =~ "viral.expert"
      # Error icon background
      assert html_response =~ "bg-red-100"
    end

    test "renders JSON for valid token with JSON Accept header", %{conn: conn, token: token} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/v1/auth/confirm?token=#{token}")

      assert json_response(conn, 200) == %{"message" => "Email confirmed successfully"}
    end

    test "renders JSON error for invalid token with JSON Accept header", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/v1/auth/confirm?token=invalid-token")

      response = json_response(conn, 404)
      assert response["error"]["code"] == "not_found"
    end

    test "renders HTML for wildcard Accept header (browser default)", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "*/*")
        |> get("/api/v1/auth/confirm?token=invalid-token")

      html_response = html_response(conn, 404)
      assert html_response =~ "Confirmation Failed"
    end
  end
end
