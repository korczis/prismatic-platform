defmodule PrismaticWeb.E2E.FormValidationTest do
  @moduledoc """
  Comprehensive E2E tests for Form Validation across the platform.

  Tests cover:
  - Real-time validation feedback
  - Server-side validation
  - Field format validation
  - Required field validation
  - Cross-field validation
  - Form submission states
  - Error recovery

  ## Test Categories
  - **Real-time**: As-you-type validation
  - **Submit**: Pre-submission validation
  - **Server**: Backend validation errors
  - **Recovery**: Fixing validation errors
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :forms
  @moduletag :validation

  describe "Form Validation - Investigation Form" do
    @tag :authenticated
    test "investigation form displays all fields", %{session: session} do
      session
      |> visit("/investigations/new")
      |> assert_has(css("#identifier-input"))
      |> assert_has(css("#identifier-type-select"))
      |> assert_has(css("#priority-select"))
      |> assert_has(css("#description-input"))
      |> assert_has(css(".submit-button"))
    end

    @tag :authenticated
    test "email identifier validates format", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "invalid-email")
      |> click(css("#description-input"))
      |> assert_has(css(".field-error", text: "Invalid email format"))
    end

    @tag :authenticated
    test "valid email clears error", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "invalid")
      |> click(css("#description-input"))
      |> assert_has(css(".field-error"))
      |> fill_in(css("#identifier-input"), with: "valid@example.com")
      |> assert_element_not_present(css(".field-error"))
    end

    @tag :authenticated
    test "phone identifier validates format", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='phone']"))
      |> fill_in(css("#identifier-input"), with: "123")
      |> click(css("#description-input"))
      |> assert_has(css(".field-error", text: "Invalid phone number"))
    end

    @tag :authenticated
    test "ICO validates Czech format", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='ico']"))
      |> fill_in(css("#identifier-input"), with: "123")
      |> click(css("#description-input"))
      |> assert_has(css(".field-error", text: "ICO must be 8 digits"))
    end

    @tag :authenticated
    test "valid ICO passes validation", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='ico']"))
      |> fill_in(css("#identifier-input"), with: "12345678")
      |> click(css("#description-input"))
      |> assert_element_not_present(css(".field-error"))
    end

    @tag :authenticated
    test "required fields show error on submit", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css(".field-error", text: "Identifier is required"))
      |> assert_has(css(".field-error", text: "Type is required"))
    end

    @tag :authenticated
    test "description length validation", %{session: session} do
      long_description = String.duplicate("a", 5001)

      session
      |> visit("/investigations/new")
      |> fill_in(css("#description-input"), with: long_description)
      |> assert_has(css(".field-error", text: "maximum 5000 characters"))
    end

    @tag :authenticated
    test "character counter updates in real-time", %{session: session} do
      session
      |> visit("/investigations/new")
      |> fill_in(css("#description-input"), with: "Test description")
      |> assert_has(css(".character-count", text: "16 / 5000"))
    end
  end

  describe "Form Validation - Profile Form" do
    @tag :authenticated
    test "profile form displays user data", %{session: session, user: user} do
      session
      |> visit("/profile")
      |> assert_has(css("#email-input[value='#{user.email}']"))
    end

    @tag :authenticated
    test "email change requires confirmation", %{session: session} do
      session
      |> visit("/profile")
      |> fill_in(css("#email-input"), with: "new@example.com")
      |> click(css(".save-button"))
      |> assert_has(css(".confirmation-modal", text: "Confirm email change"))
    end

    @tag :authenticated
    test "password change requires current password", %{session: session} do
      session
      |> visit("/profile/security")
      |> fill_in(css("#new-password-input"), with: "NewPassword123!")
      |> fill_in(css("#confirm-password-input"), with: "NewPassword123!")
      |> click(css(".save-button"))
      |> assert_has(css(".field-error", text: "Current password is required"))
    end

    @tag :authenticated
    test "password confirmation must match", %{session: session} do
      session
      |> visit("/profile/security")
      |> fill_in(css("#current-password-input"), with: "OldPassword")
      |> fill_in(css("#new-password-input"), with: "NewPassword123!")
      |> fill_in(css("#confirm-password-input"), with: "DifferentPassword!")
      |> click(css(".save-button"))
      |> assert_has(css(".field-error", text: "Passwords do not match"))
    end
  end

  describe "Form Validation - Agent Configuration Form" do
    @tag :authenticated
    test "agent name is required", %{session: session} do
      session
      |> visit("/agent-builder")
      |> click(css(".next-step-button"))
      |> assert_has(css(".field-error", text: "Name is required"))
    end

    @tag :authenticated
    test "agent name minimum length", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "AB")
      |> click(css("#agent-description"))
      |> assert_has(css(".field-error", text: "at least 3 characters"))
    end

    @tag :authenticated
    test "agent name special characters validation", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "Agent <script>")
      |> click(css("#agent-description"))
      |> assert_has(css(".field-error", text: "Invalid characters"))
    end

    @tag :authenticated
    test "temperature range validation", %{session: session} do
      session
      |> visit("/agent-builder?step=model")
      |> execute_script("document.querySelector('#temperature').value = 2.5")
      |> execute_script("document.querySelector('#temperature').dispatchEvent(new Event('change'))")
      |> assert_has(css(".field-error", text: "must be between 0 and 2"))
    end

    @tag :authenticated
    test "max tokens validation", %{session: session} do
      session
      |> visit("/agent-builder?step=model")
      |> fill_in(css("#max-tokens"), with: "1000000")
      |> click(css("#temperature"))
      |> assert_has(css(".field-error", text: "exceeds model limit"))
    end
  end

  describe "Form Validation - Search/Filter Forms" do
    @tag :authenticated
    test "date range validation", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".filter-button"))
      |> fill_in(css("#start-date"), with: "2025-12-01")
      |> fill_in(css("#end-date"), with: "2025-11-01")
      |> click(css(".apply-filter-button"))
      |> assert_has(css(".field-error", text: "End date must be after start date"))
    end

    @tag :authenticated
    test "search query minimum length", %{session: session} do
      session
      |> visit("/investigations")
      |> fill_in(css(".search-input"), with: "ab")
      |> send_keys([:enter])
      |> assert_has(css(".search-hint", text: "Enter at least 3 characters"))
    end

    @tag :authenticated
    test "search with special characters is sanitized", %{session: session} do
      session
      |> visit("/investigations")
      |> fill_in(css(".search-input"), with: "test'; DROP TABLE --")
      |> send_keys([:enter])
      |> assert_element_not_present(css(".error-message"))
    end
  end

  describe "Form Validation - Real-time Feedback" do
    @tag :authenticated
    test "field validation triggers on blur", %{session: session} do
      session
      |> visit("/investigations/new")
      |> fill_in(css("#identifier-input"), with: "")
      |> click(css("#description-input"))
      |> assert_has(css(".field-error"))
    end

    @tag :authenticated
    test "field validation triggers after delay on input", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "test")
      # Wait for debounce
      |> execute_script("await new Promise(r => setTimeout(r, 500))")
      |> assert_has(css(".field-error", text: "Invalid email"))
    end

    @tag :authenticated
    test "success indicator shows for valid field", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "valid@example.com")
      |> click(css("#description-input"))
      |> assert_has(css(".field-success"))
    end

    @tag :authenticated
    test "validation state persists during form navigation", %{session: session} do
      session
      |> visit("/agent-builder")
      |> fill_in(css("#agent-name"), with: "AB")
      |> click(css("#agent-description"))
      |> assert_has(css(".field-error"))
      |> click(css(".step[data-step='capabilities']"))
      |> click(css(".step[data-step='basic']"))
      |> assert_has(css(".field-error"))
    end
  end

  describe "Form Validation - Submission States" do
    @tag :authenticated
    test "submit button disabled during validation", %{session: session} do
      session
      |> visit("/investigations/new")
      |> assert_has(css(".submit-button"))
      |> fill_in(css("#identifier-input"), with: "test")
      |> assert_has(css(".submit-button[disabled]"))
    end

    @tag :authenticated
    test "submit button enabled when form valid", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "test@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> assert_element_not_present(css(".submit-button[disabled]"))
    end

    @tag :authenticated
    test "loading indicator during submission", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "test@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> click(css(".submit-button"))
      |> assert_has(css(".submit-button .loading-spinner"))
    end

    @tag :authenticated
    test "form disabled during submission", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "test@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> click(css(".submit-button"))
      |> assert_has(css("form.submitting"))
    end
  end

  describe "Form Validation - Error Recovery" do
    @tag :authenticated
    test "server error displays message", %{session: session} do
      session
      |> visit("/investigations/new?simulate_server_error=true")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "test@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> click(css(".submit-button"))
      |> assert_has(css(".alert-danger", text: "Server error"))
    end

    @tag :authenticated
    test "form data preserved after server error", %{session: session} do
      session
      |> visit("/investigations/new?simulate_server_error=true")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "preserved@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> click(css(".submit-button"))
      |> assert_has(css("#identifier-input[value='preserved@example.com']"))
    end

    @tag :authenticated
    test "can retry after error", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css(".field-error"))
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "retry@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> click(css(".submit-button"))
      |> assert_path("/investigations/:id")
    end

    @tag :authenticated
    test "validation errors scrolls to first error", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> execute_script(
        "return document.querySelector('.field-error').getBoundingClientRect().top < window.innerHeight"
      )
    end
  end

  describe "Form Validation - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "error messages are announced to screen readers", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css(".field-error[role='alert']"))
    end

    @tag :authenticated
    @tag :a11y
    test "invalid fields have aria-invalid", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css("#identifier-input[aria-invalid='true']"))
    end

    @tag :authenticated
    @tag :a11y
    test "error messages linked via aria-describedby", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css("#identifier-input[aria-describedby]"))
    end

    @tag :authenticated
    @tag :a11y
    test "focus moves to first error on submit", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".submit-button"))
      |> assert_has(css("#identifier-input:focus"))
    end
  end
end
