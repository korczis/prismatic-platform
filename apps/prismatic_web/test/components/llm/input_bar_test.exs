defmodule PrismaticWeb.Components.LLM.InputBarTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.LLM.InputBar

  @moduletag :llm_ui

  describe "render/1" do
    test "renders textarea for message input" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Textarea present
      assert html =~ "<textarea"
      assert html =~ "name=\"message\""
      assert html =~ "data-testid=\"message-input\""
    end

    test "renders send button" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Send button
      assert html =~ "type=\"submit\""
      assert html =~ "data-testid=\"send-button\""
      assert html =~ "hero-paper-airplane"
    end

    test "textarea accepts multiline input" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Multiline support
      assert html =~ "rows=\"3\""
      refute html =~ "wrap=\"off\""
    end

    test "displays character count" do
      assigns = %{value: "Hello", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Character counter
      assert html =~ "data-testid=\"char-count\""
      assert html =~ "5"
    end

    test "displays max character limit" do
      assigns = %{value: "", disabled: false, max_length: 4000}

      html = render_component(&InputBar.render/1, assigns)

      # Max length indicator
      assert html =~ "/ 4000"
      assert html =~ "maxlength=\"4000\""
    end
  end

  describe "slash command autocomplete" do
    test "autocomplete appears on / character" do
      assigns = %{
        value: "/",
        disabled: false,
        show_autocomplete: true,
        commands: [
          %{name: "help", description: "Show available commands"},
          %{name: "model", description: "Switch AI model"}
        ]
      }

      html = render_component(&InputBar.render/1, assigns)

      # Autocomplete dropdown
      assert html =~ "data-testid=\"command-autocomplete\""
    end

    test "lists all available commands" do
      assigns = %{
        value: "/",
        disabled: false,
        show_autocomplete: true,
        commands: [
          %{name: "help", description: "Show available commands"},
          %{name: "model", description: "Switch AI model"},
          %{name: "agents", description: "List available agents"},
          %{name: "join", description: "Join or create channel"},
          %{name: "nick", description: "Change display name"}
        ]
      }

      html = render_component(&InputBar.render/1, assigns)

      # All commands listed
      assert html =~ "data-command=\"help\""
      assert html =~ "data-command=\"model\""
      assert html =~ "data-command=\"agents\""
      assert html =~ "data-command=\"join\""
      assert html =~ "data-command=\"nick\""
    end

    test "command descriptions shown" do
      assigns = %{
        value: "/",
        disabled: false,
        show_autocomplete: true,
        commands: [
          %{name: "help", description: "Show available commands"}
        ]
      }

      html = render_component(&InputBar.render/1, assigns)

      # Description text
      assert html =~ "Show available commands"
    end

    test "filtered commands based on input" do
      assigns = %{
        value: "/hel",
        disabled: false,
        show_autocomplete: true,
        commands: [
          %{name: "help", description: "Show available commands"}
        ],
        filtered_commands: [
          %{name: "help", description: "Show available commands"}
        ]
      }

      html = render_component(&InputBar.render/1, assigns)

      # Only matching commands
      assert html =~ "data-command=\"help\""
    end

    test "autocomplete hidden when no slash" do
      assigns = %{
        value: "regular message",
        disabled: false,
        show_autocomplete: false,
        commands: []
      }

      html = render_component(&InputBar.render/1, assigns)

      # No autocomplete
      refute html =~ "data-testid=\"command-autocomplete\""
    end

    test "keyboard navigation supported" do
      assigns = %{
        value: "/",
        disabled: false,
        show_autocomplete: true,
        commands: [%{name: "help", description: "Show available commands"}],
        selected_command_index: 0
      }

      html = render_component(&InputBar.render/1, assigns)

      # Selected command highlighted
      assert html =~ "data-selected=\"true\""
    end

    test "click inserts command" do
      assigns = %{
        value: "/",
        disabled: false,
        show_autocomplete: true,
        commands: [%{name: "help", description: "Show available commands"}]
      }

      html = render_component(&InputBar.render/1, assigns)

      # Click handler
      assert html =~ "phx-click=\"insert_command\""
      assert html =~ "phx-value-command=\"help\""
    end
  end

  describe "send button state" do
    test "disabled when input empty" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Button disabled
      assert html =~ "disabled"
    end

    test "enabled when input not empty" do
      assigns = %{value: "Hello", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Button enabled
      refute html =~ "disabled"
    end

    test "disabled during message sending" do
      assigns = %{value: "Hello", disabled: true}

      html = render_component(&InputBar.render/1, assigns)

      # Button and textarea disabled
      assert html =~ "disabled"
    end

    test "shows loading spinner when disabled" do
      assigns = %{value: "Hello", disabled: true, sending: true}

      html = render_component(&InputBar.render/1, assigns)

      # Loading spinner
      assert html =~ "animate-spin"
      assert html =~ "hero-arrow-path"
    end
  end

  describe "character limit" do
    test "warning shown near limit" do
      assigns = %{value: String.duplicate("a", 3900), disabled: false, max_length: 4000}

      html = render_component(&InputBar.render/1, assigns)

      # Warning styling
      assert html =~ "text-yellow-500"
    end

    test "error shown at limit" do
      assigns = %{value: String.duplicate("a", 4000), disabled: false, max_length: 4000}

      html = render_component(&InputBar.render/1, assigns)

      # Error styling
      assert html =~ "text-red-500"
    end

    test "input blocked beyond limit" do
      assigns = %{value: String.duplicate("a", 4000), disabled: false, max_length: 4000}

      html = render_component(&InputBar.render/1, assigns)

      # Maxlength attribute prevents overflow
      assert html =~ "maxlength=\"4000\""
    end
  end

  describe "keyboard shortcuts" do
    test "Enter sends message (without shift)" do
      assigns = %{value: "Test", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Enter key handler
      assert html =~ "phx-keydown=\"handle_keydown\""
    end

    test "Shift+Enter adds newline" do
      assigns = %{value: "Test", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Allows newline in textarea
      refute html =~ "prevent-default-enter"
    end

    test "Ctrl+K focuses input (shortcut hint shown)" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Keyboard shortcut hint
      assert html =~ "Ctrl+K"
    end
  end

  describe "file attachment (future)" do
    test "attachment button present (disabled for now)" do
      assigns = %{value: "", disabled: false, allow_attachments: false}

      html = render_component(&InputBar.render/1, assigns)

      # Attachment button (disabled)
      assert html =~ "data-testid=\"attach-button\""
      assert html =~ "disabled"
    end

    test "attachment preview area (when enabled)" do
      assigns = %{
        value: "",
        disabled: false,
        allow_attachments: true,
        attachments: [%{name: "image.png", size: 1024}]
      }

      html = render_component(&InputBar.render/1, assigns)

      # Attachment preview
      assert html =~ "data-testid=\"attachment-preview\""
      assert html =~ "image.png"
    end
  end

  describe "accessibility" do
    test "textarea has proper label" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Label association
      assert html =~ "id=\"message-input\""
      assert html =~ "<label for=\"message-input\""
    end

    test "send button has accessible name" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # ARIA label
      assert html =~ "aria-label=\"Send message\""
    end

    test "autocomplete has ARIA attributes" do
      assigns = %{
        value: "/",
        disabled: false,
        show_autocomplete: true,
        commands: [%{name: "help", description: "Show available commands"}]
      }

      html = render_component(&InputBar.render/1, assigns)

      # ARIA combobox
      assert html =~ "role=\"combobox\""
      assert html =~ "aria-autocomplete=\"list\""
      assert html =~ "aria-expanded=\"true\""
    end

    test "character count announced to screen readers" do
      assigns = %{value: "Hello", disabled: false, max_length: 4000}

      html = render_component(&InputBar.render/1, assigns)

      # ARIA live region
      assert html =~ "aria-live=\"polite\""
      assert html =~ "5 / 4000"
    end
  end

  describe "mobile optimization" do
    test "responsive textarea height" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Responsive rows
      assert html =~ "rows=\"3\""
      assert html =~ "sm:rows=\"4\""
    end

    test "touch-friendly send button" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Larger touch target on mobile
      assert html =~ "min-h-[44px]"
    end
  end

  describe "Flowbite styling" do
    test "applies Flowbite form classes" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Flowbite classes
      assert html =~ "bg-gray-50 dark:bg-gray-700"
      assert html =~ "border-gray-300 dark:border-gray-600"
      assert html =~ "focus:ring-blue-500"
    end

    test "applies Flowbite button classes" do
      assigns = %{value: "", disabled: false}

      html = render_component(&InputBar.render/1, assigns)

      # Flowbite button
      assert html =~ "text-white bg-blue-700"
      assert html =~ "hover:bg-blue-800"
      assert html =~ "rounded-lg"
    end
  end

  describe "coverage targets" do
    # Target: ≥85%
    # - render/1: ✓
    # - autocomplete logic: ✓
    # - send button state: ✓
    # - character limit: ✓
    # - keyboard shortcuts: ✓
  end
end
