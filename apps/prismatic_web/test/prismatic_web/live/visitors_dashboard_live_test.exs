defmodule PrismaticWeb.VisitorsDashboardLiveTest do
  @moduledoc """
  HAWKEYE-9: Integration tests for real-time PubSub updates in the Visitors Dashboard LiveView.

  Tests the 6 event types:
  1. :session_created - New visitor session detected
  2. :company_identified - Domain/company resolved
  3. :candidates_enriched - People data fetched
  4. :role_inferred - Role hypothesis generated
  5. :inference_completed - Full profile ready
  6. :session_updated - Any profile change
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub

  describe "PubSub event integration" do
    setup %{conn: conn} do
      # Simulate an authenticated user by setting the current_user assign
      # This bypasses the authentication requirement for testing
      test_user = %{
        id: "test_user_id",
        email: "test@example.com",
        customer_id: "test_customer_123"
      }

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, "test_token")
        |> put_session(:customer_id, "test_customer_123")
        |> assign(:current_user, test_user)

      # Start a LiveView session
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Get customer_id used by LiveView
      customer_id = "test_customer_123"
      topic = "visitor_intelligence:customer_#{customer_id}"

      %{view: view, topic: topic, customer_id: customer_id}
    end

    test "handles :session_created event", %{view: view, topic: topic} do
      # Broadcast session created event
      session_id = "test_session_001"

      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           page_url: "/pricing",
           ip_address: "192.168.1.1",
           timestamp: DateTime.utc_now()
         }}
      )

      # Wait for LiveView to process the event
      :timer.sleep(100)

      # Assert the session appears in the view
      html = render(view)
      assert html =~ session_id
      assert html =~ "Detecting..."
      assert html =~ "analyzing"
    end

    test "handles :company_identified event", %{view: view, topic: topic} do
      session_id = "test_session_002"

      # First create a session
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(50)

      # Then broadcast company identification
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:company_identified,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           company_name: "Acme Corp",
           domain: "acme.com",
           company_type: "business",
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(100)

      html = render(view)
      assert html =~ "Acme Corp"
      assert html =~ "acme.com"
      assert html =~ "enriching"
    end

    test "handles :candidates_enriched event", %{view: view, topic: topic} do
      session_id = "test_session_003"

      # Create and enrich session
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(50)

      # Broadcast candidates enriched
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:candidates_enriched,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           candidates_count: 5,
           candidates: [],
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(100)

      html = render(view)
      assert html =~ session_id
      assert html =~ "5 candidates"
    end

    test "handles :role_inferred event", %{view: view, topic: topic} do
      session_id = "test_session_004"

      # Create session
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(50)

      # Broadcast role inference
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:role_inferred,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           role: "VP Engineering",
           confidence: 0.85,
           epistemic_status: :high_confidence,
           is_decision_maker: true,
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(100)

      html = render(view)
      assert html =~ "VP Engineering"
      assert html =~ "85%"
      assert html =~ "Decision Maker"
    end

    test "handles :inference_completed event", %{view: view, topic: topic} do
      session_id = "test_session_005"

      # Create session
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(50)

      # Broadcast complete inference
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:inference_completed,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           data: %{
             primary_role: "CTO",
             confidence: 0.92,
             company_name: "TechCorp",
             domain: "techcorp.io",
             epistemic_status: :high_confidence,
             is_decision_maker: true
           },
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(100)

      html = render(view)
      assert html =~ "CTO"
      assert html =~ "92%"
      assert html =~ "TechCorp"
      assert html =~ "Complete"
    end

    test "handles :session_updated event", %{view: view, topic: topic} do
      session_id = "test_session_006"

      # Create session
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(50)

      # Broadcast session update
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:session_updated,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           update: %{
             company: "UpdatedCorp",
             domain: "updated.com"
           },
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(100)

      html = render(view)
      assert html =~ "UpdatedCorp"
      assert html =~ "updated.com"
    end

    test "progressive state transitions (gray -> yellow -> green)", %{view: view, topic: topic} do
      session_id = "test_session_progressive"

      # 1. Gray state: Session created
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(50)
      html = render(view)
      assert html =~ "Detecting..."
      assert html =~ "analyzing"

      # 2. Yellow state: Company identified
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:company_identified,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           company_name: "Progressive Corp",
           domain: "progressive.com",
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(50)
      html = render(view)
      assert html =~ "Progressive Corp"
      assert html =~ "enriching"

      # 3. Green state: Role inferred
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:role_inferred,
         %{
           session_id: session_id,
           customer_id: "test_customer_123",
           role: "CEO",
           confidence: 0.95,
           is_decision_maker: true,
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(50)
      html = render(view)
      assert html =~ "CEO"
      assert html =~ "95%"
      assert html =~ "Decision Maker"
      assert html =~ "complete"
    end

    test "handles multiple concurrent sessions", %{view: view, topic: topic} do
      # Create 3 sessions simultaneously
      session_ids = ["session_multi_001", "session_multi_002", "session_multi_003"]

      Enum.each(session_ids, fn session_id ->
        PubSub.broadcast(
          Prismatic.PubSub,
          topic,
          {:session_created,
           %{
             session_id: session_id,
             customer_id: "test_customer_123",
             timestamp: DateTime.utc_now()
           }}
        )
      end)

      :timer.sleep(100)

      html = render(view)

      # All sessions should be visible
      Enum.each(session_ids, fn session_id ->
        assert html =~ session_id
      end)

      # Update one session
      PubSub.broadcast(
        Prismatic.PubSub,
        topic,
        {:role_inferred,
         %{
           session_id: "session_multi_002",
           customer_id: "test_customer_123",
           role: "Product Manager",
           confidence: 0.75,
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(100)

      html = render(view)
      assert html =~ "Product Manager"
      # Other sessions should still be present
      assert html =~ "session_multi_001"
      assert html =~ "session_multi_003"
    end
  end
end
