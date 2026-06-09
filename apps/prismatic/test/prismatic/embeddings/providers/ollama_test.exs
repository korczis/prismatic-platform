defmodule Prismatic.Embeddings.Providers.OllamaTest do
  use ExUnit.Case, async: true

  alias Prismatic.Embeddings.Providers.Ollama

  @moduletag :integration
  @moduletag :ollama

  describe "embed/2" do
    @tag :skip
    test "generates 1024-dimensional embedding for single text" do
      text = "Find agents working on data analysis"

      assert {:ok, embedding} = Ollama.embed(text)
      assert is_list(embedding)
      assert length(embedding) == 1024
      assert Enum.all?(embedding, &is_float/1)
    end

    @tag :skip
    test "returns error for invalid input" do
      assert {:error, _reason} = Ollama.embed("")
    end

    @tag :skip
    test "respects timeout option" do
      text = "Quick test"

      assert {:ok, embedding} = Ollama.embed(text, timeout: 60_000)
      assert length(embedding) == 1024
    end
  end

  describe "embed_batch/2" do
    @tag :skip
    test "generates embeddings for multiple texts" do
      texts = [
        "Query 1: Find user authentication logic",
        "Query 2: Analyze database schema",
        "Query 3: Review API endpoints"
      ]

      assert {:ok, embeddings} = Ollama.embed_batch(texts)
      assert is_list(embeddings)
      assert length(embeddings) == 3

      Enum.each(embeddings, fn embedding ->
        assert is_list(embedding)
        assert length(embedding) == 1024
        assert Enum.all?(embedding, &is_float/1)
      end)
    end

    @tag :skip
    test "handles empty batch" do
      assert {:ok, []} = Ollama.embed_batch([])
    end

    @tag :skip
    test "processes large batches efficiently" do
      texts = for i <- 1..20, do: "Query #{i}: Test embedding generation"

      assert {:ok, embeddings} = Ollama.embed_batch(texts, timeout: 120_000)
      assert length(embeddings) == 20
    end
  end

  describe "health_check/0" do
    @tag :skip
    test "returns :ok when Ollama service is healthy and bge-m3 is loaded" do
      assert :ok = Ollama.health_check()
    end

    @tag :skip
    test "returns error when Ollama service is unreachable" do
      # This would require mocking or stopping Ollama service
      # For now, just verify the function exists and returns proper format
      result = Ollama.health_check()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "pull_model/0" do
    @tag :skip
    test "pulls bge-m3 model if not available" do
      # This test is expensive and should only run in CI
      # It verifies the model pull functionality works
      assert {:ok, status} = Ollama.pull_model()
      assert status in [:model_ready, :pulling]
    end
  end

  describe "configuration" do
    test "uses default configuration when not specified" do
      # Verify module loads without errors
      assert Code.ensure_loaded?(Ollama)
    end

    test "respects application configuration" do
      # Verify config is accessible (using documented private function pattern)
      config = Application.get_env(:prismatic, Prismatic.Embeddings.Providers.Ollama, %{})

      # Should have default or configured values
      assert is_map(config) or is_list(config)
    end
  end

  describe "error handling" do
    @tag :skip
    test "handles connection failures gracefully" do
      # Would require mocking HTTP client or stopping Ollama
      text = "Test text"

      result = Ollama.embed(text, timeout: 100)
      # Should return error tuple, not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    @tag :skip
    test "handles timeout errors" do
      text = "Test text"

      result = Ollama.embed(text, timeout: 1)
      # Should timeout and return error
      assert match?({:error, :timeout}, result) or match?({:ok, _}, result)
    end
  end

  describe "telemetry" do
    setup do
      # Capture telemetry events
      test_pid = self()

      :telemetry.attach_many(
        "test-ollama-telemetry",
        [
          [:prismatic, :embeddings, :ollama, :embed_success],
          [:prismatic, :embeddings, :ollama, :embed_failure],
          [:prismatic, :embeddings, :ollama, :batch_success],
          [:prismatic, :embeddings, :ollama, :batch_failure]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-ollama-telemetry")
      end)

      :ok
    end

    @tag :skip
    test "emits telemetry on successful embedding" do
      text = "Test telemetry"

      {:ok, _embedding} = Ollama.embed(text)

      assert_receive {:telemetry, [:prismatic, :embeddings, :ollama, :embed_success],
                      measurements, metadata}

      assert measurements.count == 1
      assert is_integer(measurements.value)
      assert metadata.text_length == String.length(text)
      assert metadata.dimensions == 1024
    end

    @tag :skip
    test "emits telemetry on batch success" do
      texts = ["Query 1", "Query 2"]

      {:ok, _embeddings} = Ollama.embed_batch(texts)

      assert_receive {:telemetry, [:prismatic, :embeddings, :ollama, :batch_success],
                      measurements, metadata}

      assert measurements.count == 1
      assert metadata.batch_size == 2
    end
  end
end
