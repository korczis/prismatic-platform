defmodule PrismaticBrowser.BrowserPoolTest do
  use ExUnit.Case, async: false

  alias PrismaticBrowser.BrowserPool

  describe "browser pool" do
    test "starts with configured pool size" do
      stats = BrowserPool.stats()
      assert stats.config.pool_size >= 1
    end

    test "executes functions with browser session" do
      result = BrowserPool.execute(fn session ->
        assert is_map(session)
        assert Map.has_key?(session, :id)
        assert Map.has_key?(session, :created_at)
        :test_result
      end)

      assert {:ok, :test_result} = result
    end

    test "returns session to pool after execution" do
      before_stats = BrowserPool.stats()

      BrowserPool.execute(fn _session ->
        :ok
      end)

      after_stats = BrowserPool.stats()

      assert after_stats.pool_checkouts == before_stats.pool_checkouts + 1
      assert after_stats.pool_returns == before_stats.pool_returns + 1
    end

    test "handles errors gracefully" do
      result = BrowserPool.execute(fn _session ->
        raise "Test error"
      end)

      assert {:error, _} = result

      # Pool should still be functional
      {:ok, _} = BrowserPool.execute(fn _session -> :ok end)
    end
  end
end
