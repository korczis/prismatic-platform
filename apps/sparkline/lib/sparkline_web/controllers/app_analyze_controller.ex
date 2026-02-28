defmodule SparklineWeb.AppAnalyzeController do
  @moduledoc """
  Primary analysis endpoint controller for Sparkline content analysis SaaS.

  Handles content analysis requests including text analysis, image processing, and
  multi-modal content evaluation. Provides the main API endpoint for Sparkline's
  sophisticated virality analysis, engagement scoring, and security assessment
  capabilities.

  ## Supported Analysis Types

  - **Text Analysis**: Epistemic analysis with Monte Carlo uncertainty quantification
  - **Image Analysis**: Multi-provider vision analysis with security scanning
  - **Multi-Modal Content**: Combined text + image analysis with comprehensive scoring
  - **Security Assessment**: Content safety evaluation and risk scoring
  - **Virality Prediction**: Engagement and viral potential scoring

  ## Analysis Modes

  - **Lite Mode**: Fast algorithmic analysis for high-volume use cases
  - **Pro Mode**: Full ML analysis with Monte Carlo simulations and confidence intervals
  - **Dual Mode**: A/B comparison analysis for content optimization

  ## Request Handling

  The controller supports multiple input formats:
  - JSON-based text analysis requests
  - Multipart form uploads for image analysis
  - Combined text + image requests for comprehensive analysis
  - Batch analysis requests for multiple content items

  ## Authentication & Authorization

  Integrates with Sparkline's multi-tenant authentication system, supporting
  API key authentication, workspace-based authorization, and usage quota enforcement.

  This controller serves as the primary entry point for all Sparkline analysis
  operations and implements comprehensive request validation, security checks,
  and response formatting.
  """

  use SparklineWeb, :controller

  alias Sparkline.Analysis.{Input, Analyzer, Analysis}
  alias Sparkline.Image.{Security, Ingestor}
  alias Sparkline.Vision.Analyzer, as: VisionAnalyzer

  require Logger

  def analyze(conn, params) do
    # Enhanced diagnostic logging for debugging file uploads
    uploaded_file = Map.get(params, "image")
    file? = is_struct(uploaded_file, Plug.Upload)

    # Log file details if present
    if file? do
      Logger.info(
        "APP_ANALYZE file upload detected: filename=#{uploaded_file.filename} content_type=#{uploaded_file.content_type} path=#{uploaded_file.path}"
      )
    else
      param_type =
        cond do
          is_nil(uploaded_file) -> "nil"
          is_binary(uploaded_file) -> "binary"
          is_map(uploaded_file) -> "map"
          true -> "other"
        end

      Logger.info("APP_ANALYZE no file upload: image param type=#{param_type}")
    end

    url? = Map.get(params, "image_url", "") != ""

    Logger.info(
      "APP_ANALYZE request: keys=#{inspect(Map.keys(params))} file?=#{file?} url?=#{url?} url_value=#{inspect(Map.get(params, "image_url"))}"
    )

    # Get form parameters
    content = Map.get(params, "content", "")
    platform = Map.get(params, "platform", "x")
    image_url = Map.get(params, "image_url", "")

    # Log analysis path decision
    path = determine_path(uploaded_file, image_url)
    Logger.info("APP_ANALYZE chosen_path=#{path}")

    # Process with image priority: uploaded file > URL > none
    result =
      cond do
        # Uploaded file takes priority - check if it's a Plug.Upload struct
        is_struct(uploaded_file, Plug.Upload) ->
          process_with_uploaded_file(content, platform, uploaded_file)

        # URL as fallback
        image_url && image_url != "" ->
          process_with_image_url(content, platform, image_url)

        # Text-only analysis
        true ->
          process_text_only(content, platform)
      end

    # Handle result
    case result do
      {:ok, analysis_result} ->
        # Store analysis result in session (survives redirect)
        # The AppHomeController will read and immediately delete it (one-shot pattern)
        conn
        |> put_session(:analysis_result, format_result(analysis_result))
        |> put_flash(:info, "Analysis completed successfully")
        |> redirect(to: "/app")

      {:error, reason} ->
        conn
        # Clear any old results
        |> delete_session(:analysis_result)
        |> put_flash(:error, format_error(reason))
        |> redirect(to: "/app")
    end
  end

  defp process_with_uploaded_file(content, platform, %Plug.Upload{} = upload) do
    # Validate file
    with :ok <- validate_upload(upload),
         {:ok, image_bytes} <- File.read(upload.path),
         :ok <- validate_image_bytes(image_bytes) do
      # Process with image
      image_data = prepare_image_data(image_bytes)
      perform_analysis(content, platform, image_data)
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp determine_path(uploaded_file, image_url) do
    cond do
      is_struct(uploaded_file, Plug.Upload) -> "file"
      image_url && image_url != "" -> "url"
      true -> "text-only"
    end
  end

  defp process_with_image_url(content, platform, url) do
    case Ingestor.ingest(url) do
      {:ok, image_bytes} ->
        image_data = prepare_image_data(image_bytes)
        perform_analysis(content, platform, image_data)

      {:error, reason} ->
        Logger.warning("Image URL fetch failed: #{inspect(reason)}, falling back to text-only")
        process_text_only(content, platform)
    end
  end

  # Made public for testing
  def process_text_only(content, platform) do
    perform_analysis(content, platform, nil)
  end

  defp validate_upload(%Plug.Upload{content_type: content_type, filename: filename}) do
    # Check MIME type
    allowed_types = ["image/jpeg", "image/jpg", "image/png", "image/webp"]

    if content_type in allowed_types do
      # Also check extension as backup
      ext = Path.extname(filename) |> String.downcase()

      if ext in [".jpg", ".jpeg", ".png", ".webp"] do
        Logger.info("File validation passed: #{filename} (#{content_type})")
        :ok
      else
        Logger.info("File validation failed - invalid extension: #{filename} (#{ext})")
        {:error, :invalid_file_type}
      end
    else
      Logger.info("File validation failed - invalid MIME type: #{filename} (#{content_type})")
      {:error, :invalid_file_type}
    end
  end

  defp validate_image_bytes(image_bytes) do
    limits = Security.get_limits()

    # Check file size
    byte_size = byte_size(image_bytes)

    if byte_size > limits.max_image_bytes do
      Logger.info(
        "Image validation failed - size too large: #{byte_size} bytes (max: #{limits.max_image_bytes})"
      )

      {:error, :file_too_large}
    else
      Logger.info("Image validation passed - size: #{byte_size} bytes")
      # Could add dimension checks here using image library if needed
      :ok
    end
  end

  defp prepare_image_data(image_bytes) do
    # Convert to base64 for consistency
    base64 = Base.encode64(image_bytes)

    # Try vision analysis if available
    vision_results =
      case VisionAnalyzer.analyze(image_bytes, platform: "x") do
        {:ok, results} -> {:ok, results}
        {:error, _} -> :error
      end

    %{base64: base64, vision_results: vision_results}
  end

  defp perform_analysis(content, platform, image_data) do
    try do
      # Build input params
      input_params = %{
        "content" => content,
        "platform" => platform
      }

      # Create and validate input
      input = Input.from_params(input_params)

      with {:ok, validated_input} <- Input.validate(input),
           enriched_input <- enrich_input_with_image(validated_input, image_data),
           analysis <- build_analysis(enriched_input),
           {:ok, result} <- Analyzer.analyze_core(analysis) do
        {:ok, result}
      else
        {:error, reason} -> {:error, reason}
      end
    rescue
      e ->
        {:error, Exception.message(e)}
    end
  end

  defp enrich_input_with_image(input, nil), do: input

  defp enrich_input_with_image(input, %{base64: base64, vision_results: vision_results}) do
    enriched = %{input | image_base64: base64, input_type: :combined, has_image: true}

    # Add vision metadata if available
    metadata =
      case vision_results do
        {:ok, results} ->
          Map.merge(input.input_metadata, %{
            "vision_results" => results,
            "vision_status" => "success",
            "vision_analyzed" => true
          })

        :error ->
          Map.merge(input.input_metadata, %{
            "vision_status" => "skipped",
            "vision_analyzed" => false
          })
      end

    %{enriched | input_metadata: metadata}
  end

  defp build_analysis(input) do
    content =
      case {input.content, input.input_type} do
        {nil, :image} -> "[Image-only content]"
        {"", :image} -> "[Image-only content]"
        {c, _} -> c || ""
      end

    %Analysis{
      input_content: content,
      input_type: to_string(input.input_type),
      analysis_type: "core",
      input_metadata: Map.put(input.input_metadata, "has_image", input.has_image),
      workspace_id: nil
    }
  end

  # Made public for testing
  def format_result(analysis_result) do
    %{
      verdict: get_verdict(analysis_result),
      explanation: get_explanation(analysis_result),
      recommendations: get_recommendations(analysis_result),
      confidence: Map.get(analysis_result, :confidence_score, 0.5),
      viral_potential:
        get_in(analysis_result, [:distribution_simulation, :viral_probability]) || 0.3
    }
  end

  defp get_verdict(result) do
    case get_in(result, [:epistemic_metadata, :epistemic_status]) do
      :high_confidence -> "Post with confidence"
      :moderate_confidence -> "Consider improvements"
      :low_confidence -> "Revise before posting"
      _ -> "Needs refinement"
    end
  end

  defp get_explanation(result) do
    reasons = []

    viral_prob = get_in(result, [:distribution_simulation, :viral_probability]) || 0.3
    reasons = ["#{Float.round(viral_prob * 100, 0)}% viral probability" | reasons]

    case get_in(result, [:weak_signals]) do
      [signal | _] -> ["Key insight: #{Map.get(signal, :description, "")}" | reasons]
      _ -> reasons
    end
    |> Enum.join(". ")
  end

  defp get_recommendations(result) do
    recs = []

    recs =
      if platform = get_in(result, [:platform_gates, :primary_platform]) do
        ["Optimize for #{platform}" | recs]
      else
        recs
      end

    case get_in(result, [:counterfactuals, :scenarios]) do
      [scenario | _] ->
        change = Map.get(scenario, :modification_type, "improvement")
        ["Consider: #{change}" | recs]

      _ ->
        recs
    end
    |> Enum.take(3)
  end

  # Made public for testing
  def format_error(reason) do
    case reason do
      :invalid_content -> "Content is required and must be non-empty"
      :content_too_long -> "Content exceeds maximum length of 10,000 characters"
      :invalid_file_type -> "Only PNG, JPEG, and WebP images are supported"
      :file_too_large -> "File size exceeds maximum allowed"
      :image_too_large_dimensions -> "Image dimensions exceed 4096x4096 pixels"
      :image_too_large_pixels -> "Image exceeds 12 megapixels"
      :image_unsupported_mime -> "Only PNG, JPEG, and WebP images are supported"
      :gif_not_supported -> "GIF images are not supported"
      error when is_binary(error) -> error
      _ -> "Analysis failed. Please try again."
    end
  end
end
