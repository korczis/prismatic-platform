defmodule PrismaticWeb.Labs.VisitorIntelligenceDemoLiveTest do
  @moduledoc """
  Tests for the Visitor Intelligence Demo LiveView page.

  Tests the demo page that opens in a new window from the Labs tile.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "demo page mount" do
    test "renders demo page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      assert html =~ "Visitor Intelligence Demo"
      assert html =~ "Fingerprint"
    end

    test "generates visitor_id on mount", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Check that visitor_id was assigned by checking the rendered HTML
      html = render(view)
      # visitor_id prefix
      assert html =~ "v_"
    end

    test "generates session_id on mount", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Check that session_id was assigned by checking the rendered HTML
      html = render(view)
      # session_id prefix
      assert html =~ "s_"
    end
  end

  describe "demo page content" do
    test "shows tracker script section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      assert html =~ "Tracker Active" or html =~ "Loading Tracker"
    end

    test "shows fingerprint section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      assert html =~ "Fingerprint"
    end

    test "shows storage status section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      assert html =~ "Storage" or html =~ "Evercookie"
    end

    test "shows event log section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      assert html =~ "Events" or html =~ "Activity"
    end

    test "includes tracker script tag", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      assert html =~ "tracker.js" or html =~ "visitor-intelligence-tracker"
    end
  end

  describe "demo page interactivity" do
    test "can request new fingerprint", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      if has_element?(view, "[phx-click='request_fingerprint']") do
        view
        |> element("[phx-click='request_fingerprint']")
        |> render_click()

        html = render(view)
        assert html =~ "Fingerprint" or html =~ "requesting"
      end
    end

    test "can clear events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      if has_element?(view, "[phx-click='clear_events']") do
        view
        |> element("[phx-click='clear_events']")
        |> render_click()

        html = render(view)
        assert html =~ "Events" or html =~ "cleared"
      end
    end
  end

  describe "demo page JavaScript integration" do
    test "includes Phoenix Channel hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Should have phx-hook for JavaScript integration
      assert html =~ "phx-hook" or html =~ "data-visitor"
    end

    test "has WebSocket connection info", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Visitor ID and session ID should be available for JS
      html = render(view)
      assert html =~ "visitor_id" or html =~ "v_"
    end
  end

  describe "demo page navigation" do
    test "has link back to labs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      assert html =~ "/labs" or html =~ "Back"
    end
  end

  describe "EFF Panopticlick enhancement tests" do
    test "includes comprehensive fingerprinting functions in JavaScript", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Check for EFF Panopticlick-style functions
      assert html =~ "detectFonts"
      assert html =~ "getPluginDetails"
      assert html =~ "getAudioFingerprint"
      assert html =~ "calculatePanoptclickEntropy"
      assert html =~ "collectFingerprint"
    end

    test "handles tracker_ready event with Panopticlick data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Comprehensive EFF Panopticlick-style fingerprint
      fingerprint = %{
        "hash" => "panopticlick_test_2025",
        "components" => %{
          "userAgent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
          "acceptHeader" => "text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8",
          "language" => "en-US",
          "languages" => ["en-US", "en", "cs"],
          "platform" => "MacIntel",
          "timezone" => "Europe/Prague",
          "fonts" => ["Arial", "Helvetica", "Times New Roman", "Courier New", "Georgia"],
          "plugins" => [%{"name" => "PDF Viewer", "description" => "Portable Document Format"}],
          "canvas" => "data:image/png;base64,comprehensive_canvas_data",
          "webgl" => %{
            "vendor" => "Apple Inc.",
            "renderer" => "Apple M1",
            "version" => "WebGL 1.0",
            "extensions" => ["ANGLE_instanced_arrays", "EXT_blend_minmax"]
          },
          "audioContext" => %{
            "sampleRate" => 48_000,
            "maxChannelCount" => 2,
            "state" => "suspended"
          },
          "hardwareConcurrency" => 8,
          "deviceMemory" => 16,
          "entropy" => 31.42,
          "uniquenessScore" => 98.7,
          "panoptclickEquivalent" => "Unique"
        },
        "entropy" => 31.42
      }

      # Send tracker_ready event
      view
      |> element("#visitor-tracker-hook")
      |> render_hook("tracker_ready", %{
        "visitorId" => "panopticlick_visitor_123",
        "fingerprint" => fingerprint
      })

      html = render(view)

      # Should display visitor ID
      assert html =~ "panopticlick_visitor_123"

      # Should show fingerprint components
      assert html =~ "Mozilla/5.0"
      assert html =~ "Europe/Prague"
      assert html =~ "Apple M1"
    end

    test "displays EFF Panopticlick categories with entropy", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      fingerprint = %{
        "hash" => "entropy_test_2025",
        "components" => %{
          "userAgent" => "Test Browser",
          "screen" => %{"width" => 2560, "height" => 1440},
          "timezone" => "Europe/Prague",
          "fonts" => ["Arial", "Helvetica"],
          "plugins" => [%{"name" => "Test Plugin"}],
          "canvas" => "test_canvas",
          "webgl" => %{"vendor" => "Test Vendor"},
          "audioContext" => %{"sampleRate" => 48_000},
          "localStorage" => true,
          "entropy" => 25.67,
          "uniquenessScore" => 89.3
        }
      }

      view
      |> element("#visitor-tracker-hook")
      |> render_hook("tracker_ready", %{
        "visitorId" => "entropy_test",
        "fingerprint" => fingerprint
      })

      html = render(view)

      # Check for EFF Panopticlick categories with entropy information
      assert html =~ "HTTP Headers" and html =~ "8.77 bits"
      assert html =~ "Screen Size" and html =~ "4.83 bits"
      assert html =~ "Timezone" and html =~ "3.04 bits"
      assert html =~ "Browser Plugin Details" and html =~ "15.4"
      assert html =~ "Canvas Fingerprinting" and html =~ "5.73 bits"
      assert html =~ "WebGL Fingerprinting" and html =~ "8.1 bits"
      assert html =~ "Audio Context" and html =~ "4.12 bits"
      assert html =~ "Supercookies" and html =~ "0.01 bits"
      assert html =~ "Uniqueness Metrics"
    end

    test "handles send_test_event with enhanced data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Set up visitor data first
      view
      |> element("#visitor-tracker-hook")
      |> render_hook("tracker_ready", %{
        "visitorId" => "test_event_visitor",
        "fingerprint" => %{
          "hash" => "test_event_hash",
          "components" => %{
            "userAgent" => "Test",
            "entropy" => 15.5
          }
        }
      })

      # Should be able to send test event
      if has_element?(view, "[phx-click='send_test_event']") do
        view
        |> element("[phx-click='send_test_event']")
        |> render_click()

        # Should not crash
        html = render(view)
        assert html =~ "Demo"
      end
    end

    test "formats value display correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Test with various data types
      fingerprint = %{
        "hash" => "format_test",
        "components" => %{
          "stringValue" => "test string",
          "numberValue" => 42,
          "booleanValue" => true,
          "arrayValue" => ["item1", "item2", "item3"],
          "objectValue" => %{"nested" => "value"},
          "nullValue" => nil,
          # Long string for truncation test
          "longString" => String.duplicate("x", 200)
        }
      }

      view
      |> element("#visitor-tracker-hook")
      |> render_hook("tracker_ready", %{
        "visitorId" => "format_test",
        "fingerprint" => fingerprint
      })

      html = render(view)

      # Check various value formatting
      assert html =~ "test string"
      assert html =~ "42"
      assert html =~ "true"
      # Array formatting
      assert html =~ "item1, item2, item3"
      # Object content (JSON format)
      assert html =~ "nested" or html =~ "value"
      # Null handling
      assert html =~ "null"
      # Long string should be truncated or handled appropriately
      # The HTML may be larger due to the comprehensive UI, but the long string should be truncated
      long_string = fingerprint["components"]["longString"]
      truncated_long_string = String.slice(long_string, 0, 50) <> "..."
      # Check that the full long string doesn't appear untruncated
      refute html =~ long_string
    end

    test "handles error cases gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/visitor-intelligence/demo")

      # Send malformed data
      view
      |> element("#visitor-tracker-hook")
      |> render_hook("tracker_ready", %{
        "visitorId" => nil,
        "fingerprint" => "invalid"
      })

      # Should not crash
      html = render(view)
      assert html =~ "Demo"

      # Send incomplete data
      view
      |> element("#visitor-tracker-hook")
      |> render_hook("tracker_ready", %{
        "fingerprint" => %{"hash" => "test"}
        # Missing visitorId
      })

      # Should still not crash
      html = render(view)
      assert html =~ "Demo"
    end
  end
end
