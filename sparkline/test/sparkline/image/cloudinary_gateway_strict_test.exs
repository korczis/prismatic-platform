defmodule Sparkline.Image.CloudinaryGatewayStrictTest do
  @moduledoc """
  Test suite for strict Cloudinary gateway enforcement.
  Verifies NO pass-through behavior and proper error handling.
  """
  use ExUnit.Case, async: true
  alias Sparkline.Image.CloudinaryGateway

  describe "enabled?/0 - Always Cloudinary enforcement" do
    test "always returns true to enforce gateway requirement" do
      assert CloudinaryGateway.enabled?() == true
    end

    test "enabled? returns true even without CLOUDINARY_CLOUD_NAME" do
      # Clear the env var
      original = System.get_env("CLOUDINARY_CLOUD_NAME")
      System.delete_env("CLOUDINARY_CLOUD_NAME")

      # Still returns true - configuration missing = error, not bypass
      assert CloudinaryGateway.enabled?() == true

      # Restore
      if original, do: System.put_env("CLOUDINARY_CLOUD_NAME", original)
    end
  end

  describe "transform_url/2 - Strict enforcement" do
    setup do
      # Set up a test cloud name
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")
      on_exit(fn -> System.delete_env("CLOUDINARY_CLOUD_NAME") end)
      :ok
    end

    test "transforms HTTP URLs through Cloudinary" do
      url = "http://example.com/image.jpg"
      {:ok, result} = CloudinaryGateway.transform_url(url)

      assert result =~ "res.cloudinary.com/test-cloud/image/fetch"
      assert result =~ "http%3A%2F%2Fexample.com%2Fimage.jpg"
    end

    test "transforms HTTPS URLs through Cloudinary" do
      url = "https://example.com/image.jpg"
      {:ok, result} = CloudinaryGateway.transform_url(url)

      assert result =~ "res.cloudinary.com/test-cloud/image/fetch"
      assert result =~ "https%3A%2F%2Fexample.com%2Fimage.jpg"
    end

    test "REJECTS data URIs - no pass-through" do
      data_uri = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAAB"
      {:error, :data_uri_not_supported} = CloudinaryGateway.transform_url(data_uri)
    end

    test "REJECTS non-HTTP(S) URLs" do
      {:error, :invalid_url} = CloudinaryGateway.transform_url("ftp://example.com/image.jpg")
      {:error, :invalid_url} = CloudinaryGateway.transform_url("file:///path/to/image.jpg")
      {:error, :invalid_url} = CloudinaryGateway.transform_url("/local/path/image.jpg")
      {:error, :invalid_url} = CloudinaryGateway.transform_url("relative/path.jpg")
    end

    test "returns error when CLOUDINARY_CLOUD_NAME is missing" do
      System.delete_env("CLOUDINARY_CLOUD_NAME")

      url = "https://example.com/image.jpg"
      {:error, :cloudinary_not_configured} = CloudinaryGateway.transform_url(url)
    end

    test "returns error when CLOUDINARY_CLOUD_NAME is empty" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "")

      url = "https://example.com/image.jpg"
      {:error, :cloudinary_not_configured} = CloudinaryGateway.transform_url(url)
    end

    test "properly encodes URLs with special characters" do
      url = "https://example.com/path/to/image with spaces.jpg?param=value&other=123"
      {:ok, result} = CloudinaryGateway.transform_url(url)

      # URL should be properly encoded
      refute result =~ " "
      assert result =~ "%20"
      assert result =~ "%3D"
      assert result =~ "%26"
    end

    test "uses custom transformations when provided" do
      url = "https://example.com/image.jpg"
      opts = [transformations: "w_500,h_500,c_fill"]

      {:ok, result} = CloudinaryGateway.transform_url(url, opts)

      assert result =~ "w_500,h_500,c_fill"
      # Default transformations not used
      refute result =~ "w_2048,f_auto,q_auto"
    end

    test "includes request_id in telemetry" do
      url = "https://example.com/image.jpg"
      request_id = "test-request-123"

      # Attach telemetry handler
      handler_id = "test-handler-#{System.unique_integer()}"

      events = [
        [:sparkline, :cloudinary, :gateway, :transform, :start],
        [:sparkline, :cloudinary, :gateway, :transform, :stop]
      ]

      telemetry_ref = make_ref()
      test_pid = self()

      :telemetry.attach_many(
        handler_id,
        events,
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {telemetry_ref, metadata})
        end,
        nil
      )

      {:ok, _result} = CloudinaryGateway.transform_url(url, request_id: request_id)

      # Verify telemetry was sent with correct request_id
      assert_receive {^telemetry_ref, %{request_id: ^request_id}}, 500
      assert_receive {^telemetry_ref, %{request_id: ^request_id}}, 500

      # Cleanup
      :telemetry.detach(handler_id)
    end
  end

  describe "configured?/0" do
    test "returns true when CLOUDINARY_CLOUD_NAME is set" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")
      assert CloudinaryGateway.configured?() == true
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "returns false when CLOUDINARY_CLOUD_NAME is missing" do
      System.delete_env("CLOUDINARY_CLOUD_NAME")
      assert CloudinaryGateway.configured?() == false
    end

    test "returns false when CLOUDINARY_CLOUD_NAME is empty" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "")
      assert CloudinaryGateway.configured?() == false
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end
  end

  describe "get_cloud_name/0" do
    test "returns cloud name when configured" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "my-cloud")
      assert {:ok, "my-cloud"} = CloudinaryGateway.get_cloud_name()
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "returns error when not configured" do
      System.delete_env("CLOUDINARY_CLOUD_NAME")
      assert {:error, :not_configured} = CloudinaryGateway.get_cloud_name()
    end

    test "trims whitespace from cloud name" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "  my-cloud  ")
      assert {:ok, "my-cloud"} = CloudinaryGateway.get_cloud_name()
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end
  end

  describe "Protocol security" do
    setup do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")
      on_exit(fn -> System.delete_env("CLOUDINARY_CLOUD_NAME") end)
      :ok
    end

    test "uses HTTPS by default" do
      url = "https://example.com/image.jpg"
      {:ok, result} = CloudinaryGateway.transform_url(url)
      assert result =~ "https://res.cloudinary.com"
    end

    test "uses HTTP when CLOUDINARY_SECURE is false" do
      System.put_env("CLOUDINARY_SECURE", "false")

      url = "https://example.com/image.jpg"
      {:ok, result} = CloudinaryGateway.transform_url(url)
      assert result =~ "http://res.cloudinary.com"

      System.delete_env("CLOUDINARY_SECURE")
    end
  end
end
