defmodule Prismatic.Util.CSV do
  @moduledoc """
  CSV parsing and generation utilities using NimbleCSV.

  Provides a thin wrapper around NimbleCSV for parsing and dumping CSV data.
  """

  NimbleCSV.define(CSVParser, separator: ",", escape: "\"")

  @doc """
  Dump rows to CSV iodata.

  ## Examples

      iex> rows = [["name", "age"], ["Alice", "30"], ["Bob", "25"]]
      iex> csv = Prismatic.Util.CSV.dump!(rows)
      iex> is_binary(csv) or is_list(csv)
      true

  """
  @spec dump!(Enumerable.t()) :: iodata()
  def dump!(rows) do
    rows
    |> Enum.to_list()
    |> CSVParser.dump_to_iodata()
  end

  @doc """
  Load CSV from iodata into list of rows.

  ## Examples

      iex> csv = "name,age\\nAlice,30\\nBob,25\\n"
      iex> rows = Prismatic.Util.CSV.load!(csv)
      iex> is_list(rows)
      true

      iex> csv = "name,age\\nAlice,30\\n"
      iex> [header | _rest] = Prismatic.Util.CSV.load!(csv)
      iex> header
      ["name", "age"]

  """
  @spec load!(iodata()) :: list(list(String.t()))
  def load!(io) when is_binary(io) or is_list(io) do
    io
    |> IO.iodata_to_binary()
    |> CSVParser.parse_string(skip_headers: false)
  end

  @doc """
  Load CSV from iodata into list of maps using first row as headers.

  ## Examples

      iex> csv = "name,age\\nAlice,30\\nBob,25\\n"
      iex> maps = Prismatic.Util.CSV.load_as_maps!(csv)
      iex> is_list(maps)
      true

      iex> csv = "name,age\\nAlice,30\\n"
      iex> [first | _] = Prismatic.Util.CSV.load_as_maps!(csv)
      iex> first["name"]
      "Alice"

  """
  @spec load_as_maps!(iodata()) :: list(map())
  def load_as_maps!(io) when is_binary(io) or is_list(io) do
    [headers | rows] =
      io
      |> IO.iodata_to_binary()
      |> CSVParser.parse_string(skip_headers: false)

    Enum.map(rows, fn row ->
      headers
      |> Enum.zip(row)
      |> Map.new()
    end)
  end

  @doc """
  Dump maps to CSV iodata with headers.

  ## Examples

      iex> maps = [%{"name" => "Alice", "age" => "30"}, %{"name" => "Bob", "age" => "25"}]
      iex> csv = Prismatic.Util.CSV.dump_maps!(maps, ["name", "age"])
      iex> is_binary(csv) or is_list(csv)
      true

  """
  @spec dump_maps!(list(map()), list(String.t())) :: iodata()
  def dump_maps!(maps, headers) when is_list(maps) and is_list(headers) do
    rows =
      Enum.map(maps, fn map ->
        Enum.map(headers, fn header ->
          Map.get(map, header, "") |> to_string()
        end)
      end)

    [headers | rows]
    |> CSVParser.dump_to_iodata()
  end
end
