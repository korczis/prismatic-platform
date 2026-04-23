defmodule Mix.Tasks.Blog.StatsTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Blog.Stats

  describe "compute_stats/1" do
    test "categorizes articles by length bucket" do
      articles = [
        sample(content: String.duplicate("x", 500)),
        sample(content: String.duplicate("x", 3_000)),
        sample(content: String.duplicate("x", 8_000)),
        sample(content: String.duplicate("x", 20_000))
      ]

      stats = Stats.compute_stats(articles)

      assert stats.length_buckets.stub == 1
      assert stats.length_buckets.short == 1
      assert stats.length_buckets.medium == 1
      assert stats.length_buckets.long == 1
      assert stats.total == 4
    end

    test "handles empty article list without crashing" do
      stats = Stats.compute_stats([])
      assert stats.total == 0
      assert stats.length_buckets == %{stub: 0, short: 0, medium: 0, long: 0}
      assert stats.length_min == 0
      assert stats.length_max == 0
    end

    test "aggregates tags and categories" do
      articles = [
        sample(tags: ["elixir", "otp"], category: :engineering),
        sample(tags: ["elixir"], category: :engineering),
        sample(tags: ["security"], category: :security)
      ]

      stats = Stats.compute_stats(articles)
      top = Map.new(stats.top_tags)

      assert top["elixir"] == 2
      assert top["otp"] == 1
      assert stats.categories["engineering"] == 2
      assert stats.categories["security"] == 1
    end
  end

  defp sample(overrides) do
    Enum.into(overrides, %{
      slug: "test",
      title: "Test",
      subtitle: "",
      author: "",
      published_at: ~D[2026-01-01],
      category: :engineering,
      tags: [],
      reading_time_min: 5,
      summary: "",
      content: "",
      cover_image: nil,
      image_alt: nil,
      featured: false,
      word_count: nil,
      quality_score: nil,
      related_glossary: [],
      related_articles: [],
      related_academy: [],
      related_labs: []
    })
  end
end
