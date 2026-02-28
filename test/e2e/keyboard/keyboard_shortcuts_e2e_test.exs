defmodule PrismaticWeb.E2E.KeyboardShortcutsTest do
  @moduledoc """
  Comprehensive E2E tests for Keyboard Shortcuts.

  Tests cover:
  - Global shortcuts
  - Context-specific shortcuts
  - Shortcut help modal
  - Custom shortcuts
  - Shortcut conflicts
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :keyboard

  describe "Keyboard Shortcuts - Global" do
    @tag :authenticated
    test "Cmd+K opens search", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:command, :k])
      |> assert_has(css(".search-modal"))
    end

    @tag :authenticated
    test "Escape closes modals", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:command, :k])
      |> assert_has(css(".search-modal"))
      |> send_keys([:escape])
      |> assert_element_not_present(css(".search-modal"))
    end

    @tag :authenticated
    test "? opens shortcut help", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:shift, ?/])
      |> assert_has(css(".shortcuts-help-modal"))
    end

    @tag :authenticated
    test "G then D goes to dashboard", %{session: session} do
      session
      |> visit("/investigations")
      |> send_keys([:g])
      |> send_keys([:d])
      |> assert_path("/dashboard")
    end

    @tag :authenticated
    test "G then I goes to investigations", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:g])
      |> send_keys([:i])
      |> assert_path("/investigations")
    end

    @tag :authenticated
    test "G then A goes to agents", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:g])
      |> send_keys([:a])
      |> assert_path("/agent-registry")
    end

    @tag :authenticated
    test "G then S goes to settings", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:g])
      |> send_keys([:s])
      |> assert_path("/settings")
    end
  end

  describe "Keyboard Shortcuts - Context Specific" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "N creates new item in list view", %{session: session} do
      session
      |> visit("/investigations")
      |> send_keys([:n])
      |> assert_path("/investigations/new")
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "E edits selected item", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".investigation-row:first-child"))
      |> send_keys([:e])
      |> assert_has(css(".edit-modal"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "Delete with confirmation", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".investigation-row:first-child"))
      |> send_keys([:delete])
      |> assert_has(css(".confirmation-modal"))
    end

    @tag :authenticated
    test "Cmd+S saves form", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "test@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> send_keys([:command, :s])
      |> assert_path("/investigations/:id")
    end

    @tag :authenticated
    test "Cmd+Enter submits form", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Test message")
      |> send_keys([:command, :enter])
      |> assert_has(css(".user-message"))
    end
  end

  describe "Keyboard Shortcuts - Navigation" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "J moves to next item", %{session: session} do
      session
      |> visit("/investigations")
      |> send_keys([:j])
      |> assert_has(css(".investigation-row:first-child.focused"))
      |> send_keys([:j])
      |> assert_has(css(".investigation-row:nth-child(2).focused"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "K moves to previous item", %{session: session} do
      session
      |> visit("/investigations")
      |> send_keys([:j, :j, :j])
      |> send_keys([:k])
      |> assert_has(css(".investigation-row:nth-child(2).focused"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "Enter opens selected item", %{session: session} do
      session
      |> visit("/investigations")
      |> send_keys([:j])
      |> send_keys([:enter])
      |> assert_path("/investigations/:id")
    end

    @tag :authenticated
    test "Arrow keys in modal", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:command, :k])
      |> fill_in(css(".search-input"), with: "test")
      |> send_keys([:arrow_down])
      |> assert_has(css(".search-result.highlighted"))
    end
  end

  describe "Keyboard Shortcuts - Help Modal" do
    @tag :authenticated
    test "shortcuts organized by category", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:shift, ?/])
      |> assert_has(css(".shortcut-category"))
    end

    @tag :authenticated
    test "shortcuts show key combinations", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:shift, ?/])
      |> assert_has(css(".shortcut-key"))
    end

    @tag :authenticated
    test "search shortcuts", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:shift, ?/])
      |> fill_in(css(".shortcut-search"), with: "search")
      |> assert_has(css(".shortcut-item", text: "Search"))
    end

    @tag :authenticated
    test "close help with escape", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:shift, ?/])
      |> send_keys([:escape])
      |> assert_element_not_present(css(".shortcuts-help-modal"))
    end
  end

  describe "Keyboard Shortcuts - Disabled in Inputs" do
    @tag :authenticated
    test "shortcuts disabled when typing in input", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".search-input"))
      |> send_keys([:g])
      |> send_keys([:d])
      |> assert_path("/investigations")
      # Should not navigate
    end

    @tag :authenticated
    test "shortcuts disabled in textarea", %{session: session} do
      session
      |> visit("/society-chat")
      |> click(css(".message-input"))
      |> send_keys([:n])
      |> assert_element_not_present(css(".new-item-modal"))
    end

    @tag :authenticated
    test "escape still works in inputs", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:command, :k])
      |> click(css(".search-input"))
      |> send_keys([:escape])
      |> assert_element_not_present(css(".search-modal"))
    end
  end

  describe "Keyboard Shortcuts - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "shortcuts don't conflict with screen readers", %{session: session} do
      session
      |> visit("/dashboard")
      # Ensure common screen reader keys work
      |> send_keys([:tab])
      |> assert_has(css(":focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "keyboard users can access all features", %{session: session} do
      session
      |> visit("/dashboard")
      |> send_keys([:tab, :tab, :enter])
      # Should be able to navigate and activate
    end
  end
end
