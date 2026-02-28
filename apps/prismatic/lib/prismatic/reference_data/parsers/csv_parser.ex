defmodule Prismatic.ReferenceData.Parsers.CSVParser do
  @moduledoc """
  CSV parser utility for reference data files.

  Supports multiple delimiter types (tab, comma, pipe) and various encoding formats.

  ## Examples

      iex> CSVParser.parse_file("data/reference/codes/iso_3166_2.csv", delimiter: "\\t", headers: false)
      {:ok, [
        ["AFGHANISTAN", "AF"],
        ["ALBANIA", "AL"]
      ]}

      iex> CSVParser.parse_file("data/reference/other/country_info.csv", delimiter: "\\t", headers: true)
      {:ok, [
        %{"iso alpha2" => "AD", "name" => "Andorra", "capital" => "Andorra la Vella"},
        %{"iso alpha2" => "AE", "name" => "United Arab Emirates", "capital" => "Abu Dhabi"}
      ]}
  """

  require Logger

  @type parse_opts :: [
          delimiter: String.t(),
          headers: boolean(),
          skip_lines: non_neg_integer(),
          encoding: atom()
        ]

  @type parse_result :: {:ok, [map() | list()]} | {:error, term()}

  @doc """
  Parse a CSV file with specified options.

  ## Options

  - `:delimiter` - Column delimiter (default: "\\t" for tab)
  - `:headers` - Whether first line contains headers (default: false)
  - `:skip_lines` - Number of lines to skip at start (default: 0)
  - `:encoding` - File encoding (default: :utf8)
  - `:trim` - Trim whitespace from values (default: true)
  """
  @spec parse_file(Path.t(), parse_opts()) :: parse_result()
  def parse_file(file_path, opts \\ []) do
    delimiter = Keyword.get(opts, :delimiter, "\t")
    has_headers = Keyword.get(opts, :headers, false)
    skip_lines = Keyword.get(opts, :skip_lines, 0)
    trim = Keyword.get(opts, :trim, true)

    with {:ok, content} <- File.read(file_path),
         lines <- String.split(content, "\n", trim: true),
         lines <- Enum.drop(lines, skip_lines) do
      parse_lines(lines, delimiter, has_headers, trim)
    else
      {:error, reason} ->
        Logger.error("Failed to read file #{file_path}: #{inspect(reason)}")
        {:error, {:file_read_error, reason}}
    end
  end

  @doc """
  Parse CSV content from a string.

  ## Examples

      iex> CSVParser.parse_string("A\\tB\\nC\\tD", delimiter: "\\t")
      {:ok, [["A", "B"], ["C", "D"]]}
  """
  @spec parse_string(String.t(), parse_opts()) :: parse_result()
  def parse_string(content, opts \\ []) do
    delimiter = Keyword.get(opts, :delimiter, "\t")
    has_headers = Keyword.get(opts, :headers, false)
    trim = Keyword.get(opts, :trim, true)

    lines =
      content
      |> String.split("\n", trim: true)
      |> Enum.reject(&empty_or_comment?/1)

    parse_lines(lines, delimiter, has_headers, trim)
  end

  @doc """
  Stream parse a large CSV file to avoid loading entire file into memory.

  Returns a stream of parsed rows.

  ## Examples

      iex> CSVParser.stream_file("large_file.csv", delimiter: "\\t", headers: true)
      ...> |> Stream.take(10)
      ...> |> Enum.to_list()
  """
  @spec stream_file(Path.t(), parse_opts()) :: Enumerable.t()
  def stream_file(file_path, opts \\ []) do
    delimiter = Keyword.get(opts, :delimiter, "\t")
    has_headers = Keyword.get(opts, :headers, false)
    skip_lines = Keyword.get(opts, :skip_lines, 0)
    trim = Keyword.get(opts, :trim, true)

    stream = File.stream!(file_path, [:utf8], :line)

    stream =
      if skip_lines > 0 do
        Stream.drop(stream, skip_lines)
      else
        stream
      end

    stream =
      stream
      |> Stream.map(&String.trim/1)
      |> Stream.reject(&empty_or_comment?/1)

    if has_headers do
      stream_with_headers(stream, delimiter, trim)
    else
      stream
      |> Stream.map(&parse_line(&1, delimiter, trim))
    end
  end

  # Private functions

  defp parse_lines([], _delimiter, _has_headers, _trim), do: {:ok, []}

  defp parse_lines(lines, delimiter, false = _has_headers, trim) do
    rows =
      lines
      |> Enum.reject(&empty_or_comment?/1)
      |> Enum.map(&parse_line(&1, delimiter, trim))

    {:ok, rows}
  end

  defp parse_lines([header_line | data_lines], delimiter, true = _has_headers, trim) do
    headers =
      header_line
      |> parse_line(delimiter, trim)

    rows =
      data_lines
      |> Enum.reject(&empty_or_comment?/1)
      |> Enum.map(fn line ->
        values = parse_line(line, delimiter, trim)
        headers |> Enum.zip(values) |> Map.new()
      end)

    {:ok, rows}
  end

  defp parse_line(line, delimiter, trim) do
    line
    |> String.split(delimiter)
    |> Enum.map(fn value ->
      if trim, do: String.trim(value), else: value
    end)
  end

  defp stream_with_headers(stream, delimiter, trim) do
    [header_line | _] = Enum.take(stream, 1)
    headers = parse_line(header_line, delimiter, trim)

    stream
    |> Stream.drop(1)
    |> Stream.map(fn line ->
      values = parse_line(line, delimiter, trim)
      headers |> Enum.zip(values) |> Map.new()
    end)
  end

  defp empty_or_comment?(""), do: true
  defp empty_or_comment?("#" <> _rest), do: true
  defp empty_or_comment?(_), do: false
end
