# Always Cloudinary Implementation Plan

## Phase 1: Core Refactor (Breaking Changes)

### 1.1 Update Runtime Configuration

**File**: `config/runtime.exs`

```elixir
# Replace existing :cloudinary config (lines 107-111) with:

# Image Gateway Configuration - STRICT ENFORCEMENT
config :sparkline, :image_gateway,
  mode: System.get_env("IMAGE_GATEWAY_MODE", "cloudinary_required"),
  cloudinary: %{
    cloud_name: System.get_env("CLOUDINARY_CLOUD_NAME"),
    api_key: System.get_env("CLOUDINARY_API_KEY"),
    api_secret: System.get_env("CLOUDINARY_API_SECRET"),
    secure: System.get_env("CLOUDINARY_SECURE", "true") != "false",
    transformations: System.get_env("CLOUDINARY_TRANSFORMATIONS", "w_2048,f_auto,q_auto")
  }

# Legacy config for backwards compatibility (deprecated)
config :sparkline, :cloudinary,
  cloud_name: System.get_env("CLOUDINARY_CLOUD_NAME"),
  gateway_enabled: true,  # Always true now
  secure: System.get_env("CLOUDINARY_SECURE", "true") != "false",
  transformations: System.get_env("CLOUDINARY_TRANSFORMATIONS", "w_2048,f_auto,q_auto")
```

### 1.2 Refactor CloudinaryGateway Module

**File**: `lib/sparkline/image/cloudinary_gateway.ex`

Replace the entire module with:

