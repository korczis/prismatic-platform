defmodule PrismaticWeb.VoiceTestLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  setup %{conn: conn} do
    # Create a mock user for authentication
    user = %{id: 1, email: "test@example.com", role: :user}

    # Bypass authentication for tests
    conn =
      conn
      |> Plug.Test.init_test_session(%{})
      |> Plug.Conn.assign(:current_user, user)

    {:ok, conn: conn}
  end

  describe "Voice Test LiveView" do
    test "renders voice test page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/voice-test")

      assert html =~ "Voice to Text Demo"
      assert html =~ "Real-time speech-to-text transcription"
      assert html =~ "Start Recording"
    end

    test "has start recording button", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      assert has_element?(view, "button", "Start Recording")
    end

    test "handles start recording event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Click start recording
      view |> element("button", "Start Recording") |> render_click()

      # Should change to stop recording
      assert has_element?(view, "button", "Stop Recording")
      assert has_element?(view, "p", "Recording in progress...")
    end

    test "handles stop recording event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Start recording first
      view |> element("button", "Start Recording") |> render_click()

      # Then stop
      view |> element("button", "Stop Recording") |> render_click()

      # Should be back to start state
      assert has_element?(view, "button", "Start Recording")
      refute has_element?(view, "p", "Recording in progress...")
    end

    test "displays transcription when received", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Simulate transcription received via handle_event
      render_hook(view, "transcription_received", %{
        "text" => "Hello world",
        "confidence" => 0.95,
        "provider" => "deepgram",
        "latency_ms" => 150
      })

      html = render(view)
      assert html =~ "Hello world"
      assert html =~ "Deepgram"
      assert html =~ "95%"
      assert html =~ "150ms"
    end

    test "displays multiple transcriptions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Add first transcription
      render_hook(view, "transcription_received", %{
        "text" => "First transcription",
        "confidence" => 0.9,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      # Add second transcription
      render_hook(view, "transcription_received", %{
        "text" => "Second transcription",
        "confidence" => 0.95,
        "provider" => "assembly_ai",
        "latency_ms" => 120
      })

      html = render(view)
      assert html =~ "First transcription"
      assert html =~ "Second transcription"
      assert html =~ "2 results"
    end

    test "clears transcriptions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Add a transcription
      render_hook(view, "transcription_received", %{
        "text" => "Test transcription",
        "confidence" => 0.9,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      assert render(view) =~ "Test transcription"

      # Clear
      view |> element("button", "Clear Transcriptions") |> render_click()

      refute render(view) =~ "Test transcription"
      assert render(view) =~ "No transcriptions yet"
    end

    test "displays error when received", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Simulate audio error
      render_hook(view, "audio_error", %{"error" => "Microphone access denied"})

      html = render(view)
      assert html =~ "Error: Microphone access denied"

      # Should stop recording on error
      refute has_element?(view, "p", "Recording in progress...")
    end

    test "displays session statistics when available", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Simulate session stats
      render_hook(view, "session_stats", %{
        "uptime_ms" => 65_000,
        "total_chunks" => 130,
        "buffer_size" => 256_000
      })

      html = render(view)
      assert html =~ "Session Statistics"
      assert html =~ "1m 5s"
      assert html =~ "130"
      assert html =~ "256.00 KB"
    end

    test "shows different provider badges", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Test Deepgram provider
      render_hook(view, "transcription_received", %{
        "text" => "Deepgram test",
        "confidence" => 0.9,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      assert render(view) =~ "Deepgram"

      # Test AssemblyAI provider
      render_hook(view, "transcription_received", %{
        "text" => "AssemblyAI test",
        "confidence" => 0.92,
        "provider" => "assembly_ai",
        "latency_ms" => 110
      })

      assert render(view) =~ "AssemblyAI"

      # Test Whisper provider
      render_hook(view, "transcription_received", %{
        "text" => "Whisper test",
        "confidence" => 0.88,
        "provider" => "whisper_local",
        "latency_ms" => 200
      })

      assert render(view) =~ "Whisper"
    end

    test "shows empty state when no transcriptions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      html = render(view)
      assert html =~ "No transcriptions yet"
      assert html =~ "Start recording to see results"
    end

    test "formats duration correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Test seconds only
      render_hook(view, "session_stats", %{
        "uptime_ms" => 45_000,
        "total_chunks" => 90,
        "buffer_size" => 128_000
      })

      assert render(view) =~ "45s"

      # Test minutes and seconds
      render_hook(view, "session_stats", %{
        "uptime_ms" => 125_000,
        "total_chunks" => 250,
        "buffer_size" => 512_000
      })

      assert render(view) =~ "2m 5s"
    end

    test "formats bytes correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Test bytes
      render_hook(view, "session_stats", %{
        "uptime_ms" => 10_000,
        "total_chunks" => 20,
        "buffer_size" => 512
      })

      assert render(view) =~ "512 B"

      # Test kilobytes
      render_hook(view, "session_stats", %{
        "uptime_ms" => 10_000,
        "total_chunks" => 20,
        "buffer_size" => 5120
      })

      assert render(view) =~ "5.12 KB"

      # Test megabytes
      render_hook(view, "session_stats", %{
        "uptime_ms" => 10_000,
        "total_chunks" => 20,
        "buffer_size" => 5_242_880
      })

      assert render(view) =~ "5.24 MB"
    end

    test "displays confidence as percentage", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      render_hook(view, "transcription_received", %{
        "text" => "Confidence test",
        "confidence" => 0.875,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      html = render(view)
      # Should round to 88%
      assert html =~ "88%"
    end

    test "error clears recording state", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Start recording
      view |> element("button", "Start Recording") |> render_click()
      assert has_element?(view, "button", "Stop Recording")

      # Trigger error
      render_hook(view, "audio_error", %{"error" => "Connection lost"})

      # Recording should be stopped
      assert has_element?(view, "button", "Start Recording")
      refute has_element?(view, "button", "Stop Recording")
    end
  end

  describe "audio visualization" do
    test "updates audio level when received", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Start recording to show visualization
      view |> element("button", "Start Recording") |> render_click()

      # Send audio level update
      render_hook(view, "audio_level", %{"level" => 0.75})

      assert render(view) =~ "75%"
    end

    test "shows speaking indicator when speaking starts", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Start recording
      view |> element("button", "Start Recording") |> render_click()

      # Trigger speaking start
      render_hook(view, "speaking_start", %{})

      assert render(view) =~ "Speaking"
      assert has_element?(view, "span", "Speaking")
    end

    test "shows listening indicator when not speaking", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Start recording
      view |> element("button", "Start Recording") |> render_click()

      assert render(view) =~ "Listening"
      assert has_element?(view, "span", "Listening")
    end

    test "renders waveform canvas when recording", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Start recording
      view |> element("button", "Start Recording") |> render_click()

      assert has_element?(view, "#waveform-canvas")
    end

    test "shows audio level section when recording", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Not recording - should not show visualization
      refute render(view) =~ "Audio Levels"

      # Start recording - should show visualization
      view |> element("button", "Start Recording") |> render_click()

      assert render(view) =~ "Audio Levels"
      assert render(view) =~ "Volume"
    end

    test "hides audio level section when not recording", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Start recording first
      view |> element("button", "Start Recording") |> render_click()
      assert render(view) =~ "Audio Levels"

      # Stop recording
      view |> element("button", "Stop Recording") |> render_click()

      # Visualization should be hidden
      refute render(view) =~ "Audio Levels"
    end

    test "updates speaking state correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Start recording
      view |> element("button", "Start Recording") |> render_click()

      # Initially listening
      assert render(view) =~ "Listening"

      # Start speaking
      render_hook(view, "speaking_start", %{})
      assert render(view) =~ "Speaking"

      # Stop speaking
      render_hook(view, "speaking_stop", %{})
      assert render(view) =~ "Listening"
    end

    test "displays audio level as percentage", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/voice-test")

      # Start recording
      view |> element("button", "Start Recording") |> render_click()

      # Test different audio levels
      render_hook(view, "audio_level", %{"level" => 0.0})
      assert render(view) =~ "0%"

      render_hook(view, "audio_level", %{"level" => 0.5})
      assert render(view) =~ "50%"

      render_hook(view, "audio_level", %{"level" => 1.0})
      assert render(view) =~ "100%"
    end
  end
end
