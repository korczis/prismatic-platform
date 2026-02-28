defmodule PrismaticWeb.E2E.ModalDialogsTest do
  @moduledoc """
  Comprehensive E2E tests for Modal Dialogs and Overlays.

  Tests cover:
  - Modal rendering
  - Focus management
  - Keyboard navigation
  - Confirmation dialogs
  - Form modals
  - Nested modals
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :modals

  describe "Modal Dialogs - Basic" do
    @tag :authenticated
    test "modal opens on button click", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal"))
      |> assert_has(css(".modal-backdrop"))
    end

    @tag :authenticated
    test "modal closes on X button", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> click(css(".modal-close-button"))
      |> assert_element_not_present(css(".modal"))
    end

    @tag :authenticated
    test "modal closes on backdrop click", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> click(css(".modal-backdrop"))
      |> assert_element_not_present(css(".modal"))
    end

    @tag :authenticated
    test "modal closes on escape key", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> send_keys([:escape])
      |> assert_element_not_present(css(".modal"))
    end

    @tag :authenticated
    test "modal prevents background scroll", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css("body.modal-open"))
    end
  end

  describe "Modal Dialogs - Focus Management" do
    @tag :authenticated
    test "focus moves to modal on open", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal :focus"))
    end

    @tag :authenticated
    test "focus trapped within modal", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> send_keys([:tab, :tab, :tab, :tab, :tab])
      |> assert_has(css(".modal :focus"))
    end

    @tag :authenticated
    test "focus returns to trigger on close", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> send_keys([:escape])
      |> assert_has(css(".open-modal-button:focus"))
    end
  end

  describe "Modal Dialogs - Confirmation" do
    @tag :authenticated
    test "confirmation dialog displays", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".delete-button"))
      |> assert_has(css(".confirmation-modal"))
      |> assert_has(css(".confirm-button"))
      |> assert_has(css(".cancel-button"))
    end

    @tag :authenticated
    test "cancel prevents action", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".delete-button"))
      |> click(css(".cancel-button"))
      |> assert_element_not_present(css(".confirmation-modal"))
      |> assert_path("/investigations/123")
    end

    @tag :authenticated
    test "confirm executes action", %{session: session} do
      session
      |> visit("/investigations/123")
      |> click(css(".delete-button"))
      |> click(css(".confirm-button"))
      |> assert_path("/investigations")
    end

    @tag :authenticated
    test "destructive confirmation has warning", %{session: session} do
      session
      |> visit("/settings/data")
      |> click(css(".delete-account-button"))
      |> assert_has(css(".destructive-warning"))
      |> assert_has(css(".confirm-button.destructive"))
    end
  end

  describe "Modal Dialogs - Form Modals" do
    @tag :authenticated
    test "form modal displays", %{session: session} do
      session
      |> visit("/agent-registry")
      |> click(css(".create-agent-button"))
      |> assert_has(css(".form-modal"))
      |> assert_has(css("form"))
    end

    @tag :authenticated
    test "form validation in modal", %{session: session} do
      session
      |> visit("/agent-registry")
      |> click(css(".create-agent-button"))
      |> click(css(".submit-button"))
      |> assert_has(css(".field-error"))
    end

    @tag :authenticated
    test "unsaved changes warning on close", %{session: session} do
      session
      |> visit("/agent-registry")
      |> click(css(".create-agent-button"))
      |> fill_in(css("#agent-name"), with: "Test")
      |> click(css(".modal-close-button"))
      |> assert_has(css(".unsaved-changes-warning"))
    end

    @tag :authenticated
    test "form submission closes modal", %{session: session} do
      session
      |> visit("/agent-registry")
      |> click(css(".create-agent-button"))
      |> fill_in(css("#agent-name"), with: "Test Agent")
      |> fill_in(css("#agent-description"), with: "Test description")
      |> click(css(".submit-button"))
      |> wait_for_disappear(css(".form-modal"))
    end
  end

  describe "Modal Dialogs - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "modal has role dialog", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal[role='dialog']"))
    end

    @tag :authenticated
    @tag :a11y
    test "modal has aria-modal", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal[aria-modal='true']"))
    end

    @tag :authenticated
    @tag :a11y
    test "modal has accessible title", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal[aria-labelledby]"))
      |> assert_has(css(".modal-title[id]"))
    end
  end
end
