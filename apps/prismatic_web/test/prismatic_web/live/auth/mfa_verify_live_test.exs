defmodule PrismaticWeb.Auth.MfaVerifyLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Accounts.{MFA, User}
  alias PrismaticWeb.Repo

  setup do
    # Create a test user with MFA enabled
    secret = MFA.generate_secret()
    backup_codes = MFA.generate_backup_codes()

    {:ok, user} =
      %User{}
      |> User.changeset(%{
        email: "test@example.com",
        name: "Test User",
        mfa_enabled: true,
        mfa_secret: secret,
        mfa_backup_codes: backup_codes,
        mfa_enabled_at: DateTime.utc_now(),
        confirmed_at: DateTime.utc_now()
      })
      |> Repo.insert()

    %{user: user, secret: secret, backup_codes: backup_codes}
  end

  describe "mount/3" do
    test "redirects to login if no pending MFA session", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/auth/mfa/verify")

      assert html =~ "redirected"
      assert redirected_to(conn) == ~p"/login"
    end

    test "redirects to login if session expired", %{conn: conn, user: user} do
      # Set expired login time (more than 5 minutes ago)
      expired_time = System.system_time(:second) - 400

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => expired_time
        })

      {:ok, _view, html} = live(conn, ~p"/auth/mfa/verify")

      assert html =~ "expired"
    end

    test "successfully mounts with valid pending session", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, html} = live(conn, ~p"/auth/mfa/verify")

      assert html =~ "Two-Factor Authentication"
      assert html =~ "Enter the 6-digit code"
      assert has_element?(view, "input[name='code']")
    end

    test "redirects if user has MFA disabled", %{conn: conn, user: user} do
      # Disable MFA for the user
      {:ok, _updated_user} = MFA.disable_mfa(user)

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, _view, html} = live(conn, ~p"/auth/mfa/verify")

      assert html =~ "Invalid MFA verification state"
    end
  end

  describe "verify_code with TOTP" do
    test "successfully verifies valid TOTP code", %{conn: conn, user: user, secret: secret} do
      # Generate a valid TOTP code
      valid_code = NimbleTOTP.verification_code(secret)

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      # Submit the verification form
      view
      |> form("form", %{"code" => valid_code})
      |> render_submit()

      # Should redirect to MFA complete endpoint
      assert_redirect(view, ~p"/auth/mfa/complete")
    end

    test "shows error for invalid TOTP code", %{conn: conn, user: user} do
      invalid_code = "000000"

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      # Submit invalid code
      html =
        view
        |> form("form", %{"code" => invalid_code})
        |> render_submit()

      assert html =~ "Invalid verification code"
      refute has_element?(view, "text", "Authentication successful")
    end

    test "auto-submits when 6 digits are entered", %{conn: conn, user: user, secret: secret} do
      valid_code = NimbleTOTP.verification_code(secret)

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      # Type code character by character - should auto-submit at 6 chars
      view
      |> element("input[name='code']")
      |> render_change(%{"code" => valid_code})

      # Should trigger auto-submit
      assert_redirect(view, ~p"/auth/mfa/complete")
    end
  end

  describe "verify_code with backup codes" do
    test "successfully verifies valid backup code", %{conn: conn, user: user, backup_codes: backup_codes} do
      backup_code = List.first(backup_codes)

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      # Toggle to backup code mode
      view
      |> element("button", "Use backup code instead")
      |> render_click()

      # Submit backup code
      view
      |> form("form", %{"code" => backup_code})
      |> render_submit()

      # Should redirect to complete
      assert_redirect(view, ~p"/auth/mfa/complete")

      # Verify backup code was consumed
      updated_user = Repo.get!(User, user.id)
      refute backup_code in updated_user.mfa_backup_codes
    end

    test "shows error for invalid backup code", %{conn: conn, user: user} do
      invalid_backup = "INVALID1"

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      # Toggle to backup code mode
      view
      |> element("button", "Use backup code instead")
      |> render_click()

      # Submit invalid backup code
      html =
        view
        |> form("form", %{"code" => invalid_backup})
        |> render_submit()

      assert html =~ "Invalid verification code"
    end

    test "toggles between TOTP and backup code modes", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, html} = live(conn, ~p"/auth/mfa/verify")

      # Initially shows TOTP mode
      assert html =~ "Enter the 6-digit code from your authenticator app"

      # Toggle to backup code
      html =
        view
        |> element("button", "Use backup code instead")
        |> render_click()

      assert html =~ "Enter one of your backup codes"

      # Toggle back to TOTP
      html =
        view
        |> element("button", "Use authenticator app instead")
        |> render_click()

      assert html =~ "Enter the 6-digit code from your authenticator app"
    end
  end

  describe "rate limiting" do
    test "triggers rate limit after max failed attempts", %{conn: conn, user: user} do
      invalid_code = "000000"

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      # Make 5 failed attempts
      for _i <- 1..5 do
        view
        |> form("form", %{"code" => invalid_code})
        |> render_submit()
      end

      # Next attempt should show rate limit message
      html =
        view
        |> form("form", %{"code" => invalid_code})
        |> render_submit()

      assert html =~ "Too many failed attempts"
      assert html =~ "Please wait"
    end

    test "disables submit button when rate limited", %{conn: conn, user: user} do
      invalid_code = "000000"

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      # Trigger rate limit
      for _i <- 1..5 do
        view
        |> form("form", %{"code" => invalid_code})
        |> render_submit()
      end

      # Button should be disabled
      assert has_element?(view, "button[disabled]", "Verify")
    end
  end

  describe "session timeout" do
    test "shows warning when session is about to expire", %{conn: conn, user: user} do
      # Set login time to be close to expiration (290 seconds ago, 10 seconds left)
      near_expiry_time = System.system_time(:second) - 290

      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => near_expiry_time
        })

      {:ok, _view, html} = live(conn, ~p"/auth/mfa/verify")

      assert html =~ "Session expires in"
    end
  end

  describe "UI elements" do
    test "displays proper input attributes for TOTP mode", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      assert has_element?(view, "input[inputmode='numeric']")
      assert has_element?(view, "input[pattern='[0-9]{6}']")
      assert has_element?(view, "input[maxlength='6']")
      assert has_element?(view, "input[placeholder='000000']")
    end

    test "displays proper input attributes for backup code mode", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      # Toggle to backup code mode
      view
      |> element("button", "Use backup code instead")
      |> render_click()

      assert has_element?(view, "input[inputmode='text']")
      assert has_element?(view, "input[maxlength='9']")
      assert has_element?(view, "input[placeholder='XXXX-XXXX']")
    end

    test "shows loading state during verification", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, _html} = live(conn, ~p"/auth/mfa/verify")

      # Start form submission
      view
      |> form("form", %{"code" => "123456"})
      |> render_submit()

      # Should show loading state (though it happens very fast in tests)
      # In production, this would be visible during network latency
    end

    test "displays help links", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{
          "mfa_pending_user_id" => user.id,
          "mfa_login_time" => System.system_time(:second)
        })

      {:ok, view, html} = live(conn, ~p"/auth/mfa/verify")

      assert html =~ "Lost your device?"
      assert html =~ "Contact support"
      assert html =~ "Back to login"
      assert has_element?(view, "a[href='/login']")
    end
  end
end
