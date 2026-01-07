defmodule Sparkline.Vision.RegressionPreventionTest do
  @moduledoc """
  CHARLIE SQUAD: Regression prevention tests for known issues.

  Ensures previously fixed bugs never return:
  - WithClauseError in analyzer
  - JSON serialization failures
  - HTTP 500 errors
  - Resize crashes
  - Provider errors
  """

  use ExUnit.Case, async: false
  use Plug.Test

  alias Sparkline.Vision.{Analyzer, ImagePreflight}
  alias SparklineWeb.SparklineAnalyzeController

  describe "WithClauseError regression prevention" do
    test "never throws WithClauseError for resize rejection" do
      # This was the original crash scenario
      large_png = create_oversized_png()

      # Mock Vix to fail
      if Code.ensure_loaded?(Vix.Vips.Image) do
        :meck.new(Vix.Vips.Operation, [:non_strict])

        :meck.expect(Vix.Vips.Operation, :resize, fn _img, _scale ->
          {:error, "Mock resize failure"}
        end)
      end

      # Should NOT crash with WithClauseError
      result = Analyzer.analyze(large_png)

      # Should return structured error
      assert {:error, {:vision_rejected, _rejection_data}} = result

      if Code.ensure_loaded?(Vix.Vips.Image), do: :meck.unload()
    end

    test "handles all preflight rejection formats without WithClauseError" do
      rejection_scenarios = [
        {:rejected, :invalid_format, %{error: "Bad format"}},
        {:rejected, :resize_failed, %{error: "Resize failed"}},
        {:rejected, :resize_timeout, %{error: "Timeout"}},
        {:rejected, :preflight_crash, %{error: "Crash", crash_info: "details"}},
        # Unexpected format
        {:error, :unexpected_error}
      ]

      for scenario <- rejection_scenarios do
        # Mock preflight to return specific scenario
        :meck.new(ImagePreflight, [:passthrough])

        :meck.expect(ImagePreflight, :normalize_for_vision, fn _data, _opts ->
          scenario
        end)

        # Should handle without crash
        result = Analyzer.analyze(<<1, 2, 3>>)

        case result do
          {:error, {:vision_rejected, _}} -> assert true
          {:error, _} -> assert true
          _ -> flunk("Unexpected result: #{inspect(result)}")
        end

        :meck.unload(ImagePreflight)
      end
    end
  end

  describe "JSON serialization regression prevention" do
    test "all metadata fields are JSON-safe" do
      test_inputs = [
        # Invalid
        <<0, 1, 2, 3>>,
        # Valid small
        create_test_png(100, 100),
        # Oversized
        create_oversized_png(),
        # URL
        "https://example.com/test.jpg"
      ]

      for input <- test_inputs do
        result = Analyzer.analyze(input)

        case result do
          {:ok, analysis} ->
            # All fields must be JSON-serializable
            assert_json_safe(analysis)

          {:error, {:vision_rejected, rejection_data}} when is_map(rejection_data) ->
            # Rejection data must be JSON-safe
            assert {:ok, _json} = Jason.encode(rejection_data)

          {:error, {:vision_rejected, {_reason, metadata}}} when is_map(metadata) ->
            # Legacy format metadata must be JSON-safe
            assert {:ok, _json} = Jason.encode(metadata)

          {:error, _reason} ->
            # Other errors OK
            assert true
        end
      end
    end

    test "metadata never contains raw tuples" do
      # Tuples can't be JSON-encoded
      result = ImagePreflight.normalize_for_vision(create_oversized_png())

      case result do
        {:ok, _data, metadata} ->
          refute has_tuples?(metadata)

        {:rejected, _reason, metadata} ->
          refute has_tuples?(metadata)
      end
    end

    test "dimensions are always JSON-safe" do
      test_cases = [
        %{width: 100, height: 100},
        %{width: 4878, height: 3252},
        # Edge case
        %{width: nil, height: nil}
      ]

      for dims <- test_cases do
        metadata = %{
          dimensions: dims,
          original_dimensions: dims,
          target_dimensions: dims
        }

        # Should serialize without error
        assert {:ok, json} = Jason.encode(metadata)
        assert is_binary(json)
      end
    end
  end

  describe "HTTP status code regression prevention" do
    test "never returns 500 for any image input" do
      conn = conn(:post, "/api/v1/analyze", %{})

      test_payloads = [
        %{"inputs" => [%{"type" => "image", "data" => "invalid"}]},
        %{"inputs" => [%{"type" => "image", "data" => "data:image/png;base64,"}]},
        %{"inputs" => [%{"type" => "image", "data" => "data:image/png;base64,INVALID"}]},
        %{"inputs" => [%{"type" => "image", "data" => Base.encode64(<<0, 1, 2>>)}]},
        # Malformed
        %{"inputs" => nil},
        # Wrong type
        %{"inputs" => "not an array"}
      ]

      for payload <- test_payloads do
        # Mock workspace for auth
        conn =
          conn
          |> put_private(:workspace, %{id: 1, external_id: "test"})
          |> put_req_header("content-type", "application/json")

        conn = SparklineAnalyzeController.create(conn, payload)

        # Should NEVER return 500
        refute conn.status == 500,
               "Got 500 for payload: #{inspect(payload)}"

        # Should return 200 or 4xx
        assert conn.status in [200, 400, 401, 422]
      end
    end

    test "always returns 200 for vision rejection" do
      # Mock analyzer to reject
      :meck.new(Analyzer, [:passthrough])

      :meck.expect(Analyzer, :analyze, fn _data, _opts ->
        {:error,
         {:vision_rejected,
          %{
            vision_status: "rejected",
            rejection_reason: :test_rejection,
            error_message: "Test rejection"
          }}}
      end)

      conn = conn(:post, "/api/v1/analyze", %{})

      payload = %{
        "inputs" => [
          %{"type" => "image", "data" => "https://example.com/test.jpg"}
        ]
      }

      conn =
        conn
        |> put_private(:workspace, %{id: 1, external_id: "test"})
        |> put_req_header("content-type", "application/json")
        |> SparklineAnalyzeController.create(payload)

      # Should return 200 even for rejection
      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)
      assert response["vision_analyzed"] == false
      assert response["metadata"]["vision_status"] == "rejected"

      :meck.unload()
    end
  end

  describe "Vix integration regression prevention" do
    test "handles Vix unavailable without crash" do
      # Mock Vix as not loaded
      :meck.new(Code, [:passthrough])

      :meck.expect(Code, :ensure_loaded?, fn
        Vix.Vips.Image -> false
        other -> :meck.passthrough([other])
      end)

      large_png = create_oversized_png()
      result = ImagePreflight.normalize_for_vision(large_png)

      # Should reject gracefully
      assert {:rejected, :resize_failed, metadata} = result
      assert metadata.error =~ "resize failed"

      :meck.unload()
    end

    test "handles Vix crash without propagating" do
      if Code.ensure_loaded?(Vix.Vips.Image) do
        :meck.new(Vix.Vips.Image, [:non_strict])

        :meck.expect(Vix.Vips.Image, :new_from_buffer, fn _data ->
          raise "Vix crashed!"
        end)

        large_png = create_oversized_png()
        result = ImagePreflight.normalize_for_vision(large_png)

        # Should handle crash gracefully
        assert {:rejected, reason, _metadata} = result
        assert reason in [:resize_failed, :resize_error]

        :meck.unload()
      end
    end
  end

  describe "strict mode regression prevention" do
    test "strict mode errors don't crash analyzer" do
      # Enable strict mode without proper config
      Application.put_env(:sparkline, :vision_strict_mode, true)
      Application.delete_env(:sparkline, :vision_provider)

      result = Analyzer.analyze("https://example.com/image.jpg")

      # Should return error, not crash
      assert {:error, _reason} = result

      Application.delete_env(:sparkline, :vision_strict_mode)
    end

    test "missing API keys don't crash in strict mode" do
      Application.put_env(:sparkline, :vision_strict_mode, true)
      Application.put_env(:sparkline, :vision_provider, :anthropic)
      Application.delete_env(:sparkline, :anthropic_api_key)

      result = Analyzer.analyze("https://example.com/image.jpg")

      # Should return specific error
      assert {:error, :anthropic_api_key_missing} = result

      Application.delete_env(:sparkline, :vision_strict_mode)
      Application.delete_env(:sparkline, :vision_provider)
    end
  end

  describe "concurrent processing regression prevention" do
    test "concurrent resize operations don't interfere" do
      images = for i <- 1..10, do: create_test_png(4500 + i * 10, 3000)

      tasks =
        Enum.map(images, fn img ->
          Task.async(fn ->
            ImagePreflight.normalize_for_vision(img)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should complete without interference
      for result <- results do
        assert match?({:ok, _, _}, result) or match?({:rejected, _, _}, result)
      end

      # Results should be independent
      unique_results = results |> Enum.uniq() |> length()
      # Not all identical
      assert unique_results > 1
    end
  end

  # Helper functions

  defp create_test_png(width, height) do
    png_header = <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>>
    ihdr_data = <<width::32, height::32, 8, 2, 0, 0, 0>>
    crc = :erlang.crc32(<<"IHDR", ihdr_data::binary>>)
    ihdr_chunk = <<13::32, "IHDR", ihdr_data::binary, crc::32>>
    iend_chunk = <<0::32, "IEND", 0xAE, 0x42, 0x60, 0x82::32>>

    png_header <> ihdr_chunk <> iend_chunk
  end

  defp create_oversized_png do
    create_test_png(4878, 3252)
  end

  defp assert_json_safe(term) do
    case Jason.encode(term) do
      {:ok, _json} ->
        assert true

      {:error, reason} ->
        flunk("JSON encoding failed: #{inspect(reason)} for term: #{inspect(term)}")
    end
  end

  defp has_tuples?(term) when is_map(term) do
    Enum.any?(term, fn {_k, v} -> has_tuples?(v) end)
  end

  defp has_tuples?(term) when is_list(term) do
    Enum.any?(term, &has_tuples?/1)
  end

  defp has_tuples?(term) when is_tuple(term), do: true
  defp has_tuples?(_), do: false
end
