defmodule Prismatic.AcceptEncodingTest do
  @moduledoc """
  No HTTP client in this app may advertise a content coding the runtime cannot
  decode (GitLab #2095). A body in such a coding comes back still compressed,
  parses as an empty page, and reads as "no records".

  - Req decodes gzip; `br` only with the optional `:brotli` package and `zstd`
    only with `:ezstd`. It has no deflate decoder: Req removed its deflate
    support ("which was broken", Req CHANGELOG), and neither the locked 0.6.3
    nor 0.5.17 has a deflate clause in `Req.Steps.decompress_body/1`.
  - Finch decodes nothing: it returns the body exactly as the server sent it.
    A file that sends requests through `Finch.request` may only advertise
    `identity`, and must refuse a response whose `content-encoding` names
    anything else (`PrismaticOsintSources.Http.ContentEncoding.ensure_decoded/1`),
    because a server or cache can compress regardless of the request.

  The scan reads string-literal headers (`{"Accept-Encoding", "..."}` and
  `"Accept-Encoding" => "..."`) in `lib/`; it does not see headers built at
  runtime. The same scan guards `prismatic_osint_sources` and
  `prismatic_czech_courts`.
  """
  use ExUnit.Case, async: true

  @lib Path.expand("../../lib", __DIR__)
  @header ~r/accept-encoding"\s*(?:,|=>)\s*"([^"]*)"/i

  test "the scan sees the clients that send accept-encoding" do
    assert Enum.any?(advertised(), fn {file, _value, _finch?} ->
             file == "prismatic/autocrawler/fetch_worker.ex"
           end)
  end

  test "no client advertises brotli unless the decoder is available" do
    unless Code.ensure_loaded?(:brotli) do
      offenders = for {file, value, _} <- advertised(), "br" in tokens(value), do: {file, value}
      assert offenders == []
    end
  end

  test "no client advertises deflate, which Req cannot decode" do
    offenders =
      for {file, value, _} <- advertised(), "deflate" in tokens(value), do: {file, value}

    assert offenders == []
  end

  test "a client that sends through Finch advertises only identity" do
    offenders =
      for {file, value, true} <- advertised(), tokens(value) != ["identity"], do: {file, value}

    assert offenders == []
  end

  test "a client that sends through Finch checks the response's content-encoding" do
    offenders =
      for {file, _value, true} <- advertised(),
          not String.contains?(
            File.read!(Path.join(@lib, file)),
            "ContentEncoding.ensure_decoded"
          ),
          uniq: true,
          do: file

    assert offenders == []
  end

  defp advertised do
    for file <- Path.wildcard(Path.join(@lib, "**/*.ex")),
        source <- [File.read!(file)],
        [_, value] <- Regex.scan(@header, source),
        do: {Path.relative_to(file, @lib), value, String.contains?(source, "Finch.request")}
  end

  defp tokens(value) do
    value
    |> String.split(",")
    |> Enum.map(&(&1 |> String.split(";") |> hd() |> String.trim() |> String.downcase()))
  end
end
