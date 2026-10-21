defmodule PrismaticCrawler.AcceptEncodingTest do
  @moduledoc """
  Every request of this app goes through Finch (`PrismaticCrawler.HttpClient`,
  `PrismaticCrawler.Pipeline.Fetch`), and Finch decodes nothing: it returns the
  body exactly as the server sent it. Advertising `gzip, deflate` invited a
  compressed answer that the parsers read as an empty page, i.e. "no records"
  (GitLab #2095). So the only coding a client here may advertise is `identity`,
  and a file that calls `Finch.request` must refuse a response that is
  compressed anyway (`PrismaticCrawler.ContentEncoding.ensure_identity/1`).

  The scan reads string-literal headers (`{"Accept-Encoding", "..."}` and
  `"Accept-Encoding" => "..."`) in `lib/`; it does not see headers built at
  runtime. A client that adds a decoder must change this test with it.
  """
  use ExUnit.Case, async: true

  @lib Path.expand("../../lib", __DIR__)
  @header ~r/accept-encoding"\s*(?:,|=>)\s*"([^"]*)"/i

  test "the scan sees the clients that send accept-encoding" do
    files = for {file, _value} <- advertised(), uniq: true, do: file

    assert "prismatic_crawler/http_client.ex" in files
    assert "prismatic_crawler/pipeline/fetch.ex" in files
  end

  test "no client advertises a coding Finch would hand back still compressed" do
    offenders = for {file, value} <- advertised(), tokens(value) != ["identity"], do: {file, value}
    assert offenders == []
  end

  test "a client that sends through Finch refuses a compressed response" do
    offenders =
      for {file, _value} <- advertised(),
          source = File.read!(Path.join(@lib, file)),
          String.contains?(source, "Finch.request"),
          not String.contains?(source, "ContentEncoding.ensure_identity"),
          uniq: true,
          do: file

    assert offenders == []
  end

  defp advertised do
    for file <- Path.wildcard(Path.join(@lib, "**/*.ex")),
        [_, value] <- Regex.scan(@header, File.read!(file)),
        do: {Path.relative_to(file, @lib), value}
  end

  defp tokens(value) do
    value
    |> String.split(",")
    |> Enum.map(&(&1 |> String.split(";") |> hd() |> String.trim() |> String.downcase()))
  end
end
