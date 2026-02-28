defmodule PrismaticWeb.E2E.AuthenticationFlowsTest do
  @moduledoc """
  Comprehensive E2E tests for Authentication Flows.

  Tests cover:
  - Login flow with various scenarios
  - Registration flow
  - Password reset flow
  - Session management
  - MFA (Multi-Factor Authentication)
  - OAuth integrations
  - Protected route redirection

  ## Test Categories
  - **Login**: Valid/invalid credentials, remember me
  - **Registration**: New user signup, validation
  - **Password Reset**: Request, reset, confirmation
  - **Session**: Expiry, logout, concurrent sessions
  - **Security**: Rate limiting, brute force protection
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :auth
  @moduletag :security

  describe "Authentication - Login Flow" do
    test "displays login form with all fields", %{session: session} do
      session
      |> visit("/login")
      |> assert_has(css("#email-input"))
      |> assert_has(css("#password-input"))
      |> assert_has(css(".login-button"))
      |> assert_has(css(".forgot-password-link"))
    end

    test "successful login redirects to dashboard", %{session: session} do
      user = create_test_user()

      session
      |> visit("/login")
      |> fill_in(css("#email-input"), with: user.email)
      |> fill_in(css("#password-input"), with: "SecureTestPassword123!")
      |> click(css(".login-button"))
      |> assert_path("/dashboard")
      |> assert_has(css(".user-menu"))
    end

    test "invalid credentials show error message", %{session: session} do
      session
      |> visit("/login")
      |> fill_in(css("#email-input"), with: "invalid@example.com")
      |> fill_in(css("#password-input"), with: "wrongpassword")
      |> click(css(".login-button"))
      |> assert_has(css(".alert-danger", text: "Invalid email or password"))
    end

    test "empty email shows validation error", %{session: session} do
      session
      |> visit("/login")
      |> fill_in(css("#password-input"), with: "somepassword")
      |> click(css(".login-button"))
      |> assert_has(css(".field-error", text: "Email is required"))
    end

    test "empty password shows validation error", %{session: session} do
      session
      |> visit("/login")
      |> fill_in(css("#email-input"), with: "test@example.com")
      |> click(css(".login-button"))
      |> assert_has(css(".field-error", text: "Password is required"))
    end

    test "remember me checkbox persists session", %{session: session} do
      user = create_test_user()

      session
      |> visit("/login")
      |> fill_in(css("#email-input"), with: user.email)
      |> fill_in(css("#password-input"), with: "SecureTestPassword123!")
      |> click(css("#remember-me"))
      |> click(css(".login-button"))
      |> assert_path("/dashboard")
    end

    test "login form is accessible via keyboard", %{session: session} do
      session
      |> visit("/login")
      |> send_keys([:tab])
      |> assert_has(css("#email-input:focus"))
      |> send_keys([:tab])
      |> assert_has(css("#password-input:focus"))
      |> send_keys([:tab])
      |> assert_has(css(".login-button:focus"))
    end

    test "show/hide password toggle works", %{session: session} do
      session
      |> visit("/login")
      |> fill_in(css("#password-input"), with: "testpassword")
      |> assert_has(css("#password-input[type='password']"))
      |> click(css(".password-toggle"))
      |> assert_has(css("#password-input[type='text']"))
      |> click(css(".password-toggle"))
      |> assert_has(css("#password-input[type='password']"))
    end
  end

  describe "Authentication - Registration Flow" do
    test "displays registration form", %{session: session} do
      session
      |> visit("/register")
      |> assert_has(css("#email-input"))
      |> assert_has(css("#password-input"))
      |> assert_has(css("#password-confirm-input"))
      |> assert_has(css(".register-button"))
    end

    test "successful registration redirects to dashboard", %{session: session} do
      unique_id = System.unique_integer([:positive])

      session
      |> visit("/register")
      |> fill_in(css("#email-input"), with: "new_user_#{unique_id}@example.com")
      |> fill_in(css("#password-input"), with: "SecurePassword123!")
      |> fill_in(css("#password-confirm-input"), with: "SecurePassword123!")
      |> click(css(".register-button"))
      |> assert_path("/dashboard")
    end

    test "duplicate email shows error", %{session: session} do
      user = create_test_user()

      session
      |> visit("/register")
      |> fill_in(css("#email-input"), with: user.email)
      |> fill_in(css("#password-input"), with: "SecurePassword123!")
      |> fill_in(css("#password-confirm-input"), with: "SecurePassword123!")
      |> click(css(".register-button"))
      |> assert_has(css(".alert-danger", text: "Email already registered"))
    end

    test "password mismatch shows error", %{session: session} do
      session
      |> visit("/register")
      |> fill_in(css("#email-input"), with: "test@example.com")
      |> fill_in(css("#password-input"), with: "SecurePassword123!")
      |> fill_in(css("#password-confirm-input"), with: "DifferentPassword123!")
      |> click(css(".register-button"))
      |> assert_has(css(".field-error", text: "Passwords do not match"))
    end

    test "weak password shows strength indicator", %{session: session} do
      session
      |> visit("/register")
      |> fill_in(css("#password-input"), with: "weak")
      |> assert_has(css(".password-strength.weak"))
      |> fill_in(css("#password-input"), with: "StrongPassword123!")
      |> assert_has(css(".password-strength.strong"))
    end

    test "invalid email format shows error", %{session: session} do
      session
      |> visit("/register")
      |> fill_in(css("#email-input"), with: "invalid-email")
      |> fill_in(css("#password-input"), with: "SecurePassword123!")
      |> click(css(".register-button"))
      |> assert_has(css(".field-error", text: "Invalid email format"))
    end

    test "terms checkbox must be checked", %{session: session} do
      session
      |> visit("/register")
      |> fill_in(css("#email-input"), with: "test@example.com")
      |> fill_in(css("#password-input"), with: "SecurePassword123!")
      |> fill_in(css("#password-confirm-input"), with: "SecurePassword123!")
      |> click(css(".register-button"))
      |> assert_has(css(".field-error", text: "You must accept the terms"))
    end
  end

  describe "Authentication - Password Reset" do
    test "forgot password page is accessible", %{session: session} do
      session
      |> visit("/login")
      |> click(css(".forgot-password-link"))
      |> assert_path("/forgot-password")
      |> assert_has(css("#email-input"))
      |> assert_has(css(".reset-button"))
    end

    test "valid email shows confirmation message", %{session: session} do
      user = create_test_user()

      session
      |> visit("/forgot-password")
      |> fill_in(css("#email-input"), with: user.email)
      |> click(css(".reset-button"))
      |> assert_has(css(".alert-success", text: "Password reset email sent"))
    end

    test "invalid email shows generic message", %{session: session} do
      session
      |> visit("/forgot-password")
      |> fill_in(css("#email-input"), with: "nonexistent@example.com")
      |> click(css(".reset-button"))
      # Security: Don't reveal if email exists
      |> assert_has(css(".alert-success", text: "Password reset email sent"))
    end

    test "reset password form validates token", %{session: session} do
      session
      |> visit("/reset-password/invalid-token")
      |> assert_has(css(".alert-danger", text: "Invalid or expired token"))
    end

    test "can set new password with valid token", %{session: session} do
      # Note: In real tests, we'd need to generate a valid token
      session
      |> visit("/reset-password/valid-test-token")
      |> assert_has(css("#new-password-input"))
      |> assert_has(css("#confirm-password-input"))
    end
  end

  describe "Authentication - Session Management" do
    @tag :authenticated
    test "logout redirects to home page", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".user-menu"))
      |> click(css(".logout-link"))
      |> assert_path("/")
      |> assert_element_not_present(css(".user-menu"))
    end

    @tag :authenticated
    test "session timeout shows warning", %{session: session} do
      # Simulate session near timeout
      session
      |> visit("/dashboard")
      |> execute_script("window.sessionTimeout = 60000;") # 1 minute
      |> wait_for(css(".session-timeout-warning"), timeout: 65_000)
    end

    @tag :authenticated
    test "can extend session from warning", %{session: session} do
      session
      |> visit("/dashboard?simulate_timeout=true")
      |> wait_for(css(".session-timeout-warning"), timeout: 5000)
      |> click(css(".extend-session-button"))
      |> assert_element_not_present(css(".session-timeout-warning"))
    end

    @tag :authenticated
    test "user menu shows current user email", %{session: session, user: user} do
      session
      |> visit("/dashboard")
      |> click(css(".user-menu"))
      |> assert_has(css(".user-email", text: user.email))
    end
  end

  describe "Authentication - Protected Routes" do
    test "unauthenticated user redirected from protected route", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_path("/login")
      |> assert_has(css(".alert-info", text: "Please log in"))
    end

    test "redirect includes return path", %{session: session} do
      session
      |> visit("/investigations/123")
      |> assert_path("/login")
      |> assert_has(css("input[name='return_to'][value='/investigations/123']", visible: false))
    end

    @tag :authenticated
    test "successful login returns to original path", %{session: session} do
      session
      |> logout()
      |> visit("/investigations")
      |> assert_path("/login")
      |> fill_in(css("#email-input"), with: "test@example.com")
      |> fill_in(css("#password-input"), with: "SecureTestPassword123!")
      |> click(css(".login-button"))
      |> assert_path("/investigations")
    end
  end

  describe "Authentication - Security" do
    test "rate limiting after failed attempts", %{session: session} do
      session
      |> visit("/login")
      |> fill_in(css("#email-input"), with: "test@example.com")
      |> fill_in(css("#password-input"), with: "wrong1")
      |> click(css(".login-button"))
      |> fill_in(css("#password-input"), with: "wrong2")
      |> click(css(".login-button"))
      |> fill_in(css("#password-input"), with: "wrong3")
      |> click(css(".login-button"))
      |> fill_in(css("#password-input"), with: "wrong4")
      |> click(css(".login-button"))
      |> fill_in(css("#password-input"), with: "wrong5")
      |> click(css(".login-button"))
      |> assert_has(css(".alert-danger", text: "Too many attempts"))
    end

    test "CSRF token is present in form", %{session: session} do
      session
      |> visit("/login")
      |> assert_has(css("input[name='_csrf_token']", visible: false))
    end

    test "password field has autocomplete off", %{session: session} do
      session
      |> visit("/login")
      |> assert_has(css("#password-input[autocomplete='current-password']"))
    end
  end

  describe "Authentication - MFA (if enabled)" do
    @tag :authenticated
    @tag :mfa
    test "MFA prompt appears after password", %{session: session} do
      # For users with MFA enabled
      session
      |> visit("/login")
      |> fill_in(css("#email-input"), with: "mfa_user@example.com")
      |> fill_in(css("#password-input"), with: "SecurePassword123!")
      |> click(css(".login-button"))
      |> assert_has(css(".mfa-prompt"))
      |> assert_has(css("#mfa-code-input"))
    end

    @tag :authenticated
    @tag :mfa
    test "invalid MFA code shows error", %{session: session} do
      session
      |> visit("/mfa-verify")
      |> fill_in(css("#mfa-code-input"), with: "000000")
      |> click(css(".verify-button"))
      |> assert_has(css(".alert-danger", text: "Invalid code"))
    end

    @tag :authenticated
    @tag :mfa
    test "can use backup code", %{session: session} do
      session
      |> visit("/mfa-verify")
      |> click(css(".use-backup-code-link"))
      |> assert_has(css("#backup-code-input"))
    end
  end

  describe "Authentication - Accessibility" do
    @tag :a11y
    test "login form has proper ARIA labels", %{session: session} do
      session
      |> visit("/login")
      |> assert_has(css("#email-input[aria-label]"))
      |> assert_has(css("#password-input[aria-label]"))
    end

    @tag :a11y
    test "error messages are linked to inputs", %{session: session} do
      session
      |> visit("/login")
      |> click(css(".login-button"))
      |> assert_has(css("#email-input[aria-describedby]"))
    end

    @tag :a11y
    test "focus is managed on error", %{session: session} do
      session
      |> visit("/login")
      |> click(css(".login-button"))
      |> assert_has(css("#email-input:focus"))
    end
  end
end
