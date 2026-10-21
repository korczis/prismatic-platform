defmodule Prismatic.AcceptEncodingAssertions do
  @moduledoc """
  Assertions on the `Accept-Encoding` a Req-based client sends (GitLab #2095).

  Req 0.6 decodes gzip always, `br` only with the optional `:brotli` package
  and `zstd` only with `:ezstd`; it has no deflate decoder. A request built
  with `compressed: true` and no `Accept-Encoding` of its own advertises
  exactly those codecs. A client that advertises more is invited to receive a
  body Req hands back still compressed.
  """

  import ExUnit.Assertions

  @optional_decoders [brotli: "br", ezstd: "zstd"]

  @doc "The content codings Req can decode in this VM."
  @spec decodable_codecs() :: [String.t()]
  def decodable_codecs do
    optional = for {lib, codec} <- @optional_decoders, Code.ensure_loaded?(lib), do: codec
    ["gzip" | optional]
  end

  @doc """
  The codings named in `accept-encoding` header values, lowercased and without
  quality parameters.

  ## Examples

      iex> Prismatic.AcceptEncodingAssertions.codecs(["GZIP;q=1.0, br"])
      ["gzip", "br"]
  """
  @spec codecs([String.t()]) :: [String.t()]
  def codecs(header_values) when is_list(header_values) do
    header_values
    |> Enum.flat_map(&String.split(&1, ","))
    |> Enum.map(&(&1 |> String.split(";") |> hd() |> String.trim() |> String.downcase()))
  end

  @doc "The codings a request (`Plug.Conn`) advertised."
  @spec advertised_codecs(Plug.Conn.t()) :: [String.t()]
  def advertised_codecs(%Plug.Conn{} = conn) do
    conn |> Plug.Conn.get_req_header("accept-encoding") |> codecs()
  end

  @doc """
  Asserts that `header_values` advertise gzip and nothing Req cannot decode.
  """
  @spec assert_only_decodable([String.t()]) :: true
  def assert_only_decodable(header_values) when is_list(header_values) do
    advertised = codecs(header_values)
    assert "gzip" in advertised, "advertised #{inspect(advertised)}"
    assert advertised -- decodable_codecs() == [], "advertised #{inspect(advertised)}"
  end
end
