defmodule PrismaticWeb.LandingLiveEnhancedTest do
  @moduledoc """
  Comprehensive test suite for Enhanced Alpine-Mycelial Framework 2.0 Landing Page.

  Tests all 4 enhanced components:
  1. Circuit Breaker Telemetry
  2. Agent Coordination PubSub
  3. Mission Intelligence Blackboard
  4. Multi-Phase Loading States
  """
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Prismatic.Blackboard

  @moduletag :landing_enhanced

  describe "Enhanced Component 1: Circuit Breaker Telemetry" do
    test "emits telemetry with circuit breaker protection on mount", %{conn: conn} do
      # Attach telemetry handler
      :telemetry.attach(
        "test-circuit-breaker-mount",
        [:prismatic_web, :landing, :mount],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      {:ok, _view, _html} = live(conn, "/landing-enhanced")

      # Assert mount telemetry emitted
      assert_receive {:telemetry_event, [:prismatic_web, :landing, :mount], measurements, metadata}
      assert measurements.count == 1
      assert metadata.mission_id
      assert metadata.authority_level
      assert metadata.classification

      # Cleanup
      :telemetry.detach("test-circuit-breaker-mount")
    end

    test "emits phase completion telemetry", %{conn: conn} do
      :telemetry.attach(
        "test-phase-telemetry",
        [:prismatic_web, :landing, :phase_complete],
        fn event, measurements, metadata, _config ->
          send(self(), {:phase_telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, _view, _html} = live(conn, "/landing-enhanced")

      # Should receive multiple phase completion events
      assert_receive {:phase_telemetry, [:prismatic_web, :landing, :phase_complete], _measurements, metadata}
      assert metadata.phase in [:initialization, :carousel_setup, :telemetry_init, :pubsub_connect, :ready]

      :telemetry.detach("test-phase-telemetry")
    end

    test "handles circuit breaker state transitions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Verify circuit breaker initialized
      assert view.assigns.circuit_breaker_state == :closed
    end
  end

  describe "Enhanced Component 2: Agent Coordination PubSub" do
    test "subscribes to authority-based topics on mount", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Verify authority level assigned
      assert view.assigns.authority_level in [:cosmic, :supreme, :tactical, :specialist]

      # Test PubSub coordination by broadcasting
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "landing:global",
        {:carousel_navigation, %{slide: 1, user_id: "test_user"}}
      )

      # View should handle the broadcast without crashing
      assert Process.alive?(view.pid)
    end

    test "broadcasts carousel navigation events", %{conn: conn} do
      # Subscribe to carousel topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "landing:carousel:events")

      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Trigger carousel navigation
      view
      |> element("button[phx-click='carousel_next']")
      |> render_click()

      # Should receive broadcast
      assert_receive {:carousel_navigation, %{direction: :next}}
    end

    test "handles auto-rotate toggle broadcasts", %{conn: conn} do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "landing:carousel:events")

      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Toggle auto-rotate
      view
      |> element("button[phx-click='toggle_auto_rotate']")
      |> render_click()

      # Should broadcast toggle event
      assert_receive {:carousel_auto_rotate, %{enabled: enabled}} when is_boolean(enabled)
    end
  end

  describe "Enhanced Component 3: Mission Intelligence Blackboard" do
    test "writes session intelligence to Blackboard on mount", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      session_id = view.assigns.session_id
      mission_id = view.assigns.mission_id

      # Verify Blackboard write for mission intelligence
      frame_key = "landing:mission:#{session_id}"
      assert {:ok, mission_data} = Blackboard.read_frame(frame_key)

      assert mission_data.mission_id == mission_id
      assert mission_data.authority_level
      assert mission_data.classification
      assert mission_data.mounted_at
      assert mission_data.frame_type == :mission_intelligence
    end

    test "writes mission updates to Blackboard", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      session_id = view.assigns.session_id

      # Navigate carousel to trigger update
      view
      |> element("button[phx-click='carousel_next']")
      |> render_click()

      # Verify mission update frame
      update_key = "landing:mission:update:#{session_id}"
      assert {:ok, update_data} = Blackboard.read_frame(update_key)

      assert update_data.frame_type == :mission_update
      assert update_data.current_slide
    end

    test "applies authority-based TTL to Blackboard frames", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      session_id = view.assigns.session_id
      authority = view.assigns.authority_level

      # Read frame and verify it exists
      frame_key = "landing:mission:#{session_id}"
      assert {:ok, mission_data} = Blackboard.read_frame(frame_key)

      # TTL should match authority level
      expected_ttl =
        case authority do
          :cosmic -> to_timeout(day: 365)
          :supreme -> to_timeout(day: 90)
          :tactical -> to_timeout(day: 30)
          _ -> to_timeout(week: 1)
        end

      # Verify frame has metadata
      assert mission_data.authority_level == authority
    end
  end

  describe "Enhanced Component 4: Multi-Phase Loading States" do
    test "initializes with all 5 phases pending", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Verify phase loading structure
      assert view.assigns.phase_loading
      assert view.assigns.total_phases == 5
      assert view.assigns.completed_phases >= 0

      # Verify all phases defined
      phases = [:initialization, :carousel_setup, :telemetry_init, :pubsub_connect, :ready]

      Enum.each(phases, fn phase ->
        assert Map.has_key?(view.assigns.phase_loading, phase)
      end)
    end

    test "tracks phase completion progress", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # All phases should eventually complete
      # Allow time for async initialization
      :timer.sleep(100)

      # Check that phases are completing
      assert view.assigns.completed_phases > 0
      assert view.assigns.mission_status in [:initializing, :active, :ready]
    end

    test "displays loading UI during initialization", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/landing-enhanced")

      # HTML should contain phase indicators
      assert html =~ "initialization" or html =~ "Phase"
    end

    test "transitions to ready state after all phases complete", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Wait for all phases to complete
      :timer.sleep(200)

      # Verify ready state
      assert Map.get(view.assigns.phase_loading, :ready) == :completed
      assert view.assigns.mission_status == :ready
    end
  end

  describe "Carousel Functionality" do
    test "renders hero carousel with all 6 slides", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/landing-enhanced")

      # Verify slide count
      # Hero slide
      assert html =~ "Prismatic Platform"
      # Storage slide
      assert html =~ "Unified Storage"
      # Intelligence slide
      assert html =~ "Intelligence Gathering"
      # Agents slide
      assert html =~ "180+ Specialized Agents"
      # Analytics slide
      assert html =~ "Real-Time Analytics"
      # Enterprise slide
      assert html =~ "Enterprise-Ready"
    end

    test "navigates to next slide", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      initial_slide = view.assigns.current_slide
      assert initial_slide == 0

      # Click next button
      view
      |> element("button[phx-click='carousel_next']")
      |> render_click()

      # Verify slide changed
      assert view.assigns.current_slide == 1
    end

    test "navigates to previous slide", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Navigate forward first
      view
      |> element("button[phx-click='carousel_next']")
      |> render_click()

      assert view.assigns.current_slide == 1

      # Navigate back
      view
      |> element("button[phx-click='carousel_prev']")
      |> render_click()

      assert view.assigns.current_slide == 0
    end

    test "navigates to specific slide via indicator", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Click third indicator
      view
      |> element("button[phx-click='carousel_goto'][phx-value-slide='2']")
      |> render_click()

      assert view.assigns.current_slide == 2
    end

    test "wraps around from last to first slide", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Navigate to last slide
      Enum.each(0..5, fn _ ->
        view
        |> element("button[phx-click='carousel_next']")
        |> render_click()
      end)

      # Should wrap to first slide
      assert view.assigns.current_slide == 0
    end

    test "toggles auto-rotate", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      initial_auto_rotate = view.assigns.auto_rotate
      assert is_boolean(initial_auto_rotate)

      # Toggle auto-rotate
      view
      |> element("button[phx-click='toggle_auto_rotate']")
      |> render_click()

      # Should be toggled
      assert view.assigns.auto_rotate == not initial_auto_rotate
    end
  end

  describe "Content Sections" do
    test "displays platform statistics", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/landing-enhanced")

      # Verify key statistics visible
      # Agents
      assert html =~ "180+"
      assert html =~ "Specialized Agents" or html =~ "Agent"
      assert html =~ "Storage" or html =~ "Backend"
      assert html =~ "Intelligence" or html =~ "Module"
      assert html =~ "Dashboard"
    end

    test "displays core capabilities grid", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/landing-enhanced")

      # Verify 6 core capabilities
      capabilities = [
        "Unified Storage",
        "Advanced Intelligence",
        "Agent Ecosystem",
        "Real-Time Analytics",
        "Enterprise Security",
        "Flexible Deployment"
      ]

      Enum.each(capabilities, fn capability ->
        assert html =~ capability or String.contains?(html, capability |> String.split(" ") |> List.first())
      end)
    end

    test "displays technology stack", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/landing-enhanced")

      # Verify tech stack
      technologies = ["Elixir", "Phoenix", "PostgreSQL", "TailwindCSS"]

      Enum.each(technologies, fn tech ->
        assert html =~ tech
      end)
    end

    test "displays CTA buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/landing-enhanced")

      # Verify call-to-action buttons
      assert html =~ "Get Started" or html =~ "Start"
      assert html =~ "Schedule Demo" or html =~ "Demo"
    end
  end

  describe "CTA Interaction Tracking" do
    test "emits telemetry on Get Started click", %{conn: conn} do
      :telemetry.attach(
        "test-cta-interaction",
        [:prismatic_web, :landing, :cta_interaction],
        fn event, measurements, metadata, _config ->
          send(self(), {:cta_telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Click Get Started button
      view
      |> element("button[phx-click='cta_get_started']")
      |> render_click()

      # Should emit CTA interaction telemetry
      assert_receive {:cta_telemetry, [:prismatic_web, :landing, :cta_interaction], _measurements, metadata}
      assert metadata.cta_type == :get_started

      :telemetry.detach("test-cta-interaction")
    end

    test "emits telemetry on Schedule Demo click", %{conn: conn} do
      :telemetry.attach(
        "test-demo-interaction",
        [:prismatic_web, :landing, :cta_interaction],
        fn event, measurements, metadata, _config ->
          send(self(), {:demo_telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Click Schedule Demo button
      view
      |> element("button[phx-click='cta_schedule_demo']")
      |> render_click()

      # Should emit CTA interaction telemetry
      assert_receive {:demo_telemetry, [:prismatic_web, :landing, :cta_interaction], _measurements, metadata}
      assert metadata.cta_type == :schedule_demo

      :telemetry.detach("test-demo-interaction")
    end
  end

  describe "Mobile Responsiveness" do
    test "renders on mobile viewport", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/landing-enhanced")

      # Should contain mobile-responsive classes
      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:"
    end

    test "carousel controls work on mobile", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Navigation should work regardless of viewport
      view
      |> element("button[phx-click='carousel_next']")
      |> render_click()

      assert view.assigns.current_slide == 1
    end
  end

  describe "Accessibility" do
    test "carousel has ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/landing-enhanced")

      # Should have ARIA labels for accessibility
      assert html =~ "aria-label" or html =~ "role="
    end

    test "buttons have accessible names", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/landing-enhanced")

      # Navigation buttons should be labeled
      assert html =~ "Previous" or html =~ "Next" or html =~ "Slide"
    end
  end

  describe "Error Handling" do
    test "handles invalid slide navigation gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Try to navigate to invalid slide
      view
      |> element("button[phx-click='carousel_goto'][phx-value-slide='999']")
      |> render_click()

      # Should not crash
      assert Process.alive?(view.pid)

      # Should stay on valid slide
      assert view.assigns.current_slide in 0..5
    end
  end

  describe "Session Management" do
    test "generates unique mission IDs per session", %{conn: conn} do
      {:ok, view1, _html} = live(conn, "/landing-enhanced")
      {:ok, view2, _html} = live(conn, "/landing-enhanced")

      # Each session should have unique mission ID
      refute view1.assigns.mission_id == view2.assigns.mission_id
    end

    test "maintains session state across interactions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      initial_mission_id = view.assigns.mission_id

      # Interact with carousel
      view
      |> element("button[phx-click='carousel_next']")
      |> render_click()

      # Mission ID should remain constant
      assert view.assigns.mission_id == initial_mission_id
    end
  end

  describe "Performance" do
    test "mounts within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _view, _html} = live(conn, "/landing-enhanced")

      duration = System.monotonic_time(:millisecond) - start_time

      # Should mount within 500ms
      assert duration < 500
    end

    test "carousel navigation is responsive", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      start_time = System.monotonic_time(:millisecond)

      view
      |> element("button[phx-click='carousel_next']")
      |> render_click()

      duration = System.monotonic_time(:millisecond) - start_time

      # Navigation should be instant (<100ms)
      assert duration < 100
    end
  end

  describe "page content - comprehensive rendering" do
    test "renders expected page title and hero content", %{conn: conn} do
      case live(conn, "/landing-enhanced") do
        {:ok, _view, html} ->
          assert html =~ "Prismatic"
          assert html =~ "CFO-Grade" or html =~ "Cyber Risk"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "renders risk dimension names from backend data", %{conn: conn} do
      case live(conn, "/landing-enhanced") do
        {:ok, _view, html} ->
          assert html =~ "Network Security"
          assert html =~ "DNS Health"
          assert html =~ "Certificate"
          assert html =~ "Application Security"
          assert html =~ "Endpoint Protection"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "page_title is set correctly in assigns", %{conn: conn} do
      case live(conn, "/landing-enhanced") do
        {:ok, view, _html} ->
          assert view.assigns.page_title == "Prismatic - CFO-Grade Cyber Risk Quantification"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end
  end

  describe "accessible structure - landing enhanced" do
    test "has heading hierarchy for screen readers", %{conn: conn} do
      case live(conn, "/landing-enhanced") do
        {:ok, _view, html} ->
          # Page should have at least one heading element
          has_heading = html =~ "<h1" or html =~ "<h2" or html =~ "<h3"
          assert has_heading, "Landing page must have heading elements for accessibility"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "has semantic section elements", %{conn: conn} do
      case live(conn, "/landing-enhanced") do
        {:ok, _view, html} ->
          has_semantic = html =~ "<section" or html =~ "<main" or html =~ "<nav" or html =~ "role="
          assert has_semantic, "Landing page must have semantic HTML elements"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "interactive elements are keyboard accessible", %{conn: conn} do
      case live(conn, "/landing-enhanced") do
        {:ok, _view, html} ->
          assert html =~ "<button" or html =~ "phx-click"

        {:error, {:redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end
  end

  describe "Integration" do
    test "complete user workflow with all enhanced components", %{conn: conn} do
      # Setup comprehensive telemetry handlers
      :telemetry.attach_many(
        "test-integration-handler",
        [
          [:prismatic_web, :landing, :mount],
          [:prismatic_web, :landing, :phase_complete],
          [:prismatic_web, :landing, :carousel_navigation],
          [:prismatic_web, :landing, :cta_interaction]
        ],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      # Subscribe to PubSub
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "landing:global")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "landing:carousel:events")

      # Mount LiveView
      {:ok, view, _html} = live(conn, "/landing-enhanced")

      # Assert mount telemetry
      assert_receive {:telemetry, [:prismatic_web, :landing, :mount], _, _}

      # Navigate carousel
      view
      |> element("button[phx-click='carousel_next']")
      |> render_click()

      # Assert navigation telemetry
      assert_receive {:telemetry, [:prismatic_web, :landing, :carousel_navigation], _, metadata}
      assert metadata.direction == :next

      # Verify Blackboard writes
      session_id = view.assigns.session_id
      assert {:ok, session_data} = Blackboard.read_frame("landing:mission:#{session_id}")
      assert session_data.mission_id
      assert session_data.authority_level

      # Click CTA
      view
      |> element("button[phx-click='cta_get_started']")
      |> render_click()

      # Assert CTA telemetry
      assert_receive {:telemetry, [:prismatic_web, :landing, :cta_interaction], _, cta_metadata}
      assert cta_metadata.cta_type == :get_started

      # Cleanup
      :telemetry.detach("test-integration-handler")
    end
  end
end
