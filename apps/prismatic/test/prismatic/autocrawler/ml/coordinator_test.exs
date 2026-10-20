defmodule Prismatic.AutoCrawler.ML.CoordinatorTest do
  @moduledoc """
  The ML coordinator's embedding cache, model state, Czech text processing and
  health check.

  REGRESSION (#2110): `health_check/1` decided the embedding cache was healthy
  with `:ets.info(cache, :size) >= 0`. For a missing table that is
  `:undefined >= 0`, and atoms sort above every number in Erlang term order,
  so a coordinator without its cache reported `:ok`.
  """

  use ExUnit.Case, async: true

  alias Prismatic.AutoCrawler.ML.Coordinator

  setup do
    name = :"ml_coordinator_test_#{System.unique_integer([:positive])}"
    pid = start_supervised!({Coordinator, name: name, config: %{metrics_interval: 0}})
    {:ok, pid: pid}
  end

  describe "health_check/1" do
    test "a coordinator with its embedding cache is healthy", %{pid: pid} do
      assert Coordinator.health_check(pid) == :ok
    end

    test "a missing embedding cache is reported unhealthy", %{pid: pid} do
      gone = :ets.new(:ml_coordinator_test_gone, [:set, :public])
      :ets.delete(gone)

      :sys.replace_state(pid, &%{&1 | embedding_cache: gone})

      assert Coordinator.health_check(pid) == {:error, :unhealthy}
    end
  end

  describe "embeddings" do
    test "get_embedding/2 caches one embedding per text", %{pid: pid} do
      assert {:ok, first} = Coordinator.get_embedding(pid, "Praha")
      assert {:ok, ^first} = Coordinator.get_embedding(pid, "Praha")

      assert {:ok, %{embedding_cache: %{size: 1}}} = Coordinator.get_metrics(pid)
    end

    test "get_embeddings_batch/2 answers one embedding per text", %{pid: pid} do
      assert {:ok, [a, b]} = Coordinator.get_embeddings_batch(pid, ["Brno", "Ostrava"])
      assert a != b
    end

    test "clear_embedding_cache/1 empties the cache", %{pid: pid} do
      {:ok, _} = Coordinator.get_embedding(pid, "Plzeň")
      :ok = Coordinator.clear_embedding_cache(pid)

      # clear_embedding_cache/1 is a cast; the call below is handled after it.
      assert {:ok, %{embedding_cache: %{size: 0}}} = Coordinator.get_metrics(pid)
    end
  end

  describe "models" do
    test "get_model_state/2 knows the page classifier and not an unknown model",
         %{pid: pid} do
      assert {:ok, %{version: version}} = Coordinator.get_model_state(pid, :page_classifier)
      assert version != nil
      assert {:error, :not_found} = Coordinator.get_model_state(pid, :no_such_model)
    end

    test "update_model_params/3 bumps the model version", %{pid: pid} do
      {:ok, before} = Coordinator.get_model_state(pid, :page_classifier)

      assert :ok = Coordinator.update_model_params(pid, :page_classifier, %{threshold: 0.5})

      {:ok, after_update} = Coordinator.get_model_state(pid, :page_classifier)
      assert after_update.params == %{threshold: 0.5}
      assert after_update.version != before.version

      assert {:error, :model_not_found} =
               Coordinator.update_model_params(pid, :no_such_model, %{})
    end
  end

  describe "process_czech_text/2" do
    test "drops stopwords and keeps the original text", %{pid: pid} do
      assert {:ok, %{original: "Firma je v Praze", tokens: tokens}} =
               Coordinator.process_czech_text(pid, "Firma je v Praze")

      refute "je" in tokens
    end
  end
end
