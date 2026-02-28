defmodule PrismaticCrawlerCore.CrawlerBehaviourTest do
  use ExUnit.Case, async: true

  alias PrismaticCrawlerCore.CrawlerBehaviour

  # Test implementation of crawler behaviour
  defmodule TestCrawler do
    @behaviour CrawlerBehaviour

    @impl true
    def crawl(target, opts \\ %{}) do
      {:ok,
       %{
         status: :ok,
         artifacts: [
           %{
             type: :html_content,
             data: %{url: target, body: "test content"},
             source_url: target,
             confidence: 1.0,
             timestamp: DateTime.utc_now()
           }
         ],
         metadata: %{test: true},
         duration_ms: Map.get(opts, :duration_ms, 100),
         timestamp: DateTime.utc_now()
       }}
    end

    @impl true
    def health_check, do: :ok

    @impl true
    def rate_limit_status do
      %{
        limit: 100,
        remaining: 50,
        reset_at: DateTime.utc_now() |> DateTime.add(3600, :second)
      }
    end

    @impl true
    def supported_protocols, do: ["http", "https"]

    @impl true
    def name, do: :test_crawler
  end

  describe "CrawlerBehaviour implementation" do
    test "crawl/2 returns valid result" do
      assert {:ok, result} = TestCrawler.crawl("https://example.com")
      assert result.status == :ok
      assert is_list(result.artifacts)
      assert length(result.artifacts) == 1
      assert is_map(result.metadata)
      assert is_integer(result.duration_ms)
      assert %DateTime{} = result.timestamp
    end

    test "crawl/2 produces valid artifacts" do
      {:ok, result} = TestCrawler.crawl("https://example.com")
      [artifact] = result.artifacts

      assert artifact.type == :html_content
      assert is_map(artifact.data)
      assert is_binary(artifact.source_url)
      assert is_float(artifact.confidence)
      assert artifact.confidence >= 0.0 and artifact.confidence <= 1.0
      assert %DateTime{} = artifact.timestamp
    end

    test "health_check/0 returns ok" do
      assert :ok = TestCrawler.health_check()
    end

    test "rate_limit_status/0 returns valid status" do
      status = TestCrawler.rate_limit_status()

      assert is_integer(status.limit)
      assert is_integer(status.remaining)
      assert %DateTime{} = status.reset_at
      assert status.limit > 0
      assert status.remaining >= 0
    end

    test "supported_protocols/0 returns list of protocols" do
      protocols = TestCrawler.supported_protocols()

      assert is_list(protocols)
      assert Enum.all?(protocols, &is_binary/1)
    end

    test "name/0 returns crawler identifier" do
      assert :test_crawler = TestCrawler.name()
    end
  end

  describe "artifact types" do
    test "all artifact types are atoms" do
      types = [
        :html_content,
        :json_data,
        :xml_data,
        :social_profile,
        :business_record,
        :legal_document,
        :osint_finding,
        :metadata,
        :link
      ]

      assert Enum.all?(types, &is_atom/1)
    end
  end
end
