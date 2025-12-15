defmodule PrismaticWeb.VisitorIntelligenceIntegrationTest do
  @moduledoc """
  End-to-End integration tests for the complete Visitor Intelligence system.

  Tests the full flow: Labs tile → Demo page → API calls → Data storage → Detail page
  Tests EFF Panopticlick functionality, real-time updates, and system reliability.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "Complete E2E Visitor Intelligence Flow" do
    test "full flow: labs → demo → API → detail", %{conn: conn} do
      # Step 1: Access Labs page
      {:ok, labs_view, labs_html} = live(conn, ~p"/labs")

      # Verify Labs tile exists
      assert labs_html =~ "Visitor Intelligence"
      assert labs_html =~ "Real-time tracking"

      # Step 2: Open Demo page (simulate user click)
      {:ok, demo_view, demo_html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Verify demo page loads
      assert demo_html =~ "Visitor Intelligence Demo"
      assert demo_html =~ "Browser Fingerprint"

      # Get visitor ID from demo page
      visitor_id = demo_view.assigns[:visitor_id]
      assert visitor_id

      # Step 3: Simulate tracker data collection
      comprehensive_fingerprint = %{
        "hash" => "e2e_test_hash_2025",
        "components" => %{
          "userAgent" => "Mozilla/5.0 (E2E Test Browser)",
          "acceptHeader" => "text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8",
          "language" => "en-US",
          "languages" => ["en-US", "en"],
          "platform" => "E2E-Test-Platform",
          "timezone" => "Europe/Prague",
          "screen" => %{
            "width" => 1920,
            "height" => 1080,
            "colorDepth" => 24,
            "pixelRatio" => 1
          },
          "fonts" => ["Arial", "Helvetica", "Times New Roman", "Courier New"],
          "plugins" => [%{"name" => "E2E Test Plugin", "description" => "Test Plugin for E2E"}],
          "canvas" => "data:image/png;base64,e2e_canvas_fingerprint_test",
          "webgl" => %{
            "vendor" => "E2E Test Vendor",
            "renderer" => "E2E Test Renderer",
            "version" => "WebGL 1.0 E2E Test"
          },
          "audioContext" => %{
            "sampleRate" => 44_100,
            "maxChannelCount" => 2,
            "state" => "suspended"
          },
          "hardwareConcurrency" => 8,
          "deviceMemory" => 16,
          "entropy" => 29.87,
          "uniquenessScore" => 96.4,
          "panoptclickEquivalent" => "Unique"
        },
        "entropy" => 29.87
      }

      # Step 4: Send tracker_ready event to demo page
      demo_view
      |> element("#visitor-tracker-hook")
      |> render_hook("tracker_ready", %{
        "visitorId" => visitor_id,
        "fingerprint" => comprehensive_fingerprint
      })

      # Verify fingerprint data appears in demo page
      demo_html_updated = render(demo_view)
      assert demo_html_updated =~ "E2E Test Browser"
      assert demo_html_updated =~ "Europe/Prague"

      # Step 5: Test API endpoints directly
      # Fingerprint API
      fingerprint_response =
        post(conn, ~p"/api/v1/visitor-intelligence/fingerprint", %{
          "visitor_id" => visitor_id,
          "hash" => comprehensive_fingerprint["hash"],
          "components" => comprehensive_fingerprint["components"],
          "entropy" => comprehensive_fingerprint["entropy"]
        })

      assert json_response(fingerprint_response, 200)["status"] == "ok"
      assert json_response(fingerprint_response, 200)["stored"] == true

      # Beacon API
      beacon_response =
        post(conn, ~p"/api/v1/visitor-intelligence/beacon", %{
          "visitor_id" => visitor_id,
          "session_id" => "e2e_session_123",
          "event_type" => "e2e_test_event",
          "page_url" => "https://example.com/e2e-test"
        })

      assert json_response(beacon_response, 200)["status"] == "ok"

      # Events API
      events_response =
        post(conn, ~p"/api/v1/visitor-intelligence/events", %{
          "visitor_id" => visitor_id,
          "events" => [
            %{"type" => "pageview", "url" => "/e2e-test-1"},
            %{"type" => "click", "element" => "#e2e-button"},
            %{"type" => "scroll", "depth" => 75}
          ]
        })

      assert json_response(events_response, 200)["status"] == "ok"
      assert json_response(events_response, 200)["processed"] == 3

      # Heartbeat API
      heartbeat_response =
        post(conn, ~p"/api/v1/visitor-intelligence/heartbeat", %{
          "visitor_id" => visitor_id,
          "session_id" => "e2e_session_123"
        })

      assert json_response(heartbeat_response, 200)["status"] == "ok"

      # Step 6: Verify stats endpoint shows our data
      stats_response = get(conn, ~p"/api/v1/visitor-intelligence/stats")
      stats_data = json_response(stats_response, 200)

      assert stats_data["unique_fingerprints"] >= 1
      assert stats_data["total_events"] >= 1
      assert stats_data["active_sessions"] >= 1

      # Step 7: Test detail page with comprehensive data
      {:ok, detail_view, detail_html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{visitor_id}")

      # Verify detail page shows our data
      assert detail_html =~ visitor_id
      assert detail_html =~ "E2E Test Browser"
      assert detail_html =~ "Europe/Prague"
      assert detail_html =~ "E2E Test Renderer"

      # Verify EFF Panopticlick categories are displayed
      assert detail_html =~ "HTTP Headers"
      assert detail_html =~ "8.77 bits"
      assert detail_html =~ "WebGL Fingerprinting"
      assert detail_html =~ "Canvas Fingerprinting"
      assert detail_html =~ "Uniqueness Metrics"

      # Verify entropy and uniqueness score
      # entropy
      assert detail_html =~ "29.87"
      # uniqueness score
      assert detail_html =~ "96.4"
      # panopticlick equivalent
      assert detail_html =~ "Unique"

      # Step 8: Test send_test_event functionality
      if has_element?(demo_view, "[phx-click='send_test_event']") do
        demo_view
        |> element("[phx-click='send_test_event']")
        |> render_click()

        # Should not crash
        demo_html_final = render(demo_view)
        assert demo_html_final =~ "Demo"
      end

      # Step 9: Verify real-time updates work (PubSub test)
      # Broadcast an event and check if detail page receives it
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "visitor_intelligence", {
        :visitor_event,
        %{
          type: "e2e_pubsub_test",
          visitor_id: visitor_id,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          data: %{"test" => "e2e_real_time"}
        }
      })

      # Allow time for PubSub message
      :timer.sleep(100)

      # Render detail page to check for update
      detail_html_updated = render(detail_view)
      # Still should show visitor
      assert detail_html_updated =~ visitor_id
    end

    test "API error handling and resilience", %{conn: conn} do
      # Test fingerprint API with missing required fields
      bad_fingerprint_response =
        post(conn, ~p"/api/v1/visitor-intelligence/fingerprint", %{
          "visitor_id" => "error_test_visitor",
          # Missing hash field
          "components" => %{},
          "entropy" => 10.0
        })

      assert bad_fingerprint_response.status == 400
      assert json_response(bad_fingerprint_response, 400)["error"] =~ "hash"

      # Test beacon with minimal valid data
      minimal_beacon_response =
        post(conn, ~p"/api/v1/visitor-intelligence/beacon", %{
          "visitor_id" => "minimal_test",
          "event_type" => "test"
        })

      assert json_response(minimal_beacon_response, 200)["status"] == "ok"

      # Test events with empty list
      empty_events_response =
        post(conn, ~p"/api/v1/visitor-intelligence/events", %{
          "visitor_id" => "empty_test",
          "events" => []
        })

      assert json_response(empty_events_response, 200)["processed"] == 0

      # Test with very long visitor_id
      long_visitor_id = String.duplicate("very_long_id_", 20)

      long_id_response =
        post(conn, ~p"/api/v1/visitor-intelligence/beacon", %{
          "visitor_id" => long_visitor_id,
          "event_type" => "test"
        })

      # Should either succeed or fail gracefully
      assert long_id_response.status in [200, 400]
    end

    test "concurrent user simulation", %{conn: conn} do
      # Simulate multiple concurrent visitors
      visitor_ids =
        for i <- 1..5 do
          visitor_id = "concurrent_visitor_#{i}"

          # Each visitor sends fingerprint
          post(conn, ~p"/api/v1/visitor-intelligence/fingerprint", %{
            "visitor_id" => visitor_id,
            "hash" => "concurrent_hash_#{i}",
            "components" => %{
              "userAgent" => "Concurrent Browser #{i}",
              "screen" => %{"width" => 1920 + i * 100, "height" => 1080},
              "entropy" => 15.0 + i
            },
            "entropy" => 15.0 + i
          })

          # Each visitor sends multiple events
          for j <- 1..3 do
            post(conn, ~p"/api/v1/visitor-intelligence/beacon", %{
              "visitor_id" => visitor_id,
              "session_id" => "session_#{i}",
              "event_type" => "pageview",
              "page_url" => "https://example.com/page#{j}"
            })
          end

          visitor_id
        end

      # Verify all visitors' data can be accessed
      for visitor_id <- visitor_ids do
        {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{visitor_id}")
        assert html =~ visitor_id
        assert html =~ "Concurrent Browser"
      end

      # Verify stats reflect multiple visitors
      stats_response = get(conn, ~p"/api/v1/visitor-intelligence/stats")
      stats_data = json_response(stats_response, 200)

      assert stats_data["unique_fingerprints"] >= 5
      # 5 visitors × 3 events each
      assert stats_data["total_events"] >= 15
    end

    test "data persistence across page reloads", %{conn: conn} do
      visitor_id = "persistence_test_visitor"

      # Store initial data
      post(conn, ~p"/api/v1/visitor-intelligence/fingerprint", %{
        "visitor_id" => visitor_id,
        "hash" => "persistence_hash_test",
        "components" => %{
          "userAgent" => "Persistence Test Browser",
          "timezone" => "Europe/Prague",
          "entropy" => 20.5
        },
        "entropy" => 20.5
      })

      # First detail page load
      {:ok, view1, html1} = live(conn, ~p"/labs/visitor-intelligence/detail/#{visitor_id}")
      assert html1 =~ "Persistence Test Browser"

      # Simulate page reload by creating new connection and LiveView
      {:ok, view2, html2} = live(conn, ~p"/labs/visitor-intelligence/detail/#{visitor_id}")
      assert html2 =~ "Persistence Test Browser"
      assert html2 =~ "Europe/Prague"

      # Data should persist
      assert html1 =~ "Persistence Test Browser"
      assert html2 =~ "Persistence Test Browser"
    end

    test "EFF Panopticlick entropy calculation accuracy", %{conn: conn} do
      visitor_id = "entropy_accuracy_test"

      # High-entropy fingerprint (should be "Unique")
      high_entropy_fp = %{
        "visitor_id" => visitor_id,
        "hash" => "high_entropy_hash",
        "components" => %{
          "userAgent" => "Mozilla/5.0 (Very Unique Browser Configuration)",
          "screen" => %{"width" => 3840, "height" => 2160, "colorDepth" => 30},
          # Very rare timezone
          "timezone" => "Pacific/Marquesas",
          "fonts" => ["Arial", "Helvetica", "Custom Font 1", "Custom Font 2", "Rare Font"],
          "plugins" => [
            %{"name" => "Rare Plugin 1", "description" => "Uncommon"},
            %{"name" => "Rare Plugin 2", "description" => "Very Uncommon"}
          ],
          "canvas" => "data:image/png;base64,very_unique_canvas_rendering",
          "webgl" => %{
            "vendor" => "Rare GPU Vendor",
            "renderer" => "Unique GPU Model XYZ-9000",
            "version" => "WebGL 2.0 Custom"
          },
          "audioContext" => %{"sampleRate" => 96_000, "maxChannelCount" => 8},
          # Very high CPU count
          "hardwareConcurrency" => 64,
          # Very high memory
          "deviceMemory" => 128,
          "entropy" => 35.67,
          "uniquenessScore" => 99.8,
          "panoptclickEquivalent" => "Unique"
        },
        "entropy" => 35.67
      }

      response = post(conn, ~p"/api/v1/visitor-intelligence/fingerprint", high_entropy_fp)
      assert json_response(response, 200)["status"] == "ok"

      # Check detail page shows high uniqueness
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/#{visitor_id}")

      # High entropy
      assert html =~ "35.67"
      # High uniqueness score
      assert html =~ "99.8"
      # Panopticlick classification
      assert html =~ "Unique"

      # Verify EFF categories are properly displayed
      # Should have some "Very High" entropy categories
      assert html =~ "Very High"
      # Rare timezone
      assert html =~ "Pacific/Marquesas"
      # Unique GPU
      assert html =~ "Rare GPU Vendor"
    end
  end

  describe "System resilience and error recovery" do
    test "handles malformed JSON gracefully", %{conn: conn} do
      # Send malformed JSON to all endpoints
      malformed_conn = put_req_header(conn, "content-type", "application/json")

      endpoints = [
        ~p"/api/v1/visitor-intelligence/beacon",
        ~p"/api/v1/visitor-intelligence/fingerprint",
        ~p"/api/v1/visitor-intelligence/events",
        ~p"/api/v1/visitor-intelligence/heartbeat"
      ]

      for endpoint <- endpoints do
        # Send invalid JSON
        response = post(malformed_conn, endpoint, "invalid json{")
        # Should handle gracefully
        assert response.status in [400, 422]
      end
    end

    test "handles ETS table edge cases", %{conn: conn} do
      # Test with visitor that has no data
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/detail/nonexistent_visitor_xyz")

      # Should render without crashing
      assert html =~ "Visitor Intelligence"
      assert html =~ "nonexistent_visitor_xyz"
    end

    test "handles very large payloads", %{conn: conn} do
      # Create large fingerprint payload
      large_components = %{
        "userAgent" => String.duplicate("Large User Agent ", 100),
        "largeData" => String.duplicate("x", 10_000),
        "manyFonts" => Enum.map(1..100, fn i -> "Font #{i}" end),
        "manyPlugins" =>
          Enum.map(1..50, fn i ->
            %{"name" => "Plugin #{i}", "description" => "Description #{i}"}
          end)
      }

      response =
        post(conn, ~p"/api/v1/visitor-intelligence/fingerprint", %{
          "visitor_id" => "large_payload_test",
          "hash" => "large_hash",
          "components" => large_components,
          "entropy" => 25.0
        })

      # Should either succeed or fail gracefully with size limit
      assert response.status in [200, 413, 400]
    end
  end
end