```elixir
defmodule Sparkline.Image.CloudinaryGateway do
  @moduledoc """
  STRICT Cloudinary gateway for image URL transformation.

  SECURITY CRITICAL: This module enforces mandatory Cloudinary transformation
  for all HTTP(S) image URLs. There is NO fallback to direct fetch.

  ## Enforcement Modes
  - `cloudinary_required` (default): All URLs MUST go through Cloudinary
  - `direct_fetch_unsafe`: Only for local dev with ALLOW_UNSAFE_DIRECT_FETCH=true

  ## Configuration
  Required environment variables:
  - `CLOUDINARY_CLOUD_NAME` - Your Cloudinary cloud name (REQUIRED)
  - `IMAGE_GATEWAY_MODE` - Enforcement mode (default: cloudinary_required)
  """

  require Logger

  @default_transformations "w_2048,f_auto,q_auto"
  @telemetry_prefix [:sparkline, :cloudinary, :gateway]

  @type gateway_result :: {:ok, String.t()} | {:error, atom() | {atom(), any()}}

  @doc """
  Transform an image URL through Cloudinary gateway.
  NEVER returns the original URL - either transforms or errors.

  ## Parameters
  - `url` - Original image URL to transform
  - `opts` - Options including:
    - `:request_id` - Request ID for correlation
    - `:transformations` - Override default transformations

  ## Returns
  - `{:ok, cloudinary_url}` - Successfully transformed URL
  - `{:error, :cloudinary_not_configured}` - Missing required configuration
  - `{:error, :data_uri_not_supported}` - Data URIs are rejected
  - `{:error, {:transformation_failed, reason}}` - Transformation error

  ## Examples

      iex> transform_url!("https://example.com/image.jpg")
      {:ok, "https://res.cloudinary.com/mycloud/image/fetch/w_2048,f_auto,q_auto/https%3A%2F%2Fexample.com%2Fimage.jpg"}

      iex> transform_url!("data:image/png;base64,...")
      {:error, :data_uri_not_supported}
  """
  @spec transform_url!(String.t(), keyword()) :: gateway_result()
  def transform_url!(url, opts \\ []) do
    start_time = System.monotonic_time()
    request_id = Keyword.get(opts, :request_id, generate_request_id())

    # Start telemetry
    :telemetry.execute(
      @telemetry_prefix ++ [:transform, :start],
      %{system_time: System.system_time(:second)},
      %{request_id: request_id, enforcement_mode: enforcement_mode()}
    )

    result = do_transform_strict(url, opts, request_id)

    # Stop telemetry with enforcement tracking
    duration_ms = System.convert_time_unit(
      System.monotonic_time() - start_time,
      :native,
      :millisecond
    )

    emit_telemetry(result, duration_ms, request_id, url)

    result
  end

  @doc """
  Check if the gateway is properly configured (not just enabled).
  Returns true only if all required configuration is present.
  """
  @spec configured?() :: boolean()
  def configured? do
    config = Application.get_env(:sparkline, :image_gateway, %{})
    cloudinary = Map.get(config, :cloudinary, %{})

    # Check for required fields
    has_cloud_name?(cloudinary) and enforcement_mode_valid?()
  end

  @doc """
  Get the current enforcement mode.
  """
  @spec enforcement_mode() :: String.t()
  def enforcement_mode do
    config = Application.get_env(:sparkline, :image_gateway, %{})
    Map.get(config, :mode, "cloudinary_required")
  end

  @doc """
  Check if direct fetch is allowed (UNSAFE - dev only).
  """
  @spec direct_fetch_allowed?() :: boolean()
  def direct_fetch_allowed? do
    enforcement_mode() == "direct_fetch_unsafe" and
      System.get_env("ALLOW_UNSAFE_DIRECT_FETCH") == "true"
  end

  @doc """
  Get the Cloudinary cloud name from configuration.
  """
  @spec get_cloud_name() :: {:ok, String.t()} | {:error, :not_configured}
  def get_cloud_name do
    config = Application.get_env(:sparkline, :image_gateway, %{})
    cloudinary = Map.get(config, :cloudinary, %{})

    case Map.get(cloudinary, :cloud_name) do
      nil -> {:error, :not_configured}
      "" -> {:error, :not_configured}
      cloud_name when is_binary(cloud_name) -> {:ok, String.trim(cloud_name)}
      _ -> {:error, :not_configured}
    end
  end

  # Private functions

  defp do_transform_strict(url, opts, request_id) when is_binary(url) do
    cond do
      # Reject data URIs immediately
      String.starts_with?(url, "data:") ->
        Logger.error("Cloudinary gateway: Data URI rejected",
          request_id: request_id,
          enforcement: "strict"
        )
        {:error, :data_uri_not_supported}

      # Reject non-HTTP(S) URLs
      not String.match?(url, ~r/^https?:\/\//) ->
        Logger.error("Cloudinary gateway: Non-HTTP URL rejected",
          request_id: request_id,
          url_prefix: String.slice(url, 0, 20),
          enforcement: "strict"
        )
        {:error, :invalid_url_scheme}

      # Check enforcement mode
      true ->
        case enforcement_mode() do
          "cloudinary_required" ->
            # STRICT MODE: Must transform through Cloudinary
            enforce_cloudinary_transformation(url, opts, request_id)

          "direct_fetch_unsafe" when System.get_env("ALLOW_UNSAFE_DIRECT_FETCH") == "true" ->
            # UNSAFE MODE: Only for development
            Logger.warning("UNSAFE: Direct fetch allowed in dev mode",
              request_id: request_id,
              url: url,
              enforcement: "bypassed"
            )

            # Emit enforcement telemetry
            :telemetry.execute(
              @telemetry_prefix ++ [:enforcement],
              %{count: 1},
              %{
                mode: "direct_fetch_unsafe",
                action: "bypassed",
                request_id: request_id,
                reason: "dev_mode_override"
              }
            )

            {:ok, url}

          mode ->
            # INVALID MODE: Configuration error
            Logger.error("Cloudinary gateway: Invalid enforcement mode",
              request_id: request_id,
              mode: mode,
              enforcement: "failed"
            )
            {:error, :invalid_gateway_configuration}
        end
    end
  end

  defp do_transform_strict(_url, _opts, request_id) do
    Logger.error("Cloudinary gateway: Invalid URL type",
      request_id: request_id
    )
    {:error, :invalid_url}
  end

  defp enforce_cloudinary_transformation(url, opts, request_id) do
    with {:ok, cloud_name} <- get_cloud_name() do
      # Build Cloudinary URL
      transformations = Keyword.get(opts, :transformations, @default_transformations)
      protocol = if use_secure?(), do: "https", else: "http"
      encoded_url = properly_encode_url(url)

      cloudinary_url = "#{protocol}://res.cloudinary.com/#{cloud_name}/image/fetch/#{transformations}/#{encoded_url}"

      Logger.info("Cloudinary gateway: URL transformed (enforced)",
        request_id: request_id,
        original_url: url,
        transformed_url: cloudinary_url,
        enforcement: "required"
      )

      # Emit enforcement telemetry
      :telemetry.execute(
        @telemetry_prefix ++ [:enforcement],
        %{count: 1},
        %{
          mode: "cloudinary_required",
          action: "transformed",
          request_id: request_id,
          cloud_name: cloud_name
        }
      )

      {:ok, cloudinary_url}
    else
      {:error, :not_configured} ->
        Logger.error("Cloudinary gateway: CLOUDINARY_CLOUD_NAME not configured",
          request_id: request_id,
          enforcement: "blocked"
        )

        # Emit enforcement telemetry
        :telemetry.execute(
          @telemetry_prefix ++ [:enforcement],
          %{count: 1},
          %{
            mode: "cloudinary_required",
            action: "blocked",
            request_id: request_id,
            reason: "not_configured"
          }
        )

        {:error, :cloudinary_not_configured}
    end
  end

  defp emit_telemetry({:ok, transformed_url}, duration_ms, request_id, original_url) do
    :telemetry.execute(
      @telemetry_prefix ++ [:transform, :stop],
      %{duration: duration_ms},
      %{
        request_id: request_id,
        original_url: original_url,
        transformed_url: transformed_url,
        enforcement_mode: enforcement_mode(),
        transformation_applied: original_url != transformed_url
      }
    )
  end

  defp emit_telemetry({:error, reason}, duration_ms, request_id, original_url) do
    :telemetry.execute(
      @telemetry_prefix ++ [:transform, :error],
      %{duration: duration_ms},
      %{
        request_id: request_id,
        original_url: original_url,
        error: reason,
        enforcement_mode: enforcement_mode()
      }
    )
  end

  defp properly_encode_url(url) do
    URI.encode(url, &URI.char_unreserved?/1)
  end

  defp has_cloud_name?(cloudinary_config) do
    case Map.get(cloudinary_config, :cloud_name) do
      nil -> false
      "" -> false
      _ -> true
    end
  end

  defp enforcement_mode_valid? do
    enforcement_mode() in ["cloudinary_required", "direct_fetch_unsafe"]
  end

  defp use_secure? do
    config = Application.get_env(:sparkline, :image_gateway, %{})
    cloudinary = Map.get(config, :cloudinary, %{})
    Map.get(cloudinary, :secure, true)
  end

  defp generate_request_id do
    "cld_#{:erlang.system_time(:millisecond)}_#{:rand.uniform(99999)}"
  end
end
```

