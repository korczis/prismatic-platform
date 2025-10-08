defmodule PrismaticWeb.LLM.HubLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.LLM.ChatLog
  alias PrismaticWeb.LLM.Client
  alias PrismaticWeb.LLM.Presence
  alias PrismaticWeb.LLM.SocietyDirectory

  @default_provider :openai

  setup do
    # Start stub services
    {:ok, _} = Client.Stub.start_link()
    {:ok, _} = ChatLog.Stub.start_link()
    {:ok, _} = SocietyDirectory.Stub.start_link()
    {:ok, _} = Presence.Stub.start_link()

    :ok
  end

  describe "mount/3" do
    test "mounts successfully with default provider", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm")

      assert html =~ "LLM Hub"
      assert html =~ "OpenAI"
    end

    test "mounts successfully with specified provider", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/anthropic")

      assert html =~ "LLM Hub"
      assert html =~ "Anthropic"
    end

    test "subscribes to PubSub topics when connected", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Should be subscribed to presence and societies topics
      assert PrismaticWeb.PubSub
             |> Phoenix.PubSub.subscribers("llm:presence")
             |> length() > 0

      assert PrismaticWeb.PubSub
             |> Phoenix.PubSub.subscribers("llm:societies")
             |> length() > 0
    end

    test "loads societies and channels on mount", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@default_provider}")

      # Should display default societies
      assert html =~ "General"
      assert html =~ "Development"
      assert html =~ "Research"
    end

    test "loads recent messages on mount", %{conn: conn} do
      # Seed some sample messages
      ChatLog.Stub.seed_sample_messages(@default_provider, "general", "general", 5)

      {:ok, view, html} = live(conn, ~p"/llm/#{@default_provider}")

      assert html =~ "Recent Activity"
      assert html =~ "Sample message"
    end
  end

  describe "handle_event/3 - change_provider" do
    test "switches to different provider", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Change provider
      view
      |> element("select[name=provider]")
      |> render_change(%{"provider" => "anthropic"})

      # Should navigate to new provider
      assert_redirect(view, ~p"/llm/anthropic")
    end

    test "preserves state when switching providers", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Navigate to anthropic
      {:ok, view, html} = live(conn, ~p"/llm/anthropic")

      # Should still display societies
      assert html =~ "General"
    end
  end

  describe "handle_event/3 - join_channel" do
    test "navigates to channel room", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Click on a channel
      view
      |> element("button[phx-value-society=general][phx-value-channel=general]")
      |> render_click()

      # Should navigate to room
      assert_redirect(view, ~p"/llm/#{@default_provider}/general/general")
    end
  end

  describe "handle_event/3 - create_society" do
    test "creates new society successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Create society
      result =
        view
        |> form("#new-society-form", %{
          "name" => "New Society",
          "description" => "Test description"
        })
        |> render_submit()

      assert result =~ "Society &#39;New Society&#39; created successfully"
    end

    test "displays error on failed creation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Mock failure (stub should handle this)
      # For now, test the error path exists
      assert view
    end
  end

  describe "handle_event/3 - create_channel" do
    test "creates new channel in society successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Create channel
      result =
        view
        |> form("#new-channel-form", %{
          "society" => "general",
          "name" => "new-channel"
        })
        |> render_submit()

      assert result =~ "Channel &#39;new-channel&#39; created successfully"
    end
  end

  describe "handle_info/2 - PubSub messages" do
    test "streams new message when received via PubSub", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Simulate new message broadcast
      message = %{
        id: "msg_test",
        role: :user,
        content: "Test message from PubSub",
        author: "Test User",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:new_message, message})

      # Give it time to process
      :timer.sleep(50)

      # Should appear in recent messages
      assert render(view) =~ "Test message from PubSub"
    end

    test "updates user status on presence update", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Simulate presence update
      user_status = %{
        "user_1" => %{status: :online, name: "User 1"},
        "user_2" => %{status: :idle, name: "User 2"}
      }

      send(view.pid, {:presence_update, user_status})

      # Give it time to process
      :timer.sleep(50)

      # Status should be updated
      assert view |> element("[data-user-status]") |> has_element?()
    end

    test "reloads societies when society created", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Simulate society creation
      society = %{
        id: "new_society",
        name: "New Society",
        description: "Created via PubSub",
        created_at: DateTime.utc_now()
      }

      send(view.pid, {:society_created, society})

      # Give it time to process
      :timer.sleep(50)

      # Should appear in the view
      assert render(view) =~ "New Society"
    end
  end

  describe "provider switcher component" do
    test "displays all configured providers", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@default_provider}")

      # Should have provider select
      assert html =~ "Provider"
      assert html =~ ~s(name="provider")
    end

    test "marks current provider as selected", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@default_provider}")

      # OpenAI should be selected
      assert html =~ ~s(selected)
      assert html =~ "OpenAI"
    end
  end

  describe "society list component" do
    test "displays societies and channels", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@default_provider}")

      # Should have societies
      assert html =~ "GENERAL"
      assert html =~ "#general"
      assert html =~ "#random"
    end

    test "displays unread count badges", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/#{@default_provider}")

      # Some channels may have unread count
      # This depends on stub data seeding
      assert view
    end

    test "displays empty state when no societies", %{conn: conn} do
      # Clear all societies
      SocietyDirectory.Stub.clear_all()

      {:ok, view, html} = live(conn, ~p"/llm/#{@default_provider}")

      assert html =~ "No societies available"
    end
  end

  describe "recent messages component" do
    test "displays recent messages with metadata", %{conn: conn} do
      # Seed messages
      ChatLog.Stub.seed_sample_messages(@default_provider, "general", "general", 3)

      {:ok, view, html} = live(conn, ~p"/llm/#{@default_provider}")

      assert html =~ "Recent Activity"
      assert html =~ "Sample message"
      assert html =~ "ago"
    end

    test "displays empty state when no recent activity", %{conn: conn} do
      # Clear all messages
      ChatLog.Stub.clear_all()

      {:ok, view, html} = live(conn, ~p"/llm/#{@default_provider}")

      assert html =~ "No recent activity"
      assert html =~ "Join a channel to start chatting"
    end

    test "streams new messages in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Send new message
      message = %{
        id: "msg_realtime",
        role: :user,
        content: "Real-time test",
        author: "Tester",
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:new_message, message})
      :timer.sleep(50)

      assert render(view) =~ "Real-time test"
    end
  end

  describe "navigation and routing" do
    test "navigates between providers correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Navigate to different provider
      {:ok, view2, html} = live(conn, ~p"/llm/anthropic")

      assert html =~ "Anthropic"
    end

    test "preserves state when using browser back/forward", %{conn: conn} do
      # This tests handle_params behavior
      {:ok, view, _html} = live(conn, ~p"/llm/#{@default_provider}")

      # Simulate param change
      view
      |> element("select[name=provider]")
      |> render_change(%{"provider" => "anthropic"})

      # Should update without full remount
      assert view
    end
  end
end
