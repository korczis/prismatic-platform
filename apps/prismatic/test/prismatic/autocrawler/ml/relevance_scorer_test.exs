defmodule Prismatic.AutoCrawler.ML.RelevanceScorerTest do
  use ExUnit.Case, async: false

  alias Prismatic.AutoCrawler.ML.RelevanceScorer

  setup do
    {:ok, pid} = RelevanceScorer.start_link([])
    %{scorer: pid}
  end

  test "module loaded" do
    assert Code.ensure_loaded?(RelevanceScorer)
  end

  test "reports initial stats", %{scorer: scorer} do
    stats = RelevanceScorer.get_stats(scorer)
    assert stats.scores_computed == 0
    assert stats.cache_hits == 0
  end

  # Regression: the :score_batch handle_call used to swallow every failure via a
  # bare `rescue e ->`. process_scoring_batch/3 destructures each page_data entry
  # as `{feature_vector, _url}`, which raises FunctionClauseError for malformed
  # entries. The typed rescue must still catch that known failure mode and return
  # {:error, :scoring_failed} instead of crashing the GenServer.
  test "score_batch/3 returns {:error, :scoring_failed} for malformed page_data instead of crashing",
       %{scorer: scorer} do
    assert {:error, :scoring_failed} = RelevanceScorer.score_batch(scorer, [:not_a_tuple], %{})

    # GenServer must still be alive and usable after the rescued failure.
    assert Process.alive?(scorer)
    assert %{} = RelevanceScorer.get_stats(scorer)
  end
end
