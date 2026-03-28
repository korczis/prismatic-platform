defmodule Prismatic.ErrorIntelligence.IngestionServerTest do
  use ExUnit.Case

  alias Prismatic.ErrorIntelligence.IngestionServer

  describe "start_link/1" do
    test "starts the server" do
      assert {:ok, pid} = IngestionServer.start_link([])
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "ingest/1" do
    setup do
      {:ok, pid} = IngestionServer.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      :ok
    end

    test "accepts a valid payload without blocking" do
      assert :ok = IngestionServer.ingest(%{"message" => "test error", "source" => "frontend_js"})
    end

    test "accepts multiple payloads" do
      for i <- 1..10 do
        assert :ok =
                 IngestionServer.ingest(%{"message" => "error #{i}", "source" => "frontend_js"})
      end
    end
  end

  describe "stats/0" do
    setup do
      {:ok, pid} = IngestionServer.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      :ok
    end

    test "returns stats map" do
      stats = IngestionServer.stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :buffer_size)
      assert Map.has_key?(stats, :total_ingested)
      assert Map.has_key?(stats, :total_dropped)
      assert Map.has_key?(stats, :uptime_seconds)
    end

    test "buffer_size increases after ingest" do
      IngestionServer.ingest(%{"message" => "test", "source" => "frontend_js"})
      stats = IngestionServer.stats()
      assert stats.buffer_size >= 1
    end
  end
end
