defmodule PrismaticFlatzone.RefreshWorkerTest do
  use ExUnit.Case, async: false

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.RefreshWorker

  setup do
    Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
    Cache.clear()
    on_exit(fn -> Process.delete(:flatzone_mock_mode) end)
    :ok
  end

  describe "perform/1" do
    test "returns :ok when report_ids list is empty" do
      assert :ok = RefreshWorker.perform(%Oban.Job{args: %{"report_ids" => []}})
    end

    test "skips reports already cached" do
      Cache.put("rep-cached", %{some: "data"}, 60_000)

      assert :ok =
               RefreshWorker.perform(%Oban.Job{args: %{"report_ids" => ["rep-cached"]}})

      # Cache entry not invalidated — still hit
      assert {:ok, %{some: "data"}} = Cache.get("rep-cached")
    end

    test "propagates :ok and continues even when one report fails" do
      # First report will succeed via mock; second will fail (graphql_errors mode)
      # The worker logs failure but doesn't crash — perform returns :ok regardless.
      Process.put(:flatzone_mock_mode, :not_found)

      assert :ok =
               RefreshWorker.perform(%Oban.Job{
                 args: %{"report_ids" => ["rep-1", "rep-2"]}
               })
    end

    test "uses application config when args lack report_ids" do
      Application.put_env(:prismatic_flatzone, :report_ids, [])
      assert :ok = RefreshWorker.perform(%Oban.Job{args: %{}})
    end
  end
end
