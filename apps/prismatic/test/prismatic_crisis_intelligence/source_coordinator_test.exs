defmodule PrismaticCrisisIntelligence.SourceCoordinatorTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.SourceCoordinator

  defp unique_name do
    :"source_coordinator_test_#{System.unique_integer([:positive])}"
  end

  defp start_coordinator(name \\ nil) do
    name = name || unique_name()
    {:ok, pid} = SourceCoordinator.start_link(name: name)
    {pid, name}
  end

  describe "start_link/1" do
    test "starts with default options" do
      name = unique_name()
      assert {:ok, pid} = SourceCoordinator.start_link(name: name)
      assert Process.alive?(pid)
    end

    test "starts with custom name" do
      name = :"custom_coordinator_#{System.unique_integer([:positive])}"
      assert {:ok, pid} = SourceCoordinator.start_link(name: name)
      assert Process.whereis(name) == pid
    end

    test "returns error when name already registered" do
      name = unique_name()
      {:ok, _pid} = SourceCoordinator.start_link(name: name)
      assert {:error, {:already_started, _}} = SourceCoordinator.start_link(name: name)
    end
  end

  describe "register_source/4" do
    test "registers a source with capabilities" do
      {_pid, name} = start_coordinator()

      assert {:ok, source} =
               SourceCoordinator.register_source(name, "twitter-01", :social_media, [
                 :twitter,
                 :real_time,
                 :geolocation
               ])

      assert source.id == "twitter-01"
      assert source.type == :social_media
      assert source.capabilities == [:twitter, :real_time, :geolocation]
      assert source.status == :available
      assert source.health.consecutive_failures == 0
      assert source.health.last_check == nil
      assert %DateTime{} = source.registered_at
    end

    test "registers source with empty capabilities" do
      {_pid, name} = start_coordinator()

      assert {:ok, source} =
               SourceCoordinator.register_source(name, "bare-source", :custom, [])

      assert source.capabilities == []
    end

    test "registers multiple sources" do
      {_pid, name} = start_coordinator()

      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])
      {:ok, _} = SourceCoordinator.register_source(name, "s2", :news_feed, [:rss])
      {:ok, _} = SourceCoordinator.register_source(name, "s3", :threat_intel, [:malware])

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.total_sources == 3
      assert status.available == 3
    end

    test "overwrites source when registering with same ID" do
      {_pid, name} = start_coordinator()

      {:ok, _} = SourceCoordinator.register_source(name, "same-id", :social_media, [:twitter])
      {:ok, source} = SourceCoordinator.register_source(name, "same-id", :news_feed, [:rss])

      assert source.type == :news_feed
      assert source.capabilities == [:rss]

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.total_sources == 1
    end
  end

  describe "get_available_sources/2" do
    test "returns all available sources with :any capability" do
      {_pid, name} = start_coordinator()

      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])
      {:ok, _} = SourceCoordinator.register_source(name, "s2", :news_feed, [:rss])

      assert {:ok, sources} = SourceCoordinator.get_available_sources(name, :any)
      assert length(sources) == 2
    end

    test "returns empty list when no sources registered" do
      {_pid, name} = start_coordinator()

      assert {:ok, []} = SourceCoordinator.get_available_sources(name, :any)
    end

    test "filters by specific capability" do
      {_pid, name} = start_coordinator()

      {:ok, _} =
        SourceCoordinator.register_source(name, "s1", :social_media, [:twitter, :real_time])

      {:ok, _} = SourceCoordinator.register_source(name, "s2", :news_feed, [:rss, :real_time])
      {:ok, _} = SourceCoordinator.register_source(name, "s3", :government, [:official])

      {:ok, real_time} = SourceCoordinator.get_available_sources(name, :real_time)
      assert length(real_time) == 2

      {:ok, twitter} = SourceCoordinator.get_available_sources(name, :twitter)
      assert length(twitter) == 1
      assert hd(twitter).id == "s1"

      {:ok, official} = SourceCoordinator.get_available_sources(name, :official)
      assert length(official) == 1
      assert hd(official).id == "s3"
    end

    test "returns empty list for nonexistent capability" do
      {_pid, name} = start_coordinator()

      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      assert {:ok, []} = SourceCoordinator.get_available_sources(name, :nonexistent)
    end

    test "excludes degraded and offline sources" do
      {_pid, name} = start_coordinator()

      {:ok, _} = SourceCoordinator.register_source(name, "healthy", :social_media, [:twitter])
      {:ok, _} = SourceCoordinator.register_source(name, "sick", :social_media, [:twitter])

      # Degrade the "sick" source with 3 failures
      for _ <- 1..3 do
        SourceCoordinator.report_health(name, "sick", :error)
      end

      Process.sleep(30)

      {:ok, sources} = SourceCoordinator.get_available_sources(name, :twitter)
      assert length(sources) == 1
      assert hd(sources).id == "healthy"
    end

    test "excludes offline sources" do
      {_pid, name} = start_coordinator()

      {:ok, _} = SourceCoordinator.register_source(name, "alive", :social_media, [:twitter])
      {:ok, _} = SourceCoordinator.register_source(name, "dead", :social_media, [:twitter])

      # Take "dead" source offline with 5 failures
      for _ <- 1..5 do
        SourceCoordinator.report_health(name, "dead", :error)
      end

      Process.sleep(50)

      {:ok, sources} = SourceCoordinator.get_available_sources(name, :any)
      assert length(sources) == 1
      assert hd(sources).id == "alive"
    end
  end

  describe "report_health/3" do
    test "success report keeps source available" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "healthy", :social_media, [:twitter])

      SourceCoordinator.report_health(name, "healthy", :ok)
      Process.sleep(10)

      {:ok, sources} = SourceCoordinator.get_available_sources(name, :any)
      assert length(sources) == 1

      source = hd(sources)
      assert source.status == :available
      assert source.health.consecutive_failures == 0
      assert %DateTime{} = source.health.last_check
    end

    test "single error keeps source available" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(10)

      {:ok, sources} = SourceCoordinator.get_available_sources(name, :any)
      assert length(sources) == 1
    end

    test "two errors keep source available" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      for _ <- 1..2, do: SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(20)

      {:ok, sources} = SourceCoordinator.get_available_sources(name, :any)
      assert length(sources) == 1
    end

    test "silently ignores health report for unknown source" do
      {pid, name} = start_coordinator()

      assert :ok = SourceCoordinator.report_health(name, "nonexistent", :ok)
      assert :ok = SourceCoordinator.report_health(name, "nonexistent", :error)
      Process.sleep(10)

      assert Process.alive?(pid)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.total_sources == 0
    end
  end

  describe "health state machine: available -> degraded" do
    test "3 consecutive failures transition source to degraded" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      for _ <- 1..3, do: SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(30)

      # Source should not appear in available list
      {:ok, sources} = SourceCoordinator.get_available_sources(name, :any)
      assert sources == []

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.degraded == 1
      assert status.available == 0
    end

    test "4 consecutive failures keep source degraded" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      for _ <- 1..4, do: SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(40)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.degraded == 1
      assert status.offline == 0
    end
  end

  describe "health state machine: degraded -> offline" do
    test "5 consecutive failures transition source to offline" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      for _ <- 1..5, do: SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(50)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.offline == 1
      assert status.degraded == 0
      assert status.available == 0
    end

    test "more than 5 failures keep source offline" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      for _ <- 1..10, do: SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(50)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.offline == 1
    end
  end

  describe "health recovery" do
    test "success report recovers degraded source to available" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      # Degrade with 3 failures
      for _ <- 1..3, do: SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(30)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.degraded == 1

      # Recover with single success
      SourceCoordinator.report_health(name, "s1", :ok)
      Process.sleep(10)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.available == 1
      assert status.degraded == 0
    end

    test "success report recovers offline source to available" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      # Take offline with 5 failures
      for _ <- 1..5, do: SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(50)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.offline == 1

      # Single success recovers fully
      SourceCoordinator.report_health(name, "s1", :ok)
      Process.sleep(10)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.available == 1
      assert status.offline == 0

      # Failure counter is reset
      {:ok, sources} = SourceCoordinator.get_available_sources(name, :any)
      assert hd(sources).health.consecutive_failures == 0
    end

    test "recovery then re-failure follows state machine correctly" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      # Degrade
      for _ <- 1..3, do: SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(30)

      # Recover
      SourceCoordinator.report_health(name, "s1", :ok)
      Process.sleep(10)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.available == 1

      # Re-degrade (needs fresh 3 failures since counter was reset)
      for _ <- 1..2, do: SourceCoordinator.report_health(name, "s1", :error)
      Process.sleep(20)

      {:ok, status} = SourceCoordinator.get_status(name)
      # Only 2 failures after reset, should still be available
      assert status.available == 1
    end
  end

  describe "get_status/1" do
    test "returns correct structure for empty coordinator" do
      {_pid, name} = start_coordinator()

      assert {:ok, status} = SourceCoordinator.get_status(name)
      assert status.total_sources == 0
      assert status.available == 0
      assert status.degraded == 0
      assert status.offline == 0
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end

    test "returns accurate counts by status" do
      {_pid, name} = start_coordinator()

      {:ok, _} = SourceCoordinator.register_source(name, "healthy1", :social_media, [:twitter])
      {:ok, _} = SourceCoordinator.register_source(name, "healthy2", :news_feed, [:rss])
      {:ok, _} = SourceCoordinator.register_source(name, "sick", :threat_intel, [:malware])
      {:ok, _} = SourceCoordinator.register_source(name, "dead", :government, [:official])

      # Degrade one
      for _ <- 1..3, do: SourceCoordinator.report_health(name, "sick", :error)
      # Take one offline
      for _ <- 1..5, do: SourceCoordinator.report_health(name, "dead", :error)
      Process.sleep(50)

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.total_sources == 4
      assert status.available == 2
      assert status.degraded == 1
      assert status.offline == 1
    end

    test "uptime increases over time" do
      {_pid, name} = start_coordinator()

      {:ok, status1} = SourceCoordinator.get_status(name)
      Process.sleep(1100)
      {:ok, status2} = SourceCoordinator.get_status(name)

      assert status2.uptime_seconds >= status1.uptime_seconds
    end
  end

  describe "edge cases" do
    test "handles unexpected info messages gracefully" do
      {pid, _name} = start_coordinator()

      send(pid, :unexpected_message)
      send(pid, {:random, :data})

      assert Process.alive?(pid)
    end

    test "handles source with many capabilities" do
      {_pid, name} = start_coordinator()
      caps = Enum.map(1..50, &:"cap_#{&1}")

      {:ok, source} = SourceCoordinator.register_source(name, "multi-cap", :custom, caps)
      assert length(source.capabilities) == 50

      {:ok, sources} = SourceCoordinator.get_available_sources(name, :cap_25)
      assert length(sources) == 1
    end

    test "handles rapid health state transitions" do
      {_pid, name} = start_coordinator()
      {:ok, _} = SourceCoordinator.register_source(name, "s1", :social_media, [:twitter])

      # Rapid alternating health reports
      for _ <- 1..20 do
        SourceCoordinator.report_health(name, "s1", :error)
        SourceCoordinator.report_health(name, "s1", :ok)
      end

      Process.sleep(50)

      # Last report was :ok, so should be available
      {:ok, sources} = SourceCoordinator.get_available_sources(name, :any)
      assert length(sources) == 1
      assert hd(sources).health.consecutive_failures == 0
    end

    test "concurrent source registration" do
      {_pid, name} = start_coordinator()

      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            SourceCoordinator.register_source(name, "concurrent-#{i}", :social_media, [:twitter])
          end)
        end

      results = Task.await_many(tasks)
      assert Enum.all?(results, &match?({:ok, _}, &1))

      {:ok, status} = SourceCoordinator.get_status(name)
      assert status.total_sources == 20
    end
  end
end
