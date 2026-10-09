defmodule PrismaticOsintSources.AcceptEncodingTest do
  @moduledoc """
  Req only decodes the encodings it has a decoder for. Brotli needs the optional `:brotli`
  package; without it a `br` response stays compressed and parses as an empty result, which
  reads as "no records". No client in this app may advertise an encoding it cannot decode.
  """
  use ExUnit.Case, async: true

  @lib Path.expand("../../lib", __DIR__)
  @header ~r/accept-encoding"\s*(?:,|=>)\s*"([^"]*)"/i

  test "the scan sees the clients that send accept-encoding" do
    assert advertised() != []
  end

  test "no client advertises brotli unless the decoder is available" do
    unless Code.ensure_loaded?(:brotli) do
      offenders = for {file, value} <- advertised(), "br" in tokens(value), do: {file, value}
      assert offenders == []
    end
  end

  defp advertised do
    for file <- Path.wildcard(Path.join(@lib, "**/*.ex")),
        [_, value] <- Regex.scan(@header, File.read!(file)),
        do: {Path.relative_to(file, @lib), value}
  end

  defp tokens(value) do
    value |> String.split(",") |> Enum.map(&(&1 |> String.split(";") |> hd() |> String.trim()))
  end
end
