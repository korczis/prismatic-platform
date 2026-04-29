defmodule PrismaticFlatzone.ToolTest do
  use ExUnit.Case, async: false

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.Tool

  setup do
    Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
    Cache.clear()
    on_exit(fn -> Process.delete(:flatzone_mock_mode) end)
    :ok
  end

  describe "tool_schema/0" do
    test "returns Anthropic/OpenAI-compatible schema" do
      schema = Tool.tool_schema()
      assert schema.name == "flatzone_market_data"
      assert is_binary(schema.description)

      assert %{type: "object", properties: properties, required: ["report_id"]} =
               schema.input_schema

      assert %{report_id: %{type: "string"}, component_ids: %{type: "array"}} = properties
    end
  end

  describe "name/0" do
    test "returns canonical tool name" do
      assert "flatzone_market_data" = Tool.name()
    end
  end

  describe "execute/1 — cache-first" do
    test "returns cached data when available, no API call" do
      Cache.put(
        "rep-cached",
        %{
          report_id: "rep-cached",
          run_id: "run-1",
          status: "SUCCEEDED",
          date_finished: "2026-04-29T08:00:00Z",
          components: %{"c1" => %{kind: :invariant, payload: %{format: :json, data: %{}}}}
        }
      )

      assert {:ok, summary} = Tool.execute(%{"report_id" => "rep-cached"})
      assert summary.report_id == "rep-cached"
      assert summary.status == "SUCCEEDED"
      assert Map.has_key?(summary.components, "c1")
    end

    test "filters components when component_ids is provided" do
      Cache.put(
        "rep-multi",
        %{
          report_id: "rep-multi",
          run_id: "r",
          status: "SUCCEEDED",
          date_finished: "now",
          components: %{
            "c1" => %{data: 1},
            "c2" => %{data: 2},
            "c3" => %{data: 3}
          }
        }
      )

      assert {:ok, %{components: filtered}} =
               Tool.execute(%{"report_id" => "rep-multi", "component_ids" => ["c1", "c3"]})

      assert Map.keys(filtered) |> Enum.sort() == ["c1", "c3"]
    end
  end

  describe "execute/1 — error paths" do
    test "returns :missing_arg when report_id is absent" do
      assert {:error, {:missing_arg, "report_id"}} = Tool.execute(%{})
    end

    test "returns :missing_arg when report_id is empty string" do
      assert {:error, {:missing_arg, "report_id"}} = Tool.execute(%{"report_id" => ""})
    end

    test "returns :invalid_args for non-map input" do
      assert {:error, :invalid_args} = Tool.execute("not-a-map")
    end

    test "propagates :report_not_found from Reports" do
      Process.put(:flatzone_mock_mode, :not_found)
      assert {:error, :report_not_found} = Tool.execute(%{"report_id" => "missing"})
    end
  end

  describe "execute/1 — atom and string keys" do
    test "accepts atom-keyed args" do
      Cache.put("rep-atom", %{report_id: "rep-atom", components: %{}})
      assert {:ok, %{report_id: "rep-atom"}} = Tool.execute(%{report_id: "rep-atom"})
    end

    test "accepts string-keyed args" do
      Cache.put("rep-str", %{report_id: "rep-str", components: %{}})
      assert {:ok, %{report_id: "rep-str"}} = Tool.execute(%{"report_id" => "rep-str"})
    end
  end
end
