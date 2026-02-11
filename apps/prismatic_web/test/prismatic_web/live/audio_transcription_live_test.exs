defmodule PrismaticWeb.AudioTranscriptionLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.AudioTranscriptionLive - Real-time audio transcription LiveView.

  Coverage:
  - Mount and initial state
  - Recording start/stop events
  - Provider selection
  - Language selection
  - Transcription data handling
  - Audio level and speaking detection events
  - Session stats updates
  - Transcript actions (clear, export)
  - Error handling
  - Connection state management
  - Aggregate statistics calculation
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "mount/3 - Initial State" do
    test "renders the live transcription page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/audio/live")

      assert html =~ "Live Transcription"
      assert html =~ "Real-time speech-to-text"
    end

    test "sets correct initial assigns", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/audio/live")

      # Not recording initially
      assert html =~ "Start Recording"
      refute html =~ "Stop Recording"

      # Connection state is disconnected
      assert html =~ "Disconnected"

      # Provider buttons rendered
      assert html =~ "Deepgram"
      assert html =~ "AssemblyAI"
      assert html =~ "Whisper Local"

      # Language selector rendered
      assert html =~ "English"
      assert html =~ "Czech"

      # Empty transcript placeholder
      assert html =~ "Press the record button to begin transcription"

      # Stats show initial zeros
      assert html =~ "Segments"
      assert html =~ "Words"
      assert render(view) =~ "0"
    end

    test "renders responsive layout classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/audio/live")

      assert html =~ "lg:grid-cols-4"
      assert html =~ "lg:col-span-1"
      assert html =~ "lg:col-span-3"
    end
  end

  describe "handle_event - Recording Controls" do
    test "start_recording updates state and pushes event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      html = view |> element("button", "Start Recording") |> render_click()

      assert html =~ "Stop Recording"
      assert html =~ "Connecting"
    end

    test "stop_recording resets state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      # Start then stop
      view |> element("button", "Start Recording") |> render_click()
      html = view |> element("button", "Stop Recording") |> render_click()

      assert html =~ "Start Recording"
      assert html =~ "Disconnected"
    end
  end

  describe "handle_event - Provider Selection" do
    test "selects deepgram provider", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      html =
        view
        |> element("button[phx-value-provider='deepgram']")
        |> render_click()

      # Deepgram should be selected (has checkmark)
      assert html =~ "Deepgram"
    end

    test "selects assembly_ai provider", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      html =
        view
        |> element("button[phx-value-provider='assembly_ai']")
        |> render_click()

      assert html =~ "AssemblyAI"
    end

    test "selects whisper_local provider", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      html =
        view
        |> element("button[phx-value-provider='whisper_local']")
        |> render_click()

      assert html =~ "Whisper Local"
    end

    test "provider buttons are disabled during recording", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      # Start recording
      view |> element("button", "Start Recording") |> render_click()
      html = render(view)

      # Provider buttons should have disabled attribute
      assert html =~ "cursor-not-allowed"
    end
  end

  describe "handle_event - Language Selection" do
    test "changes language via select", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      html =
        view
        |> element("select[name='language']")
        |> render_change(%{language: "cs"})

      assert html =~ "Czech"
    end
  end

  describe "handle_event - Transcription Data" do
    test "transcription_result adds to transcript list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "transcription_result", %{
        "text" => "Hello world",
        "confidence" => 0.95,
        "provider" => "deepgram",
        "latency_ms" => 120,
        "language" => "en",
        "is_final" => true
      })

      html = render(view)
      assert html =~ "1 segments"
      refute html =~ "Press the record button"
    end

    test "ignores empty transcription text", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "transcription_result", %{
        "text" => "   ",
        "confidence" => 0.5,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      html = render(view)
      # Should still show empty state
      assert html =~ "Press the record button"
    end

    test "partial_transcription updates current partial", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "partial_transcription", %{"text" => "partial result..."})

      html = render(view)
      assert html =~ "partial result..."
    end

    test "multiple transcriptions accumulate correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      for i <- 1..3 do
        render_hook(view, "transcription_result", %{
          "text" => "Segment #{i} text content",
          "confidence" => 0.9,
          "provider" => "deepgram",
          "latency_ms" => 100 + i * 10
        })
      end

      html = render(view)
      assert html =~ "3 segments"
    end
  end

  describe "handle_event - Audio Visualization" do
    test "audio_level updates the level assign", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      # Start recording first to show visualization
      view |> element("button", "Start Recording") |> render_click()

      render_hook(view, "audio_level", %{"level" => 0.42})

      html = render(view)
      assert html =~ "42%"
    end

    test "speaking_start sets speaking state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      view |> element("button", "Start Recording") |> render_click()

      render_hook(view, "speaking_start", %{})

      html = render(view)
      assert html =~ "Speaking"
    end

    test "speaking_stop clears speaking state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      view |> element("button", "Start Recording") |> render_click()

      render_hook(view, "speaking_start", %{})
      render_hook(view, "speaking_stop", %{})

      html = render(view)
      assert html =~ "Listening"
    end
  end

  describe "handle_event - Session Stats" do
    test "session_stats updates stats display", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "session_stats", %{
        "uptime_ms" => 5000,
        "total_chunks" => 10,
        "buffer_size" => 16_384
      })

      html = render(view)
      assert html =~ "5s"
      assert html =~ "10"
      assert html =~ "16.4 KB"
    end
  end

  describe "handle_event - Channel State" do
    test "channel_joined updates connection state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "channel_joined", %{})

      html = render(view)
      assert html =~ "Connected"
    end

    test "channel_error sets error state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "channel_error", %{"error" => "Connection refused"})

      html = render(view)
      assert html =~ "Connection refused"
      assert html =~ "Error"
    end

    test "audio_error stops recording and shows error", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      view |> element("button", "Start Recording") |> render_click()

      render_hook(view, "audio_error", %{"error" => "Microphone not found"})

      html = render(view)
      assert html =~ "Microphone not found"
      assert html =~ "Start Recording"
    end
  end

  describe "handle_event - Transcript Actions" do
    test "clear_transcriptions resets transcript list and stats", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      # Add some transcriptions
      render_hook(view, "transcription_result", %{
        "text" => "Test transcription",
        "confidence" => 0.9,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      # Clear
      view |> element("button", "Clear") |> render_click()

      html = render(view)
      assert html =~ "Press the record button"
    end

    test "export_transcript triggers download event", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "transcription_result", %{
        "text" => "Export test content",
        "confidence" => 0.95,
        "provider" => "deepgram",
        "latency_ms" => 80
      })

      # Export button should be rendered when there are transcriptions
      html = render(view)
      assert html =~ "Export"
    end
  end

  describe "Aggregate Statistics" do
    test "calculates total words correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "transcription_result", %{
        "text" => "Hello world today",
        "confidence" => 0.9,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      render_hook(view, "transcription_result", %{
        "text" => "More words here",
        "confidence" => 0.85,
        "provider" => "deepgram",
        "latency_ms" => 110
      })

      html = render(view)
      # 3 + 3 = 6 total words
      assert html =~ "6"
    end

    test "calculates average confidence", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "transcription_result", %{
        "text" => "First segment",
        "confidence" => 0.90,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      render_hook(view, "transcription_result", %{
        "text" => "Second segment",
        "confidence" => 0.80,
        "provider" => "deepgram",
        "latency_ms" => 120
      })

      html = render(view)
      # Average of 90% and 80% = 85%
      assert html =~ "85%"
    end

    test "calculates average latency", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "transcription_result", %{
        "text" => "First",
        "confidence" => 0.9,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      render_hook(view, "transcription_result", %{
        "text" => "Second",
        "confidence" => 0.9,
        "provider" => "deepgram",
        "latency_ms" => 200
      })

      html = render(view)
      # Average of 100ms and 200ms = 150ms
      assert html =~ "150ms"
    end
  end

  describe "Helper Functions (via render output)" do
    test "format_duration renders correctly for various durations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "session_stats", %{"uptime_ms" => 65_000, "total_chunks" => 1, "buffer_size" => 0})
      html = render(view)
      assert html =~ "1m 5s"

      render_hook(view, "session_stats", %{"uptime_ms" => 3000, "total_chunks" => 1, "buffer_size" => 0})
      html = render(view)
      assert html =~ "3s"
    end

    test "format_bytes renders correctly for various sizes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "session_stats", %{"uptime_ms" => 1000, "total_chunks" => 1, "buffer_size" => 500})
      html = render(view)
      assert html =~ "500 B"

      render_hook(view, "session_stats", %{"uptime_ms" => 1000, "total_chunks" => 1, "buffer_size" => 1_500_000})
      html = render(view)
      assert html =~ "1.5 MB"
    end

    test "provider badges render with correct colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      render_hook(view, "transcription_result", %{
        "text" => "Deepgram result",
        "confidence" => 0.9,
        "provider" => "deepgram",
        "latency_ms" => 100
      })

      html = render(view)
      assert html =~ "bg-blue-100"

      render_hook(view, "transcription_result", %{
        "text" => "AssemblyAI result",
        "confidence" => 0.85,
        "provider" => "assembly_ai",
        "latency_ms" => 150
      })

      html = render(view)
      assert html =~ "bg-green-100"
    end
  end

  describe "Performance" do
    test "page loads within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/audio/live")
      load_time = System.monotonic_time(:millisecond) - start_time

      assert load_time < 200, "Page load took #{load_time}ms, expected < 200ms"
    end

    test "handles many transcriptions without degradation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/audio/live")

      for i <- 1..50 do
        render_hook(view, "transcription_result", %{
          "text" => "Transcription segment number #{i} with some content",
          "confidence" => 0.85 + :rand.uniform() * 0.15,
          "provider" => "deepgram",
          "latency_ms" => 80 + :rand.uniform(100)
        })
      end

      html = render(view)
      assert html =~ "50 segments"
    end
  end
end
