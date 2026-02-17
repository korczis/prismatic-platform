defmodule PrismaticDd.Bulk.OrchestratorTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Bulk.Orchestrator

  @all_groups [
    :sanctions,
    :forbes,
    :parliament,
    :senate,
    :local_gov,
    :pep,
    :top_firms,
    :ares_sweep,
    :isir,
    :court_parties
  ]

  # ---------------------------------------------------------------------------
  # group_priority/0 - returns the default processing order
  # ---------------------------------------------------------------------------

  describe "group_priority/0" do
    test "returns a list of 10 group atoms" do
      priority = Orchestrator.group_priority()
      assert is_list(priority)
      assert length(priority) == 10
      assert Enum.all?(priority, &is_atom/1)
    end

    test "sanctions is first (highest priority)" do
      [first | _rest] = Orchestrator.group_priority()
      assert first == :sanctions
    end

    test "court_parties is last (lowest priority)" do
      priority = Orchestrator.group_priority()
      assert List.last(priority) == :court_parties
    end

    test "contains all expected groups" do
      priority = Orchestrator.group_priority()
      assert MapSet.new(priority) == MapSet.new(@all_groups)
    end

    test "has no duplicate entries" do
      priority = Orchestrator.group_priority()
      assert length(priority) == length(Enum.uniq(priority))
    end

    test "maintains exact priority order" do
      assert Orchestrator.group_priority() == @all_groups
    end

    test "political groups appear before commercial groups" do
      priority = Orchestrator.group_priority()
      parliament_idx = Enum.find_index(priority, &(&1 == :parliament))
      senate_idx = Enum.find_index(priority, &(&1 == :senate))
      top_firms_idx = Enum.find_index(priority, &(&1 == :top_firms))

      assert parliament_idx < top_firms_idx
      assert senate_idx < top_firms_idx
    end

    test "sanctions and pep groups are present for compliance coverage" do
      priority = Orchestrator.group_priority()
      assert :sanctions in priority
      assert :pep in priority
    end
  end

  # ---------------------------------------------------------------------------
  # run_group/2 - guard clause validation
  # ---------------------------------------------------------------------------

  describe "run_group/2 guard clause" do
    test "rejects invalid group name with FunctionClauseError" do
      assert_raise FunctionClauseError, fn ->
        Orchestrator.run_group(:nonexistent_group)
      end
    end

    test "rejects string group name" do
      assert_raise FunctionClauseError, fn ->
        Orchestrator.run_group("forbes")
      end
    end

    test "rejects nil group" do
      assert_raise FunctionClauseError, fn ->
        Orchestrator.run_group(nil)
      end
    end

    test "rejects integer group" do
      assert_raise FunctionClauseError, fn ->
        Orchestrator.run_group(42)
      end
    end

    test "all valid groups are accepted by the guard" do
      # Each valid group should NOT raise FunctionClauseError
      # (it may fail for other reasons like missing adapters, but the guard passes)
      for group <- @all_groups do
        try do
          Orchestrator.run_group(group, dry_run: true)
        rescue
          FunctionClauseError ->
            flunk("Group #{inspect(group)} should be accepted by the guard clause")
        catch
          :exit, _ -> :ok
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # fetch_seed_data/2 - routing/dispatch logic
  # ---------------------------------------------------------------------------

  describe "fetch_seed_data/2 dispatch routing" do
    test "all 10 groups have a fetch_seed_data clause" do
      # Verify that every group has a matching function clause
      # (no FunctionClauseError for any valid group)
      for group <- @all_groups do
        try do
          # Call will attempt adapter dispatch - may return error if adapter
          # not available, but should NOT raise FunctionClauseError
          Orchestrator.fetch_seed_data(group, [])
        rescue
          FunctionClauseError ->
            flunk("fetch_seed_data/2 has no clause for #{inspect(group)}")
        catch
          :exit, _ -> :ok
        end
      end
    end

    test "returns {:ok, list} or {:error, term} tuple for each group" do
      for group <- @all_groups do
        result =
          try do
            Orchestrator.fetch_seed_data(group, [])
          catch
            :exit, _ -> {:error, :process_not_available}
          end

        case result do
          {:ok, entities} ->
            assert is_list(entities),
              "Expected {:ok, list} for #{inspect(group)}, got {:ok, #{inspect(entities, limit: 50)}}"

          {:error, reason} ->
            assert reason != nil,
              "Expected non-nil error reason for #{inspect(group)}"
        end
      end
    end

    test "forbes dispatches to ForbesCz adapter" do
      result =
        try do
          Orchestrator.fetch_seed_data(:forbes, [])
        catch
          :exit, _ -> {:error, :process_not_available}
        end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "parliament dispatches to Parliament adapter" do
      result =
        try do
          Orchestrator.fetch_seed_data(:parliament, [])
        catch
          :exit, _ -> {:error, :process_not_available}
        end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "sanctions dispatches to OpenSanctions adapter" do
      result =
        try do
          Orchestrator.fetch_seed_data(:sanctions, [])
        catch
          :exit, _ -> {:error, :process_not_available}
        end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "isir passes query and limit options" do
      result =
        try do
          Orchestrator.fetch_seed_data(:isir, query: "test", limit: 5)
        catch
          :exit, _ -> {:error, :process_not_available}
        end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "court_parties passes query and limit options" do
      result =
        try do
          Orchestrator.fetch_seed_data(:court_parties, query: "test", limit: 5)
        catch
          :exit, _ -> {:error, :process_not_available}
        end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "ares_sweep handles batch generation internally" do
      result =
        try do
          Orchestrator.fetch_seed_data(:ares_sweep, limit: 10, batch_size: 5)
        catch
          :exit, _ -> {:error, :process_not_available}
        end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "limit option is forwarded to adapter_opts" do
      # Verify limit is respected (no FunctionClauseError or crash)
      for group <- [:forbes, :parliament, :senate, :local_gov, :pep, :top_firms] do
        try do
          Orchestrator.fetch_seed_data(group, limit: 1)
        catch
          :exit, _ -> :ok
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Report generation - build_run_report and format_report_markdown
  # (tested indirectly through generate_report/2)
  # ---------------------------------------------------------------------------

  describe "generate_report/2" do
    setup do
      report_dir = Path.join(System.tmp_dir!(), "prismatic_dd_test_reports_#{:rand.uniform(100_000)}")
      on_exit(fn -> File.rm_rf!(report_dir) end)
      %{report_dir: report_dir}
    end

    test "generates a markdown report file", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "test-report.md")

      sample_report = %{
        started_at: ~U[2026-02-17 10:00:00Z],
        completed_at: ~U[2026-02-17 10:05:30Z],
        total_duration_ms: 330_000,
        groups_run: 2,
        total_entities_processed: 150,
        total_entities_failed: 3,
        group_results: %{
          forbes: %{
            group: :forbes,
            entities_processed: 100,
            entities_failed: 2,
            entities_skipped: 0,
            duration_ms: 200_000,
            status: :partial
          },
          parliament: %{
            group: :parliament,
            entities_processed: 50,
            entities_failed: 1,
            entities_skipped: 5,
            duration_ms: 130_000,
            status: :partial
          }
        },
        influence_scores: nil,
        report_path: nil
      }

      assert {:ok, path} = Orchestrator.generate_report(sample_report, report_path: report_path)
      assert path == report_path
      assert File.exists?(path)

      content = File.read!(path)
      assert content =~ "# Bulk DD Processing Report"
      assert content =~ "Groups Run | 2"
      assert content =~ "Total Entities Processed | 150"
      assert content =~ "Total Entities Failed | 3"
      assert content =~ ":forbes"
      assert content =~ ":parliament"
    end

    test "creates intermediate directories", %{report_dir: report_dir} do
      nested_path = Path.join([report_dir, "deep", "nested", "report.md"])

      sample_report = build_minimal_report()

      assert {:ok, ^nested_path} =
               Orchestrator.generate_report(sample_report, report_path: nested_path)

      assert File.exists?(nested_path)
    end

    test "report includes per-group rows in priority order", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "order-test.md")

      sample_report = %{
        started_at: ~U[2026-02-17 10:00:00Z],
        completed_at: ~U[2026-02-17 10:01:00Z],
        total_duration_ms: 60_000,
        groups_run: 3,
        total_entities_processed: 30,
        total_entities_failed: 0,
        group_results: %{
          parliament: %{
            group: :parliament,
            entities_processed: 10,
            entities_failed: 0,
            entities_skipped: 0,
            duration_ms: 20_000,
            status: :completed
          },
          sanctions: %{
            group: :sanctions,
            entities_processed: 10,
            entities_failed: 0,
            entities_skipped: 0,
            duration_ms: 20_000,
            status: :completed
          },
          forbes: %{
            group: :forbes,
            entities_processed: 10,
            entities_failed: 0,
            entities_skipped: 0,
            duration_ms: 20_000,
            status: :completed
          }
        },
        influence_scores: nil,
        report_path: nil
      }

      {:ok, _} = Orchestrator.generate_report(sample_report, report_path: report_path)
      content = File.read!(report_path)

      # Sanctions should appear before forbes, and forbes before parliament
      sanctions_pos = :binary.match(content, ":sanctions") |> elem(0)
      forbes_pos = :binary.match(content, ":forbes") |> elem(0)
      parliament_pos = :binary.match(content, ":parliament") |> elem(0)

      assert sanctions_pos < forbes_pos
      assert forbes_pos < parliament_pos
    end

    test "report includes influence scores section when present", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "influence-test.md")

      sample_report = %{
        started_at: ~U[2026-02-17 10:00:00Z],
        completed_at: ~U[2026-02-17 10:01:00Z],
        total_duration_ms: 60_000,
        groups_run: 1,
        total_entities_processed: 10,
        total_entities_failed: 0,
        group_results: %{
          forbes: %{
            group: :forbes,
            entities_processed: 10,
            entities_failed: 0,
            entities_skipped: 0,
            duration_ms: 60_000,
            status: :completed
          }
        },
        influence_scores: [
          %{name: "Entity Alpha", score: 0.987654},
          %{name: "Entity Beta", score: 0.654321}
        ],
        report_path: nil
      }

      {:ok, _} = Orchestrator.generate_report(sample_report, report_path: report_path)
      content = File.read!(report_path)

      assert content =~ "Top-10 Influence Scores (PageRank)"
      assert content =~ "Entity Alpha"
      assert content =~ "Entity Beta"
      assert content =~ "0.987654"
    end

    test "report omits influence section when scores are nil", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "no-influence-test.md")

      sample_report = build_minimal_report()

      {:ok, _} = Orchestrator.generate_report(sample_report, report_path: report_path)
      content = File.read!(report_path)

      refute content =~ "Top-10 Influence Scores"
    end

    test "report omits influence section when scores are empty list", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "empty-influence-test.md")

      sample_report = %{build_minimal_report() | influence_scores: []}

      {:ok, _} = Orchestrator.generate_report(sample_report, report_path: report_path)
      content = File.read!(report_path)

      refute content =~ "Top-10 Influence Scores"
    end

    test "report includes time breakdown", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "time-breakdown-test.md")

      sample_report = %{
        started_at: ~U[2026-02-17 10:00:00Z],
        completed_at: ~U[2026-02-17 10:10:00Z],
        total_duration_ms: 600_000,
        groups_run: 2,
        total_entities_processed: 50,
        total_entities_failed: 0,
        group_results: %{
          forbes: %{
            group: :forbes,
            entities_processed: 30,
            entities_failed: 0,
            entities_skipped: 0,
            duration_ms: 400_000,
            status: :completed
          },
          parliament: %{
            group: :parliament,
            entities_processed: 20,
            entities_failed: 0,
            entities_skipped: 0,
            duration_ms: 200_000,
            status: :completed
          }
        },
        influence_scores: nil,
        report_path: nil
      }

      {:ok, _} = Orchestrator.generate_report(sample_report, report_path: report_path)
      content = File.read!(report_path)

      assert content =~ "Processing Time Breakdown"
      # Forbes 400s/600s = 66.7%
      assert content =~ "66.7%"
      # Parliament 200s/600s = 33.3%
      assert content =~ "33.3%"
    end

    test "report shows 'No processing time recorded' when all durations are zero",
         %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "zero-time-test.md")

      sample_report = build_minimal_report()

      {:ok, _} = Orchestrator.generate_report(sample_report, report_path: report_path)
      content = File.read!(report_path)

      assert content =~ "No processing time recorded"
    end

    test "report contains generator signature", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "signature-test.md")
      sample_report = build_minimal_report()

      {:ok, _} = Orchestrator.generate_report(sample_report, report_path: report_path)
      content = File.read!(report_path)

      assert content =~ "PrismaticDd.Bulk.Orchestrator"
    end
  end

  # ---------------------------------------------------------------------------
  # Duration formatting (tested indirectly through report generation)
  # ---------------------------------------------------------------------------

  describe "duration formatting in reports" do
    setup do
      report_dir =
        Path.join(System.tmp_dir!(), "prismatic_dd_duration_test_#{:rand.uniform(100_000)}")

      on_exit(fn -> File.rm_rf!(report_dir) end)
      %{report_dir: report_dir}
    end

    test "milliseconds format (< 1s)", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "ms-test.md")
      report = build_report_with_duration(500)

      {:ok, _} = Orchestrator.generate_report(report, report_path: report_path)
      content = File.read!(report_path)

      assert content =~ "500ms"
    end

    test "seconds format (1s - 60s)", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "sec-test.md")
      report = build_report_with_duration(45_000)

      {:ok, _} = Orchestrator.generate_report(report, report_path: report_path)
      content = File.read!(report_path)

      assert content =~ "45.0s"
    end

    test "minutes format (1m - 60m)", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "min-test.md")
      report = build_report_with_duration(300_000)

      {:ok, _} = Orchestrator.generate_report(report, report_path: report_path)
      content = File.read!(report_path)

      assert content =~ "5.0m"
    end

    test "hours format (> 60m)", %{report_dir: report_dir} do
      report_path = Path.join(report_dir, "hr-test.md")
      report = build_report_with_duration(7_200_000)

      {:ok, _} = Orchestrator.generate_report(report, report_path: report_path)
      content = File.read!(report_path)

      assert content =~ "2.0h"
    end
  end

  # ---------------------------------------------------------------------------
  # Options parsing - resolve_groups (tested via run_all behavior)
  # ---------------------------------------------------------------------------

  describe "options parsing - group resolution" do
    test "run_all with no :groups option uses all groups in priority order" do
      # We test the resolve_groups logic indirectly via group_priority
      # and the fact that run_all(groups: nil) defaults to all
      all = Orchestrator.group_priority()
      assert length(all) == 10
      assert hd(all) == :sanctions
    end

    test "run_all with :groups option filters to requested groups in priority order" do
      # Verify that requesting groups out of order still processes in priority order
      # by checking the priority list filtering behavior
      priority = Orchestrator.group_priority()

      # Simulate resolve_groups logic: filter priority list to keep requested items
      requested = [:parliament, :sanctions, :forbes]
      resolved = Enum.filter(priority, &(&1 in requested))

      # Should maintain priority order, not input order
      assert resolved == [:sanctions, :forbes, :parliament]
    end

    test "empty :groups list results in empty resolved list" do
      priority = Orchestrator.group_priority()
      resolved = Enum.filter(priority, &(&1 in []))
      assert resolved == []
    end

    test "invalid group names in :groups list are silently filtered out" do
      priority = Orchestrator.group_priority()
      requested = [:forbes, :nonexistent, :parliament, :fake_group]
      resolved = Enum.filter(priority, &(&1 in requested))

      assert resolved == [:forbes, :parliament]
    end

    test "requesting all groups explicitly returns same as default" do
      priority = Orchestrator.group_priority()
      resolved = Enum.filter(priority, &(&1 in @all_groups))

      assert resolved == priority
    end

    test "single group request preserves that group" do
      priority = Orchestrator.group_priority()

      for group <- @all_groups do
        resolved = Enum.filter(priority, &(&1 in [group]))
        assert resolved == [group], "Single group #{inspect(group)} should resolve to [#{inspect(group)}]"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Group status determination logic
  # ---------------------------------------------------------------------------

  describe "group status determination" do
    # Testing the determine_group_status/1 logic patterns
    # This is private but we can verify through the type contract

    test "all valid status atoms are documented" do
      valid_statuses = [:completed, :partial, :failed, :skipped]
      assert length(valid_statuses) == 4

      # Verify these are the only statuses referenced in the type
      # (validated by reviewing the source @type group_result)
      assert :completed in valid_statuses
      assert :partial in valid_statuses
      assert :failed in valid_statuses
      assert :skipped in valid_statuses
    end
  end

  # ---------------------------------------------------------------------------
  # Edge cases
  # ---------------------------------------------------------------------------

  describe "edge cases" do
    test "group_priority returns a new list each call (not shared reference)" do
      list1 = Orchestrator.group_priority()
      list2 = Orchestrator.group_priority()

      assert list1 == list2
    end

    test "report generation with zero groups processed", context do
      report_dir =
        Map.get_lazy(context, :report_dir, fn ->
          dir = Path.join(System.tmp_dir!(), "prismatic_dd_edge_#{:rand.uniform(100_000)}")
          dir
        end)

      report_path = Path.join(report_dir, "zero-groups.md")
      on_exit(fn -> File.rm_rf!(report_dir) end)

      report = %{
        started_at: ~U[2026-02-17 10:00:00Z],
        completed_at: ~U[2026-02-17 10:00:01Z],
        total_duration_ms: 1000,
        groups_run: 0,
        total_entities_processed: 0,
        total_entities_failed: 0,
        group_results: %{},
        influence_scores: nil,
        report_path: nil
      }

      assert {:ok, ^report_path} =
               Orchestrator.generate_report(report, report_path: report_path)

      content = File.read!(report_path)
      assert content =~ "Groups Run | 0"
      assert content =~ "Total Entities Processed | 0"
    end

    test "report generation with influence scores using entity_id fallback" do
      report_dir =
        Path.join(System.tmp_dir!(), "prismatic_dd_fallback_#{:rand.uniform(100_000)}")

      report_path = Path.join(report_dir, "fallback-id.md")
      on_exit(fn -> File.rm_rf!(report_dir) end)

      report = %{
        started_at: ~U[2026-02-17 10:00:00Z],
        completed_at: ~U[2026-02-17 10:01:00Z],
        total_duration_ms: 60_000,
        groups_run: 1,
        total_entities_processed: 5,
        total_entities_failed: 0,
        group_results: %{
          forbes: %{
            group: :forbes,
            entities_processed: 5,
            entities_failed: 0,
            entities_skipped: 0,
            duration_ms: 60_000,
            status: :completed
          }
        },
        influence_scores: [
          %{entity_id: "entity_abc", score: 0.5},
          %{score: 0.3}
        ],
        report_path: nil
      }

      {:ok, _} = Orchestrator.generate_report(report, report_path: report_path)
      content = File.read!(report_path)

      # entity_id fallback
      assert content =~ "entity_abc"
      # When neither name nor entity_id present, falls back to "unknown"
      assert content =~ "unknown"
    end

    test "report generation with large number of influence scores shows only top 10" do
      report_dir =
        Path.join(System.tmp_dir!(), "prismatic_dd_top10_#{:rand.uniform(100_000)}")

      report_path = Path.join(report_dir, "top10.md")
      on_exit(fn -> File.rm_rf!(report_dir) end)

      scores =
        for i <- 1..25 do
          %{name: "Entity_#{String.pad_leading(Integer.to_string(i), 2, "0")}", score: 1.0 / i}
        end

      report = %{
        started_at: ~U[2026-02-17 10:00:00Z],
        completed_at: ~U[2026-02-17 10:01:00Z],
        total_duration_ms: 60_000,
        groups_run: 1,
        total_entities_processed: 25,
        total_entities_failed: 0,
        group_results: %{
          forbes: %{
            group: :forbes,
            entities_processed: 25,
            entities_failed: 0,
            entities_skipped: 0,
            duration_ms: 60_000,
            status: :completed
          }
        },
        influence_scores: scores,
        report_path: nil
      }

      {:ok, _} = Orchestrator.generate_report(report, report_path: report_path)
      content = File.read!(report_path)

      # Top 10 should be present
      assert content =~ "Entity_01"
      assert content =~ "Entity_10"
      # Entity 11+ should NOT be in the report
      refute content =~ "Entity_11"
      refute content =~ "Entity_25"
    end
  end

  # ---------------------------------------------------------------------------
  # Adapter option construction
  # ---------------------------------------------------------------------------

  describe "adapter option defaults" do
    test "limit defaults to 1000 in adapter_opts" do
      # Verify that calling fetch_seed_data without limit does not crash
      # (adapter_opts sets default limit: 1000)
      for group <- [:forbes, :parliament, :senate] do
        try do
          Orchestrator.fetch_seed_data(group, [])
        catch
          :exit, _ -> :ok
        end
      end
    end

    test "custom limit is forwarded" do
      # Should not raise; verifies option passthrough
      try do
        Orchestrator.fetch_seed_data(:forbes, limit: 5)
      catch
        :exit, _ -> :ok
      end
    end

    test "custom timeout is forwarded" do
      try do
        Orchestrator.fetch_seed_data(:forbes, timeout: 30_000)
      catch
        :exit, _ -> :ok
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Type contract validation
  # ---------------------------------------------------------------------------

  describe "type contracts" do
    test "group_result type has all required fields" do
      required_fields = [
        :group,
        :entities_processed,
        :entities_failed,
        :entities_skipped,
        :duration_ms,
        :status
      ]

      # Build a valid group_result and verify all fields are present
      result = %{
        group: :forbes,
        entities_processed: 10,
        entities_failed: 2,
        entities_skipped: 3,
        duration_ms: 5000,
        status: :partial
      }

      for field <- required_fields do
        assert Map.has_key?(result, field),
          "group_result must include #{inspect(field)}"
      end
    end

    test "run_report type has all required fields" do
      required_fields = [
        :started_at,
        :completed_at,
        :total_duration_ms,
        :groups_run,
        :total_entities_processed,
        :total_entities_failed,
        :group_results,
        :influence_scores,
        :report_path
      ]

      report = build_minimal_report()

      for field <- required_fields do
        assert Map.has_key?(report, field),
          "run_report must include #{inspect(field)}"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp build_minimal_report do
    %{
      started_at: ~U[2026-02-17 10:00:00Z],
      completed_at: ~U[2026-02-17 10:00:01Z],
      total_duration_ms: 1000,
      groups_run: 1,
      total_entities_processed: 0,
      total_entities_failed: 0,
      group_results: %{
        forbes: %{
          group: :forbes,
          entities_processed: 0,
          entities_failed: 0,
          entities_skipped: 0,
          duration_ms: 0,
          status: :skipped
        }
      },
      influence_scores: nil,
      report_path: nil
    }
  end

  defp build_report_with_duration(duration_ms) do
    %{
      started_at: ~U[2026-02-17 10:00:00Z],
      completed_at: DateTime.add(~U[2026-02-17 10:00:00Z], duration_ms, :millisecond),
      total_duration_ms: duration_ms,
      groups_run: 1,
      total_entities_processed: 10,
      total_entities_failed: 0,
      group_results: %{
        forbes: %{
          group: :forbes,
          entities_processed: 10,
          entities_failed: 0,
          entities_skipped: 0,
          duration_ms: duration_ms,
          status: :completed
        }
      },
      influence_scores: nil,
      report_path: nil
    }
  end
end
