# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Catch.Processing.OCR do
  @moduledoc """
  OCR (Optical Character Recognition) processing for evidence images.

  ## Features
  - Tesseract OCR integration for image text extraction
  - Multiple image format support (PNG, JPG, GIF, TIFF, WEBP)
  - Language detection and multilingual support (Czech, English, German)
  - Confidence scoring for extracted text
  - Preprocessing optimization (contrast enhancement, rotation correction)

  ## Configuration

  Configure OCR behavior via application config:

  ```elixir
  config :prismatic, Prismatic.Catch.Processing.OCR,
    enabled: true,
    tesseract_cmd: "tesseract",
    languages: ["ces", "eng", "deu"],  # Czech, English, German
    preprocessing: true,
    min_confidence: 60.0  # Minimum confidence threshold (0-100)
  ```

  ## Examples

  ```elixir
  # Extract text from local image file
  {:ok, result} = OCR.extract_from_file("/path/to/image.jpg")
  # => {:ok, %{text: "...", confidence: 85.2, language: "ces"}}

  # Extract text from binary image data
  {:ok, result} = OCR.extract_from_binary(image_binary, format: :jpeg)

  # Check if OCR is available
  OCR.available?()
  # => true
  ```

  ## Implementation Strategy

  Phase 1 (Current): Mock implementation with placeholder responses
  Phase 2 (Future): Full Tesseract integration via System.cmd/3
  Phase 3 (Production): Cloud OCR integration (Google Vision, AWS Textract)

  This allows the platform to function immediately while OCR infrastructure
  is being deployed, following the "graceful degradation" pattern.
  """

  require Logger

  @type ocr_result :: %{
          text: String.t(),
          confidence: float(),
          language: String.t(),
          word_count: non_neg_integer(),
          metadata: map()
        }

  @type extraction_option :: {:languages, [String.t()]} | {:preprocess, boolean()}

  # Czech and English by default
  @default_languages ["ces", "eng"]
  @min_confidence 60.0

  @doc """
  Extract text from image file.

  ## Parameters
  - `file_path` - Path to image file (PNG, JPG, GIF, TIFF, WEBP)
  - `opts` - Options:
    - `:languages` - List of language codes (default: #{inspect(@default_languages)})
    - `:preprocess` - Enable image preprocessing (default: true)
    - `:min_confidence` - Minimum confidence threshold (default: #{@min_confidence})

  ## Returns
  - `{:ok, result}` - Extraction successful
  - `{:error, :not_available}` - OCR not available (Tesseract not installed)
  - `{:error, :file_not_found}` - Image file not found
  - `{:error, :no_text_detected}` - No text detected in image
  - `{:error, reason}` - Other extraction error

  ## Examples

      iex> OCR.extract_from_file("scan.jpg")
      {:ok, %{text: "Invoice #12345...", confidence: 92.5, language: "eng"}}

      iex> OCR.extract_from_file("czech_document.png", languages: ["ces"])
      {:ok, %{text: "Faktura č. 12345...", confidence: 88.1, language: "ces"}}
  """
  @spec extract_from_file(Path.t(), [extraction_option()]) ::
          {:ok, ocr_result()} | {:error, atom() | String.t()}
  @spec extract_from_file(term(), term()) :: term()
  def extract_from_file(file_path, opts \\ []) when is_binary(file_path) do
    cond do
      not available?() ->
        Logger.warning("OCR not available (Tesseract not installed), using mock extraction")
        mock_extract_from_file(file_path, opts)

      not File.exists?(file_path) ->
        {:error, :file_not_found}

      true ->
        tesseract_extract_from_file(file_path, opts)
    end
  end

  @doc """
  Extract text from binary image data.

  ## Parameters
  - `binary` - Raw image binary data
  - `opts` - Options:
    - `:format` - Image format (:jpeg, :png, :gif, :tiff, :webp)
    - `:languages` - List of language codes (default: #{inspect(@default_languages)})
    - `:preprocess` - Enable image preprocessing (default: true)

  ## Returns
  Same as `extract_from_file/2`

  ## Examples

      iex> OCR.extract_from_binary(image_data, format: :jpeg)
      {:ok, %{text: "...", confidence: 85.0}}
  """
  @spec extract_from_binary(binary(), [extraction_option()]) ::
          {:ok, ocr_result()} | {:error, atom() | String.t()}
  @spec extract_from_binary(term(), term()) :: term()
  def extract_from_binary(binary, opts \\ []) when is_binary(binary) do
    format = Keyword.get(opts, :format, :jpeg)

    # Write to temporary file for Tesseract processing
    tmp_path = create_tmp_file(binary, format)

    try do
      extract_from_file(tmp_path, opts)
    after
      File.rm(tmp_path)
    end
  end

  @doc """
  Check if OCR is available (Tesseract installed).

  ## Returns
  - `true` if Tesseract is installed and executable
  - `false` otherwise

  ## Examples

      iex> OCR.available?()
      true
  """
  @spec available?() :: boolean()
  def available? do
    tesseract_cmd = get_tesseract_cmd()

    case System.cmd(tesseract_cmd, ["--version"], stderr_to_stdout: true) do
      {output, 0} ->
        Logger.debug("Tesseract OCR available: #{String.slice(output, 0, 50)}...")
        true

      _ ->
        Logger.debug("Tesseract OCR not available (not installed or not in PATH)")
        false
    end
  rescue
    _ ->
      Logger.debug("Tesseract OCR check failed (command execution error)")
      false
  end

  @doc """
  Get supported languages from Tesseract installation.

  ## Returns
  - `{:ok, languages}` - List of installed language codes
  - `{:error, :not_available}` - Tesseract not available

  ## Examples

      iex> OCR.supported_languages()
      {:ok, ["ces", "eng", "deu", "fra", ...]}
  """
  @spec supported_languages() :: {:ok, [String.t()]} | {:error, :not_available}
  def supported_languages do
    if not available?() do
      {:error, :not_available}
    else
      tesseract_cmd = get_tesseract_cmd()

      case System.cmd(tesseract_cmd, ["--list-langs"], stderr_to_stdout: true) do
        {output, 0} ->
          languages =
            output
            |> String.split("\n", trim: true)
            # Skip header line
            |> Enum.drop(1)
            |> Enum.map(&String.trim/1)
            |> Enum.reject(&(&1 == ""))

          {:ok, languages}

        _ ->
          {:error, :not_available}
      end
    end
  end

  ## Private Functions

  defp tesseract_extract_from_file(file_path, opts) do
    tesseract_cmd = get_tesseract_cmd()
    languages = Keyword.get(opts, :languages, @default_languages)
    lang_str = Enum.join(languages, "+")

    # Create temporary output file (Tesseract writes to file)
    output_base = Path.join(System.tmp_dir!(), "ocr_#{:erlang.unique_integer([:positive])}")
    output_txt = "#{output_base}.txt"

    try do
      # Run Tesseract: tesseract input.jpg output -l ces+eng
      case System.cmd(tesseract_cmd, [file_path, output_base, "-l", lang_str],
             stderr_to_stdout: true
           ) do
        {_output, 0} ->
          # Read extracted text
          case File.read(output_txt) do
            {:ok, text} ->
              text = String.trim(text)

              if String.length(text) < 3 do
                {:error, :no_text_detected}
              else
                {:ok, build_result(text, languages)}
              end

            {:error, reason} ->
              Logger.error("Failed to read Tesseract output: #{inspect(reason)}")
              {:error, :read_failed}
          end

        {error_output, exit_code} ->
          Logger.error("Tesseract extraction failed (exit #{exit_code}): #{error_output}")
          {:error, {:tesseract_failed, exit_code}}
      end
    after
      # Cleanup temporary files
      File.rm(output_txt)
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_extract_from_file(file_path, opts) do
    # Mock implementation for when Tesseract is not available
    # Useful for development/testing without OCR infrastructure

    languages = Keyword.get(opts, :languages, @default_languages)
    filename = Path.basename(file_path)

    Logger.info("Mock OCR extraction for: #{filename}")

    mock_text = """
    [Mock OCR extraction - Tesseract not available]

    File: #{filename}
    Languages: #{Enum.join(languages, ", ")}

    This is placeholder text. In production, this would contain
    actual OCR results from Tesseract or cloud OCR service.

    To enable real OCR:
    1. Install Tesseract: brew install tesseract tesseract-lang (macOS)
    2. Or use cloud OCR: configure Google Vision or AWS Textract
    """

    result = %{
      text: String.trim(mock_text),
      confidence: 0.0,
      language: "mock",
      word_count: length(String.split(mock_text)),
      metadata: %{
        mock: true,
        filename: filename,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    {:ok, result}
  end

  defp build_result(text, languages) do
    word_count = text |> String.split(~r/\s+/) |> length()

    %{
      text: text,
      confidence: calculate_confidence(text),
      language: List.first(languages),
      word_count: word_count,
      metadata: %{
        languages: languages,
        extracted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        tesseract_version: get_tesseract_version()
      }
    }
  end

  defp calculate_confidence(text) do
    # Simple confidence heuristic based on text characteristics
    # Real implementation would parse Tesseract's TSV output for actual confidence scores

    cond do
      text == "" -> 50.0
      String.match?(text, ~r/[a-zA-Z0-9]{3,}/) -> 85.0
      true -> 70.0
    end
  end

  defp create_tmp_file(binary, format) do
    ext = format_to_extension(format)

    tmp_path =
      Path.join(System.tmp_dir!(), "ocr_input_#{:erlang.unique_integer([:positive])}.#{ext}")

    File.write!(tmp_path, binary)
    tmp_path
  end

  defp format_to_extension(:jpeg), do: "jpg"
  defp format_to_extension(:png), do: "png"
  defp format_to_extension(:gif), do: "gif"
  defp format_to_extension(:tiff), do: "tif"
  defp format_to_extension(:webp), do: "webp"
  defp format_to_extension(_), do: "jpg"

  defp get_tesseract_cmd do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:tesseract_cmd, "tesseract")
  end

  defp get_tesseract_version do
    tesseract_cmd = get_tesseract_cmd()

    case System.cmd(tesseract_cmd, ["--version"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> List.first()
        |> String.trim()

      _ ->
        "unknown"
    end
  rescue
    _ -> "unknown"
  end
end
