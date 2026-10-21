defmodule PrismaticCrawler.ContentEncoding do
  @moduledoc """
  Refuses a `Finch.Response` whose body is still compressed (GitLab #2095).

  Every request of this app goes through Finch, and Finch decodes nothing: it
  hands back the body exactly as the server sent it. The clients advertise
  `Accept-Encoding: identity`, but a server or cache that compresses anyway
  still answers with gzip bytes, which the HTML parsers read as an empty page -
  "no records" for a page that was never read. `ensure_identity/1` turns such a
  response into a typed error before any parser sees it:

      {:error, {:undecoded_content_encoding, ["gzip"]}}

  This is a private copy of `PrismaticOsintSources.Http.ContentEncoding` on
  purpose: prismatic_crawler does not depend on prismatic_osint_sources, and
  adding that dependency for one function would invert the app layering (the
  same reasoning as `PrismaticCzechCourts.Clients.ReqClient`). The reason tuple
  is the same, so callers can match either.
  """

  @typedoc "Reason returned when a response body is still compressed."
  @type reason :: {:undecoded_content_encoding, [String.t()]}

  @doc """
  Returns `{:ok, response}` when `content-encoding` is absent or names only
  `identity`, otherwise `{:error, {:undecoded_content_encoding, codecs}}`.

  ## Examples

      iex> alias PrismaticCrawler.ContentEncoding
      iex> {:ok, _} = ContentEncoding.ensure_identity(%Finch.Response{status: 200, headers: []})
      iex> response = %Finch.Response{status: 200, headers: [{"content-encoding", "gzip"}]}
      iex> ContentEncoding.ensure_identity(response)
      {:error, {:undecoded_content_encoding, ["gzip"]}}
  """
  @spec ensure_identity(Finch.Response.t()) :: {:ok, Finch.Response.t()} | {:error, reason()}
  def ensure_identity(%Finch.Response{} = response) do
    case codecs(response) do
      [] -> {:ok, response}
      codecs -> {:error, {:undecoded_content_encoding, codecs}}
    end
  end

  @doc """
  Codecs named in the response's `content-encoding` headers, lowercased, with
  `identity` and empty entries removed. Header names compare case-insensitively.

  ## Examples

      iex> alias PrismaticCrawler.ContentEncoding
      iex> ContentEncoding.codecs(%Finch.Response{headers: [{"Content-Encoding", "Identity, BR"}]})
      ["br"]
  """
  @spec codecs(Finch.Response.t()) :: [String.t()]
  def codecs(%Finch.Response{headers: headers}) do
    for {name, value} <- headers,
        String.downcase(name) == "content-encoding",
        codec <- String.split(value, ","),
        codec = codec |> String.trim() |> String.downcase(),
        codec not in ["", "identity"],
        do: codec
  end
end
