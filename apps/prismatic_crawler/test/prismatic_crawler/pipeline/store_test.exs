defmodule PrismaticCrawler.Pipeline.StoreTest do
  use ExUnit.Case, async: true

  alias PrismaticCrawler.Pipeline.Store

  describe "execute/2" do
    test "stores summarize result with metadata" do
      summarize_result = %{
        summary: "Test summary",
        key_points: ["point 1"],
        entities: [],
        topics: [],
        method: :extraction,
        summarized_at: DateTime.utc_now() |> DateTime.truncate(:second),
        original_data: %{title: "Test"}
      }

      assert {:ok, result} = Store.execute(summarize_result)
      assert is_binary(result.stored_id)
      assert is_list(result.storage_locations)
      assert %DateTime{} = result.stored_at
    end
  end
end
