defmodule PrismaticCrawler.Pipeline.SummarizeTest do
  use ExUnit.Case, async: true

  alias PrismaticCrawler.Pipeline.Summarize

  describe "execute/2" do
    test "summarizes content with extraction method when AI unavailable" do
      parse_result = %{
        title: "Test Article",
        text_content: "This is a test article. It contains important information. The content is meaningful."
      }

      assert {:ok, result} = Summarize.execute(parse_result)
      assert is_binary(result.summary)
      assert is_list(result.key_points)
      assert is_list(result.entities)
      assert is_list(result.topics)
      assert result.method == :extraction
      assert %DateTime{} = result.summarized_at
    end

    test "handles empty content gracefully" do
      parse_result = %{title: "Empty", text_content: ""}

      assert {:ok, result} = Summarize.execute(parse_result)
      assert is_binary(result.summary)
    end
  end
end
