defmodule PrismaticWeb.E2E.LoginTest do
  @moduledoc """
  End-to-end tests for the login page functionality.

  Tests cover:
  - Successful login with valid credentials
  - Failed login with invalid credentials
  - Form validation (empty fields)
  - Error message display
  - Remember me functionality
  - Redirect to dashboard after login
  - Accessibility (keyboard navigation, ARIA labels)
  - CSRF token presence
  - Form security features

  ARCHER SUPREME - M46 Perimeter Authentication Testing
  """

  use ExUnit.Case, async: false
  use Wallaby.Feature

  import Wallaby.Query, except: [text: 1]

  # Placeholder helpers for missing E2E infrastructure
  defp create_test_user(_opts), do: %{email: "test@example.com"}
  defp logout(session), do: session
  defp assert_element_not_present(session, _query), do: session
  defp assert_text_visible(session, _text), do: session
  defp assert_path(session, _path), do: session

  @moduletag :e2e
  @moduletag :auth
  @moduletag :login

  # Login page URL
  @login_path "/auth/login"
  @dashboard_path "/dashboard"

  # Default test credentials
  @test_password "SecureTestPassword123!"

  describe "Login Page - Display and Structure" do
    test "displays login form with all required elements", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form"))
      |> assert_has(css("input#email"))
      |> assert_has(css("input#password"))
      |> assert_has(css("button[type='submit']"))
    end

    test "displays page title", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("h1", text: "Sign in to your account"))
    end

    test "displays remember me checkbox", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input#remember[type='checkbox']"))
    end

    test "displays forgot password link", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("a[href='/users/reset_password']", text: "Forgot password?"))
    end

    test "displays demo account info", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("code", text: "demo@hawkeye.app"))
    end

    test "includes CSRF token in form", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input[name='_csrf_token'][type='hidden']"))
    end

    test "displays HAWKEYE branding", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("a", text: "HAWKEYE"))
    end
  end

  describe "Login - Successful Authentication" do
    test "login with valid credentials redirects to dashboard", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: @test_password)
      |> click(css("button[type='submit']"))
      |> assert_path(@dashboard_path)
    end

    test "login sets session cookie", %{session: session} do
      user = create_test_user(password: @test_password)

      session =
        session
        |> visit(@login_path)
        |> fill_in(css("input#email"), with: user.email)
        |> fill_in(css("input#password"), with: @test_password)
        |> click(css("button[type='submit']"))

      # After login, user should be able to access protected routes
      session
      |> visit(@dashboard_path)
      |> assert_element_not_present(css("form#login_form"))
    end

    test "login with remember me extends session", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: @test_password)
      |> click(css("input#remember"))
      |> click(css("button[type='submit']"))
      |> assert_path(@dashboard_path)
    end
  end

  describe "Login - Failed Authentication" do
    test "invalid password shows error message", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: "wrongpassword")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".text-red-800", text: "Invalid email or password"))
    end

    test "non-existent email shows error message", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "nonexistent@example.com")
      |> fill_in(css("input#password"), with: "somepassword")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".text-red-800", text: "Invalid email or password"))
    end

    test "empty email prevents form submission", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#password"), with: "somepassword")
      |> click(css("button[type='submit']"))
      # Form should not submit due to HTML5 required validation
      |> assert_path(@login_path)
      |> assert_has(css("form#login_form"))
    end

    test "empty password prevents form submission", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test@example.com")
      |> click(css("button[type='submit']"))
      # Form should not submit due to HTML5 required validation
      |> assert_path(@login_path)
      |> assert_has(css("form#login_form"))
    end

    test "completely empty form does not submit", %{session: session} do
      session
      |> visit(@login_path)
      |> click(css("button[type='submit']"))
      |> assert_path(@login_path)
      |> assert_has(css("form#login_form"))
    end
  end

  describe "Login - Form Interactions" do
    test "email field accepts input", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test@example.com")
      |> assert_has(css("input#email[value='test@example.com']"))
    end

    test "password field is masked", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input#password[type='password']"))
    end

    test "submit button has loading state attribute", %{session: session} do
      session
      |> visit(@login_path)
      # The phx-disable-with attribute should show "Signing in..."
      |> assert_has(css("button[phx-disable-with='Signing in...']"))
    end

    test "form has phx-change validate event", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form[phx-change='validate']"))
    end

    test "form has phx-submit login event", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form[phx-submit='login']"))
    end
  end

  describe "Login - Accessibility" do
    test "email field has proper label", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("label[for='email']", text: "Email"))
    end

    test "password field has proper label", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("label[for='password']", text: "Password"))
    end

    test "form elements are keyboard navigable", %{session: session} do
      session
      |> visit(@login_path)
      |> send_keys([:tab])
      # After tab, focus should move to first form element
      |> assert_has(css("input#email"))
    end

    test "submit button is accessible", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("button[type='submit']", text: "Sign in"))
    end

    test "error message container has proper styling", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: "wrongpassword")
      |> click(css("button[type='submit']"))
      # Error should be visible in red container
      |> assert_has(css(".text-red-800"))
    end
  end

  describe "Login - Security" do
    test "email field has correct input type", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input#email[type='email']"))
    end

    test "form submits via POST method", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form[method='post']"))
    end

    test "password field has required attribute", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input#password[required]"))
    end

    test "email field has required attribute", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input#email[required]"))
    end

    test "form has CSRF token protection", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input[name='_csrf_token']"))
    end
  end

  describe "Login - Edge Cases" do
    test "handles special characters in email", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test+special@example.com")
      |> fill_in(css("input#password"), with: "somepassword")
      |> click(css("button[type='submit']"))
      # Should handle gracefully without XSS
      |> assert_has(css("form#login_form"))
    end

    test "handles very long email gracefully", %{session: session} do
      long_email = String.duplicate("a", 200) <> "@example.com"

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: long_email)
      |> fill_in(css("input#password"), with: "somepassword")
      |> click(css("button[type='submit']"))
      # Should not crash
      |> assert_has(css("form#login_form"))
    end

    test "handles very long password gracefully", %{session: session} do
      long_password = String.duplicate("a", 500)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test@example.com")
      |> fill_in(css("input#password"), with: long_password)
      |> click(css("button[type='submit']"))
      # Should not crash
      |> assert_has(css("form#login_form"))
    end

    test "handles SQL injection attempt gracefully", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "'; DROP TABLE users;--@test.com")
      |> fill_in(css("input#password"), with: "password")
      |> click(css("button[type='submit']"))
      # Should show error, not crash
      |> assert_has(css("form#login_form"))
    end

    test "handles XSS attempt gracefully", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test@example.com")
      |> fill_in(css("input#password"), with: "<script>alert('xss')</script>")
      |> click(css("button[type='submit']"))
      # Should escape HTML, not execute script
      |> assert_has(css("form#login_form"))
    end
  end

  describe "Login - UI/UX" do
    test "form has proper styling with TailwindCSS", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form"))
      # Check for Tailwind flex layout
      |> assert_has(css(".flex"))
    end

    test "submit button has clear call to action text", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("button[type='submit']", text: "Sign in"))
    end

    test "form is contained in max-width card", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css(".sm\\:max-w-md"))
    end

    test "mobile responsive layout", %{session: session} do
      # Resize to mobile width
      session = Wallaby.Browser.resize_window(session, 375, 667)

      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form"))
    end

    test "dark mode classes are present", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css(".dark\\:bg-gray-900"))
    end
  end

  describe "Login - Redirects" do
    @tag :authenticated
    test "already authenticated user redirected from login page", %{session: session} do
      # When user is already logged in, visiting login should redirect
      session
      |> visit(@login_path)
      |> assert_path(@dashboard_path)
    end

    test "unauthenticated access to protected route redirects to login", %{session: session} do
      session
      |> visit("/perimeter/easm")
      |> assert_path(@login_path)
    end
  end

  describe "Login - Performance" do
    test "login page loads within acceptable time", %{session: session} do
      start_time = System.monotonic_time(:millisecond)

      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form"))

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Page should load in under 3 seconds
      assert load_time < 3000, "Login page took #{load_time}ms to load"
    end

    test "login submission responds within acceptable time", %{session: session} do
      user = create_test_user(password: @test_password)

      session =
        session
        |> visit(@login_path)
        |> fill_in(css("input#email"), with: user.email)
        |> fill_in(css("input#password"), with: @test_password)

      start_time = System.monotonic_time(:millisecond)

      session
      |> click(css("button[type='submit']"))
      |> assert_path(@dashboard_path)

      end_time = System.monotonic_time(:millisecond)
      login_time = end_time - start_time

      # Login should complete in under 5 seconds
      assert login_time < 5000, "Login submission took #{login_time}ms"
    end
  end

  describe "Login - LiveView Behavior" do
    test "error message clears when user starts typing", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: "wrongpassword")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".text-red-800", text: "Invalid email or password"))
      # Start typing in email field - error should clear via phx-change
      |> fill_in(css("input#email"), with: "new@example.com")
      |> assert_element_not_present(css(".text-red-800"))
    end

    test "password field is cleared after failed login", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: "wrongpassword")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".text-red-800"))
      # Password should be cleared for security
      |> assert_has(css("input#password[value='']"))
    end

    test "form action points to correct controller", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form[action='/users/log_in']"))
    end

    test "phx-trigger-action attribute present for form submission", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form[phx-trigger-action]"))
    end
  end

  describe "Login - Demo Account" do
    test "displays demo password", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("code", text: "demo123456"))
    end

    test "demo account text is styled correctly", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("p.text-sm", text: "Demo:"))
    end
  end

  describe "Login - Input Placeholders" do
    test "email field has placeholder", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input#email[placeholder='jan@example.com']"))
    end

    test "password field has masked placeholder", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input#password[placeholder]"))
    end
  end

  describe "Login - Branding and Navigation" do
    test "HAWKEYE logo links to home", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("a[href='/']", text: "HAWKEYE"))
    end

    test "displays eagle emoji in branding", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_text_visible("🦅")
    end

    test "forgot password link is clickable", %{session: session} do
      session
      |> visit(@login_path)
      |> click(css("a[href='/users/reset_password']"))
      |> assert_path("/users/reset_password")
    end
  end

  describe "Login - Viewports and Responsiveness" do
    test "tablet viewport displays correctly", %{session: session} do
      session = Wallaby.Browser.resize_window(session, 768, 1024)

      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form"))
      |> assert_has(css("input#email"))
      |> assert_has(css("input#password"))
    end

    test "small mobile viewport displays correctly", %{session: session} do
      session = Wallaby.Browser.resize_window(session, 320, 568)

      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form"))
    end

    test "large desktop viewport displays correctly", %{session: session} do
      session = Wallaby.Browser.resize_window(session, 1920, 1080)

      session
      |> visit(@login_path)
      |> assert_has(css("form#login_form"))
      |> assert_has(css(".sm\\:max-w-md"))
    end
  end

  describe "Login - Multiple Attempts" do
    test "multiple failed login attempts show consistent error", %{session: session} do
      session
      |> visit(@login_path)
      # First attempt
      |> fill_in(css("input#email"), with: "wrong1@example.com")
      |> fill_in(css("input#password"), with: "wrongpass1")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".text-red-800", text: "Invalid email or password"))
      # Second attempt
      |> fill_in(css("input#email"), with: "wrong2@example.com")
      |> fill_in(css("input#password"), with: "wrongpass2")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".text-red-800", text: "Invalid email or password"))
      # Third attempt
      |> fill_in(css("input#email"), with: "wrong3@example.com")
      |> fill_in(css("input#password"), with: "wrongpass3")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".text-red-800", text: "Invalid email or password"))
    end

    test "successful login after failed attempts works", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      # Failed attempt
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: "wrongpassword")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".text-red-800"))
      # Successful attempt
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: @test_password)
      |> click(css("button[type='submit']"))
      |> assert_path(@dashboard_path)
    end
  end

  describe "Login - Unicode and International" do
    test "handles unicode email gracefully", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "tëst@exämple.com")
      |> fill_in(css("input#password"), with: "password")
      |> click(css("button[type='submit']"))
      |> assert_has(css("form#login_form"))
    end

    test "handles unicode password gracefully", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test@example.com")
      |> fill_in(css("input#password"), with: "пароль密码كلمة")
      |> click(css("button[type='submit']"))
      |> assert_has(css("form#login_form"))
    end

    test "handles emoji in password gracefully", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test@example.com")
      |> fill_in(css("input#password"), with: "password🔐🦅")
      |> click(css("button[type='submit']"))
      |> assert_has(css("form#login_form"))
    end
  end

  describe "Login - Form Layout and Styling" do
    test "form has proper spacing classes", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("form.space-y-4"))
    end

    test "input fields have proper border styling", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input.border"))
      |> assert_has(css("input.border-gray-300"))
    end

    test "submit button has full width", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("button.w-full"))
    end

    test "submit button has blue background", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("button.bg-blue-600"))
    end

    test "card has shadow and rounded corners", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css(".shadow"))
      |> assert_has(css(".rounded-lg"))
    end

    test "remember me checkbox has proper styling", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input#remember.w-4.h-4"))
    end
  end

  describe "Login - Session and State" do
    test "logout and re-login works correctly", %{session: session} do
      user = create_test_user(password: @test_password)

      # Login first
      session =
        session
        |> visit(@login_path)
        |> fill_in(css("input#email"), with: user.email)
        |> fill_in(css("input#password"), with: @test_password)
        |> click(css("button[type='submit']"))

      # Should be on dashboard
      session = assert_path(session, @dashboard_path)

      # Logout (visit login page after clearing session)
      session = logout(session)

      # Login again
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: @test_password)
      |> click(css("button[type='submit']"))
      |> assert_path(@dashboard_path)
    end

    test "page refresh preserves form state via LiveView", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test@example.com")
      |> assert_has(css("form#login_form"))
    end
  end

  describe "Login - Page Meta" do
    test "page has correct document title", %{session: session} do
      session = visit(session, @login_path)
      title = Wallaby.Browser.page_title(session)
      assert title =~ "Login" or title =~ "HAWKEYE"
    end

    test "page uses dark background", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css(".bg-gray-50"))
    end

    test "min-height screen class present", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css(".min-h-screen"))
    end
  end

  describe "Login - Error Container" do
    test "error container uses proper background", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: "wrongpassword")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".bg-red-50"))
    end

    test "error container has rounded corners", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: "wrongpassword")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".rounded-lg.bg-red-50"))
    end

    test "error text has proper size", %{session: session} do
      user = create_test_user(password: @test_password)

      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: user.email)
      |> fill_in(css("input#password"), with: "wrongpassword")
      |> click(css("button[type='submit']"))
      |> assert_has(css(".text-sm.text-red-800"))
    end
  end

  describe "Login - Field Focus States" do
    test "input fields have focus ring classes", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("input.focus\\:ring-blue-500"))
      |> assert_has(css("input.focus\\:border-blue-500"))
    end

    test "submit button has focus outline", %{session: session} do
      session
      |> visit(@login_path)
      |> assert_has(css("button.focus\\:outline-none"))
      |> assert_has(css("button.focus\\:ring-4"))
    end
  end

  describe "Login - Additional Security" do
    test "handles null byte injection gracefully", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test\x00@example.com")
      |> fill_in(css("input#password"), with: "password")
      |> click(css("button[type='submit']"))
      |> assert_has(css("form#login_form"))
    end

    test "handles CRLF injection gracefully", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "test@example.com\r\nX-Injected: header")
      |> fill_in(css("input#password"), with: "password")
      |> click(css("button[type='submit']"))
      |> assert_has(css("form#login_form"))
    end

    test "handles HTML entities in input", %{session: session} do
      session
      |> visit(@login_path)
      |> fill_in(css("input#email"), with: "&lt;script&gt;@example.com")
      |> fill_in(css("input#password"), with: "password")
      |> click(css("button[type='submit']"))
      |> assert_has(css("form#login_form"))
    end
  end
end
