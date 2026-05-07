defmodule SparklineWeb.Controllers.VisionHttpStatusTest do
  @moduledoc """
  Comprehensive test ensuring HTTP endpoints always return 200 for vision errors.

  DELTA SQUAD MISSION COMPLIANCE:
  - HTTP 200 response validation (never 500) for all error paths
  - Proper error metadata in response body
  - No uncaught exceptions causing 500s
  """
  use SparklineWeb.ConnCase, async: true

  describe "HTTP status codes - ALWAYS 200 for vision errors" do
    test "resize timeout returns HTTP 200 with error in body", %{conn: conn} do
      # Create image that will timeout
      oversized_image = create_timeout_image()

      params = %{
        "content" => "Test content",
        "image_base64" => Base.encode64(oversized_image),
        "platform" => "instagram"
      }

      # Mock timeout scenario
      mock_resize_timeout()

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      # CRITICAL: Must return 200, not 500
      assert conn.status == 200

      response = json_response(conn, 200)

      # Error details should be in the response body
      assert response["meta"]["vision"]["status"] == "rejected"
      assert response["meta"]["vision"]["warning_code"] == "vision_rejected"
      assert response["meta"]["vision"]["details"]["reason"] == "resize_timeout"
    end

    test "resize failure returns HTTP 200 with error details", %{conn: conn} do
      # Create image that will fail resize
      invalid_image = create_invalid_image()

      params = %{
        "content" => "Test content",
        "image_base64" => Base.encode64(invalid_image),
        "platform" => "twitter"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      # Must be 200, not 500
      assert conn.status == 200

      response = json_response(conn, 200)

      assert response["meta"]["vision"]["status"] == "rejected"
      assert response["meta"]["vision_analyzed"] == false
      assert is_map(response["meta"]["vision"]["details"])
    end

    test "vision provider failure returns HTTP 200", %{conn: conn} do
      # Valid image but provider will fail
      valid_image = create_valid_small_image()

      params = %{
        "content" => "Test content",
        "image_base64" => Base.encode64(valid_image),
        "platform" => "linkedin"
      }

      # Mock provider failure
      mock_provider_failure()

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      # Must be 200, not 500
      assert conn.status == 200

      response = json_response(conn, 200)

      assert response["meta"]["vision"]["status"] == "failed"
      assert response["meta"]["vision_analyzed"] == false
      assert response["meta"]["vision"]["warning_code"] == "vision_failed"
    end

    test "invalid base64 encoding returns HTTP 200", %{conn: conn} do
      params = %{
        "content" => "Test content",
        "image_base64" => "not-valid-base64!@#$%",
        "platform" => "instagram"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      # Must be 200, not 500
      assert conn.status == 200

      response = json_response(conn, 200)

      # Should handle gracefully
      assert response["meta"]["vision_analyzed"] == false
      assert response["meta"]["vision"]["status"] in ["rejected", "failed", "error"]
    end

    test "nil image data returns HTTP 200", %{conn: conn} do
      params = %{
        "content" => "Test content",
        "image_base64" => nil,
        "platform" => "twitter"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      # Must be 200, not 500
      assert conn.status == 200

      response = json_response(conn, 200)

      # Should be handled as text-only
      assert response["meta"]["input_type"] == "text"
      assert response["meta"]["vision_analyzed"] == false
    end

    test "empty image data returns HTTP 200", %{conn: conn} do
      params = %{
        "content" => "Test content",
        "image_base64" => "",
        "platform" => "linkedin"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      # Must be 200, not 500
      assert conn.status == 200

      response = json_response(conn, 200)

      assert response["meta"]["vision_analyzed"] == false
      assert response["meta"]["input_type"] in ["text", "text_with_rejected_image"]
    end

    test "massive image (100MB simulation) returns HTTP 200", %{conn: conn} do
      # Don't actually create 100MB, just simulate with metadata
      massive_image = create_massive_image_simulation()

      params = %{
        "content" => "Test content",
        "image_base64" => Base.encode64(massive_image),
        "platform" => "instagram"
      }

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      # Must be 200, not 500 even for massive images
      assert conn.status == 200

      response = json_response(conn, 200)

      # Should reject but return 200
      assert conn.status == 200
      assert response["meta"]["vision_analyzed"] == false
    end

    test "concurrent vision errors all return HTTP 200", %{conn: conn} do
      # Test multiple simultaneous errors don't cause 500s
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            image = if rem(i, 2) == 0, do: create_timeout_image(), else: create_invalid_image()

            params = %{
              "content" => "Concurrent test #{i}",
              "image_base64" => Base.encode64(image),
              "platform" => "instagram"
            }

            conn = post(build_conn(), ~p"/api/sparkline/v1/analyze", params)
            {conn.status, json_response(conn, conn.status)}
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should return 200
      for {status, response} <- results do
        assert status == 200, "Expected HTTP 200 but got #{status}"
        assert is_map(response["meta"])
      end
    end

    test "OOM simulation returns HTTP 200", %{conn: conn} do
      # Simulate out-of-memory scenario
      image = create_valid_small_image()

      params = %{
        "content" => "OOM test",
        "image_base64" => Base.encode64(image),
        "platform" => "instagram"
      }

      # Mock OOM error
      mock_oom_error()

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      # Even OOM should return 200
      assert conn.status == 200

      response = json_response(conn, 200)
      assert response["meta"]["vision"]["status"] in ["failed", "error"]
    end

    test "process crash during vision returns HTTP 200", %{conn: conn} do
      image = create_valid_small_image()

      params = %{
        "content" => "Crash test",
        "image_base64" => Base.encode64(image),
        "platform" => "twitter"
      }

      # Mock process crash
      mock_process_crash()

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      # Crash should be caught and return 200
      assert conn.status == 200

      response = json_response(conn, 200)
      assert response["meta"]["vision_analyzed"] == false
    end
  end

  describe "error response body structure" do
    test "rejected vision has proper error structure", %{conn: conn} do
      oversized = create_timeout_image()

      params = %{
        "content" => "Test",
        "image_base64" => Base.encode64(oversized),
        "platform" => "instagram"
      }

      mock_resize_timeout()

      conn = post(conn, ~p"/api/sparkline/v1/analyze", params)

      response = json_response(conn, 200)

      # Verify error structure
      vision = response["meta"]["vision"]
      assert vision["status"] == "rejected"
      assert vision["analyzed"] == false
      assert vision["warning_code"] == "vision_rejected"

      details = vision["details"]
      assert is_map(details)
      assert details["reason"] == "resize_timeout"
      assert is_binary(details["error"])

      # No Elixir-specific structures
      encoded = Jason.encode!(details)
      refute String.contains?(encoded, "%{")
      refute String.contains?(encoded, "~U[")
    end

    test "all error types are JSON-serializable", %{conn: conn} do
      test_cases = [
        {create_invalid_image(), "invalid_format"},
        {create_timeout_image(), "resize_timeout"},
        {<<0>>, "invalid_input"}
      ]

      for {image_data, expected_reason} <- test_cases do
        params = %{
          "content" => "Test #{expected_reason}",
          "image_base64" => Base.encode64(image_data),
          "platform" => "instagram"
        }

        conn = post(build_conn(), ~p"/api/sparkline/v1/analyze", params)

        assert conn.status == 200
        response = json_response(conn, 200)

        # Must be JSON serializable
        assert {:ok, _} = Jason.encode(response)

        # Should have expected structure
        if response["meta"]["vision"]["status"] == "rejected" do
          details = response["meta"]["vision"]["details"]
          assert is_map(details)
          assert is_binary(details["error"] || "")
        end
      end
    end
  end

  describe "metadata type validation" do
    test "vision_analyzed is always boolean, not string", %{conn: conn} do
      test_cases = [
        create_valid_small_image(),
        create_timeout_image(),
        create_invalid_image()
      ]

      for image <- test_cases do
        params = %{
          "content" => "Type test",
          "image_base64" => Base.encode64(image),
          "platform" => "instagram"
        }

        conn = post(build_conn(), ~p"/api/sparkline/v1/analyze", params)
        response = json_response(conn, 200)

        vision_analyzed = response["meta"]["vision_analyzed"]

        # Must be boolean, not string
        assert is_boolean(vision_analyzed),
               "vision_analyzed must be boolean, got: #{inspect(vision_analyzed)}"

        # Also check nested analyzed field
        if vision = response["meta"]["vision"] do
          if Map.has_key?(vision, "analyzed") do
            assert is_boolean(vision["analyzed"]),
                   "vision.analyzed must be boolean, got: #{inspect(vision["analyzed"])}"
          end
        end
      end
    end

    test "input_type is always a string", %{conn: conn} do
      test_cases = [
        {nil, "text"},
        {create_valid_small_image(), "combined"},
        {create_timeout_image(), "text_with_rejected_image"}
      ]

      for {image, _expected_type} <- test_cases do
        params =
          if image do
            %{
              "content" => "Type test",
              "image_base64" => Base.encode64(image),
              "platform" => "instagram"
            }
          else
            %{
              "content" => "Type test",
              "platform" => "instagram"
            }
          end

        conn = post(build_conn(), ~p"/api/sparkline/v1/analyze", params)
        response = json_response(conn, 200)

        input_type = response["meta"]["input_type"]

        assert is_binary(input_type),
               "input_type must be string, got: #{inspect(input_type)}"
      end
    end
  end

  # Helper functions

  defp create_timeout_image do
    # Large image that will timeout
    <<
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      6000::32,
      5000::32,
      0x08,
      0x02,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00
    >> <> :crypto.strong_rand_bytes(200)
  end

  defp create_invalid_image do
    <<0xFF, 0x00, 0xFF, 0x00>>
  end

  defp create_valid_small_image do
    <<
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      100::32,
      100::32,
      0x08,
      0x02,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00
    >> <> :crypto.strong_rand_bytes(50)
  end

  defp create_massive_image_simulation do
    # Don't actually create massive data, just enough to trigger size checks
    <<
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      10_000::32,
      10_000::32,
      0x08,
      0x02,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00
    >> <> :crypto.strong_rand_bytes(1000)
  end

  defp mock_resize_timeout do
    Application.put_env(:sparkline, :vision_analyzer_impl, %{
      analyze: fn _image, _opts ->
        {:error,
         {:vision_rejected,
          %{
            vision_status: "rejected",
            rejection_reason: :resize_timeout,
            error_message: "Image resize timed out after 100ms"
          }}}
      end
    })
  end

  defp mock_provider_failure do
    Application.put_env(:sparkline, :vision_analyzer_impl, %{
      analyze: fn _image, _opts ->
        {:error, :provider_unavailable}
      end
    })
  end

  defp mock_oom_error do
    Application.put_env(:sparkline, :vision_analyzer_impl, %{
      analyze: fn _image, _opts ->
        {:error, :enomem}
      end
    })
  end

  defp mock_process_crash do
    Application.put_env(:sparkline, :vision_analyzer_impl, %{
      analyze: fn _image, _opts ->
        # Simulate crash
        Process.exit(self(), :kill)
        {:error, :crashed}
      end
    })
  end
end
