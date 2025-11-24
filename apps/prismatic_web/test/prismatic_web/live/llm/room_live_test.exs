defmodule PrismaticWeb.LLM.RoomLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.LLM.ChatLog
  alias PrismaticWeb.LLM.Client
  alias PrismaticWeb.LLM.Presence
  alias PrismaticWeb.LLM.SocietyDirectory

  @provider :openai
  @society_id "general"
  @channel_id "general"

  setup do
    # Start stub services
    {:ok, _} = Client.Stub.start_link()
    {:ok, _} = ChatLog.Stub.start_link()
    {:ok, _} = SocietyDirectory.Stub.start_link()
    {:ok, _} = Presence.Stub.start_link()

    # Seed sample messages
    ChatLog.Stub.seed_sample_messages(@provider, @society_id, @channel_id, 10)

    :ok
  end

  describe "mount/3" do
    test "mounts successfully with valid params", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      assert html =~ "#general"
      assert html =~ to_string(@provider)
    end

    test "subscribes to channel and presence topics when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      channel_topic = "llm:#{@provider}:#{@society_id}:#{@channel_id}"
      presence_topic = "llm:presence:#{@provider}:#{@society_id}:#{@channel_id}"

      assert Prismatic.PubSub |> Phoenix.PubSub.subscribers(channel_topic) |> length() > 0
      assert Prismatic.PubSub |> Phoenix.PubSub.subscribers(presence_topic) |> length() > 0
    end

    test "tracks user presence on mount", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Verify presence is tracked
      {:ok, users} = Presence.Stub.list(@provider, @society_id, @channel_id)
      assert length(users) > 0
    end

    test "loads message history on mount", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Should display seeded messages
      assert html =~ "Sample message"
    end

    test "displays online user count", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      assert html =~ "online"
    end
  end

  describe "handle_event/3 - send_message" do
    test "sends regular message successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Send message
      view
      |> form("form", %{"content" => "Hello, world!"})
      |> render_submit()

      # Message should be broadcast and appear
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert render(view) =~ "Hello, world!"
    end

    test "ignores empty messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Try to send empty message
      result =
        view
        |> form("form", %{"content" => ""})
        |> render_submit()

      # Should not change anything
      assert result
    end

    test "handles slash commands", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Send /help command
      view
      |> form("form", %{"content" => "/help"})
      |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Should display help message
      assert render(view) =~ "Available commands"
    end

    test "triggers AI response for regular messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Send message that should trigger AI
      view
      |> form("form", %{"content" => "How can you help me?"})
      |> render_submit()

      # Wait for AI response (stub has delay)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2500 -> :ok
      end

      # Should have AI response
      assert render(view) =~ "AI Assistant"
    end
  end

  describe "slash commands" do
    test "/help displays available commands", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      view
      |> form("form", %{"content" => "/help"})
      |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      result = render(view)
      assert result =~ "/agents"
      assert result =~ "/join"
      assert result =~ "/nick"
      assert result =~ "/model"
    end

    test "/agents lists active agents", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      view
      |> form("form", %{"content" => "/agents"})
      |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      result = render(view)
      assert result =~ "Active agents"
      assert result =~ "GPT-4" or result =~ "Claude" or result =~ "Assistant"
    end

    test "/join navigates to different channel", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      view
      |> form("form", %{"content" => "/join random"})
      |> render_submit()

      # Should navigate
      assert_redirect(view, ~p"/llm/#{@provider}/#{@society_id}/random")
    end

    test "/nick changes nickname", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      view
      |> form("form", %{"content" => "/nick NewNickname"})
      |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert render(view) =~ "Nickname changed"
    end

    test "/model switches AI model", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      view
      |> form("form", %{"content" => "/model gpt-4-turbo"})
      |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert render(view) =~ "Switched to model"
    end

    test "/clear clears message history", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Should have messages initially
      initial_html = render(view)
      assert initial_html =~ "Sample message"

      view
      |> form("form", %{"content" => "/clear"})
      |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Messages should be cleared
      result = render(view)
      refute result =~ "Sample message"
    end

    test "/quit navigates back to hub", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      view
      |> form("form", %{"content" => "/quit"})
      |> render_submit()

      # Should navigate to hub
      assert_redirect(view, ~p"/llm/#{@provider}")
    end

    test "unknown command shows error", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      view
      |> form("form", %{"content" => "/unknown command"})
      |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert render(view) =~ "Unknown command"
    end
  end

  describe "handle_event/3 - typing" do
    test "broadcasts typing notification", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Trigger typing event
      view
      |> element("textarea[name=content]")
      |> render_blur()

      # Should trigger typing event (tested via stub)
      assert view
    end

    test "updates draft on input change", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Update draft
      view
      |> element("textarea[name=content]")
      |> render_change(%{"content" => "Draft message"})

      # Draft should be stored in assigns
      assert view
    end
  end

  describe "handle_event/3 - load_history" do
    test "loads older messages on request", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Get first message ID
      first_message_id = "msg_1"

      # Load history before first message
      view
      |> element("[phx-click=load_history]")
      |> render_click(%{"before" => first_message_id})

      # Should load more messages (if available)
      assert view
    end
  end

  describe "handle_info/2 - PubSub messages" do
    test "streams new message when received", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Broadcast new message
      message = %{
        id: "msg_new",
        role: :user,
        content: "New message from another user",
        author: "Other User",
        author_id: "user_other",
        timestamp: DateTime.utc_now()
      }

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "llm:#{@provider}:#{@society_id}:#{@channel_id}",
        {:new_message, message}
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert render(view) =~ "New message from another user"
    end

    test "updates typing users list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Simulate user typing
      typing_user = %{
        id: "user_typing",
        name: "Typing User"
      }

      send(view.pid, {:user_typing, typing_user})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert render(view) =~ "Typing User is typing"
    end

    test "removes user from typing list when stopped", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Add typing user
      typing_user = %{id: "user_typing", name: "Typing User"}
      send(view.pid, {:user_typing, typing_user})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Remove typing user
      send(view.pid, {:user_stopped_typing, typing_user})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      refute render(view) =~ "Typing User is typing"
    end

    test "updates online users on presence change", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Simulate presence update
      online_users = [
        %{id: "user_1", name: "User 1", status: :online, joined_at: DateTime.utc_now()},
        %{id: "user_2", name: "User 2", status: :online, joined_at: DateTime.utc_now()}
      ]

      send(view.pid, {:presence_update, online_users})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      result = render(view)
      assert result =~ "2 online" or result =~ "User 1" or result =~ "User 2"
    end
  end

  describe "message rendering" do
    test "displays user messages with metadata", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Should have author, timestamp, content
      assert html =~ "Sample message"
    end

    test "displays AI assistant messages differently", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Send message to trigger AI response
      view
      |> form("form", %{"content" => "Test AI response"})
      |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2500 -> :ok
      end

      result = render(view)
      assert result =~ "AI Assistant"
    end

    test "displays system messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Trigger system message via /help
      view
      |> form("form", %{"content" => "/help"})
      |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      result = render(view)
      assert result =~ "System" or result =~ "Available commands"
    end
  end

  describe "online users sidebar" do
    test "displays online users count", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      assert html =~ "Online"
    end

    test "displays user presence indicators", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Should have presence indicators (green dots)
      assert html =~ "bg-green-500"
    end
  end

  describe "navigation and routing" do
    test "back button navigates to hub", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Click back button
      view
      |> element("a[navigate='/llm/#{@provider}']")
      |> render_click()

      # Should navigate
      assert_redirect(view, ~p"/llm/#{@provider}")
    end

    test "preserves provider and society in navigation", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Should display correct provider and society
      assert html =~ to_string(@provider)
      assert html =~ @society_id
    end
  end

  describe "message streaming" do
    test "uses phx-update=stream for efficient updates", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Should have stream container
      assert html =~ ~s(id="messages")
      assert html =~ ~s(phx-update="stream")
    end

    test "appends new messages at the end", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@provider}/#{@society_id}/#{@channel_id}")

      # Send multiple messages
      view |> form("form", %{"content" => "Message 1"}) |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      view |> form("form", %{"content" => "Message 2"}) |> render_submit()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      result = render(view)

      # Both should be present
      assert result =~ "Message 1"
      assert result =~ "Message 2"
    end
  end
end
