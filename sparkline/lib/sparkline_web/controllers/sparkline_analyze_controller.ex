defmodule SparklineWeb.SparklineAnalyzeController do
  @moduledoc """
  OpenAPI Controller for Sparkline CORE Analysis Engine

  Provides a production-ready, OpenAPI-documented endpoint for Sparkline CORE analysis.
  This is the primary API interface for strategic content analysis with full epistemic
  validation, engagement prediction, and platform-specific optimization.

  ## Endpoint

  POST /api/sparkline/v1/analyze - Production analysis endpoint

  ## Purpose

  - Strategic content analysis for paying customers
  - Full epistemic and engagement analysis
  - Monte Carlo distribution simulation (~8s)
  - Platform-specific optimization recommendations
  - Counterfactual scenario generation

  ## Architecture

  - ALWAYS uses Sparkline.Analysis.Analyzer.analyze_core/1
  - No mode switching - CORE is the only public mode
  - Provides structured response optimized for decision-making
  - LITE exists internally only as a baseline validator
  """

  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Sparkline.PlatformIntelligence.Builder, as: PlatformIntelligenceBuilder
  alias SparklineWeb.JsonUtils

  alias Sparkline.Analysis.{Analysis, Analyzer, Decision, Input}
  alias Sparkline.Image.{CloudinaryGateway, Ingestor}
  alias Sparkline.Vision.Analyzer, as: VisionAnalyzer
  # Used in OpenApiSpex operation specs
  # credo:disable-for-next-line Credo.Check.Warning.UnusedAliases
  alias SparklineWeb.Schemas.SparklineAnalyzeApi

  # Mark alias as used for OpenApiSpex references
  @doc false
  def __used_openapi_schemas__, do: [SparklineAnalyzeApi]

  require Logger

  tags(["Sparkline CORE Analysis"])

  operation(:analyze,
    summary: "Analyze content using Sparkline CORE engine",
    description: """
    Production-ready content analysis using Sparkline CORE engine for strategic insights
    and engagement optimization.

    **CORE Engine Features**:
    - Full epistemic confidence analysis with safety checks
    - Monte Carlo distribution simulation (1000+ iterations)
    - Platform-specific algorithmic gates analysis
    - Counterfactual scenario generation with impact scoring
    - Audience resonance modeling across multiple archetypes
    - Truth claims extraction with confidence scoring
    - Uncertainty detection and conflict resolution

    **Processing**: ~8 seconds for full CORE analysis with Monte Carlo simulation

    **Determinism**: Seeded randomness ensures reproducible results for testing

    **No Mode Switching**: This endpoint ALWAYS uses CORE. There are no mode parameters
    or fallback options. LITE mode exists only internally as a baseline validator.

    **Use Cases**:
    - Production content optimization for paying customers
    - Strategic posting decisions based on epistemic confidence
    - Platform-specific content adaptation
    - A/B testing scenarios with counterfactual analysis
    """,
    parameters: [],
    request_body:
      {"Content analysis request", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineAnalyzeRequest"},
       examples: %{
         "text_only" => %{
           summary: "Text-only analysis",
           description: "Analyze text content for virality and engagement",
           value: %{
             "content" => "🚀 Just launched our new AI-powered content optimization platform! After 18 months of development, we're finally ready to help content creators 10x their engagement.",
             "platform" => "linkedin"
           }
         },
         "image_only_url" => %{
           summary: "Image-only analysis (URL)",
           description: "Analyze image content from HTTPS URL",
           value: %{
             "image_url" => "https://images.unsplash.com/photo-1516035069371-29a1b244cc32",
             "platform" => "instagram"
           }
         },
         "combined_text_and_image_url" => %{
           summary: "Combined text + image (URL)",
           description: "Analyze both text and image together for comprehensive insights",
           value: %{
             "content" => "Check out this amazing sunset from my latest adventure! 🌅 Nature never ceases to amaze me.",
             "image_url" => "https://images.unsplash.com/photo-1506905925346-21bda4d32df4",
             "platform" => "instagram",
             "timing" => "evening"
           }
         }
       }},
    responses: %{
      200 =>
        {"Analysis completed successfully", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineAnalyzeResponse"}},
      400 => {"Invalid request", "application/json",
              %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineErrorResponse"}},
      422 => {"Validation error", "application/json",
              %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineErrorResponse"}},
      500 => {"Analysis failed", "application/json",
              %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineErrorResponse"}}
    }
  )

  def analyze(conn, params) do
    # Create canonical input
    input = Input.from_params(params)

    with {:ok, validated_input} <- Input.validate(input),
         {:ok, enriched_input} <- process_image_if_present(validated_input),
         analysis <- build_analysis_from_input(enriched_input),
         {:ok, result} <- execute_analysis(analysis, enriched_input) do
      response = format_response(result, enriched_input)

      conn
      |> put_status(:ok)
      |> JsonUtils.safe_json(response)
    else
      {:error, :invalid_content} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_content",
            message: "Content field is required and must be a non-empty string",
            details: "Provide content text between 1 and 10,000 characters"
          }
        })

      {:error, :no_image_provided} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "missing_input",
            message: "Image-only analysis requires either image_url or image_data",
            details: "Provide an HTTPS image URL or base64-encoded data URI"
          }
        })

      {:error, :content_too_long} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "content_too_long",
            message: "Content exceeds maximum length",
            details: "Content must be 10,000 characters or less"
          }
        })

      {:error, :gif_not_supported} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "gif_not_supported",
            message: "GIF images are not supported",
            details: "Please provide PNG, JPEG, or WebP images only"
          }
        })

      {:error, :invalid_url} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_image_url",
            message: "Invalid image URL provided",
            details: "URL must be valid HTTPS and publicly accessible"
          }
        })

      {:error, :blocked_ip} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "blocked_image_url",
            message: "Image URL points to blocked IP range",
            details: "URL must not point to private or local IP addresses"
          }
        })

      {:error, :size_exceeded} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_too_large_bytes",
            message: "Image file too large",
            details: "Maximum image size is 10MB"
          }
        })

      {:error, :image_too_large_dimensions} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_too_large_dimensions",
            message: "Image dimensions exceed maximum allowed",
            details: "Maximum image dimensions are 4096x4096 pixels"
          }
        })

      {:error, :image_too_large_pixels} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_too_large_pixels",
            message: "Image pixel count exceeds maximum allowed",
            details: "Maximum total pixels is 12 million (12MP)"
          }
        })

      {:error, :image_unsupported_mime} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_unsupported_mime",
            message: "Unsupported image format",
            details: "Supported formats: PNG, JPEG, WebP"
          }
        })

      {:error, :invalid_content_type} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_invalid_content_type",
            message: "Invalid Content-Type header",
            details: "Server returned non-image Content-Type. Expected image/* or application/octet-stream"
          }
        })

      {:error, :invalid_format} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_invalid_format",
            message: "Invalid or corrupted image format",
            details: "Image format could not be determined from file contents"
          }
        })

      {:error, :invalid_base64} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_base64_invalid",
            message: "Invalid base64 encoding",
            details: "Ensure image_base64 contains raw base64 data (not a data URI)"
          }
        })

      {:error, :invalid_data_uri} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_base64_invalid",
            message: "Invalid data URI format",
            details: "Use image_base64 field for raw base64 data (not data URIs)"
          }
        })

      {:error, :image_url_and_base64_exclusive} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "missing_input",
            message: "image_url and image_base64 are mutually exclusive",
            details: "Provide either image_url OR image_base64, not both"
          }
        })

      {:error, :invalid_platform} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "invalid_platform",
            message: "Platform must be one of: linkedin, x, instagram, tiktok, threads",
            details: "Use a supported social media platform identifier"
          }
        })

      {:error, :fetch_failed} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_fetch_failed",
            message: "Failed to fetch image from URL",
            details: "Network error or timeout occurred while fetching the image"
          }
        })

      {:error, :dns_failed} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "dns_resolution_failed",
            message: "Failed to resolve image URL domain",
            details: "DNS lookup failed for the provided URL"
          }
        })

      {:error, :too_many_redirects} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "too_many_redirects",
            message: "Too many redirects while fetching image",
            details: "URL redirect chain exceeded maximum allowed redirects"
          }
        })

      {:error, {:http_error, status}} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "http_error",
            message: "HTTP error while fetching image",
            details: "Server returned HTTP status #{status}"
          }
        })

      {:error, :image_fetch_failed} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_fetch_failed",
            message: "Image fetch boundary violation detected",
            details: "Streaming protocol error occurred during image fetch"
          }
        })

      {:error, :vision_provider_required} ->
        conn
        |> put_status(:service_unavailable)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "vision_provider_required",
            message: "No vision provider available",
            details: "Vision analysis requires a configured provider with API key (strict mode enabled)"
          }
        })

      {:error, :anthropic_api_key_missing} ->
        conn
        |> put_status(:service_unavailable)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "anthropic_api_key_missing",
            message: "Anthropic API key not configured",
            details: "ANTHROPIC_API_KEY environment variable is required (strict mode enabled)"
          }
        })

      {:error, :openai_api_key_missing} ->
        conn
        |> put_status(:service_unavailable)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "openai_api_key_missing",
            message: "OpenAI API key not configured",
            details: "OPENAI_API_KEY environment variable is required (strict mode enabled)"
          }
        })

      {:error, :vision_provider_unavailable} ->
        conn
        |> put_status(:service_unavailable)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "vision_provider_unavailable",
            message: "Vision provider initialization failed",
            details: "Vision provider could not be initialized despite having API key"
          }
        })

      {:error, :image_resize_timeout} ->
        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(%{
          meta: %{
            engine_version: "1.3.0",
            request_id: Map.get(params, "request_id", Ecto.UUID.generate()),
            deterministic: true,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            processing_time_ms: 0,
            input_type: "image_rejected",
            vision_analyzed: false,
            vision: %{
              status: "not_analyzed",
              reason: "resize_timeout",
              provider: nil,
              duration_ms: nil,
              confidence: nil
            }
          },
          analysis: %{
            decision: "cannot_analyze",
            decision_label: "Cannot Analyze",
            reason: "image_too_large",
            message: "We attempted to resize your image for analysis, but it exceeded technical limits. Please upload an image with maximum dimension 4096px or smaller.",
            score: nil,
            confidence: nil,
            uncertainty: nil
          }
        })

      {:error, :image_resize_failed} ->
        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(%{
          meta: %{
            engine_version: "1.3.0",
            request_id: Map.get(params, "request_id", Ecto.UUID.generate()),
            deterministic: true,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            processing_time_ms: 0,
            input_type: "image_rejected",
            vision_analyzed: false,
            vision: %{
              status: "not_analyzed",
              reason: "resize_failed",
              provider: nil,
              duration_ms: nil,
              confidence: nil
            }
          },
          analysis: %{
            decision: "cannot_analyze",
            decision_label: "Cannot Analyze",
            reason: "image_too_large",
            message: "We attempted to resize your image for analysis, but it exceeded technical limits. Please upload an image with maximum dimension 4096px or smaller.",
            score: nil,
            confidence: nil,
            uncertainty: nil
          }
        })

      {:error, :image_invalid_input} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_invalid_input",
            message: "Invalid image input provided",
            details: "The provided image data is invalid or empty."
          }
        })

      {:error, :image_processing_failed} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_processing_failed",
            message: "Image processing failed",
            details: "An error occurred during image processing. Please try a different image."
          }
        })

      {:error, :image_analysis_rejected} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_analysis_rejected",
            message: "Image analysis rejected",
            details: "The image could not be analyzed. Please ensure it meets size and format requirements."
          }
        })

      {:error, :cloudinary_not_configured} ->
        conn
        |> put_status(:service_unavailable)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "cloudinary_not_configured",
            message: "Image gateway configuration missing",
            details: "CLOUDINARY_CLOUD_NAME environment variable is required for image processing"
          }
        })

      {:error, :data_uri_not_supported} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "data_uri_not_supported",
            message: "Data URIs are not supported in image_url field",
            details: "Use image_base64 field for base64-encoded image data"
          }
        })

      {:error, :image_gateway_failed} ->
        conn
        |> put_status(:bad_gateway)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "image_gateway_failed",
            message: "Image gateway transformation failed",
            details: "Unable to process image through optimization gateway. Please try again later."
          }
        })

      {:error, reason} ->
        Logger.error("Sparkline CORE analysis failed", error: reason)

        conn
        |> put_status(:internal_server_error)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "analysis_failed",
            message: "Analysis engine encountered an error",
            details: "Check request format and try again"
          }
        })
    end
  end

  # Private helper functions

  defp process_image_if_present(%Input{} = input) do
    if Input.requires_vision?(input) do
      process_image_input(input)
    else
      {:ok, input}
    end
  end

  defp process_image_input(%Input{} = input) do
    # Get image source
    case Input.get_image_source(input) do
      {:url, url} ->
        # URLs MUST go through Cloudinary gateway
        ingest_and_analyze_image(input, url)

      {:base64, base64} ->
        # Base64 images are processed directly (no gateway needed)
        # Convert raw base64 to data URI for Ingestor compatibility
        # Assume PNG if no mime type info (will be validated by Ingestor)
        data_uri = "data:image/png;base64,#{base64}"
        # Process base64 directly through Ingestor (bypasses gateway check)
        process_base64_image(input, data_uri)

      nil ->
        {:error, :no_image_provided}
    end
  end

  # New helper for base64 images that don't need Cloudinary
  defp process_base64_image(input, data_uri) do
    Logger.info("Processing base64 image for request #{input.request_id}")

    try do
      # Base64 images go directly to ingestion (no Cloudinary transformation)
      ingest_opts = [request_id: input.request_id]

      case Ingestor.ingest(data_uri, ingest_opts) do
        {:ok, image_bytes} ->
          # Run vision analysis (same as URL-based images)
          analyze_vision(input, image_bytes)

        {:error, reason} = error ->
          Logger.error("Image ingestion failed for #{input.request_id}: #{inspect(reason)}",
            request_id: input.request_id,
            ingestion_error: reason
          )
          error
      end
    rescue
      error ->
        Logger.error("Image processing crashed: #{inspect(error)}", request_id: input.request_id)
        {:error, :image_processing_failed}
    end
  end

  # Extract vision analysis logic to reusable function
  defp analyze_vision(input, image_bytes) do
    # Track vision analysis telemetry
    vision_start_time = System.monotonic_time(:native)
    vision_metadata = %{
      request_id: input.request_id,
      provider: "openai", # or from config
      platform: input.platform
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

    case result do
      {:ok, vision_result} ->
        # Emit success telemetry
        stop_metadata = Map.merge(vision_metadata, %{
          duration_ms: vision_duration_ms,
          confidence: Map.get(vision_result, :confidence, 0.5)
        })

        :telemetry.execute(
          [:sparkline, :vision, :stop],
          %{duration: vision_duration_ms},
          stop_metadata
        )

        Logger.info("Vision analysis completed for #{input.request_id}",
          request_id: input.request_id,
          duration_ms: vision_duration_ms,
          confidence: stop_metadata.confidence
        )

        # Enrich input with vision results
        enriched_input = %{input |
          input_metadata: Map.merge(input.input_metadata, %{
            "vision_results" => vision_result,
            "vision_status" => "success",
            "vision_duration_ms" => vision_duration_ms,
            "image_bytes_processed" => byte_size(image_bytes),
            "vision_analyzed" => true
          })
        }
        {:ok, enriched_input}

      {:error, {:vision_rejected, rejection_data}} ->
        handle_vision_rejection(input, rejection_data, vision_metadata, vision_duration_ms)

      {:error, reason} ->
        handle_vision_error(input, reason, vision_metadata, vision_duration_ms)
    end
  end

  defp handle_vision_rejection(input, rejection_data, vision_metadata, vision_duration_ms) do
    {rejection_reason, _rejection_meta} = case rejection_data do
      {reason, meta} when is_atom(reason) and is_map(meta) ->
        {reason, meta}
      %{} = meta ->
        {Map.get(meta, :rejection_reason, :unknown), meta}
      _ ->
        {:unknown, %{}}
    end

    Logger.warning("Vision analysis rejected during preflight for #{input.request_id}: #{rejection_reason}",
      request_id: input.request_id,
      duration_ms: vision_duration_ms,
      rejection_reason: rejection_reason
    )

    # Emit rejection telemetry
    rejection_telemetry_meta = Map.merge(vision_metadata, %{
      duration_ms: vision_duration_ms,
      rejection_reason: rejection_reason,
      preflight_failed: true
    })

    :telemetry.execute(
      [:sparkline, :vision, :rejected],
      %{duration: vision_duration_ms},
      rejection_telemetry_meta
    )

    # Map preflight rejection reasons to user-friendly error codes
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

  defp handle_vision_error(input, reason, vision_metadata, vision_duration_ms) do
    error_metadata = Map.merge(vision_metadata, %{
      duration_ms: vision_duration_ms,
      error_code: reason
    })

    :telemetry.execute(
      [:sparkline, :vision, :error],
      %{duration: vision_duration_ms},
      error_metadata
    )

    Logger.error("Vision analysis failed for #{input.request_id}: #{inspect(reason)}",
      request_id: input.request_id,
      duration_ms: vision_duration_ms,
      error: reason
    )

    # Forward the vision provider error directly
    {:error, reason}
  end

  defp ingest_and_analyze_image(input, image_source) do
    Logger.info("Processing image for request #{input.request_id}")

    # ALPHA SQUAD: Safety wrapper for image ingestion
    try do
      # STRICT ENFORCEMENT: Transform ALL HTTP(S) URLs through Cloudinary
      transformed_source = case image_source do
        # Data URIs starting with "data:" are rejected in strict mode
        "data:" <> _ = _data_uri ->
          Logger.error("Data URI not supported in image_url field",
            request_id: input.request_id
          )
          {:cloudinary_error, :data_uri_not_supported}

        # HTTP(S) URLs MUST go through Cloudinary - NO EXCEPTIONS
        url when is_binary(url) ->
          case CloudinaryGateway.transform_url(url, request_id: input.request_id) do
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

              cloudinary_url

            {:error, :cloudinary_not_configured} ->
              # Configuration error - return service unavailable
              Logger.error("Cloudinary gateway not configured",
                request_id: input.request_id
              )

              # Emit error telemetry
              :telemetry.execute(
                [:sparkline, :cloudinary, :gateway, :failed],
                %{count: 1},
                %{
                  request_id: input.request_id,
                  error: :cloudinary_not_configured
                }
              )

              # Return special error marker
              {:cloudinary_error, :cloudinary_not_configured}

            {:error, :data_uri_not_supported} ->
              # Data URI in image_url field - reject
              Logger.error("Data URI not supported in image_url field",
                request_id: input.request_id
              )
              {:cloudinary_error, :data_uri_not_supported}

            {:error, :invalid_url} ->
              # Invalid URL format
              Logger.error("Invalid URL format",
                request_id: input.request_id
              )
              {:cloudinary_error, :invalid_url}

            {:error, reason} ->
              # Other transformation error - NO FALLBACK
              Logger.error("Cloudinary gateway transformation failed",
                request_id: input.request_id,
                error: reason
              )

              # Emit error telemetry
              :telemetry.execute(
                [:sparkline, :cloudinary, :gateway, :failed],
                %{count: 1},
                %{
                  request_id: input.request_id,
                  error: reason
                }
              )

              # Return error marker
              {:cloudinary_error, reason}
          end

        _ ->
          # Invalid source type
          {:cloudinary_error, :invalid_url}
      end

      # Check for Cloudinary transformation error
      case transformed_source do
        {:cloudinary_error, :cloudinary_not_configured} ->
          # Configuration error - return service unavailable (503)
          {:error, :cloudinary_not_configured}

        {:cloudinary_error, :data_uri_not_supported} ->
          # Data URI rejection - return bad request (400)
          {:error, :data_uri_not_supported}

        {:cloudinary_error, :invalid_url} ->
          # Invalid URL - return bad request (400)
          {:error, :invalid_url}

        {:cloudinary_error, reason} ->
          # Other transformation error - return bad gateway (502)
          Logger.error("Cloudinary gateway error: #{inspect(reason)}",
            request_id: input.request_id
          )
          {:error, :image_gateway_failed}

        source when is_binary(source) ->
          # Proceed with ingestion (transformed URL ONLY - no data URIs reach here)
          # Ingest image with security checks (pass request_id for correlation)
          ingest_opts = [request_id: input.request_id]

          case Ingestor.ingest(image_source, ingest_opts) do
            {:ok, image_bytes} ->
              # Use shared vision analysis function
              analyze_vision(input, image_bytes)

            {:error, reason} = error ->
              Logger.error("Image ingestion failed for #{input.request_id}: #{inspect(reason)}",
                request_id: input.request_id,
                ingestion_error: reason
              )
              error
          end

        {:error, reason} ->
          # Direct error from transformation check
          Logger.error("Image processing failed before ingestion: #{inspect(reason)}",
            request_id: input.request_id
          )
          {:error, reason}
      end
    rescue
      error ->
        Logger.error("Image processing crashed: #{inspect(error)}", request_id: input.request_id)
        # ALPHA SQUAD: Processing crash - EXPLICIT REJECTION, NO FALLBACK
        {:error, :image_processing_failed}
    end
  end

  defp build_analysis_from_input(%Input{} = input) do
    # Create Analysis struct from canonical input
    # For image-only input, provide a minimal placeholder content
    content = case {input.content, input.input_type} do
      {nil, :image} -> "[Image-only content]"
      {"", :image} -> "[Image-only content]"
      {c, _} -> c || ""
    end

    %Analysis{
      input_content: content,
      input_type: to_string(input.input_type),
      # Always use CORE mode
      analysis_type: "core",
      # Store has_image flag in metadata for downstream processing
      input_metadata: Map.put(input.input_metadata, "has_image", input.has_image),
      # No workspace for API
      workspace_id: nil
    }
  end

  defp execute_analysis(analysis, input) do
    # Track processing time
    start_time = System.monotonic_time(:millisecond)

    # Check for test mock data (only in test environment)
    result = if Mix.env() == :test and Application.get_env(:sparkline, :test_mock_analysis) do
      mock_result = Application.get_env(:sparkline, :test_mock_analysis)
      {:ok, mock_result}
    else
      # Always execute CORE analysis with input context
      analysis_with_vision = maybe_inject_vision_results(analysis, input)
      Analyzer.analyze_core(analysis_with_vision)
    end

    # Add processing time to result
    case result do
      {:ok, analysis_result} ->
        processing_time = System.monotonic_time(:millisecond) - start_time
        enriched_result = analysis_result
        |> Map.put(:processing_time_ms, processing_time)
        |> Map.put(:input_type, input.input_type)
        |> Map.put(:had_vision, input.input_metadata["vision_status"] == "success")

        {:ok, enriched_result}

      error ->
        Logger.error("Analyzer.analyze_core failed with error: #{inspect(error)}")
        error
    end
  end

  defp maybe_inject_vision_results(analysis, input) do
    # If we have vision results, inject them for trait analysis
    case input.input_metadata["vision_results"] do
      %{} = vision_results ->
        # Extract traits from vision if available
        vision_traits = extract_vision_traits(vision_results)

        updated_metadata = analysis.input_metadata
        |> Map.put("vision_traits", vision_traits)
        |> Map.put("has_vision", true)

        %{analysis | input_metadata: updated_metadata}

      _ ->
        analysis
    end
  end

  defp extract_vision_traits(vision_results) do
    # Extract relevant traits from vision analysis
    # Handle nil or non-map inputs gracefully
    case vision_results do
      %{} = results ->
        %{
          "visual_elements" =>
            results
            |> Map.get(:perception, %{})
            |> safe_map_get(:visual_elements, []),
          "detected_text" =>
            results
            |> Map.get(:ocr_results, %{})
            |> safe_map_get(:text, ""),
          "confidence" => safe_get_confidence(results),
          "algorithmic_signals" => Map.get(results, :algorithmic_analysis, %{})
        }
      _ ->
        # Return safe defaults for nil or invalid input
        %{
          "visual_elements" => [],
          "detected_text" => "",
          "confidence" => 0.5,
          "algorithmic_signals" => %{}
        }
    end
  end

  # Helper to safely get nested map values
  defp safe_map_get(nil, _key, default), do: default
  defp safe_map_get(map, key, default) when is_map(map) do
    Map.get(map, key, default)
  end
  defp safe_map_get(_, _, default), do: default

  # Helper to safely get confidence with default
  defp safe_get_confidence(results) when is_map(results) do
    case Map.get(results, :confidence) do
      nil -> 0.5
      conf when is_number(conf) -> conf
      _ -> 0.5
    end
  end
  defp safe_get_confidence(_), do: 0.5

  # Fix input_type correctness based on actual vision analysis results
  defp fix_input_type_based_on_vision(input, vision_meta) do
    # input_type MUST be "combined" ONLY if vision_analyzed == true
    vision_analyzed = Map.get(vision_meta, :analyzed, false)
    vision_status = Map.get(vision_meta, :status, "skipped")

    case {input.input_type, vision_analyzed, vision_status} do
      # Text-only input should always be "text"
      {:text, _, _} ->
        "text"

      # Image-only input
      {:image, true, "success"} ->
        "image"

      {:image, false, _} ->
        # Vision was rejected or failed, input type should reflect that
        "image_degraded"

      # Combined text + image input
      {:combined, true, "success"} ->
        "combined"

      {:combined, false, _} ->
        # Vision was rejected or failed, downgrade to text-only
        "text_with_rejected_image"

      # Image with data (legacy)
      {:image_with_data, true, "success"} ->
        "combined"

      {:image_with_data, false, _} ->
        "text_with_rejected_image"

      # Fallback to string representation
      {input_type, _, _} ->
        to_string(input_type)
    end
  end

  defp build_vision_metadata(input, _analysis_result) do
    # Build vision metadata based on input type and vision analysis results
    case input.input_type do
      :text ->
        %{
          status: "skipped",
          provider: nil,
          duration_ms: nil,
          confidence: nil
        }

      _ ->
        # Check vision status from input metadata
        vision_status = get_in(input.input_metadata, ["vision_status"]) || "skipped"
        vision_duration = get_in(input.input_metadata, ["vision_duration_ms"])
        vision_analyzed = get_in(input.input_metadata, ["vision_analyzed"]) || false

        # Normalize vision status according to requirements
        normalized_status = case {vision_status, vision_analyzed} do
          {"success", true} -> "success"    # Provider ran and returned output
          {"rejected", false} -> "rejected" # Preflight rejection (dimensions, format, etc.)
          {"failed", true} -> "failed"      # Provider runtime error (was called but failed)
          {_, false} -> "rejected"          # Any other case where vision didn't run
          {status, _} -> status             # Fallback to original status
        end

        # Get vision confidence if available
        vision_confidence = case Map.get(input.input_metadata, "vision_results") do
          nil ->
            nil
          %Sparkline.Vision.AnalysisResult{confidence: confidence} when is_number(confidence) ->
            # Handle direct number confidence
            confidence
          %Sparkline.Vision.AnalysisResult{confidence: confidence_map} when is_map(confidence_map) ->
            # Access the final confidence from the confidence map
            Map.get(confidence_map, :final)
          %Sparkline.Vision.AnalysisResult{confidence: nil} ->
            # Handle struct with nil confidence
            nil
          %Sparkline.Vision.AnalysisResult{} = result ->
            # Handle any other struct case (shouldn't happen, but be safe)
            try do
              case result.confidence do
                conf when is_number(conf) -> conf
                conf when is_map(conf) -> Map.get(conf, :final)
                _ -> nil
              end
            rescue
              _ -> nil
            end
          vision_results when is_map(vision_results) and not is_struct(vision_results) ->
            # Handle case where it's a plain map (not a struct)
            case Map.get(vision_results, :confidence) || Map.get(vision_results, "confidence") do
              nil -> nil
              conf when is_number(conf) -> conf
              conf when is_map(conf) -> Map.get(conf, :final) || Map.get(conf, "final")
              _ -> nil
            end
          _ ->
            nil
        end

        # Build warning metadata with JSON-serializable details
        warning_metadata = case normalized_status do
          "rejected" ->
            rejection_reason = get_in(input.input_metadata, ["rejection_reason"])
            %{
              warning_code: "vision_rejected",
              details: %{
                reason: if(is_atom(rejection_reason), do: Atom.to_string(rejection_reason), else: rejection_reason),
                error: get_in(input.input_metadata, ["vision_error"])
              }
            }

          "failed" ->
            %{
              warning_code: "vision_failed",
              details: %{
                error: get_in(input.input_metadata, ["vision_error"])
              }
            }

          _ ->
            %{}
        end

        base_meta = %{
          status: normalized_status,
          provider: if(normalized_status == "success", do: "openai", else: nil),
          duration_ms: vision_duration,
          confidence: vision_confidence,
          analyzed: vision_analyzed
        }

        # Merge warning metadata if present
        Map.merge(base_meta, warning_metadata)
    end
  end

  defp format_response(analysis_result, %Input{} = input) do
    request_id = input.request_id

    # Extract key metrics for decision logic with epistemic safety
    confidence = extract_confidence(analysis_result)
    uncertainty = calculate_uncertainty(analysis_result)
    engagement_score = calculate_engagement_score_with_limits(analysis_result)

    # Get canonical decision value
    decision = make_posting_decision(confidence, uncertainty, analysis_result)

    # Normalize through Decision module for consistency (should be passthrough since we're already canonical)
    canonical_decision = Decision.normalize_decision(decision)

    # Get human-readable label
    decision_label = Decision.decision_label(canonical_decision)

    # Build vision metadata
    vision_meta = build_vision_metadata(input, analysis_result)

    # Build image metadata with limits
    image_meta = build_image_metadata(input)

    # Fix input_type correctness based on vision analysis results
    corrected_input_type = fix_input_type_based_on_vision(input, vision_meta)

    # Collect any warnings
    warnings = collect_warnings(analysis_result, input)

    %{
      meta: %{
        # Updated for enhanced contract with vision support
        engine_version: "1.3.0",
        request_id: request_id,
        # CORE is deterministic with seeded Monte Carlo
        deterministic: true,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        processing_time_ms: Map.get(analysis_result, :processing_time_ms, 0),
        deterministic_seed: Map.get(analysis_result, :deterministic_seed),
        input_type: corrected_input_type,
        vision_analyzed: Map.get(vision_meta, :analyzed, false),
        vision: vision_meta,
        image: image_meta,
        warnings: warnings
      },
      analysis: %{
        score: engagement_score,
        confidence: confidence,
        uncertainty: uncertainty,
        decision: canonical_decision,
        decision_label: decision_label,
        epistemic_status: get_epistemic_status(analysis_result)
      },
      analysis_traits: extract_analysis_traits(analysis_result),
      platform_intelligence: build_platform_intelligence(analysis_result, input),
      counterfactuals: format_counterfactuals(analysis_result),
      explanations: %{
        why: generate_why_explanations(analysis_result),
        assumptions: list_assumptions(analysis_result),
        limits: list_epistemic_limits(analysis_result)
      },
      # Remove raw output for production - available via debug endpoint
      debug_available: true
    }
  end

  # Removed unused build_summary function as we now use the new format_response

  # New helper functions for product-grade response

  defp calculate_engagement_score_with_limits(analysis_result) do
    # Extract epistemic metadata for safety checks
    epistemic_metadata = Map.get(analysis_result, :epistemic_metadata, %{})
    epistemic_status = Map.get(epistemic_metadata, :epistemic_status, :moderate_confidence)

    # Combine viral probability, platform scores, and epistemic confidence
    viral_prob = get_in(analysis_result, [:distribution_simulation, :viral_probability]) || 0.3
    platform_score = extract_best_platform_score(analysis_result)
    epistemic_conf = extract_confidence(analysis_result)

    # Apply epistemic limits to score calculation
    score =
      case epistemic_status do
        :insufficient_signal ->
          # Severely limit score when insufficient signal
          min(viral_prob * 0.2 + platform_score * 0.2 + epistemic_conf * 0.1, 0.3)

        :low_confidence ->
          # Moderate limits on low confidence
          viral_prob * 0.3 + platform_score * 0.3 + epistemic_conf * 0.2

        _ ->
          # Normal weighted average for moderate/high confidence
          viral_prob * 0.4 + platform_score * 0.3 + epistemic_conf * 0.3
      end

    Float.round(score, 2)
  end

  defp calculate_uncertainty(analysis_result) do
    # Extract from epistemic split or calculate from weak signals
    epistemic_uncertainty =
      get_in(analysis_result, [:epistemic_split, :uncertainty_sources]) || []

    weak_signals = get_in(analysis_result, [:weak_signals]) || []

    # Base uncertainty on count of uncertainty sources and weak signals
    uncertainty = length(epistemic_uncertainty) * 0.1 + length(weak_signals) * 0.05
    min(Float.round(uncertainty, 2), 1.0)
  end

  defp make_posting_decision(confidence, uncertainty, analysis_result) do
    engagement_score = calculate_engagement_score_with_limits(analysis_result)

    cond do
      # Strong post: high confidence, low uncertainty, good engagement
      confidence >= 0.7 and uncertainty <= 0.3 and engagement_score >= 0.6 ->
        "post"

      # Weak post: moderate confidence or higher uncertainty
      confidence >= 0.5 or (confidence >= 0.4 and uncertainty <= 0.5) ->
        "revise_content"

      # Do not post: low confidence or high uncertainty
      true ->
        "do_not_post"
    end
  end

  # Delegate to shared platform intelligence builder
  # This ensures consistency between API and Dev Console
  defp build_platform_intelligence(analysis_result, %Input{} = input) do
    # Convert Input struct to params format for compatibility
    params = %{
      platform: input.platform,
      timing: input.timing
    }
    PlatformIntelligenceBuilder.build(analysis_result, params)
  end


  defp format_counterfactuals(analysis_result) do
    scenarios = get_in(analysis_result, [:counterfactuals, :scenarios]) || []

    scenarios
    # Limit to top 3 most impactful
    |> Enum.take(3)
    |> Enum.map(fn scenario ->
      %{
        change: scenario[:modification_type] || scenario[:description] || "unknown_change",
        delta: Float.round(Map.get(scenario, :predicted_improvement, 0), 2),
        explanation: generate_counterfactual_explanation(scenario),
        confidence: Map.get(scenario, :confidence, 0.7)
      }
    end)
  end

  defp generate_counterfactual_explanation(scenario) do
    changes = Map.get(scenario, :specific_changes, [])
    improvement = Map.get(scenario, :predicted_improvement, 0)

    # predicted_improvement is already a decimal (e.g., 0.24 for 24%)
    # Format it properly as a percentage
    improvement_pct = Float.round(improvement * 100, 1)

    if length(changes) > 0 do
      "#{List.first(changes)} could improve engagement by #{improvement_pct}%"
    else
      "This modification shows #{improvement_pct}% potential improvement"
    end
  end

  defp generate_why_explanations(analysis_result) do
    reasons = []

    # Viral probability explanation
    viral_prob = get_in(analysis_result, [:distribution_simulation, :viral_probability]) || 0

    reasons =
      if viral_prob > 0.3 do
        reasons ++
          [
            "Content has #{Float.round(viral_prob * 100, 0)}% viral probability based on Monte Carlo simulation"
          ]
      else
        reasons ++ ["Limited viral potential detected (#{Float.round(viral_prob * 100, 0)}%)"]
      end

    # Platform optimization explanation
    primary_platform = get_in(analysis_result, [:platform_gates, :primary_platform])

    reasons =
      if primary_platform do
        reasons ++
          ["Content optimized for #{primary_platform} based on platform-specific signals"]
      else
        reasons
      end

    # Audience resonance explanation
    primary_archetype = get_in(analysis_result, [:audience_resonance, :primary_archetype])

    reasons =
      if primary_archetype do
        reasons ++ ["Strong resonance with #{primary_archetype} audience archetype"]
      else
        reasons
      end

    # Top weak signals
    weak_signals = get_in(analysis_result, [:weak_signals]) || []

    reasons =
      if length(weak_signals) > 0 do
        top_signal = List.first(weak_signals)

        reasons ++
          ["Weak signal detected: #{Map.get(top_signal, :description, "uncertainty marker")}"]
      else
        reasons
      end

    # Top reasons from analysis
    top_reasons = Map.get(analysis_result, :top_reasons, [])
    reasons ++ Enum.take(top_reasons, 2)
  end

  defp list_assumptions(analysis_result) do
    [
      "Target audience is #{get_in(analysis_result, [:input_metadata, "target_audience"]) || "general"}",
      "Content goal is #{get_in(analysis_result, [:input_metadata, "content_goal"]) || "engagement"}",
      "Analysis uses deterministic seed #{Map.get(analysis_result, :deterministic_seed, "unknown")}",
      "Platform algorithms favor engagement over reach",
      "Historical patterns predict future performance"
    ]
  end

  defp list_epistemic_limits(analysis_result) do
    limits = [
      "Cannot predict external events impact",
      "Limited to textual analysis (no visual/video assessment)"
    ]

    # Add uncertainty-based limits
    uncertainty_sources = get_in(analysis_result, [:epistemic_split, :uncertainty_sources]) || []

    limits =
      if "insufficient_content" in uncertainty_sources do
        limits ++ ["Content too brief for comprehensive analysis"]
      else
        limits
      end

    # Add weak signal limits
    weak_signals = get_in(analysis_result, [:weak_signals]) || []

    limits =
      if length(weak_signals) > 5 do
        limits ++ ["High uncertainty: #{length(weak_signals)} weak signals detected"]
      else
        limits
      end

    # Add confidence-based limits
    confidence = extract_confidence(analysis_result)

    if confidence < 0.6 do
      limits ++ ["Low confidence (#{Float.round(confidence, 2)}) limits prediction accuracy"]
    else
      limits
    end
  end

  defp extract_best_platform_score(analysis_result) do
    platform_scores = get_in(analysis_result, [:platform_gates, :platform_scores]) || %{}

    if map_size(platform_scores) > 0 do
      {_platform, score} =
        Enum.max_by(platform_scores, fn {_p, s} -> s end, fn -> {"unknown", 0.5} end)

      Float.round(score, 2)
    else
      0.5
    end
  end

  defp extract_confidence(%{confidence_score: confidence}) when is_number(confidence) do
    confidence
  end

  defp extract_confidence(%{epistemic: %{confidence: confidence}}) when is_number(confidence) do
    confidence
  end

  defp extract_confidence(_), do: 0.0

  defp get_epistemic_status(analysis_result) do
    status =
      get_in(analysis_result, [:epistemic_metadata, :epistemic_status]) || :moderate_confidence

    # Convert atom to string for API response
    case status do
      :insufficient_signal -> "insufficient_signal"
      :low_confidence -> "low_confidence"
      :moderate_confidence -> "moderate_confidence"
      :high_confidence -> "high_confidence"
      other when is_binary(other) -> other
      _ -> "moderate_confidence"
    end
  end

  defp extract_analysis_traits(analysis_result) do
    case Map.get(analysis_result, :trait_analysis) do
      %{trait_profile: trait_profile, virality_scores: virality_scores} = trait_analysis
        when is_map(trait_profile) and is_map(virality_scores) ->
        # NEW: Full trait analysis with virality scores (real values)
        %{
          virality_score: normalize_score(virality_scores[:viral_potential]),
          personality_traits: extract_personality_traits(trait_profile),
          communication_traits: extract_communication_traits(trait_profile),
          cognitive_traits: extract_cognitive_traits(trait_profile),
          social_traits: extract_social_traits(trait_profile),
          dominant_traits: extract_dominant_traits_from_virality(virality_scores, trait_profile),
          trait_confidence: calculate_trait_confidence_from_virality(virality_scores, trait_profile),
          # Debug information (can be removed in production)
          debug: %{
            status: trait_analysis[:status],
            method: trait_analysis[:method],
            modality_count: map_size(virality_scores[:modality_scores] || %{}),
            active_modalities: virality_scores[:active_modalities] || 0
          }
        }

      %{trait_profile: trait_profile} = trait_analysis when is_map(trait_profile) ->
        # Fallback: Only trait profile available (legacy or partial)
        %{
          virality_score: nil,
          personality_traits: extract_personality_traits(trait_profile),
          communication_traits: extract_communication_traits(trait_profile),
          cognitive_traits: extract_cognitive_traits(trait_profile),
          social_traits: extract_social_traits(trait_profile),
          dominant_traits: extract_dominant_traits_from_profile(trait_profile),
          trait_confidence: calculate_trait_confidence_from_profile(trait_profile),
          debug: %{
            status: trait_analysis[:status],
            reason: "virality_scores_unavailable"
          }
        }

      _ ->
        # No trait analysis available
        nil
    end
  end

  defp extract_personality_traits(trait_data) do
    %{
      openness: normalize_score(Map.get(trait_data, :openness)),
      conscientiousness: normalize_score(Map.get(trait_data, :conscientiousness)),
      extraversion: normalize_score(Map.get(trait_data, :extraversion)),
      agreeableness: normalize_score(Map.get(trait_data, :agreeableness)),
      neuroticism: normalize_score(Map.get(trait_data, :neuroticism))
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_communication_traits(trait_data) do
    %{
      assertiveness: normalize_score(Map.get(trait_data, :assertiveness)),
      enthusiasm: normalize_score(Map.get(trait_data, :enthusiasm)),
      warmth: normalize_score(Map.get(trait_data, :warmth))
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_cognitive_traits(trait_data) do
    %{
      analytical_thinking: normalize_score(Map.get(trait_data, :analytical_thinking)),
      creativity: normalize_score(Map.get(trait_data, :creativity)),
      curiosity: normalize_score(Map.get(trait_data, :curiosity))
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp extract_social_traits(trait_data) do
    %{
      social_confidence: normalize_score(Map.get(trait_data, :social_confidence)),
      empathy: normalize_score(Map.get(trait_data, :empathy)),
      leadership: normalize_score(Map.get(trait_data, :leadership))
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end


  defp categorize_trait(trait) when is_atom(trait) do
    trait_str = to_string(trait)

    cond do
      trait_str in ["openness", "conscientiousness", "extraversion", "agreeableness", "neuroticism"] ->
        "personality"
      trait_str in ["assertiveness", "enthusiasm", "warmth"] ->
        "communication"
      trait_str in ["analytical_thinking", "creativity", "curiosity"] ->
        "cognitive"
      trait_str in ["social_confidence", "empathy", "leadership"] ->
        "social"
      trait_str in ["achievement_orientation", "persistence", "risk_taking"] ->
        "task"
      true ->
        "other"
    end
  end

  defp extract_dominant_traits_from_virality(virality_scores, trait_profile) do
    # Extract dominant traits from virality modality scores
    modality_scores = virality_scores[:modality_scores] || %{}

    # Map all modalities to traits with scores
    trait_candidates = modality_scores
    |> Enum.map(fn {modality, score} ->
      trait_name = map_modality_to_trait(modality)
      category = categorize_modality(modality)
      %{
        trait: to_string(trait_name),
        score: Float.round(score, 3),
        category: category
      }
    end)

    # Deduplicate by trait name, keeping highest score
    # If scores are tied, prefer non-"supporting" categories
    unique_traits = trait_candidates
    |> Enum.group_by(& &1.trait)
    |> Enum.map(fn {_trait_name, duplicates} ->
      # Sort by: score desc, then by category preference (non-supporting first), then by trait name
      duplicates
      |> Enum.sort_by(fn item ->
        {-item.score, (if item.category == "supporting", do: 1, else: 0), item.trait}
      end)
      |> List.first()
    end)
    |> Enum.sort_by(fn item -> {-item.score, item.trait} end)  # Deterministic ordering: highest scores first, then alphabetical
    |> Enum.take(3)

    # Fallback to trait profile if no modality scores
    if Enum.empty?(unique_traits) do
      extract_dominant_traits_from_profile(trait_profile)
    else
      unique_traits
    end
  end

  defp extract_dominant_traits_from_profile(trait_profile) do
    # Extract the top 3 traits from trait profile directly
    trait_profile
    |> Map.to_list()
    |> Enum.filter(fn {k, v} ->
      is_atom(k) and not String.starts_with?(to_string(k), "_") and is_number(v)
    end)
    |> Enum.sort_by(fn {_k, v} -> v end, :desc)
    |> Enum.take(3)
    |> Enum.map(fn {k, v} ->
      %{
        trait: to_string(k),
        score: Float.round(v, 3),
        category: categorize_trait(k)
      }
    end)
  end

  defp map_modality_to_trait(modality) do
    # Map virality modalities back to source traits
    case modality do
      :emotional_contagion -> :neuroticism
      :emotional_authenticity -> :openness
      :joy_expression -> :enthusiasm
      :energy_display -> :extraversion
      :social_initiation -> :extraversion
      :influence_tactics -> :assertiveness
      :group_contribution -> :agreeableness
      :trust_building -> :warmth
      :recognition_seeking -> :achievement_orientation
      :storytelling -> :creativity
      :humor -> :openness
      :wisdom_expression -> :analytical_thinking
      :teaching_approach -> :leadership
      :metaphor_usage -> :creativity
      :question_formulation -> :curiosity
      :alternative_consideration -> :openness
      :problem_reframing -> :analytical_thinking
      :competition_engagement -> :achievement_orientation
      :creative_risk_taking -> :risk_taking
      :confidence_expression -> :social_confidence
      :expertise_demonstration -> :conscientiousness
      :original_ideas -> :creativity
      _ -> modality
    end
  end

  defp categorize_modality(modality) do
    # Categorize modalities into virality categories
    case modality do
      m when m in [:emotional_contagion, :emotional_authenticity, :joy_expression, :surprise_reactions, :energy_display] ->
        "emotional_contagion"
      m when m in [:social_initiation, :influence_tactics, :group_contribution, :trust_building, :recognition_seeking] ->
        "social_amplification"
      m when m in [:storytelling, :humor, :wisdom_expression, :teaching_approach, :metaphor_usage] ->
        "content_shareability"
      m when m in [:question_formulation, :alternative_consideration, :problem_reframing, :competition_engagement, :creative_risk_taking] ->
        "engagement_triggers"
      _ ->
        "supporting"
    end
  end

  defp calculate_trait_confidence_from_virality(virality_scores, _trait_profile) do
    # Use confidence from virality scorer if available
    virality_scores[:confidence] || 0.75
  end

  defp calculate_trait_confidence_from_profile(trait_profile) do
    # Calculate confidence based on trait score consistency (fallback method)
    values = trait_profile
    |> Map.values()
    |> Enum.filter(&is_number/1)

    if length(values) > 0 do
      mean = Enum.sum(values) / length(values)
      variance = Enum.reduce(values, 0, fn v, acc ->
        acc + :math.pow(v - mean, 2)
      end) / length(values)

      # Lower variance = higher confidence (more consistent traits)
      # Max variance is ~0.25 (when values are 0 and 1), normalize to 0-1 scale
      confidence = 1.0 - min(variance * 4, 1.0)
      Float.round(confidence, 3)
    else
      0.5
    end
  end

  defp normalize_score(nil), do: nil
  defp normalize_score(score) when is_number(score), do: Float.round(score, 2)
  defp normalize_score(_), do: nil

  defp build_image_metadata(%Input{input_type: :text_only}), do: nil

  defp build_image_metadata(%Input{} = input) do
    # Get security limits
    limits = Sparkline.Image.Security.get_limits()

    %{
      limits_applied: %{
        max_bytes: limits.max_image_bytes,
        max_width: limits.max_image_width,
        max_height: limits.max_image_height,
        max_pixels: limits.max_image_pixels,
        allowed_formats: ["png", "jpeg", "webp"],
        blocked_formats: ["gif", "svg", "tiff", "bmp"]
      },
      source: determine_image_source(input),
      validation_performed: true
    }
  end

  defp determine_image_source(%Input{image_url: url}) when is_binary(url), do: "url"
  defp determine_image_source(%Input{image_base64: data}) when is_binary(data), do: "base64"
  defp determine_image_source(_), do: nil

  defp collect_warnings(analysis_result, input) do
    warnings = []

    # Check for vision failure warning
    warnings =
      if get_in(input.input_metadata, ["vision_status"]) == "failed" do
        warning = %{
          code: "vision_failed",
          message: "Vision analysis failed, proceeding with text-only analysis",
          details: %{
            error: get_in(input.input_metadata, ["vision_error"])
          }
        }
        warnings ++ [warning]
      else
        warnings
      end

    # Check for legacy input type warning
    warnings =
      if get_in(input.input_metadata, ["input_type_legacy"]) do
        warning = %{
          code: "deprecated_field",
          message: "image_data field is deprecated, use image_base64 instead",
          details: %{
            field: "image_data",
            replacement: "image_base64"
          }
        }
        warnings ++ [warning]
      else
        warnings
      end

    # Check for epistemic warnings
    epistemic_warnings = Map.get(analysis_result, :epistemic_warnings, [])
    formatted_epistemic = Enum.map(epistemic_warnings, fn warning ->
      %{
        code: "epistemic_warning",
        message: warning,
        details: nil
      }
    end)
    warnings = warnings ++ formatted_epistemic

    # Check for low confidence warning
    confidence = extract_confidence(analysis_result)
    warnings =
      if confidence < 0.5 do
        warning = %{
          code: "low_confidence",
          message: "Analysis confidence is below threshold",
          details: %{
            confidence: confidence,
            threshold: 0.5
          }
        }
        warnings ++ [warning]
      else
        warnings
      end

    # Return unique warnings by code
    warnings |> Enum.uniq_by(& &1.code)
  end

end
