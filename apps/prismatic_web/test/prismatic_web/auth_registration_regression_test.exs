defmodule PrismaticWeb.AuthRegistrationRegressionTest do
  @moduledoc """
  Regression test for auth registration endpoints.

  Prevents recurrence of UndefinedFunctionError: function PrismaticWeb.AuthController.register_user/2 is undefined or private
  """
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.HTML

  describe "GET /users/register" do
    test "returns 200 and renders registration form", %{conn: conn} do
      conn = get(conn, ~p"/users/register")
      assert html_response(conn, 200)

      # Check for essential form elements
      response = html_response(conn, 200)
      assert response =~ "<form"
      assert response =~ "action=\"/users/register\""
      assert response =~ "method=\"post\""
      assert response =~ "name=\"user[name]\""
      assert response =~ "name=\"user[email]\""
      assert response =~ "name=\"user[password]\""
      assert response =~ "name=\"user[password_confirmation]\""
      assert response =~ "_csrf_token"
    end
  end

  describe "POST /users/register" do
    test "with valid params returns 302 redirect to login", %{conn: conn} do
      # First get the CSRF token from the form
      conn = get(conn, ~p"/users/register")
      html = html_response(conn, 200)

      # Extract CSRF token from hidden input
      [_, csrf_token] = Regex.run(~r/name="_csrf_token" value="([^"]*)"/, html)

      user_params = %{
        "name" => "Test User",
        "email" => "test#{System.unique_integer()}@example.com",
        "password" => "Password123!",
        "password_confirmation" => "Password123!"
      }

      # Submit registration form
      conn =
        post(conn, ~p"/users/register", %{
          "_csrf_token" => csrf_token,
          "user" => user_params,
          "terms" => "on"
        })

      # Should redirect to login page
      assert redirected_to(conn, 302) == ~p"/login"

      # Check flash message
      assert get_flash(conn, :info) =~ "Account created successfully"
      assert get_flash(conn, :info) =~ "check your email"
    end

    test "with invalid params returns 422 and re-renders form with errors", %{conn: conn} do
      # First get the CSRF token from the form
      conn = get(conn, ~p"/users/register")
      html = html_response(conn, 200)

      # Extract CSRF token from hidden input
      [_, csrf_token] = Regex.run(~r/name="_csrf_token" value="([^"]*)"/, html)

      # Submit with invalid data (missing required fields)
      user_params = %{
        "name" => "",
        "email" => "invalid-email",
        "password" => "short",
        "password_confirmation" => "different"
      }

      conn =
        post(conn, ~p"/users/register", %{
          "_csrf_token" => csrf_token,
          "user" => user_params,
          "terms" => "on"
        })

      # Should return 422 and re-render form
      assert html_response(conn, 422)
      assert get_flash(conn, :error) =~ "Please correct the errors below"
    end

    test "does not raise UndefinedFunctionError for register_user/2", %{conn: conn} do
      # This is the critical regression test - ensure the function exists
      # First get the CSRF token from the form
      conn = get(conn, ~p"/users/register")
      html = html_response(conn, 200)

      # Extract CSRF token from hidden input
      [_, csrf_token] = Regex.run(~r/name="_csrf_token" value="([^"]*)"/, html)

      user_params = %{
        "name" => "Test User",
        "email" => "test#{System.unique_integer()}@example.com",
        "password" => "Password123!",
        "password_confirmation" => "Password123!"
      }

      # This should NOT raise UndefinedFunctionError
      assert_raise_not_match(UndefinedFunctionError, fn ->
        post(conn, ~p"/users/register", %{
          "_csrf_token" => csrf_token,
          "user" => user_params,
          "terms" => "on"
        })
      end)
    end
  end

  describe "GET /users/confirm/:token" do
    test "with valid token redirects to login with success message", %{conn: conn} do
      # Create a user first to get a valid token
      {:ok, user} =
        PrismaticWeb.Accounts.register_user(%{
          "name" => "Test User",
          "email" => "confirm_test#{System.unique_integer()}@example.com",
          "password" => "Password123!",
          "password_confirmation" => "Password123!"
        })

      # Generate confirmation token
      token = PrismaticWeb.Accounts.generate_user_confirmation_token(user)

      # Visit confirmation URL
      conn = get(conn, ~p"/users/confirm/#{token}")

      # Should redirect to login
      assert redirected_to(conn, 302) == ~p"/login"
      assert get_flash(conn, :info) =~ "Account confirmed successfully"
    end

    test "with invalid token redirects to login with error message", %{conn: conn} do
      # Use an invalid token
      invalid_token = "invalid_token_123"

      conn = get(conn, ~p"/users/confirm/#{invalid_token}")

      # Should redirect to login with error
      assert redirected_to(conn, 302) == ~p"/login"
      assert get_flash(conn, :error) =~ "confirmation link is invalid or it has expired"
    end
  end

  # Helper function to assert function exists (doesn't raise UndefinedFunctionError)
  defp assert_raise_not_match(exception_type, fun) do
    fun.()
  rescue
    e ->
      if e.__struct__ == exception_type do
        flunk("Expected function not to raise #{inspect(exception_type)}, but it did: #{Exception.message(e)}")
      end

      # Other exceptions are fine, we just don't want the specific one
      :ok
  else
    _result ->
      # Function executed successfully, which is what we want
      :ok
  end
end