### 1.3 Update Application Startup Validation

**File**: `lib/sparkline/application.ex`

Add after line 14 (after alias statements):

```elixir
  @doc false
  def start(_type, _args) do
    # Validate gateway configuration before starting
    validate_gateway_configuration!()

    # ... rest of existing start function
```

Add at end of module (before final `end`):

```elixir
  defp validate_gateway_configuration! do
    alias Sparkline.Image.CloudinaryGateway

    mode = CloudinaryGateway.enforcement_mode()

    case mode do
      "cloudinary_required" ->
        unless CloudinaryGateway.configured?() do
          raise """
          FATAL: Cloudinary gateway not properly configured!

          IMAGE_GATEWAY_MODE is set to 'cloudinary_required' but CLOUDINARY_CLOUD_NAME is missing.

          To fix:
          1. Set CLOUDINARY_CLOUD_NAME environment variable
          2. Or set IMAGE_GATEWAY_MODE=direct_fetch_unsafe AND ALLOW_UNSAFE_DIRECT_FETCH=true (dev only)
          """
        end

        Logger.info("Cloudinary gateway configured",
          mode: mode,
          cloud_name: elem(CloudinaryGateway.get_cloud_name(), 1)
        )

      "direct_fetch_unsafe" ->
        unless System.get_env("ALLOW_UNSAFE_DIRECT_FETCH") == "true" do
          raise """
          FATAL: Unsafe direct fetch mode requires explicit override!

          IMAGE_GATEWAY_MODE is set to 'direct_fetch_unsafe' but ALLOW_UNSAFE_DIRECT_FETCH is not 'true'.

          This mode bypasses Cloudinary and is ONLY for local development.
          Set ALLOW_UNSAFE_DIRECT_FETCH=true to acknowledge the security risk.
          """
        end

        Logger.warning("UNSAFE: Direct image fetch enabled - DO NOT USE IN PRODUCTION",
          mode: mode
        )

      other ->
        raise """
        FATAL: Invalid IMAGE_GATEWAY_MODE: #{inspect(other)}

        Supported modes:
        - cloudinary_required (default, recommended)
        - direct_fetch_unsafe (dev only, requires ALLOW_UNSAFE_DIRECT_FETCH=true)
        """
    end
  end
```

