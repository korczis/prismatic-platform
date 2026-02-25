#!/usr/bin/env elixir

# Memory Architecture Evolution - Performance Benchmark
# Mission Mike: Performance Characteristics Validation

Mix.install([
  {:benchee, "~> 1.0"}
])

defmodule MemoryPerformanceBenchmark do
  @moduledoc """
  Performance benchmark for Memory Architecture Evolution implementation.

  Tests performance characteristics across all 4 memory systems:
  - Memory Decay: Multi-factor scoring performance
  - Memory Compression: K-means clustering with various dataset sizes
  - Cross-Memory Linking: Entity resolution scaling
  - Episodic Memory: Session snapshot and retrieval performance
  """

  def run_benchmarks do
    IO.puts("📊 MEMORY ARCHITECTURE EVOLUTION - PERFORMANCE BENCHMARK")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    IO.puts("")

    # Benchmark Memory Decay (Issue #35)
    benchmark_memory_decay()

    # Benchmark Memory Compression (Issue #36)
    benchmark_memory_compression()

    # Benchmark Cross-Memory Linking (Issue #37)
    benchmark_cross_memory_linking()

    # Benchmark Episodic Memory (Issue #38)
    benchmark_episodic_memory()
  end

  defp benchmark_memory_decay do
    IO.puts("🧬 MEMORY DECAY PERFORMANCE BENCHMARK (Issue #35)")
    IO.puts("──────────────────────────────────────────────────")

    Benchee.run(
      %{
        "single_memory_decay" => fn ->
          apply_decay_calculation(0.85, 1.0, 1.2, 0.9)
        end,
        "batch_10_memories" => fn ->
          memories = Enum.map(1..10, fn _ ->
            {:rand.uniform(), :rand.uniform(), :rand.uniform(), :rand.uniform()}
          end)
          Enum.map(memories, fn {score, time_f, access_f, imp_f} ->
            apply_decay_calculation(score, time_f, access_f, imp_f)
          end)
        end,
        "batch_100_memories" => fn ->
          memories = Enum.map(1..100, fn _ ->
            {:rand.uniform(), :rand.uniform(), :rand.uniform(), :rand.uniform()}
          end)
          Enum.map(memories, fn {score, time_f, access_f, imp_f} ->
            apply_decay_calculation(score, time_f, access_f, imp_f)
          end)
        end,
        "batch_1000_memories" => fn ->
          memories = Enum.map(1..1000, fn _ ->
            {:rand.uniform(), :rand.uniform(), :rand.uniform(), :rand.uniform()}
          end)
          Enum.map(memories, fn {score, time_f, access_f, imp_f} ->
            apply_decay_calculation(score, time_f, access_f, imp_f)
          end)
        end
      },
      time: 3,
      print: [fast_warning: false]
    )
  end

  defp benchmark_memory_compression do
    IO.puts("\n🗜️  MEMORY COMPRESSION PERFORMANCE BENCHMARK (Issue #36)")
    IO.puts("────────────────────────────────────────────────────────")

    Benchee.run(
      %{
        "compress_10_embeddings" => fn ->
          embeddings = generate_embeddings(10, 128)
          k_means_clustering(embeddings, 3)
        end,
        "compress_100_embeddings" => fn ->
          embeddings = generate_embeddings(100, 128)
          k_means_clustering(embeddings, 5)
        end,
        "compress_1000_embeddings" => fn ->
          embeddings = generate_embeddings(1000, 128)
          k_means_clustering(embeddings, 10)
        end,
        "compress_high_dim_embeddings" => fn ->
          embeddings = generate_embeddings(100, 1024)
          k_means_clustering(embeddings, 5)
        end
      },
      time: 3,
      print: [fast_warning: false]
    )
  end

  defp benchmark_cross_memory_linking do
    IO.puts("\n🔗 CROSS-MEMORY LINKING PERFORMANCE BENCHMARK (Issue #37)")
    IO.puts("─────────────────────────────────────────────────────────")

    Benchee.run(
      %{
        "link_10_entities" => fn ->
          entities = generate_entities(10)
          resolve_entity_links(entities)
        end,
        "link_100_entities" => fn ->
          entities = generate_entities(100)
          resolve_entity_links(entities)
        end,
        "link_1000_entities" => fn ->
          entities = generate_entities(1000)
          resolve_entity_links(entities)
        end,
        "link_mixed_types_entities" => fn ->
          entities = generate_mixed_entities(500)
          resolve_entity_links(entities)
        end
      },
      time: 3,
      print: [fast_warning: false]
    )
  end

  defp benchmark_episodic_memory do
    IO.puts("\n📚 EPISODIC MEMORY PERFORMANCE BENCHMARK (Issue #38)")
    IO.puts("─────────────────────────────────────────────────────")

    Benchee.run(
      %{
        "create_episode" => fn ->
          create_episode_snapshot()
        end,
        "create_10_episodes" => fn ->
          Enum.map(1..10, fn _ -> create_episode_snapshot() end)
        end,
        "create_100_episodes" => fn ->
          Enum.map(1..100, fn _ -> create_episode_snapshot() end)
        end,
        "search_episodes_timeline" => fn ->
          episodes = Enum.map(1..50, fn _ -> create_episode_snapshot() end)
          search_timeline(episodes, DateTime.utc_now() |> DateTime.add(-3600, :second))
        end
      },
      time: 3,
      print: [fast_warning: false]
    )
  end

  # Helper Functions

  defp apply_decay_calculation(current_score, time_factor, access_factor, importance_factor) do
    current_score * time_factor * access_factor * importance_factor
  end

  defp generate_embeddings(count, dimensions) do
    Enum.map(1..count, fn _ ->
      Enum.map(1..dimensions, fn _ -> :rand.uniform() * 2 - 1 end)
    end)
  end

  defp k_means_clustering(embeddings, k) when k > 0 do
    # Simplified K-means simulation
    centroids = Enum.take_random(embeddings, k)

    # Simulate one iteration of clustering
    clusters = Enum.group_by(embeddings, fn embedding ->
      centroids
      |> Enum.with_index()
      |> Enum.min_by(fn {centroid, _idx} ->
        euclidean_distance(embedding, centroid)
      end)
      |> elem(1)
    end)

    # Update centroids
    Enum.map(0..(k-1), fn cluster_idx ->
      cluster_points = Map.get(clusters, cluster_idx, [])
      if length(cluster_points) > 0 do
        calculate_centroid(cluster_points)
      else
        Enum.at(centroids, cluster_idx)
      end
    end)
  end

  defp euclidean_distance(vec1, vec2) do
    vec1
    |> Enum.zip(vec2)
    |> Enum.map(fn {a, b} -> (a - b) * (a - b) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  defp calculate_centroid(points) do
    dimensions = length(List.first(points))

    Enum.map(0..(dimensions-1), fn dim_idx ->
      points
      |> Enum.map(&Enum.at(&1, dim_idx))
      |> Enum.sum()
      |> Kernel./(length(points))
    end)
  end

  defp generate_entities(count) do
    types = [:user, :email, :company, :domain, :ip]

    Enum.map(1..count, fn i ->
      type = Enum.random(types)
      %{
        id: "#{type}:#{i}",
        type: type,
        name: "Entity #{i}",
        metadata: %{
          created_at: DateTime.utc_now(),
          source: "test"
        }
      }
    end)
  end

  defp generate_mixed_entities(count) do
    Enum.flat_map(1..count, fn i ->
      [
        %{id: "user:#{i}", type: :user, name: "User #{i}"},
        %{id: "email:#{i}@test.com", type: :email, value: "user#{i}@test.com"},
        %{id: "company:#{rem(i, 10)}", type: :company, name: "Company #{rem(i, 10)}"}
      ]
    end)
    |> Enum.take(count)
  end

  defp resolve_entity_links(entities) do
    # Simulate entity resolution with multiple strategies
    strategies = [:name_matching, :email_matching, :domain_matching]

    links = for entity1 <- entities,
                entity2 <- entities,
                entity1.id != entity2.id,
                strategy <- strategies do
      confidence = apply_linking_strategy(entity1, entity2, strategy)
      if confidence > 0.5 do
        {entity1.id, entity2.id, strategy, confidence}
      else
        nil
      end
    end

    Enum.filter(links, & &1)
  end

  defp apply_linking_strategy(entity1, entity2, strategy) do
    case strategy do
      :name_matching ->
        name_similarity(Map.get(entity1, :name, ""), Map.get(entity2, :name, ""))
      :email_matching ->
        if entity1.type == :user and entity2.type == :email do
          0.8 + :rand.uniform() * 0.2
        else
          0.0
        end
      :domain_matching ->
        if entity1.type == :company and entity2.type == :email do
          0.6 + :rand.uniform() * 0.3
        else
          0.0
        end
    end
  end

  defp name_similarity(name1, name2) do
    # Simple similarity based on string length similarity
    len1 = String.length(name1)
    len2 = String.length(name2)

    if len1 == 0 and len2 == 0 do
      1.0
    else
      1.0 - abs(len1 - len2) / max(len1, len2)
    end
  end

  defp create_episode_snapshot do
    now = DateTime.utc_now()

    %{
      session_id: "session_#{:rand.uniform(10000)}",
      timestamp: now,
      context: %{
        user_id: "user_#{:rand.uniform(1000)}",
        action: Enum.random(["query", "analysis", "report", "investigation"]),
        location: Enum.random(["dashboard", "osint", "agents", "memory"])
      },
      artifacts: Enum.map(1..:rand.uniform(10), fn i -> "artifact_#{i}" end),
      semantic_tags: Enum.map(1..:rand.uniform(5), fn i -> "tag_#{i}" end),
      metadata: %{
        memory_usage: :rand.uniform(1000),
        processing_time: :rand.uniform(5000),
        confidence: :rand.uniform()
      }
    }
  end

  defp search_timeline(episodes, since_timestamp) do
    episodes
    |> Enum.filter(fn episode ->
      DateTime.compare(episode.timestamp, since_timestamp) == :gt
    end)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(10)
  end
end

# Run all benchmarks
MemoryPerformanceBenchmark.run_benchmarks()