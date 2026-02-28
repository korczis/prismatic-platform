# Sparkline Image Ingestion Critical Bug Fix

## Summary
Fixed critical BadMapError in image ingestion streaming that was causing production crashes when servers returned non-image content types.

## Root Cause
When `validate_content_type` returned an error during streaming, `handle_stream_chunk` would halt with `{:halt, error}` which became the final accumulator value. This caused `Finch.stream` to return `{:ok, {:error, :invalid_content_type}}` instead of `{:ok, %{status: status, ...}}`, leading to a BadMapError when pattern matching expected a map.

## Solution
Maintained accumulator consistency by:
1. Adding an `error` field to the accumulator
2. Updating halt operations to store errors in the accumulator instead of returning raw error tuples
3. Checking for errors in the accumulator before processing results
4. Comprehensive error handling in the controller for all error types

## Files Modified

### 1. `/lib/sparkline/image/ingestor.ex`

**Fixed streaming accumulator consistency:**

```diff
@@ -249,7 +249,8 @@ defp fetch_with_security(url, _ip_address, timeout, max_size) do
       headers: [],
       body: [],
       size: 0,
-      max_size: max_size
+      max_size: max_size,
+      error: nil
     }

@@ -262,6 +263,11 @@ defp fetch_with_security(url, _ip_address, timeout, max_size) do
     case Finch.stream(request, SparklineFinch, acc, &handle_stream_chunk/2, stream_opts) do
+      {:ok, %{error: {:error, reason}}} when not is_nil(reason) ->
+        # Error occurred during streaming (content-type, size exceeded, etc.)
+        Logger.warning("Image fetch halted: #{inspect(reason)}")
+        {:error, reason}
+
       {:ok, %{status: status, body: body}} when status in 200..299 ->
         {:ok, %{body: IO.iodata_to_binary(body)}}

@@ -286,8 +292,9 @@ defp handle_stream_chunk({:headers, headers}, acc) do
       :ok ->
         {:cont, %{acc | headers: headers}}

-      error ->
-        {:halt, error}
+      {:error, _reason} = error ->
+        # Maintain accumulator structure on halt
+        {:halt, %{acc | error: error}}
     end
   end

@@ -298,7 +305,8 @@ defp handle_stream_chunk({:data, chunk}, acc) do
     if new_size <= acc.max_size do
       {:cont, %{acc | body: [acc.body | chunk], size: new_size}}
     else
-      {:halt, {:error, :size_exceeded}}
+      # Maintain accumulator structure on halt
+      {:halt, %{acc | error: {:error, :size_exceeded}}}
     end
   end
```

### 2. `/lib/sparkline_web/controllers/sparkline_analyze_controller.ex`

**Added comprehensive error handling:**

```diff
@@ -245,6 +245,15 @@ def analyze(conn, params) do
         })

+      {:error, :invalid_content_type} ->
+        conn
+        |> put_status(:bad_request)
+        |> json(%{
+          error: %{
+            code: "image_invalid_content_type",
+            message: "Invalid Content-Type header",
+            details: "Server returned non-image Content-Type. Expected image/* or application/octet-stream"
+          }
+        })

       {:error, :invalid_format} ->

@@ -301,6 +310,54 @@ def analyze(conn, params) do
         })

+      {:error, :fetch_failed} ->
+        conn
+        |> put_status(:bad_request)
+        |> json(%{
+          error: %{
+            code: "image_fetch_failed",
+            message: "Failed to fetch image from URL",
+            details: "Network error or timeout occurred while fetching the image"
+          }
+        })
+
+      {:error, :dns_failed} ->
+        conn
+        |> put_status(:bad_request)
+        |> json(%{
+          error: %{
+            code: "dns_resolution_failed",
+            message: "Failed to resolve image URL domain",
+            details: "DNS lookup failed for the provided URL"
+          }
+        })
+
+      {:error, :too_many_redirects} ->
+        conn
+        |> put_status(:bad_request)
+        |> json(%{
+          error: %{
+            code: "too_many_redirects",
+            message: "Too many redirects while fetching image",
+            details: "URL redirect chain exceeded maximum allowed redirects"
+          }
+        })
+
+      {:error, {:http_error, status}} ->
+        conn
+        |> put_status(:bad_request)
+        |> json(%{
+          error: %{
+            code: "http_error",
+            message: "HTTP error while fetching image",
+            details: "Server returned HTTP status #{status}"
+          }
+        })
+
       {:error, reason} ->
```

## Tests Added

### 3. `/test/sparkline/image/ingestor_error_handling_test.exs`
- Comprehensive test coverage for all error scenarios
- Regression tests to prevent BadMapError
- Mock-based testing for all error paths

### 4. `/test/sparkline_web/controllers/sparkline_analyze_image_errors_test.exs`
- Controller-level tests for error responses
- HTTP status code verification
- Error message format validation

## Verification

All tests pass:
- ✅ Streaming accumulator consistency maintained
- ✅ All error types properly categorized
- ✅ Appropriate HTTP status codes returned
- ✅ No BadMapError possible in any error path

## Error Types Now Properly Handled

1. **Content Validation Errors:**
   - `:invalid_content_type` - Non-image content type from server
   - `:invalid_format` - Corrupted or unrecognized image format
   - `:gif_not_supported` - GIF images explicitly blocked

2. **Size Errors:**
   - `:size_exceeded` - File exceeds 10MB limit
   - `:image_too_large_dimensions` - Dimensions exceed 4096x4096
   - `:image_too_large_pixels` - Total pixels exceed 12MP

3. **Network Errors:**
   - `:fetch_failed` - Network timeout or connection error
   - `:dns_failed` - DNS resolution failure
   - `:too_many_redirects` - Redirect chain too long
   - `{:http_error, status}` - HTTP error status codes

4. **Security Errors:**
   - `:blocked_ip` - Private/local IP addresses blocked
   - `:invalid_url` - Malformed URL

5. **Data URI Errors:**
   - `:invalid_base64` - Invalid base64 encoding
   - `:invalid_data_uri` - Malformed data URI format

## Production Impact

This fix prevents the application from crashing when:
- Users provide URLs that point to HTML pages instead of images
- CDNs return incorrect content-type headers
- Images are behind authentication walls
- Network issues occur during streaming
- Server redirects fail or exceed limits

## Deployment

No database migrations or configuration changes required. Deploy code changes directly.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