### 1.4 Refactor Controller Image Processing

**File**: `lib/sparkline_web/controllers/sparkline_analyze_controller.ex`

Replace `ingest_and_analyze_image` function (lines 571-803) with:

```elixir
  defp ingest_and_analyze_image(input, image_source) do
    Logger.info("Processing image for request #{input.request_id}")

    # ALPHA SQUAD: Strict enforcement wrapper for image ingestion
    try do
      # Classify and enforce Cloudinary transformation
      result = case classify_image_source(image_source) do
        {:url, url} ->
          enforce_cloudinary_and_ingest(url, input)

        {:data_uri, _data} ->
          # REJECT data URIs in image_url field
          Logger.error("Data URI rejected in image_url field",
            request_id: input.request_id
          )
          {:error, :data_uri_not_supported}

        {:base64, base64} ->
          # Raw base64 is allowed (from image_base64 field)
          # Convert to data URI for Ingestor compatibility
          data_uri = "data:image/png;base64,#{base64}"
          ingest_and_analyze_data_uri(data_uri, input)

        {:error, reason} ->
          {:error, reason}
      end

      result
    rescue
      error ->
        Logger.error("Image processing crashed: #{inspect(error)}",
          request_id: input.request_id
        )
        {:error, :image_processing_failed}
    end
  end

  defp classify_image_source(source) when is_binary(source) do
    cond do
      String.starts_with?(source, "data:") ->
        {:data_uri, source}

      String.match?(source, ~r/^https?:\/\//) ->
        {:url, source}

      # Assume raw base64 if no prefix
      String.match?(source, ~r/^[A-Za-z0-9+\/]+=*$/) ->
        {:base64, source}

      true ->
        {:error, :invalid_image_source}
    end
  end

  defp classify_image_source(_), do: {:error, :invalid_image_source}

  defp enforce_cloudinary_and_ingest(url, input) do
    # STRICT: Enforce Cloudinary transformation
    case CloudinaryGateway.transform_url!(url, request_id: input.request_id) do
      {:ok, cloudinary_url} ->
        Logger.info("Using Cloudinary gateway for image",
          request_id: input.request_id,
          original_url: url,
          cloudinary_url: cloudinary_url
        )

        # Emit telemetry for gateway usage
        :telemetry.execute(
          [:sparkline, :cloudinary, :gateway, :used],
          %{count: 1},
          %{
            request_id: input.request_id,
            platform: input.platform,
            original_url: url,
            transformed_url: cloudinary_url
          }
        )

        # Proceed with ingestion using transformed URL
        ingest_and_vision_analyze(cloudinary_url, input, "cloudinary")

      {:error, :cloudinary_not_configured} ->
        Logger.error("Cloudinary not configured - blocking request",
          request_id: input.request_id
        )
        {:error, :cloudinary_configuration_missing}

      {:error, :data_uri_not_supported} ->
        {:error, :data_uri_not_supported}

      {:error, :invalid_url_scheme} ->
        {:error, :invalid_url}

      {:error, :invalid_gateway_configuration} ->
        {:error, :invalid_gateway_configuration}

      {:error, reason} ->
        Logger.error("Cloudinary gateway error: #{inspect(reason)}",
          request_id: input.request_id
        )
        {:error, :image_gateway_failed}
    end
  end

  defp ingest_and_analyze_data_uri(data_uri, input) do
    # Process data URI (from image_base64 field)
    ingest_and_vision_analyze(data_uri, input, "base64")
  end

  defp ingest_and_vision_analyze(source, input, source_type) do
    # Common ingestion and vision analysis logic
    ingest_opts = [request_id: input.request_id]

    case Ingestor.ingest(source, ingest_opts) do
      {:ok, image_bytes} ->
        # Track vision analysis
        vision_start_time = System.monotonic_time(:native)
        vision_metadata = %{
          request_id: input.request_id,
          provider: "openai",
          platform: input.platform,
          source_type: source_type
        }

        :telemetry.execute(
          [:sparkline, :vision, :start],
          %{system_time: System.system_time(:second)},
          vision_metadata
        )

        # Run vision analysis
        vision_opts = [
          base_epistemic_confidence: 0.75,
          platform: input.platform,
          include_ocr: true
        ]

        result = VisionAnalyzer.analyze(image_bytes, vision_opts)

        # Calculate duration
        vision_duration_ms = System.convert_time_unit(
          System.monotonic_time() - vision_start_time,
          :native,
          :millisecond
        )

        handle_vision_result(result, input, vision_duration_ms, vision_metadata, image_bytes)

      {:error, reason} = error ->
        Logger.error("Image ingestion failed for #{input.request_id}: #{inspect(reason)}",
          request_id: input.request_id,
          ingestion_error: reason
        )
        error
    end
  end

  defp handle_vision_result({:ok, vision_result}, input, duration_ms, metadata, image_bytes) do
    # Success case - existing logic
    stop_metadata = Map.merge(metadata, %{
      duration_ms: duration_ms,
      confidence: Map.get(vision_result, :confidence, 0.5)
    })

    :telemetry.execute(
      [:sparkline, :vision, :stop],
      %{duration: duration_ms},
      stop_metadata
    )

    Logger.info("Vision analysis completed for #{input.request_id}",
      request_id: input.request_id,
      duration_ms: duration_ms,
      confidence: stop_metadata.confidence
    )

    # Enrich input with vision results
    enriched_input = %{input |
      input_metadata: Map.merge(input.input_metadata, %{
        "vision_results" => vision_result,
        "vision_status" => "success",
        "vision_duration_ms" => duration_ms,
        "image_bytes_processed" => byte_size(image_bytes),
        "vision_analyzed" => true
      })
    }
    {:ok, enriched_input}
  end

  defp handle_vision_result({:error, {:vision_rejected, rejection_data}}, input, duration_ms, metadata, _) do
    # Vision rejected - existing logic
    {rejection_reason, rejection_meta} = case rejection_data do
      {reason, meta} when is_atom(reason) and is_map(meta) ->
        {reason, meta}
      %{} = meta ->
        {Map.get(meta, :rejection_reason, :unknown), meta}
      _ ->
        {:unknown, %{}}
    end

    Logger.warning("Vision analysis rejected for #{input.request_id}: #{rejection_reason}",
      request_id: input.request_id,
      duration_ms: duration_ms,
      rejection_reason: rejection_reason
    )

    rejection_telemetry_meta = Map.merge(metadata, %{
      duration_ms: duration_ms,
      rejection_reason: rejection_reason,
      preflight_failed: true
    })

    :telemetry.execute(
      [:sparkline, :vision, :rejected],
      %{duration: duration_ms},
      rejection_telemetry_meta
    )

    error_code = case rejection_reason do
      :resize_timeout -> :image_resize_timeout
      :resize_failed -> :image_resize_failed
      :resize_error -> :image_resize_failed
      :invalid_format -> :image_invalid_format
      :invalid_input -> :image_invalid_input
      :preflight_crash -> :image_processing_failed
      _ -> :image_analysis_rejected
    end

    {:error, error_code}
  end

  defp handle_vision_result({:error, reason}, input, duration_ms, metadata, _) do
    # Vision failed - existing logic
    error_metadata = Map.merge(metadata, %{
      duration_ms: duration_ms,
      error_code: reason
    })

    :telemetry.execute(
      [:sparkline, :vision, :error],
      %{duration: duration_ms},
      error_metadata
    )

    Logger.error("Vision analysis failed for #{input.request_id}: #{inspect(reason)}",
      request_id: input.request_id,
      duration_ms: duration_ms,
      error: reason
    )

    {:error, reason}
  end
```

