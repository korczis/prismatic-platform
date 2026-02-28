defmodule SparklineWeb.UIAppController do
  @moduledoc """
  Controller for UI-based content analysis app with file upload.
  Provides a rich interface for text and image analysis without API dependencies.
  """
  use SparklineWeb, :controller

  alias Sparkline.Analysis.CoreEngine
  alias Sparkline.Image.CloudinaryUploader
  alias SparklineWeb.UIMapper

  require Logger

  def index(conn, _params) do
    conn
    |> put_layout(html: {SparklineWeb.Layouts, :app})
    |> render(:index,
      page_title: "Visual Content Analysis - Sparkline",
      active_tab: :analysis,
      selected_platform: "x",
      content_text: "",
      analysis_result: get_session(conn, :ui_analysis_result)
    )
  end

  def analyze(conn, params) do
    Logger.info("UI analysis request received", platform: params["platform"])

    # Extract form inputs
    content = params["content"] || ""
    platform = params["platform"] || "x"
    uploaded_file = params["image_file"]

    # Process uploaded image if present
    image_url =
      if uploaded_file && uploaded_file.path do
        case CloudinaryUploader.upload(uploaded_file.path) do
          {:ok, url} ->
            Logger.info("Image uploaded successfully", url: url)
            url

          {:error, reason} ->
            Logger.error("Image upload failed", error: reason)
            nil
        end
      else
        nil
      end

    # Build input for analysis
    input = build_analysis_input(content, image_url, platform)

    # Run the actual core analysis
    analysis_result =
      try do
        # Extract features from input
        features = extract_features(input)
        # Start with empty weak signals
        weak_signals = []

        # Call the real core engine
        CoreEngine.analyze(input, features, weak_signals)
      rescue
        error ->
          Logger.error("Analysis engine crashed", error: inspect(error))

          %{
            error: true,
            message: "Analysis temporarily unavailable",
            confidence_score: 0.0
          }
      end

    # Map engine result to UI-friendly format
    ui_result = UIMapper.map_result(analysis_result, platform)

    # Store in session and redirect
    conn
    |> put_session(:ui_analysis_result, ui_result)
    |> redirect(to: "/app/ui")
  end

  def clear(conn, _params) do
    conn
    |> delete_session(:ui_analysis_result)
    |> redirect(to: "/app/ui")
  end

  # Private helpers

  defp build_analysis_input(content, image_url, platform) do
    %{
      content: content,
      platform: platform,
      input_metadata: %{
        "image_url" => image_url,
        "source" => "ui_app",
        "timestamp" => DateTime.utc_now()
      }
    }
  end

  defp extract_features(input) do
    content = input[:content] || ""

    %{
      word_count: Enum.count(String.split(content)),
      hashtags: Regex.scan(~r/#\w+/, content) |> Enum.map(&List.first/1),
      emojis: extract_emojis(content),
      # Base confidence
      confidence_score: 0.5,
      # Base quality
      quality_score: 0.5
    }
  end

  defp extract_emojis(content) do
    # Simple emoji detection using codepoint ranges
    content
    |> String.codepoints()
    |> Enum.filter(fn char ->
      case String.to_charlist(char) do
        [cp] when cp >= 0x1F600 and cp <= 0x1F64F -> true
        [cp] when cp >= 0x1F300 and cp <= 0x1F5FF -> true
        [cp] when cp >= 0x1F680 and cp <= 0x1F6FF -> true
        _ -> false
      end
    end)
  end
end
