defmodule Sparkline.Image.CloudinaryGatewayTest do
  use ExUnit.Case, async: true

  alias Sparkline.Image.CloudinaryGateway

  describe "transform_url/2" do
    test "transforms HTTPS URLs when cloud name configured" do
      # Set environment variables
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")
      System.put_env("CLOUDINARY_SECURE", "true")

      url = "https://example.com/image.jpg"
      {:ok, transformed} = CloudinaryGateway.transform_url(url)

      assert transformed =~ "https://res.cloudinary.com/test-cloud/image/fetch/"
      assert transformed =~ "w_2048,f_auto,q_auto"
      assert transformed =~ URI.encode(url, &URI.char_unreserved?/1)
    after
      # Clean up
      System.delete_env("CLOUDINARY_CLOUD_NAME")
      System.delete_env("CLOUDINARY_SECURE")
    end

    test "transforms HTTP URLs when cloud name configured" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")
      System.put_env("CLOUDINARY_SECURE", "false")

      url = "http://example.com/image.jpg"
      {:ok, transformed} = CloudinaryGateway.transform_url(url)

      assert transformed =~ "http://res.cloudinary.com/test-cloud/image/fetch/"
      assert transformed =~ URI.encode(url, &URI.char_unreserved?/1)
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
      System.delete_env("CLOUDINARY_SECURE")
    end

    test "properly encodes URLs with special characters" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      url = "https://example.com/path with spaces/image.jpg?param=value&other=test"
      {:ok, transformed} = CloudinaryGateway.transform_url(url)

      # Should encode special characters
      assert transformed =~ "https://res.cloudinary.com/test-cloud/image/fetch/"

      assert transformed =~
               "https%3A%2F%2Fexample.com%2Fpath%20with%20spaces%2Fimage.jpg%3Fparam%3Dvalue%26other%3Dtest"
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "REJECTS data URIs - no pass-through allowed" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      data_uri =
        "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="

      {:error, :data_uri_not_supported} = CloudinaryGateway.transform_url(data_uri)
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "NO pass-through even when CLOUDINARY_GATEWAY_ENABLED is false" do
      System.put_env("CLOUDINARY_GATEWAY_ENABLED", "false")
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      url = "https://example.com/image.jpg"
      {:ok, result} = CloudinaryGateway.transform_url(url)

      # Should still transform - gateway is ALWAYS enabled
      assert result =~ "res.cloudinary.com/test-cloud/image/fetch/"
      refute result == url
    after
      System.delete_env("CLOUDINARY_GATEWAY_ENABLED")
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "returns specific error when cloud name is missing" do
      # Don't set CLOUDINARY_CLOUD_NAME

      url = "https://example.com/image.jpg"
      {:error, :cloudinary_not_configured} = CloudinaryGateway.transform_url(url)
    end

    test "accepts custom transformations via options" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      url = "https://example.com/image.jpg"
      opts = [transformations: "w_1024,h_768,c_fill,q_85"]
      {:ok, transformed} = CloudinaryGateway.transform_url(url, opts)

      assert transformed =~ "w_1024,h_768,c_fill,q_85"
      refute transformed =~ "w_2048,f_auto,q_auto"
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "emits telemetry events on transformation" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      :telemetry.attach_many(
        "test-cloudinary-events",
        [
          [:sparkline, :cloudinary, :gateway, :transform, :start],
          [:sparkline, :cloudinary, :gateway, :transform, :stop]
        ],
        fn name, measurements, metadata, _config ->
          send(self(), {:telemetry_event, name, measurements, metadata})
        end,
        nil
      )

      url = "https://example.com/image.jpg"
      CloudinaryGateway.transform_url(url, request_id: "test-123")

      assert_receive {:telemetry_event, [:sparkline, :cloudinary, :gateway, :transform, :start],
                      _, %{request_id: "test-123"}}

      assert_receive {:telemetry_event, [:sparkline, :cloudinary, :gateway, :transform, :stop],
                      %{duration: _}, metadata}

      assert metadata.original_url == url
      assert metadata.transformation_applied == true

      :telemetry.detach("test-cloudinary-events")
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "emits error telemetry when transformation fails" do
      # No cloud name set - will cause error

      :telemetry.attach(
        "test-cloudinary-error",
        [:sparkline, :cloudinary, :gateway, :transform, :error],
        fn name, measurements, metadata, _config ->
          send(self(), {:telemetry_error, name, measurements, metadata})
        end,
        nil
      )

      url = "https://example.com/image.jpg"
      {:error, _} = CloudinaryGateway.transform_url(url, request_id: "test-456")

      assert_receive {:telemetry_error, [:sparkline, :cloudinary, :gateway, :transform, :error],
                      %{duration: _}, metadata}

      assert metadata.request_id == "test-456"
      assert metadata.error == :cloudinary_not_configured

      :telemetry.detach("test-cloudinary-error")
    end
  end

  describe "enabled?/0 - Always Cloudinary enforcement" do
    test "always returns true regardless of configuration" do
      # Test with cloud name present
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")
      assert CloudinaryGateway.enabled?() == true

      # Test without cloud name
      System.delete_env("CLOUDINARY_CLOUD_NAME")
      assert CloudinaryGateway.enabled?() == true
    end

    test "returns true even when CLOUDINARY_GATEWAY_ENABLED is false" do
      System.put_env("CLOUDINARY_GATEWAY_ENABLED", "false")
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      # Gateway is ALWAYS enabled in strict mode
      assert CloudinaryGateway.enabled?() == true
    after
      System.delete_env("CLOUDINARY_GATEWAY_ENABLED")
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "returns true even when cloud name is missing" do
      System.delete_env("CLOUDINARY_CLOUD_NAME")

      # Always returns true - missing config = error, not bypass
      assert CloudinaryGateway.enabled?() == true
    end

    test "returns true even when cloud name is empty" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "")

      # Always returns true - missing config = error, not bypass
      assert CloudinaryGateway.enabled?() == true
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end
  end

  describe "configured?/0" do
    test "returns true when CLOUDINARY_CLOUD_NAME is set" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")
      assert CloudinaryGateway.configured?() == true
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "returns false when CLOUDINARY_CLOUD_NAME is missing" do
      System.delete_env("CLOUDINARY_CLOUD_NAME")
      assert CloudinaryGateway.configured?() == false
    end

    test "returns false when CLOUDINARY_CLOUD_NAME is empty" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "")
      assert CloudinaryGateway.configured?() == false
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end
  end

  describe "get_cloud_name/0" do
    test "returns cloud name when configured" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "my-cloud")

      assert CloudinaryGateway.get_cloud_name() == {:ok, "my-cloud"}
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "returns error when not configured" do
      # Don't set CLOUDINARY_CLOUD_NAME
      System.delete_env("CLOUDINARY_CLOUD_NAME")
      assert CloudinaryGateway.get_cloud_name() == {:error, :not_configured}
    end

    test "returns error when empty" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "")

      assert CloudinaryGateway.get_cloud_name() == {:error, :not_configured}
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end

    test "trims whitespace from cloud name" do
      System.put_env("CLOUDINARY_CLOUD_NAME", "  my-cloud  ")

      assert CloudinaryGateway.get_cloud_name() == {:ok, "my-cloud"}
    after
      System.delete_env("CLOUDINARY_CLOUD_NAME")
    end
  end
end
