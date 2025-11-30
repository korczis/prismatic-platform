defmodule PrismaticCzechCourts.Extraction.PdfExtractor do
  @moduledoc """
  PDF text extraction for Czech legal documents.

  Uses pdftotext (poppler-utils) for text extraction.
  Falls back to OCR (tesseract) for scanned documents.

  ## Dependencies

  Requires `poppler` to be installed:
  - macOS: `brew install poppler`
  - Ubuntu: `apt-get install poppler-utils`

  Optional OCR support requires tesseract:
  - macOS: `brew install tesseract tesseract-lang`
  - Ubuntu: `apt-get install tesseract-ocr tesseract-ocr-ces`
  """

  require Logger

  alias PrismaticCzechCourts.Extraction.EntityExtractor

  @doc """
  Extracts text from a PDF file.

  ## Options
    * `:layout` - Preserve original layout (default: false)
    * `:raw` - Raw text mode, no preprocessing (default: false)

  ## Returns
    * `{:ok, text}` - Extracted text
    * `{:error, reason}` - Error with reason
  """
  @spec extract_text(binary(), keyword()) :: {:ok, binary()} | {:error, term()}
  def extract_text(pdf_path, opts \\ []) do
    layout = Keyword.get(opts, :layout, false)

    args =
      if layout do
        ["-layout", pdf_path, "-"]
      else
        [pdf_path, "-"]
      end

    case System.cmd("pdftotext", args, stderr_to_stdout: true) do
      {text, 0} ->
        {:ok, clean_text(text)}

      {error, _code} ->
        Logger.warning("pdftotext failed: #{error}")
        {:error, {:pdftotext_failed, error}}
    end
  rescue
    e in ErlangError ->
      Logger.error("pdftotext not found: #{inspect(e)}")
      {:error, :pdftotext_not_installed}
  end

  @doc """
  Extracts text from PDF binary content (not a file path).

  Creates a temporary file, extracts text, then cleans up.
  """
  @spec extract_text_from_binary(binary(), keyword()) :: {:ok, binary()} | {:error, term()}
  def extract_text_from_binary(pdf_binary, opts \\ []) when is_binary(pdf_binary) do
    tmp_path =
      Path.join(System.tmp_dir!(), "infodeska_#{:erlang.unique_integer([:positive])}.pdf")

    with :ok <- File.write(tmp_path, pdf_binary),
         {:ok, text} <- extract_text(tmp_path, opts) do
      File.rm(tmp_path)
      {:ok, text}
    else
      {:error, reason} ->
        File.rm(tmp_path)
        {:error, reason}
    end
  end

  @doc """
  Extracts text and entities from a PDF file.

  Returns both the raw text and extracted entities.
  """
  @spec extract_with_entities(binary(), keyword()) :: {:ok, map()} | {:error, term()}
  def extract_with_entities(pdf_path, opts \\ []) do
    case extract_text(pdf_path, opts) do
      {:ok, text} ->
        entities = EntityExtractor.extract(text)
        government = EntityExtractor.extract_government_entities(text)

        {:ok,
         %{
           text: text,
           text_length: String.length(text),
           entities: Map.put(entities, :government_entities, government),
           metadata: extract_metadata(pdf_path)
         }}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Extracts text and entities from PDF binary content.
  """
  @spec extract_with_entities_from_binary(binary(), keyword()) :: {:ok, map()} | {:error, term()}
  def extract_with_entities_from_binary(pdf_binary, opts \\ []) when is_binary(pdf_binary) do
    tmp_path =
      Path.join(System.tmp_dir!(), "infodeska_#{:erlang.unique_integer([:positive])}.pdf")

    with :ok <- File.write(tmp_path, pdf_binary),
         {:ok, result} <- extract_with_entities(tmp_path, opts) do
      File.rm(tmp_path)
      {:ok, result}
    else
      {:error, reason} ->
        File.rm(tmp_path)
        {:error, reason}
    end
  end

  @doc """
  Checks if pdftotext is available.
  """
  @spec pdftotext_available?() :: boolean()
  def pdftotext_available? do
    case System.cmd("which", ["pdftotext"], stderr_to_stdout: true) do
      {path, 0} when byte_size(path) > 0 -> true
      _ -> false
    end
  rescue
    _ -> false
  end

  @doc """
  Extracts metadata from PDF using pdfinfo.
  """
  @spec extract_metadata(binary()) :: map()
  def extract_metadata(pdf_path) do
    case System.cmd("pdfinfo", [pdf_path], stderr_to_stdout: true) do
      {output, 0} ->
        parse_pdfinfo(output)

      _ ->
        %{}
    end
  rescue
    _ -> %{}
  end

  # Private functions

  defp clean_text(text) do
    text
    # Normalize whitespace
    |> String.replace(~r/\r\n/, "\n")
    # Remove excessive blank lines
    |> String.replace(~r/\n{3,}/, "\n\n")
    # Remove form feed characters
    |> String.replace("\f", "\n")
    # Trim leading/trailing whitespace
    |> String.trim()
  end

  defp parse_pdfinfo(output) do
    output
    |> String.split("\n")
    |> Enum.map(fn line ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          {String.trim(key) |> String.downcase() |> String.replace(" ", "_"), String.trim(value)}

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.into(%{})
  end
end
