defmodule Sparkline.Vision.VisionRejectionTest do
  use ExUnit.Case, async: true

  alias Sparkline.Vision.RejectionReason

  describe "RejectionReason.from_error_message/1" do
    test "categorizes API key errors correctly" do
      assert RejectionReason.from_error_message("API key not found") == :api_key_missing
      assert RejectionReason.from_error_message("authentication failed") == :api_key_missing
      assert RejectionReason.from_error_message("unauthorized request") == :api_key_missing
    end

    test "categorizes timeout errors correctly" do
      assert RejectionReason.from_error_message("Request timed out") == :timeout
      assert RejectionReason.from_error_message("timeout after 5000ms") == :timeout
    end

    test "categorizes rate limit errors correctly" do
      assert RejectionReason.from_error_message("rate limit exceeded") == :rate_limit
      assert RejectionReason.from_error_message("too many requests") == :rate_limit
    end

    test "categorizes fetch errors correctly" do
      assert RejectionReason.from_error_message("Failed to fetch image") == :fetch_failed
      assert RejectionReason.from_error_message("Could not download from URL") == :fetch_failed
      assert RejectionReason.from_error_message("Unable to retrieve image") == :fetch_failed
    end

    test "categorizes resize errors correctly" do
      assert RejectionReason.from_error_message("resize failed") == :resize_failed
      assert RejectionReason.from_error_message("resize error occurred") == :resize_failed
      assert RejectionReason.from_error_message("resize_timeout") == :resize_timeout
    end

    test "categorizes invalid image errors correctly" do
      assert RejectionReason.from_error_message("invalid image format") == :invalid_format
      assert RejectionReason.from_error_message("unsupported format PNG") == :invalid_format
      assert RejectionReason.from_error_message("corrupt image data") == :invalid_image
      assert RejectionReason.from_error_message("malformed JPEG") == :invalid_image
    end

    test "categorizes service availability errors correctly" do
      assert RejectionReason.from_error_message("service unavailable") == :service_unavailable
      assert RejectionReason.from_error_message("API not available") == :service_unavailable

      assert RejectionReason.from_error_message("service down for maintenance") ==
               :service_unavailable
    end

    test "handles atom inputs from preflight" do
      assert RejectionReason.from_error_message(:resize_timeout) == :resize_timeout
      assert RejectionReason.from_error_message(:resize_failed) == :resize_failed
      assert RejectionReason.from_error_message(:invalid_format) == :invalid_format
    end

    test "defaults to internal_error for unknown messages" do
      assert RejectionReason.from_error_message("something went wrong") == :internal_error
      assert RejectionReason.from_error_message("unexpected issue") == :internal_error
    end

    test "handles non-string inputs gracefully" do
      assert RejectionReason.from_error_message(nil) == :unknown
      assert RejectionReason.from_error_message(123) == :unknown
      assert RejectionReason.from_error_message(%{error: "test"}) == :unknown
    end
  end

  describe "RejectionReason.to_message/1" do
    test "provides human-readable messages for all reasons" do
      assert RejectionReason.to_message(:api_key_missing) == "Vision API key is not configured"
      assert RejectionReason.to_message(:timeout) == "Vision analysis timed out"
      assert RejectionReason.to_message(:rate_limit) == "Vision API rate limit exceeded"

      assert RejectionReason.to_message(:invalid_image) ==
               "The provided image is invalid or corrupted"

      assert RejectionReason.to_message(:fetch_failed) ==
               "Failed to fetch the image from the provided URL"

      assert RejectionReason.to_message(:unknown) == "An unknown error occurred"
    end
  end

  describe "RejectionReason.retryable?/1" do
    test "identifies retryable errors" do
      assert RejectionReason.retryable?(:timeout) == true
      assert RejectionReason.retryable?(:rate_limit) == true
      assert RejectionReason.retryable?(:provider_unavailable) == true
      assert RejectionReason.retryable?(:service_unavailable) == true
    end

    test "identifies non-retryable errors" do
      assert RejectionReason.retryable?(:invalid_image) == false
      assert RejectionReason.retryable?(:api_key_missing) == false
      assert RejectionReason.retryable?(:invalid_format) == false
      assert RejectionReason.retryable?(:fetch_failed) == false
    end
  end

  describe "RejectionReason.severity/1" do
    test "categorizes critical errors" do
      assert RejectionReason.severity(:api_key_missing) == :critical
      assert RejectionReason.severity(:provider_config_error) == :critical
    end

    test "categorizes high severity errors" do
      assert RejectionReason.severity(:internal_error) == :high
      assert RejectionReason.severity(:service_unavailable) == :high
      assert RejectionReason.severity(:provider_unavailable) == :high
    end

    test "categorizes medium severity errors" do
      assert RejectionReason.severity(:timeout) == :medium
      assert RejectionReason.severity(:rate_limit) == :medium
      assert RejectionReason.severity(:resize_timeout) == :medium
    end

    test "categorizes low severity errors" do
      assert RejectionReason.severity(:invalid_image) == :low
      assert RejectionReason.severity(:invalid_format) == :low
      assert RejectionReason.severity(:fetch_failed) == :low
      assert RejectionReason.severity(:unknown) == :low
    end
  end
end