Add new error handlers in the controller's `analyze` function (add after line 506):

```elixir
      {:error, :data_uri_not_supported} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "data_uri_not_supported",
            message: "Data URIs are not supported in image_url field",
            details: "Use image_base64 field for base64 encoded images or provide an HTTPS URL"
          }
        })

      {:error, :invalid_gateway_configuration} ->
        conn
        |> put_status(:service_unavailable)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_gateway_configuration",
            message: "Image gateway is misconfigured",
            details: "IMAGE_GATEWAY_MODE has an invalid value. Contact system administrator."
          }
        })
```

## Phase 2: Testing Updates

### 2.1 Create Migration Test Suite

**File**: `test/sparkline_web/controllers/cloudinary_enforcement_test.exs`

```elixir
defmodule SparklineWeb.CloudinaryEnforcementTest do
  use SparklineWeb.ConnCase

  describe "cloudinary enforcement - strict mode" do
    setup do
      # Save original env
      original_mode = System.get_env("IMAGE_GATEWAY_MODE")
      original_cloud = System.get_env("CLOUDINARY_CLOUD_NAME")
      original_unsafe = System.get_env("ALLOW_UNSAFE_DIRECT_FETCH")

      on_exit(fn ->
        # Restore original env
        restore_env("IMAGE_GATEWAY_MODE", original_mode)
        restore_env("CLOUDINARY_CLOUD_NAME", original_cloud)
        restore_env("ALLOW_UNSAFE_DIRECT_FETCH", original_unsafe)
      end)

      :ok
    end

    test "rejects requests when Cloudinary not configured", %{conn: conn} do
      # Clear Cloudinary config
      System.delete_env("CLOUDINARY_CLOUD_NAME")
      System.put_env("IMAGE_GATEWAY_MODE", "cloudinary_required")

      # Restart config
      Application.stop(:sparkline)
      Application.start(:sparkline)

      conn = post(conn, "/api/sparkline/v1/analyze", %{
        "image_url" => "https://example.com/image.jpg",
        "platform" => "instagram"
      })

      assert %{
        "error" => %{
          "code" => "cloudinary_not_configured",
          "message" => "Image gateway configuration missing"
        }
      } = json_response(conn, 503)
    end

    test "rejects data URIs in image_url field", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")

      conn = post(conn, "/api/sparkline/v1/analyze", %{
        "image_url" => "data:image/png;base64,iVBORw0KGgo...",
        "platform" => "instagram"
      })

      assert %{
        "error" => %{
          "code" => "data_uri_not_supported",
          "message" => "Data URIs are not supported in image_url field"
        }
      } = json_response(conn, 400)
    end

    test "transforms URLs through Cloudinary when configured", %{conn: conn} do
      System.put_env("CLOUDINARY_CLOUD_NAME", "test-cloud")
      System.put_env("IMAGE_GATEWAY_MODE", "cloudinary_required")

      # Mock the Ingestor to verify URL transformation
      Mox.expect(SparklineImageIngestorMock, :ingest, fn url, _opts ->
        # Verify it's a Cloudinary URL
        assert String.contains?(url, "res.cloudinary.com")
        assert String.contains?(url, "test-cloud")
        {:ok, <<137, 80, 78, 71>>}  # PNG header
      end)

      # Mock vision analyzer
      Mox.expect(SparklineVisionAnalyzerMock, :analyze, fn _bytes, _opts ->
        {:ok, %{confidence: 0.8}}
      end)

      conn = post(conn, "/api/sparkline/v1/analyze", %{
        "image_url" => "https://example.com/image.jpg",
        "platform" => "instagram"
      })

      assert json_response(conn, 200)
    end

    test "allows direct fetch ONLY with explicit unsafe override", %{conn: conn} do
      System.put_env("IMAGE_GATEWAY_MODE", "direct_fetch_unsafe")
      System.put_env("ALLOW_UNSAFE_DIRECT_FETCH", "true")

      # Mock the Ingestor to verify direct URL
      Mox.expect(SparklineImageIngestorMock, :ingest, fn url, _opts ->
        # Verify it's NOT a Cloudinary URL
        refute String.contains?(url, "cloudinary.com")
        assert url == "https://example.com/image.jpg"
        {:ok, <<137, 80, 78, 71>>}
      end)

      conn = post(conn, "/api/sparkline/v1/analyze", %{
        "image_url" => "https://example.com/image.jpg",
        "platform" => "instagram"
      })

      assert json_response(conn, 200)
    end

    test "blocks direct fetch without unsafe override", %{conn: conn} do
      System.put_env("IMAGE_GATEWAY_MODE", "direct_fetch_unsafe")
      System.delete_env("ALLOW_UNSAFE_DIRECT_FETCH")

      # Should fail at startup validation
      assert_raise RuntimeError, ~r/ALLOW_UNSAFE_DIRECT_FETCH/, fn ->
        Application.stop(:sparkline)
        Application.start(:sparkline)
      end
    end
  end

  defp restore_env(_key, nil), do: :ok
  defp restore_env(key, value), do: System.put_env(key, value)
end
```

