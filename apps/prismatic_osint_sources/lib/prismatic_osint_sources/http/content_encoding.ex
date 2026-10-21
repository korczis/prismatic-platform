defmodule PrismaticOsintSources.Http.ContentEncoding do
  @moduledoc """
  Refuses a `Req.Response` or `Finch.Response` whose body is still compressed.

  Req decompresses a response only when the request passed `compressed: true`,
  and only for codecs it can decode at runtime: gzip always, `br` only with the
  optional `:brotli` library, `zstd` only with `:ezstd`. Req has no deflate
  decoder at all. For any other codec - or when `compressed: true` was not
  passed at all - Req leaves the body as compressed bytes and keeps the codec in
  the `content-encoding` header (Req 0.6.3 `Req.Steps.decompress_body/1`), and
  skips body decoding.

  A registry adapter that hands such a body to Floki gets an empty document and
  reports `{:ok, []}` - "no records" - for a page it never read. That is a
  silent false negative (#2095). `ensure_decoded/1` turns it into a typed
  error at the HTTP boundary, before parsing:

      {:error, {:undecoded_content_encoding, ["br"]}}

  Req deletes `content-encoding` once every codec has been decoded (or was
  `identity`), so an absent header is the success signal.

  Finch decodes nothing: it hands back the body exactly as the server sent it.
  A client that sends through `Finch.request` advertises `Accept-Encoding:
  identity`, but a server or cache that compresses anyway still produces gzip
  bytes. For a `Finch.Response` every codec other than `identity` is therefore
  undecoded, and `ensure_decoded/1` refuses it the same way.

  `PrismaticCzechCourts.Clients.ReqClient` carries a private copy of this check
  on purpose: prismatic_czech_courts does not depend on prismatic_osint_sources,
  and adding that dependency for one function would invert the app layering.
  """

  @typedoc "Reason returned when a response body was left compressed."
  @type reason :: {:undecoded_content_encoding, [String.t()]}

  @doc """
  Returns `{:ok, response}` when the body is decoded, or
  `{:error, {:undecoded_content_encoding, codecs}}` when `content-encoding`
  still names a codec other than `identity`.

  ## Examples

      iex> alias PrismaticOsintSources.Http.ContentEncoding
      iex> {:ok, _} = ContentEncoding.ensure_decoded(Req.Response.new(status: 200, body: "ok"))
      iex> response =
      ...>   Req.Response.new(status: 200, body: <<0, 1, 2>>)
      ...>   |> Req.Response.put_header("content-encoding", "x-unsupported")
      iex> ContentEncoding.ensure_decoded(response)
      {:error, {:undecoded_content_encoding, ["x-unsupported"]}}
  """
  @spec ensure_decoded(response) :: {:ok, response} | {:error, reason()}
        when response: Req.Response.t() | Finch.Response.t()
  def ensure_decoded(%struct{} = response) when struct in [Req.Response, Finch.Response] do
    case undecoded_codecs(response) do
      [] -> {:ok, response}
      codecs -> {:error, {:undecoded_content_encoding, codecs}}
    end
  end

  @doc """
  Codecs still named in the response's `content-encoding` header, lowercased,
  with `identity` and empty entries removed.

  ## Examples

      iex> alias PrismaticOsintSources.Http.ContentEncoding
      iex> Req.Response.new(status: 200)
      ...> |> Req.Response.put_header("content-encoding", "Identity, BR")
      ...> |> ContentEncoding.undecoded_codecs()
      ["br"]

      iex> alias PrismaticOsintSources.Http.ContentEncoding
      iex> response = %Finch.Response{status: 200, headers: [{"content-encoding", "gzip"}]}
      iex> ContentEncoding.undecoded_codecs(response)
      ["gzip"]
  """
  @spec undecoded_codecs(Req.Response.t() | Finch.Response.t()) :: [String.t()]
  def undecoded_codecs(%Req.Response{} = response) do
    response
    |> Req.Response.get_header("content-encoding")
    |> normalise_codecs()
  end

  # Finch keeps headers as a plain list; compare names case-insensitively.
  def undecoded_codecs(%Finch.Response{headers: headers}) do
    values = for {name, value} <- headers, String.downcase(name) == "content-encoding", do: value
    normalise_codecs(values)
  end

  defp normalise_codecs(values) do
    values
    |> Enum.flat_map(&String.split(&1, ","))
    |> Enum.map(&(&1 |> String.trim() |> String.downcase()))
    |> Enum.reject(&(&1 in ["", "identity"]))
  end
end
