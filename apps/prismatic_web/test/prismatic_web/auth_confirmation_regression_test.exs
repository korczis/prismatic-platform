defmodule PrismaticWeb.AuthConfirmationRegressionTest do
  @moduledoc """
  Regression test for email confirmation endpoint.

  Prevents recurrence of:
  KeyError: key :time_zone not found in: ~N[2025-12-27 20:46:26.035917]

  This was caused by applying DateTime.truncate/2 to a NaiveDateTime in
  PrismaticWeb.Accounts.User.confirm_changeset/1
  """
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Accounts

  describe "GET /users/confirm/:token" do
    test "with valid token confirms user and redirects to login", %{conn: conn} do
      # Create user using production registration function
      user_attrs = %{
        "name" => "Confirmation Test User",
        "email" => "confirm_test_#{System.unique_integer()}@example.com",
        "password" => "TestPassword123!",
        "password_confirmation" => "TestPassword123!"
      }

      {:ok, user} = Accounts.register_user(user_attrs)

      # Verify user is not confirmed initially
      assert is_nil(user.confirmed_at)

      # Generate confirmation token using production function
      token = Accounts.generate_user_confirmation_token(user)

      # Call confirmation endpoint
      conn = get(conn, ~p"/users/confirm/#{token}")

      # Should redirect to login with success message
      assert redirected_to(conn, 302) == ~p"/login"
      assert get_flash(conn, :info) =~ "Account confirmed successfully"

      # Verify user is now confirmed in database
      confirmed_user = Accounts.get_user!(user.id)
      assert confirmed_user.confirmed_at
      assert %NaiveDateTime{} = confirmed_user.confirmed_at
    end

    test "with invalid token redirects to login with error", %{conn: conn} do
      invalid_token = "***REMOVED***"

      conn = get(conn, ~p"/users/confirm/#{invalid_token}")

      # Should redirect to login with error
      assert redirected_to(conn, 302) == ~p"/login"
      assert get_flash(conn, :error) =~ "confirmation link is invalid or it has expired"
    end

    test "does not raise KeyError for NaiveDateTime type mismatch", %{conn: conn} do
      # This is the critical regression test
      user_attrs = %{
        "name" => "KeyError Regression Test",
        "email" => "keyerror_test_#{System.unique_integer()}@example.com",
        "password" => "TestPassword123!",
        "password_confirmation" => "TestPassword123!"
      }

      {:ok, user} = Accounts.register_user(user_attrs)
      token = Accounts.generate_user_confirmation_token(user)

      # This should NOT raise KeyError about :time_zone
      assert_raise_not_match(KeyError, fn ->
        get(conn, ~p"/users/confirm/#{token}")
      end)
    end

    test "confirm_changeset function produces correct NaiveDateTime", %{conn: conn} do
      # Direct test of the fixed function
      user_attrs = %{
        "name" => "Direct Test User",
        "email" => "direct_test_#{System.unique_integer()}@example.com",
        "password" => "TestPassword123!",
        "password_confirmation" => "TestPassword123!"
      }

      {:ok, user} = Accounts.register_user(user_attrs)

      # Test the changeset directly
      changeset = PrismaticWeb.Accounts.User.confirm_changeset(user)

      # Should have confirmed_at change
      assert %Ecto.Changeset{} = changeset
      assert {:ok, confirmed_at} = Ecto.Changeset.fetch_change(changeset, :confirmed_at)

      # Should be NaiveDateTime (not DateTime)
      assert %NaiveDateTime{} = confirmed_at

      # Should have second precision (no microseconds)
      assert confirmed_at.microsecond == {0, 0}
    end
  end

  # Helper function to assert function doesn't raise specific exception
  defp assert_raise_not_match(exception_type, fun) do
    fun.()
  rescue
    e ->
      if e.__struct__ == exception_type do
        flunk("Expected function not to raise #{exception_type}, but it did: #{inspect(e)}")
      else
        # Other exceptions are fine, we specifically don't want the target exception
        :ok
      end
  else
    _result ->
      # Function executed successfully, which is what we want
      :ok
  end
end
