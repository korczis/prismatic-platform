# Test script to verify TLS fix with Cloudinary image
#
# This script tests our TLS certificate fix by:
# 1. Testing ImageFetcher directly with Cloudinary URL
# 2. Simulating the vision analysis flow
# 3. Verifying no TLS handshake failures

alias Sparkline.Vision.ImageFetcher

cloudinary_url = "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg"

IO.puts("🔍 Testing TLS Certificate Fix")
IO.puts("================================")
IO.puts("URL: #{cloudinary_url}")
IO.puts("")

case ImageFetcher.fetch_image(cloudinary_url) do
  {:ok, image_data} ->
    IO.puts("✅ SUCCESS: Image fetched successfully")
    IO.puts("📊 Image size: #{byte_size(image_data)} bytes")
    IO.puts("🎯 TLS certificate validation: WORKING")

  {:error, :tls_handshake_failure} ->
    IO.puts("❌ FAILURE: TLS handshake failed")
    IO.puts("🚫 Certificate validation not working")

  {:error, :cacerts_error} ->
    IO.puts("❌ FAILURE: CA certificates error")
    IO.puts("🚫 CA certificate bundle not loaded properly")

  {:error, reason} ->
    IO.puts("⚠️  WARNING: Fetch failed with: #{inspect(reason)}")

    # Check if it's a TLS-related error
    error_str = inspect(reason)
    if String.contains?(error_str, "tls") or
       String.contains?(error_str, "ssl") or
       String.contains?(error_str, "certificate") or
       String.contains?(error_str, "handshake") do
      IO.puts("❌ This appears to be a TLS-related error")
    else
      IO.puts("✅ This is a non-TLS error (network, timeout, etc.)")
    end
end

IO.puts("")
IO.puts("🔧 Testing CA certificate loading...")

case ImageFetcher.get_ca_certificates() do
  certs when is_list(certs) and length(certs) > 0 ->
    IO.puts("✅ CA certificates loaded: #{length(certs)} certificates")

  [] ->
    IO.puts("❌ No CA certificates loaded")

  error ->
    IO.puts("❌ CA certificate loading failed: #{inspect(error)}")
end

IO.puts("")
IO.puts("🏁 TLS Fix Test Complete")