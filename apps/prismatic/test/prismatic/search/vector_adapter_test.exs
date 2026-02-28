defmodule Prismatic.Search.VectorAdapterTest do
  use ExUnit.Case, async: false

  alias Prismatic.Search.VectorAdapter
  alias Prismatic.Storage.Meilisearch.Adapter, as: MeiliAdapter

  @moduletag :integration

  @test_index "vector_adapter_test_#{:rand.uniform(1_000_000)}"

  setup do
    # Create test index
    settings = %{
      primaryKey: "id",
      searchableAttributes: ["content", "description"],
      filterableAttributes: ["category", "priority"],
      sortableAttributes: ["created_at"]
    }

    case MeiliAdapter.create_index(@test_index, settings) do
      {:ok, _} -> :ok
      # Index might already exist
      {:error, _} -> :ok
    end

    # Wait for index to be ready
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      1000 -> :ok
    end

    on_exit(fn ->
      MeiliAdapter.delete_index(@test_index)
    end)

    {:ok, index_name: @test_index}
  end

  describe "vector_search/3" do
    test "performs vector similarity search with embeddings", %{index_name: index_name} do
      # Index documents with embeddings
      docs = [
        %{
          id: "doc1",
          content: "Machine learning and artificial intelligence",
          embedding: [0.1, 0.2, 0.3, 0.4, 0.5]
        },
        %{
          id: "doc2",
          content: "Deep learning neural networks",
          # Similar to doc1
          embedding: [0.15, 0.25, 0.35, 0.45, 0.55]
        },
        %{
          id: "doc3",
          content: "Cooking recipes and food",
          # Very different
          embedding: [0.9, 0.8, 0.7, 0.6, 0.5]
        }
      ]

      {:ok, _} = MeiliAdapter.add_documents(index_name, docs)
      # Wait for indexing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      # Query with embedding similar to doc1
      query_embedding = [0.12, 0.22, 0.32, 0.42, 0.52]

      {:ok, results} = VectorAdapter.vector_search(index_name, query_embedding, limit: 3)

      assert length(results) <= 3
      assert Enum.all?(results, &Map.has_key?(&1, :score))
      assert Enum.all?(results, &Map.has_key?(&1, :document))

      # Results should be sorted by similarity (highest first)
      scores = Enum.map(results, & &1.score)
      assert scores == Enum.sort(scores, :desc)
    end

    test "filters candidates with Meilisearch filter", %{index_name: index_name} do
      docs = [
        %{
          id: "doc1",
          content: "AI research",
          category: "tech",
          embedding: [0.1, 0.2, 0.3]
        },
        %{
          id: "doc2",
          content: "AI cooking",
          category: "food",
          embedding: [0.15, 0.25, 0.35]
        }
      ]

      {:ok, _} = MeiliAdapter.add_documents(index_name, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      query_embedding = [0.12, 0.22, 0.32]

      {:ok, results} =
        VectorAdapter.vector_search(
          index_name,
          query_embedding,
          filter: "category = 'tech'",
          limit: 10
        )

      assert Enum.all?(results, fn result ->
               Map.get(result.document, "category") == "tech"
             end)
    end

    test "respects threshold parameter", %{index_name: index_name} do
      docs = [
        %{id: "doc1", content: "test", embedding: [0.1, 0.2, 0.3]},
        %{id: "doc2", content: "test", embedding: [0.9, 0.8, 0.7]}
      ]

      {:ok, _} = MeiliAdapter.add_documents(index_name, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      query_embedding = [0.15, 0.25, 0.35]

      {:ok, results} =
        VectorAdapter.vector_search(
          index_name,
          query_embedding,
          threshold: 0.8,
          limit: 10
        )

      # Only high-similarity results should be returned
      assert Enum.all?(results, &(&1.score >= 0.8))
    end

    test "supports different similarity metrics", %{index_name: index_name} do
      docs = [
        %{id: "doc1", content: "test", embedding: [1.0, 0.0, 0.0]},
        %{id: "doc2", content: "test", embedding: [0.0, 1.0, 0.0]}
      ]

      {:ok, _} = MeiliAdapter.add_documents(index_name, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      query_embedding = [1.0, 0.0, 0.0]

      # Test cosine similarity
      {:ok, cosine_results} =
        VectorAdapter.vector_search(
          index_name,
          query_embedding,
          similarity: :cosine,
          limit: 2
        )

      # Test euclidean distance
      {:ok, euclidean_results} =
        VectorAdapter.vector_search(
          index_name,
          query_embedding,
          similarity: :euclidean,
          limit: 2
        )

      # Test dot product
      {:ok, dot_results} =
        VectorAdapter.vector_search(
          index_name,
          query_embedding,
          similarity: :dot_product,
          limit: 2
        )

      assert length(cosine_results) == 2
      assert length(euclidean_results) == 2
      assert length(dot_results) == 2

      # Scores should be different for different metrics
      refute cosine_results == euclidean_results
    end

    test "handles empty index gracefully", %{index_name: index_name} do
      query_embedding = [0.1, 0.2, 0.3]

      {:ok, results} = VectorAdapter.vector_search(index_name, query_embedding)

      assert results == []
    end

    test "handles documents without embeddings", %{index_name: index_name} do
      docs = [
        %{id: "doc1", content: "has embedding", embedding: [0.1, 0.2, 0.3]},
        # Missing embedding
        %{id: "doc2", content: "no embedding"}
      ]

      {:ok, _} = MeiliAdapter.add_documents(index_name, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      query_embedding = [0.15, 0.25, 0.35]

      {:ok, results} = VectorAdapter.vector_search(index_name, query_embedding)

      # Should only return documents with embeddings
      assert Enum.all?(results, fn result ->
               Map.has_key?(result.document, "embedding")
             end)
    end
  end

  describe "hybrid_search/4" do
    test "combines text and vector search", %{index_name: index_name} do
      docs = [
        %{
          id: "doc1",
          content: "machine learning algorithms",
          embedding: [0.1, 0.2, 0.3]
        },
        %{
          id: "doc2",
          content: "deep learning networks",
          embedding: [0.15, 0.25, 0.35]
        },
        %{
          id: "doc3",
          content: "cooking recipes",
          embedding: [0.9, 0.8, 0.7]
        }
      ]

      {:ok, _} = MeiliAdapter.add_documents(index_name, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      query_embedding = [0.12, 0.22, 0.32]

      {:ok, results} =
        VectorAdapter.hybrid_search(
          index_name,
          "machine learning",
          query_embedding,
          limit: 3,
          text_weight: 0.5,
          vector_weight: 0.5
        )

      assert length(results) <= 3
      assert Enum.all?(results, &Map.has_key?(&1, :score))

      # doc1 should rank high (matches both text and vector)
      top_result = hd(results)
      assert Map.get(top_result.document, "id") == "doc1"
    end

    test "adjusts scores based on weights", %{index_name: index_name} do
      docs = [
        %{
          id: "doc1",
          content: "exact match text",
          embedding: [0.5, 0.5, 0.5]
        },
        %{
          id: "doc2",
          content: "different text",
          # Very similar to query
          embedding: [0.1, 0.1, 0.1]
        }
      ]

      {:ok, _} = MeiliAdapter.add_documents(index_name, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      query_embedding = [0.12, 0.12, 0.12]

      # High text weight - doc1 should win
      {:ok, text_weighted} =
        VectorAdapter.hybrid_search(
          index_name,
          "exact match",
          query_embedding,
          text_weight: 0.9,
          vector_weight: 0.1
        )

      # High vector weight - doc2 should win
      {:ok, vector_weighted} =
        VectorAdapter.hybrid_search(
          index_name,
          "exact match",
          query_embedding,
          text_weight: 0.1,
          vector_weight: 0.9
        )

      # Rankings should be different
      refute hd(text_weighted).id == hd(vector_weighted).id
    end
  end

  describe "find_similar/3" do
    test "finds similar documents by reference embedding", %{index_name: index_name} do
      docs = [
        %{id: "doc1", content: "reference", embedding: [0.1, 0.2, 0.3]},
        %{id: "doc2", content: "similar", embedding: [0.15, 0.25, 0.35]},
        %{id: "doc3", content: "different", embedding: [0.9, 0.8, 0.7]}
      ]

      {:ok, _} = MeiliAdapter.add_documents(index_name, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      reference_embedding = [0.1, 0.2, 0.3]

      {:ok, similar} =
        VectorAdapter.find_similar(
          index_name,
          reference_embedding,
          limit: 2
        )

      assert length(similar) <= 2
      # Most similar should be doc2
      assert hd(similar).document["id"] in ["doc1", "doc2"]
    end

    test "excludes specified document IDs", %{index_name: index_name} do
      docs = [
        %{id: "doc1", content: "test", embedding: [0.1, 0.2, 0.3]},
        %{id: "doc2", content: "test", embedding: [0.15, 0.25, 0.35]},
        %{id: "doc3", content: "test", embedding: [0.2, 0.3, 0.4]}
      ]

      {:ok, _} = MeiliAdapter.add_documents(index_name, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      reference_embedding = [0.1, 0.2, 0.3]

      {:ok, similar} =
        VectorAdapter.find_similar(
          index_name,
          reference_embedding,
          exclude_ids: ["doc1"],
          limit: 10
        )

      # doc1 should not be in results
      refute Enum.any?(similar, &(&1.id == "doc1"))
    end
  end

  describe "similarity calculations" do
    test "cosine similarity is correct" do
      # Identical vectors
      vec_a = [1.0, 0.0, 0.0]
      vec_b = [1.0, 0.0, 0.0]

      docs = [%{id: "doc1", embedding: vec_b}]
      {:ok, _} = MeiliAdapter.add_documents(@test_index, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      {:ok, [result]} = VectorAdapter.vector_search(@test_index, vec_a, similarity: :cosine)

      # Cosine of identical vectors should be 1.0
      assert_in_delta result.score, 1.0, 0.01
    end

    test "orthogonal vectors have zero cosine similarity" do
      vec_a = [1.0, 0.0, 0.0]
      # Orthogonal
      vec_b = [0.0, 1.0, 0.0]

      docs = [%{id: "doc1", embedding: vec_b}]
      {:ok, _} = MeiliAdapter.add_documents(@test_index, docs)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      {:ok, [result]} = VectorAdapter.vector_search(@test_index, vec_a, similarity: :cosine)

      # Cosine of orthogonal vectors should be ~0
      assert_in_delta result.score, 0.0, 0.01
    end
  end

  describe "performance and scalability" do
    @tag timeout: 60_000
    test "handles large candidate sets efficiently", %{index_name: index_name} do
      # Index 1000 documents
      docs =
        for i <- 1..1000 do
          %{
            id: "doc#{i}",
            content: "document #{i}",
            embedding: Enum.map(1..384, fn _ -> :rand.uniform() end)
          }
        end

      # Batch insert
      docs
      |> Enum.chunk_every(100)
      |> Enum.each(fn batch ->
        {:ok, _} = MeiliAdapter.add_documents(index_name, batch)
      end)

      # Wait for indexing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      query_embedding = Enum.map(1..384, fn _ -> :rand.uniform() end)

      {time_us, {:ok, results}} =
        :timer.tc(fn ->
          VectorAdapter.vector_search(index_name, query_embedding, limit: 10)
        end)

      time_ms = time_us / 1000

      assert length(results) == 10
      # Should complete in reasonable time (< 1 second)
      assert time_ms < 1000, "Search took #{time_ms}ms, expected < 1000ms"
    end
  end

  describe "error handling" do
    test "handles invalid index name gracefully" do
      query_embedding = [0.1, 0.2, 0.3]

      assert {:error, _} = VectorAdapter.vector_search("nonexistent_index", query_embedding)
    end

    test "handles malformed embeddings" do
      {:ok, _} =
        MeiliAdapter.add_documents(@test_index, [
          %{id: "doc1", embedding: "not_a_list"}
        ])

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      query_embedding = [0.1, 0.2, 0.3]

      # Should not crash, just return empty or skip malformed docs
      assert {:ok, _results} = VectorAdapter.vector_search(@test_index, query_embedding)
    end
  end
end
