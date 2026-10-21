defmodule PrismaticCrawler.PodnikatelCrawlerTest do
  @moduledoc """
  `PrismaticCrawler.PodnikatelCrawler` fetches podnikatel.cz through
  `PrismaticCrawler.HttpClient`, i.e. Finch, which decodes nothing (GitLab
  #2095). Its request headers advertised `gzip, deflate`, which invited a
  compressed page that the parser read as no companies.

  The headers are private and the base URL is fixed, so this reads the
  compiled module's source: the only Accept-Encoding it may send is
  `identity`, and its requests go through `HttpClient.get`, which refuses a
  2xx body that is still compressed (see `http_client_test.exs`).
  """
  use ExUnit.Case, async: true

  alias PrismaticCrawler.PodnikatelCrawler

  @header ~r/"accept-encoding"\s*,\s*"([^"]*)"/i

  setup_all do
    source = PodnikatelCrawler.module_info(:compile)[:source] |> to_string() |> File.read!()
    %{source: source}
  end

  test "advertises only identity", %{source: source} do
    values = for [_, value] <- Regex.scan(@header, source), do: value

    assert values != [], "positive control: the scan must see the crawler's header"
    assert Enum.uniq(values) == ["identity"]
  end

  test "sends every request through HttpClient.get", %{source: source} do
    assert source =~ "HttpClient.get("
    refute source =~ "Finch.request"
    refute source =~ "Req."
  end
end
