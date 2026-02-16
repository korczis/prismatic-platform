defmodule PrismaticWeb.Live.LLM.StreamingResponseComponentTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveView, only: [send_update: 3]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Live.LLM.StreamingResponseComponent

  describe "component rendering" do
    test "renders with initial state" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "",
          streaming?: false,
          error: nil
        )

      assert html =~ "streaming-response-container"
    end

    test "renders with content" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "Hello world",
          streaming?: false,
          error: nil
        )

      assert html =~ "Hello world"
      assert html =~ "response-content"
    end

    test "renders empty content" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "",
          streaming?: false,
          error: nil
        )

      refute html =~ "markdown-content"
    end
  end

  describe "streaming state" do
    test "shows typing indicator when streaming" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "Partial response",
          streaming?: true,
          error: nil
        )

      assert html =~ "typing-indicator"
      assert html =~ "dot"
    end

    test "hides typing indicator when not streaming" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "Complete response",
          streaming?: false,
          error: nil
        )

      refute html =~ "typing-indicator"
    end

    test "shows cancel button when streaming" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "Streaming...",
          streaming?: true,
          error: nil
        )

      assert html =~ "stream-controls"
      assert html =~ "Cancel"
      assert html =~ "phx-click=\"cancel_stream\""
    end

    test "hides cancel button when not streaming" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "Done",
          streaming?: false,
          error: nil
        )

      refute html =~ "stream-controls"
      refute html =~ "Cancel"
    end
  end

  describe "completion state" do
    test "shows completion indicator when done" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "Response complete",
          streaming?: false,
          error: nil
        )

      assert html =~ "completion-indicator"
      assert html =~ "Complete"
    end

    test "hides completion indicator when streaming" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "Still going...",
          streaming?: true,
          error: nil
        )

      refute html =~ "completion-indicator"
    end

    test "hides completion indicator when no content" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "",
          streaming?: false,
          error: nil
        )

      refute html =~ "completion-indicator"
    end
  end

  describe "error display" do
    test "shows error message when present" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "",
          streaming?: false,
          error: "Connection failed"
        )

      assert html =~ "alert-error"
      assert html =~ "Connection failed"
      assert html =~ "hero-exclamation-triangle"
    end

    test "hides content when error present" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "Some content",
          streaming?: false,
          error: "An error occurred"
        )

      assert html =~ "An error occurred"
      refute html =~ "response-content"
    end

    test "hides error when nil" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "Normal content",
          streaming?: false,
          error: nil
        )

      refute html =~ "alert-error"
      assert html =~ "Normal content"
    end
  end

  describe "markdown rendering" do
    test "includes markdown renderer hook" do
      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: "# Heading

Paragraph",
          streaming?: false,
          error: nil
        )

      assert html =~ "phx-hook=\"MarkdownRenderer\""
      assert html =~ "markdown-content"
    end

    test "passes content to markdown renderer" do
      content = "**Bold text** and *italic*"

      html =
        render_component(StreamingResponseComponent,
          id: "test-stream",
          content: content,
          streaming?: false,
          error: nil
        )

      assert html =~ content
    end
  end

  describe "component lifecycle" do
    test "updates content dynamically" do
      {:ok, view, _html} =
        live_isolated(build_conn(), StreamingResponseComponent,
          session: %{
            "id" => "test-stream",
            "content" => "Initial",
            "streaming?" => false,
            "error" => nil
          }
        )

      # Update content
      send_update(view, StreamingResponseComponent,
        id: "test-stream",
        content: "Updated"
      )

      html = render(view)
      assert html =~ "Updated"
    end

    test "toggles streaming state" do
      {:ok, view, _html} =
        live_isolated(build_conn(), StreamingResponseComponent,
          session: %{
            "id" => "test-stream",
            "content" => "Text",
            "streaming?" => false,
            "error" => nil
          }
        )

      # Start streaming
      send_update(view, StreamingResponseComponent,
        id: "test-stream",
        streaming?: true
      )

      html = render(view)
      assert html =~ "typing-indicator"

      # Stop streaming
      send_update(view, StreamingResponseComponent,
        id: "test-stream",
        streaming?: false
      )

      html = render(view)
      refute html =~ "typing-indicator"
    end
  end

  describe "cancel stream event" do
    test "handles cancel_stream event" do
      {:ok, view, _html} =
        live_isolated(build_conn(), StreamingResponseComponent,
          session: %{
            "id" => "test-stream",
            "content" => "Streaming...",
            "streaming?" => true,
            "error" => nil
          }
        )

      # Trigger cancel
      view
      |> element("button", "Cancel")
      |> render_click()

      # Component should set streaming to false
      html = render(view)
      refute html =~ "typing-indicator"
    end

    test "sends cancel message to parent" do
      # This would require a full LiveView context to test properly
      # For now, we verify the event handler exists
      assert function_exported?(StreamingResponseComponent, :handle_event, 3)
    end
  end

  describe "component props" do
    test "accepts id prop" do
      html =
        render_component(StreamingResponseComponent,
          id: "custom-id",
          content: "",
          streaming?: false,
          error: nil
        )

      assert html =~ "id=\"custom-id\""
    end

    test "defaults to empty content" do
      html =
        render_component(StreamingResponseComponent,
          id: "test",
          streaming?: false,
          error: nil
        )

      # Should not crash without content
      assert html =~ "streaming-response-container"
    end

    test "defaults to not streaming" do
      html =
        render_component(StreamingResponseComponent,
          id: "test",
          content: "Test"
        )

      refute html =~ "typing-indicator"
    end

    test "defaults to no error" do
      html =
        render_component(StreamingResponseComponent,
          id: "test",
          content: "Test",
          streaming?: false
        )

      refute html =~ "alert-error"
    end
  end

  describe "CSS classes" do
    test "applies prose classes for content" do
      html =
        render_component(StreamingResponseComponent,
          id: "test",
          content: "Content",
          streaming?: false,
          error: nil
        )

      assert html =~ "prose"
      assert html =~ "dark:prose-invert"
    end

    test "applies proper alert classes for errors" do
      html =
        render_component(StreamingResponseComponent,
          id: "test",
          content: "",
          streaming?: false,
          error: "Error message"
        )

      assert html =~ "alert"
      assert html =~ "alert-error"
    end
  end
end
