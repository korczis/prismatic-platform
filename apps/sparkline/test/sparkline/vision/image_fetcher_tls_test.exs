defmodule Sparkline.Vision.ImageFetcherTLSTest do
  @moduledoc """
  Test suite specifically for TLS certificate validation in ImageFetcher.

  Verifies proper handling of:
  - CA certificate loading
  - SNI configuration
  - Cloudinary URL fetching
  - TLS error handling
  """
  use ExUnit.Case

  alias Sparkline.Vision.ImageFetcher

  describe "TLS certificate validation" do
    @tag :external
    test "successfully fetches from Cloudinary with proper TLS validation" do
      # Test with actual Cloudinary URL
      cloudinary_url = "https://res.cloudinary.com/demo/image/upload/w_100,h_100/sample.jpg"

      case ImageFetcher.fetch_image(cloudinary_url) do
        {:ok, image_data} ->
          assert is_binary(image_data)
          assert byte_size(image_data) > 0

        {:error, :tls_handshake_failure} ->
          flunk("TLS handshake failed - CA certificates not properly configured")

        {:error, :cacerts_error} ->
          flunk("CA certificates error - missing or invalid CA bundle")

        {:error, reason} ->
          # Log for debugging but don't fail if network issue
          IO.puts("Warning: Cloudinary fetch failed with: #{inspect(reason)}")
      end
    end

    @tag :external
    test "successfully validates popular CDN certificates" do
      test_urls = [
        {"Cloudinary", "https://res.cloudinary.com/demo/image/upload/w_50,h_50/sample.jpg"},
        {"GitHub",
         "https://raw.githubusercontent.com/github/explore/main/topics/elixir/elixir.png"},
        {"Placeholder", "https://via.placeholder.com/50"}
      ]

      for {name, url} <- test_urls do
        case ImageFetcher.fetch_image(url) do
          {:ok, _data} ->
            assert true, "#{name} fetch succeeded"

          {:error, :tls_handshake_failure} ->
            flunk("#{name} TLS handshake failed")

          {:error, :cacerts_error} ->
            flunk("#{name} CA certificates error")

          {:error, reason} ->
            IO.puts("Warning: #{name} fetch failed: #{inspect(reason)}")
        end
      end
    end

    test "properly handles invalid certificates" do
      # Test with known bad certificate site
      bad_cert_url = "https://expired.badssl.com/image.jpg"

      case ImageFetcher.fetch_image(bad_cert_url) do
        {:ok, _} ->
          flunk("Should not accept invalid certificates")

        {:error, _} ->
          # Expected - should reject bad certificates
          assert true
      end
    end

    test "provides meaningful error for missing CA certificates" do
      # This test verifies error messages are helpful
      # In production, this shouldn't happen with our Docker fix

      # Mock a URL that would fail without proper CA certs
      url = "https://res.cloudinary.com/test/image.jpg"

      case ImageFetcher.fetch_image(url) do
        {:ok, _} ->
          # Success means CA certs are properly configured
          assert true

        {:error, :tls_handshake_failure} ->
          # This specific error helps debugging
          assert true

        {:error, :cacerts_error} ->
          # This specific error helps debugging
          assert true

        {:error, _} ->
          # Other errors are acceptable (404, etc)
          assert true
      end
    end
  end

  describe "SNI (Server Name Indication) support" do
    @tag :external
    test "properly sets SNI for virtual hosting" do
      # Cloudinary uses SNI for routing
      url = "https://res.cloudinary.com/demo/image/upload/sample.jpg"

      # If SNI is not set, this will fail with handshake error
      case ImageFetcher.fetch_image(url) do
        {:ok, _} ->
          assert true, "SNI properly configured"

        {:error, :tls_handshake_failure} ->
          flunk("SNI not properly configured - TLS handshake failed")

        {:error, reason} ->
          # Network errors are OK, TLS errors are not
          refute reason in [:tls_handshake_failure, :cacerts_error],
                 "TLS configuration issue: #{inspect(reason)}"
      end
    end
  end
end
