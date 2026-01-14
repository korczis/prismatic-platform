defmodule SparklineWeb.SparklineAnalyzeControllerTelemetryTest do
  @moduledoc """
  Tests for telemetry events in the Sparkline analyze controller.

  Verifies vision analysis telemetry and end-to-end request correlation.
  """
  use SparklineWeb.ConnCase, async: true

  import Mox
  import SparklineWeb.SparklineApiTestHelpers

  setup :verify_on_exit!

  setup %{conn: conn} do
    # Mock the image ingestor and vision analyzer for controller tests
    Application.put_env(:sparkline, :image_ingestor_impl, Sparkline.Image.IngestorMock)
    Application.put_env(:sparkline, :vision_analyzer_impl, Sparkline.Vision.AnalyzerMock)

    on_exit(fn ->
      Application.delete_env(:sparkline, :image_ingestor_impl)
      Application.delete_env(:sparkline, :vision_analyzer_impl)
    end)

    # Set up authenticated connection with API key
    conn = setup_authenticated_conn(conn, credits: 100)
    {:ok, conn: conn}
  end

  @test_png_base64 "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="

  describe "vision analysis telemetry" do
    setup do
      # Set up telemetry handler
      test_pid = self()
      handler_id = "vision_test_#{:rand.uniform(999_999)}"

      events = [
        [:sparkline, :vision, :start],
        [:sparkline, :vision, :stop],
        [:sparkline, :vision, :error],
        [:sparkline, :image, :ingest, :start],
        [:sparkline, :image, :ingest, :stop]
      ]

      :telemetry.attach_many(
        handler_id,
        events,
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach(handler_id)
      end)

      :ok
    end

    test "emits vision telemetry events for image analysis", %{conn: conn} do
      # Mock successful image ingestion
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:ok, Base.decode64!(@test_png_base64)}
      end)

      # Mock successful vision analysis
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        {:ok,
         %{
           confidence: 0.85,
           perception: %{
             visual_elements: ["person", "outdoor"],
             dominant_colors: ["blue", "green"]
           },
           algorithmic_analysis: %{
             composition_score: 0.78,
             visual_appeal: 0.82
           }
         }}
      end)

      # Make API request with image
      params = %{
        "content" => "Check out this amazing view!",
        "platform" => "instagram",
        "image_data" => @test_png_base64
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)

      # Check response
      assert json_response(conn, 200)

      # Verify image ingestion events
      assert_receive {:telemetry_event, [:sparkline, :image, :ingest, :start], _,
                      %{request_id: img_request_id}}

      assert_receive {:telemetry_event, [:sparkline, :image, :ingest, :stop], _,
                      %{request_id: ^img_request_id}}

      # Verify vision analysis events
      assert_receive {:telemetry_event, [:sparkline, :vision, :start], %{system_time: _},
                      vision_start_metadata}

      assert_receive {:telemetry_event, [:sparkline, :vision, :stop], %{duration: duration},
                      vision_stop_metadata}

      # Check vision metadata
      assert vision_start_metadata.provider == "openai"
      assert vision_start_metadata.platform == "instagram"
      assert vision_stop_metadata.duration_ms > 0
      assert vision_stop_metadata.confidence == 0.85
      assert duration > 0
    end

    test "emits vision error event when analysis fails", %{conn: conn} do
      # Mock successful image ingestion
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:ok, Base.decode64!(@test_png_base64)}
      end)

      # Mock failed vision analysis
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        {:error, :vision_api_error}
      end)

      params = %{
        "content" => "Test content",
        "platform" => "linkedin",
        "image_data" => @test_png_base64
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)

      # Should still succeed with degraded mode
      response = json_response(conn, 200)
      assert response["meta"]["vision_analyzed"] == false

      # Verify vision error event
      assert_receive {:telemetry_event, [:sparkline, :vision, :error], %{duration: duration},
                      metadata}

      assert metadata.error_code == :vision_api_error
      assert metadata.duration_ms > 0
      assert duration > 0
    end

    test "correlates request_id across image and vision pipelines", %{conn: conn} do
      # Mock successful vision
      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        {:ok, %{confidence: 0.75}}
      end)

      params = %{
        "content" => "Test",
        "platform" => "x",
        "image_url" => "https://example.com/image.png"
      }

      # Mock the image ingestion to succeed
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, opts ->
        # Verify request_id is passed through
        assert Keyword.has_key?(opts, :request_id)
        {:ok, Base.decode64!(@test_png_base64)}
      end)

      conn = post(conn, "/api/sparkline/v1/analyze", params)
      response = json_response(conn, 200)

      # Get the request_id from response
      request_id = response["meta"]["request_id"]
      assert is_binary(request_id)

      # Image ingestion should have the request_id
      assert_receive {:telemetry_event, [:sparkline, :image, :ingest, :start], _,
                      %{request_id: image_req_id}}

      # Vision analysis should have the same base request_id
      assert_receive {:telemetry_event, [:sparkline, :vision, :start], _,
                      %{request_id: vision_req_id}}

      # They should be related (same base ID)
      assert String.contains?(image_req_id, String.slice(request_id, 0..10))
      assert vision_req_id == request_id
    end
  end

  describe "telemetry metadata completeness" do
    setup do
      # Set up telemetry handler
      test_pid = self()
      handler_id = "metadata_test_#{:rand.uniform(999_999)}"

      events = [
        [:sparkline, :vision, :start],
        [:sparkline, :vision, :stop],
        [:sparkline, :vision, :error]
      ]

      :telemetry.attach_many(
        handler_id,
        events,
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach(handler_id)
      end)

      :ok
    end

    test "includes all required fields in vision stop event", %{conn: conn} do
      # Mock successful image ingestion
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:ok, Base.decode64!(@test_png_base64)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        {:ok, %{confidence: 0.9}}
      end)

      params = %{
        "content" => "Test",
        "platform" => "instagram",
        "image_data" => @test_png_base64
      }

      post(conn, "/api/sparkline/v1/analyze", params)

      assert_receive {:telemetry_event, [:sparkline, :vision, :stop], _measurements, metadata}

      # Verify all required fields
      required_fields = [:request_id, :provider, :platform, :duration_ms, :confidence]

      for field <- required_fields do
        assert Map.has_key?(metadata, field), "Missing required field: #{field}"
        assert not is_nil(metadata[field]), "Field #{field} is nil"
      end
    end

    test "includes all required fields in vision error event", %{conn: conn} do
      # Mock successful image ingestion
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:ok, Base.decode64!(@test_png_base64)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        {:error, :rate_limit_exceeded}
      end)

      params = %{
        "content" => "Test",
        "image_data" => @test_png_base64
      }

      post(conn, "/api/sparkline/v1/analyze", params)

      assert_receive {:telemetry_event, [:sparkline, :vision, :error], _measurements, metadata}

      # Verify error event fields
      required_fields = [:request_id, :provider, :duration_ms, :error_code]

      for field <- required_fields do
        assert Map.has_key?(metadata, field), "Missing required field: #{field}"
        assert not is_nil(metadata[field]), "Field #{field} is nil"
      end

      assert metadata.error_code == :rate_limit_exceeded
    end
  end

  describe "performance tracking" do
    setup do
      # Set up telemetry handler
      test_pid = self()
      handler_id = "perf_test_#{:rand.uniform(999_999)}"

      events = [
        [:sparkline, :image, :ingest, :stop],
        [:sparkline, :vision, :stop]
      ]

      :telemetry.attach_many(
        handler_id,
        events,
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach(handler_id)
      end)

      :ok
    end

    test "tracks duration for both image and vision processing", %{conn: conn} do
      # Mock successful image ingestion
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _data, _opts ->
        {:ok, Base.decode64!(@test_png_base64)}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image_bytes, _opts ->
        # Simulate some processing time
        Process.sleep(10)
        {:ok, %{confidence: 0.8}}
      end)

      params = %{
        "content" => "Performance test",
        "platform" => "linkedin",
        "image_data" => @test_png_base64
      }

      conn = post(conn, "/api/sparkline/v1/analyze", params)
      response = json_response(conn, 200)

      # Response should include processing time
      assert response["meta"]["processing_time_ms"] > 0

      # Check telemetry events have duration
      assert_receive {:telemetry_event, [:sparkline, :image, :ingest, :stop],
                      %{duration: img_duration}, %{duration_ms: img_duration_ms}}

      assert_receive {:telemetry_event, [:sparkline, :vision, :stop], %{duration: vis_duration},
                      %{duration_ms: vis_duration_ms}}

      # Durations should be positive
      assert img_duration > 0
      assert img_duration_ms > 0
      assert vis_duration > 0
      # We added 10ms sleep
      assert vis_duration_ms >= 10
    end
  end
end