### 2.2 Update CloudinaryGateway Tests

**File**: `test/sparkline/image/cloudinary_gateway_test.exs`

Replace the entire test module to test new strict behavior.

## Phase 3: Documentation Updates

### 3.1 Update Environment Variables Documentation

**File**: `.env.example`

```bash
# Image Gateway Configuration (REQUIRED)
# Mode: cloudinary_required (default) or direct_fetch_unsafe (dev only)
IMAGE_GATEWAY_MODE=cloudinary_required

# Cloudinary Configuration (REQUIRED for production)
CLOUDINARY_CLOUD_NAME=your-cloud-name
CLOUDINARY_API_KEY=***REMOVED***        # Optional, for signed URLs
CLOUDINARY_API_SECRET=your-secret      # Optional, for signed URLs
CLOUDINARY_SECURE=true                 # Use HTTPS (default: true)
CLOUDINARY_TRANSFORMATIONS=w_2048,f_auto,q_auto  # Default transformations

# UNSAFE: Direct Fetch Override (NEVER use in production)
# Only works when IMAGE_GATEWAY_MODE=direct_fetch_unsafe
# ALLOW_UNSAFE_DIRECT_FETCH=true
```

### 3.2 Update API Documentation

**File**: `docs/api/image-processing.md`

Add section on new error codes and enforcement behavior.

