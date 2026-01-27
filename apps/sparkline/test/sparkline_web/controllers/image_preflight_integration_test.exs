defmodule SparklineWeb.Controllers.ImagePreflightIntegrationTest do
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Analysis.Input
  alias Sparkline.Vision.ImagePreflight

  setup do
    # Ensure clean test environment
    Application.put_env(:sparkline, :vision_analyzer_impl, nil)
    :ok
  end

  describe "image preflight integration" do
    test "oversized JPEG with successful resize - vision_analyzed = true, input_type = combined",
         %{conn: conn} do
      # Create oversized image (simulating 4878x3252)
      oversized_jpeg = create_large_jpeg()

      # Mock successful vision analysis after resize
      mock_successful_vision_analysis()

      params = %{
        "content" => "Test content with large image",
        "image_base64" => Base.encode64(oversized_jpeg),
        "platform" => "instagram"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      assert %{
               "meta" => %{
                 "vision_analyzed" => true,
                 "input_type" => "combined",
                 "vision" => %{
                   "status" => "success",
                   "analyzed" => true,
                   "provider" => "openai"
                 }
               }
             } = json_response(conn, 200)
    end

    test "oversized image with resize timeout - vision_analyzed = false, input_type != combined",
         %{conn: conn} do
      # Create oversized image that will timeout during resize
      oversized_image = create_large_png()

      # Mock resize timeout scenario
      mock_vision_rejection_timeout()

      params = %{
        "content" => "Test content with image that times out",
        "image_base64" => Base.encode64(oversized_image),
        "platform" => "instagram"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      response = json_response(conn, 200)

      assert %{
               "meta" => %{
                 "vision_analyzed" => false,
                 "input_type" => input_type,
                 "vision" => %{
                   "status" => "rejected",
                   "analyzed" => false,
                   "warning_code" => "vision_rejected",
                   "details" => %{
                     "reason" => "resize_timeout",
                     "error" => error_message
                   }
                 }
               }
             } = response

      # input_type should NOT be "combined"
      refute input_type == "combined"
      assert input_type == "text_with_rejected_image"
      assert String.contains?(error_message, "timed out")
    end

    test "image already within limits - no resize, vision proceeds normally", %{conn: conn} do
      # Create small image within limits
      small_image = create_small_png()

      # Mock successful vision analysis
      mock_successful_vision_analysis()

      params = %{
        "content" => "Test content with small image",
        "image_base64" => Base.encode64(small_image),
        "platform" => "linkedin"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      assert %{
               "meta" => %{
                 "vision_analyzed" => true,
                 "input_type" => "combined",
                 "vision" => %{
                   "status" => "success",
                   "analyzed" => true,
                   "provider" => "openai"
                 }
               }
             } = json_response(conn, 200)
    end

    test "invalid image format - vision_analyzed = false, proper metadata", %{conn: conn} do
      # Create invalid image data
      invalid_data = <<0, 1, 2, 3, 4, 5>>

      params = %{
        "content" => "Test content with invalid image",
        "image_base64" => Base.encode64(invalid_data),
        "platform" => "twitter"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      response = json_response(conn, 200)

      assert %{
               "meta" => %{
                 "vision_analyzed" => false,
                 "input_type" => input_type,
                 "vision" => %{
                   "status" => "rejected",
                   "analyzed" => false,
                   "warning_code" => "vision_rejected",
                   "details" => %{
                     "reason" => "invalid_format",
                     "error" => error_message
                   }
                 }
               }
             } = response

      refute input_type == "combined"
      assert String.contains?(error_message, "Could not detect image format")
    end

    test "vision provider failure after successful preflight", %{conn: conn} do
      # Create valid small image
      small_image = create_small_png()

      # Mock vision provider failure (not preflight failure)
      mock_vision_provider_failure()

      params = %{
        "content" => "Test content with provider failure",
        "image_base64" => Base.encode64(small_image),
        "platform" => "instagram"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      response = json_response(conn, 200)

      assert %{
               "meta" => %{
                 "vision_analyzed" => false,
                 "input_type" => input_type,
                 "vision" => %{
                   "status" => "failed",
                   "analyzed" => false,
                   "warning_code" => "vision_failed",
                   "details" => %{
                     "error" => error_message
                   }
                 }
               }
             } = response

      refute input_type == "combined"
      assert is_binary(error_message)
    end

    test "warning details are JSON-serializable maps", %{conn: conn} do
      # Test that warning details don't contain Elixir-specific structures
      oversized_image = create_large_png()
      mock_vision_rejection_with_complex_metadata()

      params = %{
        "content" => "Test complex metadata serialization",
        "image_base64" => Base.encode64(oversized_image),
        "platform" => "instagram"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      response = json_response(conn, 200)

      vision_details = get_in(response, ["meta", "vision", "details"])

      # Ensure details is a proper map
      assert is_map(vision_details)

      # Ensure no Elixir-specific structures like "%{}", "~U[]", etc.
      details_json = Jason.encode!(vision_details)
      refute String.contains?(details_json, "%{")
      refute String.contains?(details_json, "~U[")
      refute String.contains?(details_json, "#")

      # Ensure all values are JSON-serializable primitives
      assert_json_serializable(vision_details)
    end

    test "text-only input has correct metadata", %{conn: conn} do
      params = %{
        "content" => "Just text content without any image",
        "platform" => "linkedin"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      assert %{
               "meta" => %{
                 "vision_analyzed" => false,
                 "input_type" => "text",
                 "vision" => %{
                   "status" => "skipped",
                   "provider" => nil,
                   "duration_ms" => nil,
                   "confidence" => nil
                 }
               }
             } = json_response(conn, 200)
    end
  end

  describe "telemetry events during integration" do
    test "emits correct telemetry for resize operations", %{conn: conn} do
      oversized_image = create_large_png()

      # Setup telemetry capture
      test_pid = self()

      :telemetry.attach_many(
        "test-integration-telemetry",
        [
          [:sparkline, :vision, :preflight_resize_attempted],
          [:sparkline, :vision, :preflight_resize_timeout],
          [:sparkline, :vision, :rejected]
        ],
        fn name, measurements, metadata, _ ->
          send(test_pid, {:telemetry, name, measurements, metadata})
        end,
        nil
      )

      params = %{
        "content" => "Test telemetry",
        "image_base64" => Base.encode64(oversized_image),
        "platform" => "instagram"
      }

      post(conn, ~p"/api/sparkline/v1/analyze", params)

      # Should receive resize attempted
      assert_receive {:telemetry, [:sparkline, :vision, :preflight_resize_attempted], _, _}

      # Should receive timeout or rejection
      assert_receive {:telemetry, [:sparkline, :vision, :preflight_resize_timeout], _, _}

      :telemetry.detach("test-integration-telemetry")
    end
  end

  # Test helper functions

  defp create_large_jpeg do
    # Create JPEG header with large dimensions (4878x3252)
    # Add some random data
    <<
      # JPEG signature
      0xFF,
      0xD8,
      # SOF0 marker
      0xFF,
      0xC0,
      # Segment length
      0x00,
      0x11,
      # Precision
      0x08,
      # Height
      3252::16,
      # Width
      4878::16,
      # Components
      0x01,
      # Component info
      0x01,
      0x11,
      0x00,
      # End marker
      0xFF,
      0xD9
    >> <> :crypto.strong_rand_bytes(1000)
  end

  defp create_large_png do
    # Create PNG header with large dimensions (5000x4000)
    <<
      # PNG signature
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      # IHDR chunk length
      0x00,
      0x00,
      0x00,
      0x0D,
      # IHDR chunk type
      0x49,
      0x48,
      0x44,
      0x52,
      # Width
      5000::32,
      # Height
      4000::32,
      # PNG parameters
      0x08,
      0x02,
      0x00,
      0x00,
      0x00,
      # CRC placeholder
      0x00,
      0x00,
      0x00,
      0x00
    >> <> :crypto.strong_rand_bytes(500)
  end

  defp create_small_png do
    # Create PNG header with small dimensions (800x600)
    <<
      # PNG signature
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      # IHDR chunk length
      0x00,
      0x00,
      0x00,
      0x0D,
      # IHDR chunk type
      0x49,
      0x48,
      0x44,
      0x52,
      # Width
      800::32,
      # Height
      600::32,
      # PNG parameters
      0x08,
      0x02,
      0x00,
      0x00,
      0x00,
      # CRC placeholder
      0x00,
      0x00,
      0x00,
      0x00
    >> <> :crypto.strong_rand_bytes(100)
  end

  defp mock_successful_vision_analysis do
    # Mock VisionAnalyzer to return successful analysis
    success_result = %Sparkline.Vision.AnalysisResult{
      request_id: "test_123",
      confidence: %{final: 0.85},
      perception: %{extracted_text: "Test image content"},
      timestamp: DateTime.utc_now()
    }

    mock_impl = fn _image_data, _opts ->
      {:ok, success_result}
    end

    Application.put_env(:sparkline, :vision_analyzer_impl, %{analyze: mock_impl})
  end

  defp mock_vision_rejection_timeout do
    # Mock VisionAnalyzer to return preflight rejection
    rejection_data = %{
      request_id: "test_rejection",
      vision_status: "rejected",
      rejection_reason: :resize_timeout,
      error_message: "Image resize timed out after 100ms",
      vision_input: nil,
      timestamp: DateTime.utc_now(),
      processing_time_ms: 105
    }

    mock_impl = fn _image_data, _opts ->
      {:error, {:vision_rejected, rejection_data}}
    end

    Application.put_env(:sparkline, :vision_analyzer_impl, %{analyze: mock_impl})
  end

  defp mock_vision_provider_failure do
    # Mock VisionAnalyzer to return provider failure
    mock_impl = fn _image_data, _opts ->
      {:error, :anthropic_api_key_missing}
    end

    Application.put_env(:sparkline, :vision_analyzer_impl, %{analyze: mock_impl})
  end

  defp mock_vision_rejection_with_complex_metadata do
    # Mock rejection with complex metadata to test JSON serialization
    rejection_data = %{
      request_id: "test_complex",
      vision_status: "rejected",
      rejection_reason: :resize_failed,
      error_message: "Complex error message",
      vision_input: %{
        original_dimensions: {5000, 4000},
        target_dimensions: {4096, 3277},
        resize_attempts: [:timeout, :memory_error],
        timestamp: ~U[2024-01-01 12:00:00Z]
      },
      timestamp: DateTime.utc_now(),
      processing_time_ms: 150
    }

    mock_impl = fn _image_data, _opts ->
      {:error, {:vision_rejected, rejection_data}}
    end

    Application.put_env(:sparkline, :vision_analyzer_impl, %{analyze: mock_impl})
  end

  # Helper to assert JSON serializability
  defp assert_json_serializable(data) do
    case Jason.encode(data) do
      {:ok, _json} -> :ok
      {:error, reason} -> flunk("Data is not JSON serializable: #{inspect(reason)}")
    end
  end
end
