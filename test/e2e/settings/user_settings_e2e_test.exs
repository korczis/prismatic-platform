defmodule PrismaticWeb.E2E.UserSettingsTest do
  @moduledoc """
  Comprehensive E2E tests for User Settings pages.

  Tests cover:
  - Profile settings
  - Security settings
  - Notification preferences
  - Display preferences
  - API keys management
  - Session management
  - Data export/deletion

  ## Test Categories
  - **Profile**: Name, email, avatar
  - **Security**: Password, MFA, sessions
  - **Notifications**: Email, push, in-app
  - **Preferences**: Theme, language, display
  - **API**: Key management
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :settings

  describe "User Settings - Navigation" do
    @tag :authenticated
    test "settings accessible from user menu", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".user-menu"))
      |> click(css(".settings-link"))
      |> assert_path("/settings")
    end

    @tag :authenticated
    test "settings sidebar shows all sections", %{session: session} do
      session
      |> visit("/settings")
      |> assert_has(css(".settings-nav"))
      |> assert_has(css(".nav-item[data-section='profile']"))
      |> assert_has(css(".nav-item[data-section='security']"))
      |> assert_has(css(".nav-item[data-section='notifications']"))
      |> assert_has(css(".nav-item[data-section='preferences']"))
      |> assert_has(css(".nav-item[data-section='api']"))
    end

    @tag :authenticated
    test "can navigate between settings sections", %{session: session} do
      session
      |> visit("/settings")
      |> click(css(".nav-item[data-section='security']"))
      |> assert_path("/settings/security")
      |> assert_has(css(".security-settings"))
    end
  end

  describe "User Settings - Profile" do
    @tag :authenticated
    test "displays current user info", %{session: session, user: user} do
      session
      |> visit("/settings/profile")
      |> assert_has(css("#email-input[value='#{user.email}']"))
    end

    @tag :authenticated
    test "can update display name", %{session: session} do
      session
      |> visit("/settings/profile")
      |> fill_in(css("#display-name"), with: "New Display Name")
      |> click(css(".save-profile-button"))
      |> assert_has(css(".alert-success", text: "Profile updated"))
    end

    @tag :authenticated
    test "email change requires confirmation", %{session: session} do
      session
      |> visit("/settings/profile")
      |> fill_in(css("#email-input"), with: "newemail@example.com")
      |> click(css(".save-profile-button"))
      |> assert_has(css(".email-confirmation-modal"))
    end

    @tag :authenticated
    test "can upload avatar", %{session: session} do
      session
      |> visit("/settings/profile")
      |> assert_has(css(".avatar-upload"))
      |> click(css(".change-avatar-button"))
      |> assert_has(css(".avatar-upload-modal"))
    end

    @tag :authenticated
    test "avatar preview shown", %{session: session} do
      session
      |> visit("/settings/profile")
      |> assert_has(css(".avatar-preview"))
    end

    @tag :authenticated
    test "can remove avatar", %{session: session} do
      session
      |> visit("/settings/profile")
      |> click(css(".remove-avatar-button"))
      |> assert_has(css(".confirm-remove-modal"))
    end
  end

  describe "User Settings - Security" do
    @tag :authenticated
    test "password change form displayed", %{session: session} do
      session
      |> visit("/settings/security")
      |> assert_has(css("#current-password"))
      |> assert_has(css("#new-password"))
      |> assert_has(css("#confirm-password"))
    end

    @tag :authenticated
    test "password strength indicator", %{session: session} do
      session
      |> visit("/settings/security")
      |> fill_in(css("#new-password"), with: "weak")
      |> assert_has(css(".password-strength.weak"))
      |> fill_in(css("#new-password"), with: "StrongP@ssw0rd123!")
      |> assert_has(css(".password-strength.strong"))
    end

    @tag :authenticated
    test "password mismatch error", %{session: session} do
      session
      |> visit("/settings/security")
      |> fill_in(css("#current-password"), with: "currentpass")
      |> fill_in(css("#new-password"), with: "NewPassword123!")
      |> fill_in(css("#confirm-password"), with: "DifferentPassword123!")
      |> click(css(".change-password-button"))
      |> assert_has(css(".field-error", text: "Passwords do not match"))
    end

    @tag :authenticated
    test "MFA setup available", %{session: session} do
      session
      |> visit("/settings/security")
      |> assert_has(css(".mfa-section"))
      |> assert_has(css(".enable-mfa-button"))
    end

    @tag :authenticated
    test "MFA setup shows QR code", %{session: session} do
      session
      |> visit("/settings/security")
      |> click(css(".enable-mfa-button"))
      |> assert_has(css(".mfa-setup-modal"))
      |> assert_has(css(".qr-code"))
      |> assert_has(css(".backup-codes"))
    end

    @tag :authenticated
    test "active sessions list", %{session: session} do
      session
      |> visit("/settings/security")
      |> assert_has(css(".active-sessions"))
      |> assert_has(css(".session-item"))
    end

    @tag :authenticated
    test "can revoke other sessions", %{session: session} do
      session
      |> visit("/settings/security")
      |> click(css(".session-item:not(.current) .revoke-button"))
      |> assert_has(css(".confirm-revoke-modal"))
    end

    @tag :authenticated
    test "can revoke all other sessions", %{session: session} do
      session
      |> visit("/settings/security")
      |> click(css(".revoke-all-sessions-button"))
      |> assert_has(css(".confirm-revoke-all-modal"))
    end
  end

  describe "User Settings - Notifications" do
    @tag :authenticated
    test "notification preferences displayed", %{session: session} do
      session
      |> visit("/settings/notifications")
      |> assert_has(css(".notification-category"))
      |> assert_has(css(".notification-toggle"))
    end

    @tag :authenticated
    test "can toggle email notifications", %{session: session} do
      session
      |> visit("/settings/notifications")
      |> click(css(".notification-toggle[data-type='email']"))
      |> assert_has(css(".notification-toggle[data-type='email'].enabled"))
    end

    @tag :authenticated
    test "can toggle push notifications", %{session: session} do
      session
      |> visit("/settings/notifications")
      |> click(css(".notification-toggle[data-type='push']"))
      |> assert_has(css(".browser-permission-prompt"))
    end

    @tag :authenticated
    test "notification frequency selection", %{session: session} do
      session
      |> visit("/settings/notifications")
      |> click(css(".frequency-select"))
      |> assert_has(css(".frequency-option[data-value='immediate']"))
      |> assert_has(css(".frequency-option[data-value='daily']"))
      |> assert_has(css(".frequency-option[data-value='weekly']"))
    end

    @tag :authenticated
    test "category-specific settings", %{session: session} do
      session
      |> visit("/settings/notifications")
      |> assert_has(css(".category[data-category='investigations']"))
      |> assert_has(css(".category[data-category='agents']"))
      |> assert_has(css(".category[data-category='system']"))
    end

    @tag :authenticated
    test "quiet hours configuration", %{session: session} do
      session
      |> visit("/settings/notifications")
      |> assert_has(css(".quiet-hours-toggle"))
      |> click(css(".quiet-hours-toggle"))
      |> assert_has(css(".quiet-hours-config"))
      |> assert_has(css("#quiet-start-time"))
      |> assert_has(css("#quiet-end-time"))
    end
  end

  describe "User Settings - Preferences" do
    @tag :authenticated
    test "theme selection", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> assert_has(css(".theme-selector"))
      |> click(css(".theme-option[data-theme='dark']"))
      |> assert_has(css("html.dark"))
    end

    @tag :authenticated
    test "language selection", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> assert_has(css(".language-select"))
      |> click(css(".language-select"))
      |> assert_has(css(".language-option[data-lang='cs']", text: "Czech"))
    end

    @tag :authenticated
    test "timezone selection", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> assert_has(css(".timezone-select"))
    end

    @tag :authenticated
    test "date format selection", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> assert_has(css(".date-format-select"))
      |> click(css(".date-format-select"))
      |> assert_has(css(".format-option"))
    end

    @tag :authenticated
    test "dashboard layout preference", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> assert_has(css(".layout-selector"))
      |> click(css(".layout-option[data-layout='compact']"))
      |> assert_has(css(".layout-option[data-layout='compact'].selected"))
    end

    @tag :authenticated
    test "auto-refresh toggle", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> assert_has(css(".auto-refresh-toggle"))
      |> assert_has(css(".refresh-interval-select"))
    end
  end

  describe "User Settings - API Keys" do
    @tag :authenticated
    test "API keys section displayed", %{session: session} do
      session
      |> visit("/settings/api")
      |> assert_has(css(".api-keys-section"))
    end

    @tag :authenticated
    test "can create new API key", %{session: session} do
      session
      |> visit("/settings/api")
      |> click(css(".create-api-key-button"))
      |> assert_has(css(".create-key-modal"))
      |> fill_in(css("#key-name"), with: "My API Key")
      |> click(css(".create-button"))
      |> assert_has(css(".new-key-display"))
    end

    @tag :authenticated
    test "API key shown only once", %{session: session} do
      session
      |> visit("/settings/api")
      |> click(css(".create-api-key-button"))
      |> fill_in(css("#key-name"), with: "Test Key")
      |> click(css(".create-button"))
      |> assert_has(css(".key-warning", text: "shown only once"))
      |> assert_has(css(".copy-key-button"))
    end

    @tag :authenticated
    test "existing keys listed with last used", %{session: session} do
      session
      |> visit("/settings/api")
      |> assert_has(css(".api-key-item"))
      |> assert_has(css(".key-name"))
      |> assert_has(css(".key-last-used"))
    end

    @tag :authenticated
    test "can revoke API key", %{session: session} do
      session
      |> visit("/settings/api")
      |> click(css(".api-key-item:first-child .revoke-button"))
      |> assert_has(css(".confirm-revoke-modal"))
      |> click(css(".confirm-revoke-button"))
      |> assert_has(css(".alert-success", text: "Key revoked"))
    end

    @tag :authenticated
    test "API documentation link available", %{session: session} do
      session
      |> visit("/settings/api")
      |> assert_has(css(".api-docs-link"))
    end
  end

  describe "User Settings - Data Management" do
    @tag :authenticated
    test "data export option available", %{session: session} do
      session
      |> visit("/settings/data")
      |> assert_has(css(".export-data-button"))
    end

    @tag :authenticated
    test "data export shows format options", %{session: session} do
      session
      |> visit("/settings/data")
      |> click(css(".export-data-button"))
      |> assert_has(css(".export-modal"))
      |> assert_has(css(".format-option[data-format='json']"))
      |> assert_has(css(".format-option[data-format='csv']"))
    end

    @tag :authenticated
    test "account deletion option", %{session: session} do
      session
      |> visit("/settings/data")
      |> assert_has(css(".delete-account-section"))
      |> assert_has(css(".delete-account-button"))
    end

    @tag :authenticated
    test "account deletion requires confirmation", %{session: session} do
      session
      |> visit("/settings/data")
      |> click(css(".delete-account-button"))
      |> assert_has(css(".delete-confirmation-modal"))
      |> assert_has(css("#confirm-email"))
      |> assert_has(css("#confirm-password"))
    end
  end

  describe "User Settings - Saving" do
    @tag :authenticated
    test "unsaved changes warning", %{session: session} do
      session
      |> visit("/settings/profile")
      |> fill_in(css("#display-name"), with: "Changed Name")
      |> click(css(".nav-item[data-section='security']"))
      |> assert_has(css(".unsaved-changes-modal"))
    end

    @tag :authenticated
    test "can discard unsaved changes", %{session: session} do
      session
      |> visit("/settings/profile")
      |> fill_in(css("#display-name"), with: "Changed Name")
      |> click(css(".nav-item[data-section='security']"))
      |> click(css(".discard-changes-button"))
      |> assert_path("/settings/security")
    end

    @tag :authenticated
    test "save confirmation shown", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> click(css(".theme-option[data-theme='dark']"))
      |> click(css(".save-preferences-button"))
      |> assert_has(css(".alert-success"))
    end

    @tag :authenticated
    test "reset to defaults option", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> click(css(".reset-defaults-button"))
      |> assert_has(css(".confirm-reset-modal"))
    end
  end

  describe "User Settings - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "settings navigation is keyboard accessible", %{session: session} do
      session
      |> visit("/settings")
      |> send_keys([:tab])
      |> assert_has(css(".nav-item:focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "form fields have labels", %{session: session} do
      session
      |> visit("/settings/profile")
      |> assert_has(css("label[for='display-name']"))
      |> assert_has(css("label[for='email-input']"))
    end

    @tag :authenticated
    @tag :a11y
    test "toggle switches have accessible names", %{session: session} do
      session
      |> visit("/settings/notifications")
      |> assert_has(css(".notification-toggle[aria-label]"))
    end

    @tag :authenticated
    @tag :a11y
    test "save confirmation announced", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> click(css(".save-preferences-button"))
      |> assert_has(css("[role='alert']"))
    end
  end
end
