defmodule Prismatic.QueryPaginationTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Investigations.Case
  alias Prismatic.Investigations.EpistemicRun
  alias Prismatic.Investigations.IRResult
  alias Prismatic.QueryPagination

  import Ecto.Query

  describe "paginate/2" do
    setup do
      # Create a case for our test results
      {:ok, test_case} =
        Prismatic.Investigations.create_case(%{
          identifier: "test-pagination@example.com",
          identifier_type: :email
        })

      # Create a run for IR results
      {:ok, run} =
        Prismatic.Investigations.start_epistemic_run(test_case)

      %{case: test_case, run: run}
    end

    test "returns first page with cursor", %{run: run} do
      # Create some test IR results
      for i <- 1..10 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          confidence: 0.8 + i * 0.01,
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      assert {:ok, result} = QueryPagination.paginate(query, page_size: 5)

      assert length(result.data) == 5
      assert result.has_more == true
      assert result.cursor != nil
      assert result.page_size == 5
    end

    test "returns empty results for empty query", %{run: _run} do
      query = from(r in IRResult, where: r.run_id == ^Ecto.UUID.generate())

      assert {:ok, result} = QueryPagination.paginate(query, page_size: 10)

      assert result.data == []
      assert result.has_more == false
      assert result.cursor == nil
    end

    test "respects max page size", %{run: run} do
      # Create 1500 results to exceed max page size
      for i <- 1..20 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      # Request more than max (1000), should be capped
      assert {:ok, result} = QueryPagination.paginate(query, page_size: 5000)

      # Should be capped at 1000
      assert result.page_size == 1000
    end

    test "respects min page size", %{run: _run} do
      query = from(r in IRResult)

      # Request less than min (1), should be set to 1
      assert {:ok, result} = QueryPagination.paginate(query, page_size: -5)

      assert result.page_size == 1
    end

    test "includes total count when requested", %{run: run} do
      for i <- 1..15 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      assert {:ok, result} =
               QueryPagination.paginate(query, page_size: 5, include_total_count: true)

      assert result.total_count == 15
    end

    test "cursor pagination provides stable results", %{run: run} do
      for i <- 1..20 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      # Get first page
      {:ok, page1} = QueryPagination.paginate(query, page_size: 7)
      assert length(page1.data) == 7
      assert page1.has_more == true

      # Get second page using cursor
      {:ok, page2} = QueryPagination.paginate(query, page_size: 7, cursor: page1.cursor)
      assert length(page2.data) == 7
      assert page2.has_more == true

      # Get third page
      {:ok, page3} = QueryPagination.paginate(query, page_size: 7, cursor: page2.cursor)
      assert length(page3.data) == 6
      assert page3.has_more == false
      assert page3.cursor == nil

      # Verify no duplicates across pages
      all_ids =
        Enum.concat([page1.data, page2.data, page3.data])
        |> Enum.map(& &1.id)

      assert length(all_ids) == length(Enum.uniq(all_ids))
    end
  end

  describe "stream_all/2" do
    setup do
      {:ok, test_case} =
        Prismatic.Investigations.create_case(%{
          identifier: "stream-test@example.com",
          identifier_type: :email
        })

      {:ok, run} =
        Prismatic.Investigations.start_epistemic_run(test_case)

      %{case: test_case, run: run}
    end

    test "streams all results lazily", %{run: run} do
      for i <- 1..25 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      results =
        query
        |> QueryPagination.stream_all(page_size: 10)
        |> Enum.to_list()

      assert length(results) == 25
    end

    test "respects max_results option", %{run: run} do
      for i <- 1..50 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      results =
        query
        |> QueryPagination.stream_all(page_size: 10, max_results: 25)
        |> Enum.to_list()

      assert length(results) == 25
    end

    test "works with Stream.take", %{run: run} do
      for i <- 1..100 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      results =
        query
        |> QueryPagination.stream_all(page_size: 20)
        |> Enum.take(15)

      assert length(results) == 15
    end

    test "works with Stream.filter", %{run: run} do
      for i <- 1..30 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          # Alternate between high and low confidence
          confidence: if(rem(i, 2) == 0, do: 0.9, else: 0.5),
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      high_confidence_results =
        query
        |> QueryPagination.stream_all(page_size: 10)
        |> Stream.filter(&(&1.confidence > 0.8))
        |> Enum.to_list()

      assert length(high_confidence_results) == 15
    end
  end

  describe "jump_to_page/3" do
    setup do
      {:ok, test_case} =
        Prismatic.Investigations.create_case(%{
          identifier: "jump-test@example.com",
          identifier_type: :email
        })

      {:ok, run} =
        Prismatic.Investigations.start_epistemic_run(test_case)

      %{case: test_case, run: run}
    end

    test "jumps to specific page", %{run: run} do
      for i <- 1..100 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      {:ok, page3} = QueryPagination.jump_to_page(query, 3, page_size: 20)

      assert length(page3.data) == 20
      assert page3.page_number == 3
      assert page3.total_pages == 5
      assert page3.total_count == 100
      assert page3.has_more == true
    end

    test "returns last page correctly", %{run: run} do
      for i <- 1..45 do
        Prismatic.Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "test-agent-#{i}",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{index: i}
        })
      end

      query = from(r in IRResult, where: r.run_id == ^run.id)

      {:ok, last_page} = QueryPagination.jump_to_page(query, 5, page_size: 10)

      assert length(last_page.data) == 5
      assert last_page.has_more == false
    end
  end

  describe "decode_cursor/1" do
    test "decodes valid cursor" do
      # Create a cursor manually
      cursor_data = %{
        id: Ecto.UUID.generate(),
        sort_value: ~U[2025-01-01 00:00:00Z],
        sort_field: :inserted_at
      }

      cursor =
        cursor_data
        |> :erlang.term_to_binary()
        |> Base.url_encode64(padding: false)

      assert {:ok, decoded} = QueryPagination.decode_cursor(cursor)
      assert decoded[:id] == cursor_data[:id]
      assert decoded[:sort_field] == :inserted_at
    end

    test "returns error for invalid cursor" do
      assert {:error, :invalid_cursor} = QueryPagination.decode_cursor("invalid-base64!")
    end

    test "returns empty map for nil cursor" do
      assert {:ok, %{}} = QueryPagination.decode_cursor(nil)
    end
  end

  describe "create_context/2" do
    test "creates pagination context with defaults" do
      query = from(c in Case)

      context = QueryPagination.create_context(query)

      assert context.page_size == 50
      assert context.sort_field == :inserted_at
      assert context.sort_direction == :desc
      assert context.cursor == nil
    end

    test "creates pagination context with custom options" do
      query = from(c in Case)

      context =
        QueryPagination.create_context(query,
          page_size: 100,
          sort_field: :priority,
          sort_direction: :asc,
          cursor: "test-cursor"
        )

      assert context.page_size == 100
      assert context.sort_field == :priority
      assert context.sort_direction == :asc
      assert context.cursor == "test-cursor"
    end
  end

  describe "estimated_count/1" do
    test "returns count for query" do
      # Create some test cases
      for i <- 1..5 do
        Prismatic.Investigations.create_case(%{
          identifier: "count-test-#{i}@example.com",
          identifier_type: :email
        })
      end

      query = from(c in Case, where: like(c.identifier, ^"count-test-%"))

      assert {:ok, count} = QueryPagination.estimated_count(query)
      assert count == 5
    end
  end
end
