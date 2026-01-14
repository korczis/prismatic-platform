defmodule SparklineWeb.SparklineAnalyzeE2ETest do
  @moduledoc """
  CHARLIE SQUAD: End-to-end API tests for SparklineAnalyzeController.

  Comprehensive testing of:
  - Full HTTP request/response cycle
  - JSON response validation
  - Status code verification
  - Error handling
  - Metadata structure
  """

  use SparklineWeb.ConnCase, async: false
  import Phoenix.ConnTest

  alias Sparkline.Test.Fixtures

  setup do
    # Setup test workspace
    workspace = Fixtures.workspace_fixture(%{name: "Test Workspace"})
    {:ok, workspace: workspace}
  end

  describe "POST /api/v1/analyze - success scenarios" do
    test "returns 200 with valid small image", %{conn: conn, workspace: workspace} do
      # Create small valid PNG
      small_png = create_valid_png(800, 600)
      image_b64 = Base.encode64(small_png)

      payload = %{
        "inputs" => [
          %{
            "type" => "image",
            "data" => "data:image/png;base64,#{image_b64}"
          }
        ]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", Jason.encode!(payload))

      assert response = json_response(conn, 200)

      # Validate response structure
      assert Map.has_key?(response, "vision_analyzed")
      assert Map.has_key?(response, "metadata")
      assert Map.has_key?(response.metadata, "input_type")
      assert Map.has_key?(response.metadata, "vision_status")
    end

    test "returns 200 with image URL", %{conn: conn, workspace: workspace} do
      payload = %{
        "inputs" => [
          %{
            "type" => "image",
            "data" => "https://example.com/test-image.jpg"
          }
        ]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", Jason.encode!(payload))

      assert response = json_response(conn, 200)

      # URL inputs should be marked appropriately
      assert response.metadata["input_type"] == "url"
      assert response.metadata["vision_status"] in ["accepted", "rejected", "error"]
    end

    test "returns 200 with text-only input (no image)", %{conn: conn, workspace: workspace} do
      payload = %{
        "inputs" => [
          %{
            "type" => "text",
            "data" => "Analyze this text content"
          }
        ]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", Jason.encode!(payload))

      assert response = json_response(conn, 200)

      # Should not have vision analysis
      assert response["vision_analyzed"] == false
      assert Map.has_key?(response, "traits")
      assert Map.has_key?(response, "metadata")
    end
  end

  describe "POST /api/v1/analyze - oversized image handling" do
    test "returns 200 with resized image metadata when Vix available", %{
      conn: conn,
      workspace: workspace
    } do
      # Simulate oversized image
      large_png = create_valid_png(4878, 3252)
      image_b64 = Base.encode64(large_png)

      payload = %{
        "inputs" => [
          %{
            "type" => "image",
            "data" => "data:image/png;base64,#{image_b64}"
          }
        ]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", Jason.encode!(payload))

      assert response = json_response(conn, 200)

      # Check for resize metadata
      if response["vision_analyzed"] do
        assert response.metadata["vision_status"] in ["resized", "accepted"]

        if response.metadata["was_resized"] do
          assert Map.has_key?(response.metadata, "original_dimensions")
          assert Map.has_key?(response.metadata, "target_dimensions")
          assert Map.has_key?(response.metadata, "resize_duration_ms")
        end
      else
        # Vision rejected but still 200 status
        assert response.metadata["vision_status"] == "rejected"
        assert Map.has_key?(response, "vision_rejection_reason")
      end
    end

    test "returns 200 with rejection when resize fails", %{conn: conn, workspace: workspace} do
      # Mock Vix unavailable
      Application.put_env(:sparkline, :vix_available, false)

      # Oversized image
      large_png = create_valid_png(5000, 3000)
      image_b64 = Base.encode64(large_png)

      payload = %{
        "inputs" => [
          %{
            "type" => "image",
            "data" => "data:image/png;base64,#{image_b64}"
          }
        ]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", Jason.encode!(payload))

      assert response = json_response(conn, 200)

      # Should reject but still return 200
      assert response["vision_analyzed"] == false
      assert response.metadata["vision_status"] == "rejected"
      assert Map.has_key?(response, "vision_rejection_reason")
      assert Map.has_key?(response, "recommendations")
    after
      Application.delete_env(:sparkline, :vix_available)
    end
  end

  describe "POST /api/v1/analyze - error scenarios" do
    test "returns 200 with rejection for invalid image format", %{
      conn: conn,
      workspace: workspace
    } do
      invalid_data = "Not a valid image"
      image_b64 = Base.encode64(invalid_data)

      payload = %{
        "inputs" => [
          %{
            "type" => "image",
            "data" => "data:image/png;base64,#{image_b64}"
          }
        ]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", Jason.encode!(payload))

      assert response = json_response(conn, 200)

      # Invalid format should be rejected gracefully
      assert response["vision_analyzed"] == false
      assert response.metadata["vision_status"] == "rejected"
      assert response["vision_rejection_reason"] in ["invalid_format", "invalid_input"]
    end

    test "returns 200 with rejection for empty image data", %{conn: conn, workspace: workspace} do
      payload = %{
        "inputs" => [
          %{
            "type" => "image",
            # Empty base64
            "data" => "data:image/png;base64,"
          }
        ]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", Jason.encode!(payload))

      assert response = json_response(conn, 200)

      assert response["vision_analyzed"] == false
      assert response.metadata["vision_status"] == "rejected"
    end

    test "returns 400 for malformed JSON", %{conn: conn, workspace: workspace} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", "not valid json")

      assert json_response(conn, 400)
    end

    test "returns 401 for missing workspace", %{conn: conn} do
      payload = %{
        "inputs" => [
          %{"type" => "text", "data" => "test"}
        ]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", Jason.encode!(payload))

      assert json_response(conn, 401)
    end
  end

  describe "metadata validation" do
    test "metadata is always JSON-serializable", %{conn: conn, workspace: workspace} do
      # Try various inputs that might cause serialization issues
      test_cases = [
        create_valid_png(100, 100),
        # Invalid binary
        <<0, 1, 2, 3>>,
        # Random data
        <<"FAKE", :crypto.strong_rand_bytes(50)::binary>>
      ]

      for image_data <- test_cases do
        image_b64 = Base.encode64(image_data)

        payload = %{
          "inputs" => [
            %{
              "type" => "image",
              "data" => "data:image/png;base64,#{image_b64}"
            }
          ]
        }

        conn =
          build_conn()
          |> put_req_header("content-type", "application/json")
          |> put_req_header("x-workspace-id", workspace.external_id)
          |> post("/api/v1/analyze", Jason.encode!(payload))

        assert response = json_response(conn, 200)

        # Verify metadata can be re-encoded
        assert {:ok, _} = Jason.encode(response["metadata"])

        # Check for expected metadata fields
        assert is_map(response["metadata"])
        assert Map.has_key?(response.metadata, "vision_status")

        if response["vision_analyzed"] == false do
          # Rejected images should have recommendations
          assert Map.has_key?(response, "recommendations") or
                   Map.has_key?(response, "vision_rejection_reason")
        end
      end
    end

    test "warnings field is always a list", %{conn: conn, workspace: workspace} do
      payload = %{
        "inputs" => [
          %{"type" => "text", "data" => "Test content"},
          %{"type" => "image", "data" => "https://example.com/image.jpg"}
        ]
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", Jason.encode!(payload))

      assert response = json_response(conn, 200)

      # Warnings should always be present and a list
      assert Map.has_key?(response, "warnings")
      assert is_list(response["warnings"])
    end
  end

  describe "concurrent request handling" do
    test "handles multiple concurrent requests without crashes", %{workspace: workspace} do
      # Spawn multiple concurrent requests
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            conn = build_conn()

            image_data =
              if rem(i, 2) == 0 do
                create_valid_png(100, 100)
              else
                # Invalid data
                <<0, 1, 2, 3>>
              end

            image_b64 = Base.encode64(image_data)

            payload = %{
              "inputs" => [
                %{
                  "type" => "image",
                  "data" => "data:image/png;base64,#{image_b64}"
                }
              ]
            }

            conn
            |> put_req_header("content-type", "application/json")
            |> put_req_header("x-workspace-id", workspace.external_id)
            |> post("/api/v1/analyze", Jason.encode!(payload))
          end)
        end

      # Collect all results
      results = Task.await_many(tasks, 5000)

      # All should return 200 status
      for conn <- results do
        assert conn.status == 200
        response = Jason.decode!(conn.resp_body)
        assert is_map(response)
        assert Map.has_key?(response, "metadata")
      end
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "resize timeout is enforced", %{conn: conn, workspace: workspace} do
      # Create image that would trigger resize
      large_png = create_valid_png(5000, 3000)

      # Mock slow resize
      :meck.new(Vix.Vips.Operation, [:non_strict])

      :meck.expect(Vix.Vips.Operation, :resize, fn _img, _scale ->
        # Longer than 100ms timeout
        Process.sleep(200)
        {:ok, :mock_resized}
      end)

      image_b64 = Base.encode64(large_png)

      payload = %{
        "inputs" => [
          %{
            "type" => "image",
            "data" => "data:image/png;base64,#{image_b64}"
          }
        ]
      }

      start_time = System.monotonic_time(:millisecond)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-workspace-id", workspace.external_id)
        |> post("/api/v1/analyze", Jason.encode!(payload))

      elapsed = System.monotonic_time(:millisecond) - start_time

      assert response = json_response(conn, 200)

      # Should timeout and reject, completing quickly
      # Should complete well under 500ms even with timeout
      assert elapsed < 500
      assert response["vision_analyzed"] == false
      assert response["vision_rejection_reason"] in ["resize_timeout", "resize_failed"]

      :meck.unload()
    end
  end

  # Helper functions

  defp create_valid_png(width, height) do
    # Create minimal valid PNG
    png_header = <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>>
    ihdr_chunk = create_ihdr_chunk(width, height)
    iend_chunk = <<0, 0, 0, 0, "IEND", 0xAE, 0x42, 0x60, 0x82>>

    png_header <> ihdr_chunk <> iend_chunk
  end

  defp create_ihdr_chunk(width, height) do
    ihdr_data = <<
      width::32,
      height::32,
      # Bit depth
      8,
      # Color type (RGB)
      2,
      # Compression
      0,
      # Filter
      0,
      # Interlace
      0
    >>

    crc = :erlang.crc32(<<"IHDR", ihdr_data::binary>>)

    <<
      # Chunk length
      13::32,
      "IHDR",
      ihdr_data::binary,
      crc::32
    >>
  end
end
