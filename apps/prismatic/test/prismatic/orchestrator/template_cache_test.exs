defmodule Prismatic.Orchestrator.TemplateCacheTest do
  # async: false because we're using ETS
  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.{TemplateCache, Session, Job}

  setup do
    # Start cache
    {:ok, _pid} = start_supervised(TemplateCache)

    # Clear cache before each test
    TemplateCache.clear()

    session = Session.new(%{type: "osint"}, %{}, %{})
    job1 = Job.new(session.id, 1, :ir_execution, %{task: :test})

    {:ok, session: session, jobs: [job1]}
  end

  describe "put_template/4 and get_template/2" do
    test "caches and retrieves template", %{jobs: jobs} do
      params = %{target_email: "test@example.com"}

      # Cache template
      :ok = TemplateCache.put_template(:osint_email, params, jobs)

      # Retrieve from cache
      assert {:ok, cached_jobs} = TemplateCache.get_template(:osint_email, params)
      assert cached_jobs == jobs
    end

    test "returns miss for non-existent template" do
      params = %{target_email: "nonexistent@example.com"}

      assert :miss = TemplateCache.get_template(:osint_email, params)
    end

    test "respects TTL expiration", %{jobs: jobs} do
      params = %{target_email: "test@example.com"}

      # Cache with very short TTL
      :ok = TemplateCache.put_template(:osint_email, params, jobs, ttl: 10)

      # Should be available immediately
      assert {:ok, _} = TemplateCache.get_template(:osint_email, params)

      # Wait for expiration
      :timer.sleep(20)

      # Should be expired
      assert :miss = TemplateCache.get_template(:osint_email, params)
    end

    test "normalizes parameters for consistent cache keys", %{jobs: jobs} do
      # Different parameter order should result in same cache key
      params1 = %{depth: :standard, target_email: "test@example.com"}
      params2 = %{target_email: "test@example.com", depth: :standard}

      :ok = TemplateCache.put_template(:osint_email, params1, jobs)

      # Should retrieve with different param order
      assert {:ok, _} = TemplateCache.get_template(:osint_email, params2)
    end

    test "tracks access count", %{jobs: jobs} do
      params = %{target_email: "test@example.com"}

      :ok = TemplateCache.put_template(:osint_email, params, jobs)

      # First access
      {:ok, _} = TemplateCache.get_template(:osint_email, params)

      # Second access
      {:ok, _} = TemplateCache.get_template(:osint_email, params)

      # Access count should be incremented (checked via stats)
      stats = TemplateCache.stats()
      assert stats.hits == 2
    end
  end

  describe "put_metadata/2 and get_metadata/1" do
    test "caches and retrieves metadata" do
      metadata = %{job_count: 5, stage_count: 3}

      :ok = TemplateCache.put_metadata(:osint_email, metadata)

      assert {:ok, cached_metadata} = TemplateCache.get_metadata(:osint_email)
      assert cached_metadata == metadata
    end

    test "metadata has infinite TTL" do
      metadata = %{job_count: 5}

      :ok = TemplateCache.put_metadata(:osint_email, metadata)

      # Should still be available after some time
      :timer.sleep(50)

      assert {:ok, _} = TemplateCache.get_metadata(:osint_email)
    end

    test "returns miss for non-existent metadata" do
      assert :miss = TemplateCache.get_metadata(:nonexistent)
    end
  end

  describe "clear/0" do
    test "clears all cache entries", %{jobs: jobs} do
      params = %{target_email: "test@example.com"}

      :ok = TemplateCache.put_template(:osint_email, params, jobs)
      :ok = TemplateCache.put_metadata(:osint_email, %{job_count: 5})

      assert {:ok, _} = TemplateCache.get_template(:osint_email, params)
      assert {:ok, _} = TemplateCache.get_metadata(:osint_email)

      :ok = TemplateCache.clear()

      assert :miss = TemplateCache.get_template(:osint_email, params)
      assert :miss = TemplateCache.get_metadata(:osint_email)
    end

    test "resets statistics", %{jobs: jobs} do
      params = %{target_email: "test@example.com"}

      :ok = TemplateCache.put_template(:osint_email, params, jobs)
      {:ok, _} = TemplateCache.get_template(:osint_email, params)

      stats_before = TemplateCache.stats()
      assert stats_before.hits > 0

      :ok = TemplateCache.clear()

      stats_after = TemplateCache.stats()
      assert stats_after.hits == 0
      assert stats_after.misses == 0
    end
  end

  describe "invalidate/1" do
    test "invalidates specific template", %{jobs: jobs} do
      params1 = %{target_email: "test1@example.com"}
      params2 = %{target_domain: "example.com"}

      :ok = TemplateCache.put_template(:osint_email, params1, jobs)
      :ok = TemplateCache.put_template(:osint_domain, params2, jobs)

      assert {:ok, _} = TemplateCache.get_template(:osint_email, params1)
      assert {:ok, _} = TemplateCache.get_template(:osint_domain, params2)

      :ok = TemplateCache.invalidate(:osint_email)

      # osint_email should be gone
      assert :miss = TemplateCache.get_template(:osint_email, params1)

      # osint_domain should still exist
      assert {:ok, _} = TemplateCache.get_template(:osint_domain, params2)
    end

    test "invalidates template metadata", %{jobs: jobs} do
      :ok = TemplateCache.put_metadata(:osint_email, %{job_count: 5})

      assert {:ok, _} = TemplateCache.get_metadata(:osint_email)

      :ok = TemplateCache.invalidate(:osint_email)

      assert :miss = TemplateCache.get_metadata(:osint_email)
    end
  end

  describe "stats/0" do
    test "returns cache statistics", %{jobs: jobs} do
      params = %{target_email: "test@example.com"}

      # Generate some hits and misses
      :ok = TemplateCache.put_template(:osint_email, params, jobs)
      # hit
      {:ok, _} = TemplateCache.get_template(:osint_email, params)
      # miss
      :miss = TemplateCache.get_template(:osint_domain, %{})

      stats = TemplateCache.stats()

      assert Map.has_key?(stats, :hits)
      assert Map.has_key?(stats, :misses)
      assert Map.has_key?(stats, :total_requests)
      assert Map.has_key?(stats, :hit_rate)
      assert Map.has_key?(stats, :entry_count)
      assert Map.has_key?(stats, :memory_bytes)

      assert stats.hits == 1
      assert stats.misses == 1
      assert stats.total_requests == 2
      assert stats.hit_rate == 0.5
      assert stats.entry_count >= 1
    end

    test "calculates hit rate correctly", %{jobs: jobs} do
      params = %{target_email: "test@example.com"}

      :ok = TemplateCache.put_template(:osint_email, params, jobs)

      # 3 hits
      {:ok, _} = TemplateCache.get_template(:osint_email, params)
      {:ok, _} = TemplateCache.get_template(:osint_email, params)
      {:ok, _} = TemplateCache.get_template(:osint_email, params)

      # 1 miss
      :miss = TemplateCache.get_template(:osint_domain, %{})

      stats = TemplateCache.stats()

      assert stats.hits == 3
      assert stats.misses == 1
      assert stats.hit_rate == 0.75
    end
  end

  describe "cleanup_expired/0" do
    test "removes expired entries", %{jobs: jobs} do
      params1 = %{target_email: "expired@example.com"}
      params2 = %{target_email: "valid@example.com"}

      # Cache one with short TTL
      :ok = TemplateCache.put_template(:osint_email, params1, jobs, ttl: 10)

      # Cache one with long TTL
      :ok = TemplateCache.put_template(:osint_domain, params2, jobs, ttl: 10_000)

      # Wait for first to expire
      :timer.sleep(20)

      # Run cleanup
      {:ok, deleted_count} = TemplateCache.cleanup_expired()

      assert deleted_count >= 1

      # Expired should be gone
      assert :miss = TemplateCache.get_template(:osint_email, params1)

      # Valid should remain
      assert {:ok, _} = TemplateCache.get_template(:osint_domain, params2)
    end

    test "does not remove non-expired entries", %{jobs: jobs} do
      params = %{target_email: "test@example.com"}

      :ok = TemplateCache.put_template(:osint_email, params, jobs, ttl: 10_000)

      {:ok, deleted_count} = TemplateCache.cleanup_expired()

      # Nothing should be deleted
      assert deleted_count == 0

      # Entry should still exist
      assert {:ok, _} = TemplateCache.get_template(:osint_email, params)
    end
  end
end