## Phase 4: Deployment

### 4.1 Pre-Deployment Checklist

1. **Environment Variables**
   - [ ] Set `CLOUDINARY_CLOUD_NAME` in all environments
   - [ ] Set `IMAGE_GATEWAY_MODE=cloudinary_required` (or omit for default)
   - [ ] Remove any `CLOUDINARY_GATEWAY_ENABLED` settings
   - [ ] Ensure `ALLOW_UNSAFE_DIRECT_FETCH` is NOT set in production

2. **Testing**
   - [ ] Run `mix test test/sparkline_web/controllers/cloudinary_enforcement_test.exs`
   - [ ] Test with real Cloudinary account
   - [ ] Verify startup validation works

3. **Monitoring**
   - [ ] Set up alerts for `cloudinary_not_configured` errors
   - [ ] Monitor `sparkline.cloudinary.enforcement` telemetry
   - [ ] Track image processing latency

### 4.2 Rollback Plan

If issues arise, can temporarily switch to unsafe mode:
```bash
IMAGE_GATEWAY_MODE=direct_fetch_unsafe
ALLOW_UNSAFE_DIRECT_FETCH=true
```

But this should be avoided in production.

## Success Criteria

1. **Zero Direct Fetches**: No image URLs fetched directly from origin
2. **Clear Errors**: All misconfiguration shows clear error messages
3. **No Silent Failures**: Gateway never silently falls back
4. **Telemetry Coverage**: 100% of image requests have enforcement telemetry
5. **Performance**: P99 latency < 3s with Cloudinary transformation

## Timeline

- **Phase 1**: Core refactor - 4 hours
- **Phase 2**: Testing - 2 hours
- **Phase 3**: Documentation - 1 hour
- **Phase 4**: Deployment - 1 hour

**Total**: ~8 hours of implementation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
