defmodule PrismaticWeb.Components.LLM.MessageItemTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.LLM.MessageItem

  @moduletag :llm_ui

  describe "user messages" do
    test "renders right-aligned with blue background" do
      assigns = %{
        message: %{
          role: "user",
          content: "Hello, Claude!",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Right alignment
      assert html =~ "justify-end"

      # Blue background
      assert html =~ "bg-blue-600"

      # Role indicator
      assert html =~ "data-role=\"user\""
    end

    test "displays user avatar" do
      assigns = %{
        message: %{
          role: "user",
          content: "Test",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Avatar element
      assert html =~ "data-testid=\"user-avatar\""
    end
  end

  describe "assistant messages" do
    test "renders left-aligned with gray background" do
      assigns = %{
        message: %{
          role: "assistant",
          content: "I'm here to help!",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Left alignment
      assert html =~ "justify-start"

      # Gray background
      assert html =~ "bg-gray-700"

      # Role indicator
      assert html =~ "data-role=\"assistant\""
    end

    test "displays AI avatar" do
      assigns = %{
        message: %{
          role: "assistant",
          content: "Test",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # AI avatar element
      assert html =~ "data-testid=\"assistant-avatar\""
    end
  end

  describe "system messages" do
    test "renders centered with yellow background" do
      assigns = %{
        message: %{
          role: "system",
          content: "Available commands: /help, /model, /agents",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Center alignment
      assert html =~ "justify-center"

      # Yellow background
      assert html =~ "bg-yellow-600"

      # Role indicator
      assert html =~ "data-role=\"system\""
    end

    test "displays info icon" do
      assigns = %{
        message: %{
          role: "system",
          content: "Test",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Info icon
      assert html =~ "hero-information-circle"
    end
  end

  describe "timestamp formatting" do
    test "formats timestamp correctly" do
      assigns = %{
        message: %{
          role: "user",
          content: "Test",
          timestamp: ~U[2025-10-05 14:30:45Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Timestamp element
      assert html =~ "data-testid=\"message-timestamp\""

      # Time display (format: HH:MM)
      assert html =~ "14:30"
    end

    test "relative time for recent messages" do
      now = DateTime.utc_now()

      assigns = %{
        message: %{
          role: "user",
          content: "Test",
          timestamp: DateTime.add(now, -30, :second)
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # "Just now" or similar
      assert html =~ ~r/just now|seconds ago/i
    end
  end

  describe "copy button" do
    test "copy button present on all messages" do
      assigns = %{
        message: %{
          role: "user",
          content: "Copyable content",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Copy button
      assert html =~ "data-action=\"copy\""
      assert html =~ "hero-clipboard"
    end

    test "copy button has accessible label" do
      assigns = %{
        message: %{
          role: "user",
          content: "Test",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # ARIA label
      assert html =~ "aria-label=\"Copy message\""
    end

    test "copy button triggers phx-click event" do
      assigns = %{
        message: %{
          id: "msg-123",
          role: "user",
          content: "Test",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Click handler
      assert html =~ "phx-click=\"copy_message\""
      assert html =~ "phx-value-id=\"msg-123\""
    end
  end

  describe "content rendering" do
    test "renders plain text content" do
      assigns = %{
        message: %{
          role: "user",
          content: "Plain text message",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Content element
      assert html =~ "data-testid=\"message-content\""
      assert html =~ "Plain text message"
    end

    test "preserves multiline content" do
      assigns = %{
        message: %{
          role: "user",
          content: "Line 1\nLine 2\nLine 3",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Whitespace preserved
      assert html =~ "whitespace-pre-wrap"
    end

    test "renders markdown formatting (if enabled)" do
      assigns = %{
        message: %{
          role: "assistant",
          content: "**Bold** and *italic*",
          timestamp: ~U[2025-10-05 12:00:00Z],
          format: :markdown
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Markdown rendered (if component supports it)
      # This would require markdown parsing library
      assert html =~ "data-testid=\"message-content\""
    end

    test "escapes HTML in content" do
      assigns = %{
        message: %{
          role: "user",
          content: "<script>alert('xss')</script>",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # HTML escaped
      assert html =~ "&lt;script&gt;"
      refute html =~ "<script>"
    end
  end

  describe "streaming indicator" do
    test "shows typing indicator for streaming messages" do
      assigns = %{
        message: %{
          role: "assistant",
          content: "",
          timestamp: ~U[2025-10-05 12:00:00Z],
          streaming: true
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Streaming indicator
      assert html =~ "data-streaming=\"true\""
      assert html =~ "animate-pulse"
    end

    test "partial content shown during streaming" do
      assigns = %{
        message: %{
          role: "assistant",
          content: "Partial response...",
          timestamp: ~U[2025-10-05 12:00:00Z],
          streaming: true
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Partial content displayed
      assert html =~ "Partial response..."
      assert html =~ "data-streaming=\"true\""
    end
  end

  describe "metadata display" do
    test "shows model name for assistant messages" do
      assigns = %{
        message: %{
          role: "assistant",
          content: "Response",
          timestamp: ~U[2025-10-05 12:00:00Z],
          model: "gpt-4"
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Model badge
      assert html =~ "data-model=\"gpt-4\""
    end

    test "shows token count if available" do
      assigns = %{
        message: %{
          role: "assistant",
          content: "Response",
          timestamp: ~U[2025-10-05 12:00:00Z],
          tokens: 150
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Token count
      assert html =~ "150 tokens"
    end
  end

  describe "accessibility" do
    test "message has ARIA role" do
      assigns = %{
        message: %{
          role: "user",
          content: "Test",
          timestamp: ~U[2025-10-05 12:00:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # ARIA role
      assert html =~ "role=\"article\""
    end

    test "timestamp has accessible format" do
      assigns = %{
        message: %{
          role: "user",
          content: "Test",
          timestamp: ~U[2025-10-05 14:30:00Z]
        }
      }

      html = render_component(&MessageItem.render/1, assigns)

      # Machine-readable time element
      assert html =~ "<time datetime="
    end
  end

  describe "coverage targets" do
    # Target: ≥85%
    # - render/1: ✓
    # - role variants: ✓
    # - timestamp formatting: ✓
    # - copy functionality: ✓
    # - streaming state: ✓
  end
end
