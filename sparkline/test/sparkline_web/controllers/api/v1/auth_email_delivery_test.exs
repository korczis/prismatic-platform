defmodule SparklineWeb.Api.V1.AuthEmailDeliveryTest do
  @moduledoc """
  Critical email delivery tests for authentication endpoints.

  These tests ensure that emails are ACTUALLY SENT, not just that tokens are generated.

  **REGRESSION PREVENTION**: This test suite prevents the bug where forgot_password
  generated tokens but didn't send emails (fixed 2026-01-07).

  Tested endpoints:
  - POST /api/v1/auth/register → Should send confirmation email
  - POST /api/v1/auth/forgot_password → Should send password reset email
  - POST /api/v1/auth/request_confirmation → Should send confirmation email
  """
  use SparklineWeb.ConnCase, async: false

  import Sparkline.AuthFixtures
  import Swoosh.TestAssertions

  setup %{conn: conn} do
    {:ok, conn: put_req_header(conn, "content-type", "application/json")}
  end

  # Generate unique email for each test to avoid conflicts
  defp unique_email(prefix) do
    "#{prefix}_#{System.unique_integer([:positive])}@example.com"
  end

  describe "📧 POST /api/v1/auth/register - Email Delivery" do
    test "MUST send confirmation email on successful registration", %{conn: conn} do
      email = unique_email("register_test")

      user_params = %{
        email: email,
        password: "SecurePass123!",
        password_confirmation: "SecurePass123!"
      }

      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)

      assert json_response(conn, 201)

      # CRITICAL: Verify email was sent
      assert_email_sent(
        subject: "Confirm your Sparkline account",
        to: [{email, email}]
      )
    end

    test "confirmation email contains valid confirmation link", %{conn: conn} do
      email = unique_email("link_test")

      user_params = %{
        email: email,
        password: "SecurePass123!",
        password_confirmation: "SecurePass123!"
      }

      post(conn, ~p"/api/v1/auth/register", user: user_params)

      # Get the sent email and verify content
      assert_email_sent(fn sent_email ->
        assert sent_email.html_body =~ "/api/v1/auth/confirm?token="
        assert sent_email.text_body =~ "/api/v1/auth/confirm?token="
      end)
    end
  end

  describe "🔒 POST /api/v1/auth/forgot_password - Email Delivery" do
    test "MUST send password reset email for existing user", %{conn: conn} do
      email = unique_email("forgot_test")
      user = user_fixture(%{email: email})

      forgot_params = %{email: user.email}

      conn = post(conn, ~p"/api/v1/auth/forgot_password", forgot_params)

      assert json_response(conn, 200)

      # CRITICAL: Verify email was sent
      assert_email_sent(
        subject: "Reset your Sparkline password",
        to: [{email, email}]
      )
    end

    test "reset email contains valid reset link", %{conn: conn} do
      email = unique_email("reset_link_test")
      user = user_fixture(%{email: email})

      forgot_params = %{email: user.email}

      post(conn, ~p"/api/v1/auth/forgot_password", forgot_params)

      # Get the sent email and verify content
      assert_email_sent(fn sent_email ->
        # Verify email contains reset URL (pointing to Lovable frontend)
        assert sent_email.html_body =~ "sparkline-five.lovable.app/auth/reset-password?token="
        assert sent_email.text_body =~ "sparkline-five.lovable.app/auth/reset-password?token="

        # Verify expiration notice
        assert sent_email.html_body =~ "24 hours"
      end)
    end

    test "does NOT send email for non-existent user (but still returns 200)", %{conn: conn} do
      forgot_params = %{email: "nonexistent_#{System.unique_integer([:positive])}@example.com"}

      conn = post(conn, ~p"/api/v1/auth/forgot_password", forgot_params)

      # Returns success for anti-enumeration
      assert json_response(conn, 200)

      # But no email should be sent
      assert_no_email_sent()
    end
  end

  describe "📨 POST /api/v1/auth/request_confirmation - Email Delivery" do
    test "MUST send confirmation email for existing unconfirmed user", %{conn: conn} do
      email = unique_email("confirm_test")
      user = user_fixture(%{email: email, confirmed_at: nil})

      confirm_params = %{email: user.email}

      conn = post(conn, ~p"/api/v1/auth/request_confirmation", confirm_params)

      assert json_response(conn, 200)

      # CRITICAL: Verify email was sent
      assert_email_sent(
        subject: "Confirm your Sparkline account",
        to: [{email, email}]
      )
    end

    test "does NOT send email for non-existent user (but still returns 200)", %{conn: conn} do
      confirm_params = %{email: "nonexistent_#{System.unique_integer([:positive])}@example.com"}

      conn = post(conn, ~p"/api/v1/auth/request_confirmation", confirm_params)

      # Returns success for anti-enumeration
      assert json_response(conn, 200)

      # But no email should be sent
      assert_no_email_sent()
    end
  end

  describe "🚨 REGRESSION TESTS - Critical Bug Prevention" do
    test "forgot_password REGRESSION: Must call Mailer.deliver, not just generate token", %{
      conn: conn
    } do
      # This test prevents the bug from 2026-01-07 where tokens were generated
      # but emails were never sent

      email = unique_email("regression_forgot")
      user = user_fixture(%{email: email})
      forgot_params = %{email: user.email}

      # Make request
      conn = post(conn, ~p"/api/v1/auth/forgot_password", forgot_params)
      assert json_response(conn, 200)

      # CRITICAL: Email MUST be sent with correct FROM address
      assert_email_sent(fn sent_email ->
        assert sent_email.subject == "Reset your Sparkline password"
        assert sent_email.to == [{email, email}]

        # Verify from address matches production Mailgun config
        {_name, from_email} = sent_email.from
        assert from_email == "noreply@viral.expert"
      end)
    end

    test "register REGRESSION: Must call Mailer.deliver for confirmation email", %{conn: conn} do
      email = unique_email("regression_register")

      user_params = %{
        email: email,
        password: "SecurePass123!",
        password_confirmation: "SecurePass123!"
      }

      # Make request
      conn = post(conn, ~p"/api/v1/auth/register", user: user_params)
      assert json_response(conn, 201)

      # CRITICAL: Email MUST be sent
      assert_email_sent(
        subject: "Confirm your Sparkline account",
        to: [{email, email}]
      )
    end
  end

  describe "🔧 Email Content Validation" do
    test "all emails use correct FROM address (noreply@viral.expert)", %{conn: conn} do
      # Test registration email
      reg_email = unique_email("from_test_reg")

      user_params = %{
        email: reg_email,
        password: "SecurePass123!",
        password_confirmation: "SecurePass123!"
      }

      post(conn, ~p"/api/v1/auth/register", user: user_params)

      assert_email_sent(fn sent_email ->
        assert sent_email.subject == "Confirm your Sparkline account"
        {sender_name, sender_email} = sent_email.from
        assert sender_name == "Sparkline"
        assert sender_email == "noreply@viral.expert"
      end)

      # Test password reset email
      reset_email = unique_email("from_test_reset")
      reset_user = user_fixture(%{email: reset_email})

      post(conn, ~p"/api/v1/auth/forgot_password", %{email: reset_user.email})

      assert_email_sent(fn sent_email ->
        assert sent_email.subject == "Reset your Sparkline password"
        {sender_name, sender_email} = sent_email.from
        assert sender_name == "Sparkline"
        assert sender_email == "noreply@viral.expert"
      end)

      # Test confirmation request email
      confirm_email = unique_email("from_test_confirm")
      confirm_user = user_fixture(%{email: confirm_email, confirmed_at: nil})

      post(conn, ~p"/api/v1/auth/request_confirmation", %{email: confirm_user.email})

      assert_email_sent(fn sent_email ->
        assert sent_email.subject == "Confirm your Sparkline account"
        {sender_name, sender_email} = sent_email.from
        assert sender_name == "Sparkline"
        assert sender_email == "noreply@viral.expert"
      end)
    end
  end
end
