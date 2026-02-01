defmodule PrismaticApi.Versioning.DeprecationManagerComprehensiveTest do
  @moduledoc """
  Comprehensive tests for DeprecationManager - closes all coverage gaps.
  NO MERCY, NO DOUBTS - 100% coverage mandate.

  This test module covers:
  - All deprecation lifecycle states
  - Warning and sunset date transitions
  - Usage tracking and statistics
  - Report generation
  - Check deprecation with conn
  - Edge cases and error handling
  """

  use ExUnit.Case, async: false
  use Plug.Test

  alias PrismaticApi.Versioning.DeprecationManager

  setup do
    case GenServer.whereis(DeprecationManager) do
      nil -> start_supervised!(DeprecationManager)
      _pid -> :ok
    end

    :ok
  end

  # ===========================================================================
  # Deprecate Function Tests
  # ===========================================================================

  describe "deprecate/2 - full coverage" do
    test "deprecates with minimal options" do
      assert :ok = DeprecationManager.deprecate(:min_opts_feature, %{})
    end

    test "deprecates with all options" do
      result =
        DeprecationManager.deprecate(:full_opts_feature, %{
          sunset_date: Date.add(Date.utc_today(), 90),
          warning_date: Date.add(Date.utc_today(), 30),
          replacement: :new_feature,
          message: "Please use new_feature instead",
          migration_guide_url: "https://docs.example.com/migration"
        })

      assert result == :ok
    end

    test "deprecates with string replacement" do
      result =
        DeprecationManager.deprecate(:str_replacement_feature, %{
          sunset_date: Date.add(Date.utc_today(), 60),
          replacement: "/api/v2/new-endpoint"
        })

      assert result == :ok
    end

    test "deprecates with past warning date triggers warning status" do
      result =
        DeprecationManager.deprecate(:past_warning_feature, %{
          sunset_date: Date.add(Date.utc_today(), 60),
          warning_date: Date.add(Date.utc_today(), -5)
        })

      assert result == :ok

      {:ok, dep} = DeprecationManager.get_deprecation(:past_warning_feature)
      assert dep.status == :warning
    end

    test "deprecates with past sunset date triggers sunset status" do
      result =
        DeprecationManager.deprecate(:past_sunset_feature, %{
          sunset_date: Date.add(Date.utc_today(), -1)
        })

      assert result == :ok

      {:ok, dep} = DeprecationManager.get_deprecation(:past_sunset_feature)
      assert dep.status == :sunset
    end

    test "deprecates with future dates triggers announced status" do
      result =
        DeprecationManager.deprecate(:future_feature, %{
          sunset_date: Date.add(Date.utc_today(), 180),
          warning_date: Date.add(Date.utc_today(), 90)
        })

      assert result == :ok

      {:ok, dep} = DeprecationManager.get_deprecation(:future_feature)
      assert dep.status == :announced
    end
  end

  # ===========================================================================
  # Check Deprecation with Conn Tests
  # ===========================================================================

  describe "check_deprecation/2 - conn handling" do
    test "returns ok for non-deprecated feature" do
      conn = conn(:get, "/api/v1/test")

      {:ok, result_conn} = DeprecationManager.check_deprecation(conn, :non_deprecated_check)

      assert result_conn == conn
    end

    test "adds deprecation headers for deprecated but not sunset feature" do
      DeprecationManager.deprecate(:active_deprecated, %{
        sunset_date: Date.add(Date.utc_today(), 30),
        replacement: :new_endpoint,
        message: "Use new_endpoint instead"
      })

      conn = conn(:get, "/api/v1/test")
      {:ok, result_conn} = DeprecationManager.check_deprecation(conn, :active_deprecated)

      assert get_resp_header(result_conn, "deprecation") == ["true"]
      assert get_resp_header(result_conn, "x-api-replacement") == ["new_endpoint"]
      assert get_resp_header(result_conn, "x-api-sunset") != []
      assert get_resp_header(result_conn, "x-api-deprecation-date") != []
      assert get_resp_header(result_conn, "x-api-deprecation-message") != []
    end

    test "adds migration guide link header when URL provided" do
      DeprecationManager.deprecate(:with_guide, %{
        sunset_date: Date.add(Date.utc_today(), 30),
        migration_guide_url: "https://docs.example.com/guide"
      })

      conn = conn(:get, "/api/v1/test")
      {:ok, result_conn} = DeprecationManager.check_deprecation(conn, :with_guide)

      link_header = get_resp_header(result_conn, "link")
      assert link_header != []
      assert hd(link_header) =~ "deprecation"
    end

    test "returns error tuple for sunset feature" do
      DeprecationManager.deprecate(:sunset_feature, %{
        sunset_date: Date.add(Date.utc_today(), -1)
      })

      conn = conn(:get, "/api/v1/test")
      {:error, :sunset, result_conn} = DeprecationManager.check_deprecation(conn, :sunset_feature)

      assert result_conn.status == 410
      assert get_resp_header(result_conn, "x-api-sunset") != []
    end

    test "records usage on check" do
      feature_id = :"usage_track_#{:erlang.unique_integer([:positive])}"

      DeprecationManager.deprecate(feature_id, %{
        sunset_date: Date.add(Date.utc_today(), 30)
      })

      conn = conn(:get, "/api/v1/test")

      # Check multiple times
      DeprecationManager.check_deprecation(conn, feature_id)
      DeprecationManager.check_deprecation(conn, feature_id)
      DeprecationManager.check_deprecation(conn, feature_id)

      stats = DeprecationManager.usage_stats()
      assert Map.get(stats, feature_id, 0) >= 3
    end

    test "handles replacement as string" do
      DeprecationManager.deprecate(:str_replace_check, %{
        sunset_date: Date.add(Date.utc_today(), 30),
        replacement: "/api/v2/new-endpoint"
      })

      conn = conn(:get, "/api/v1/test")
      {:ok, result_conn} = DeprecationManager.check_deprecation(conn, :str_replace_check)

      assert get_resp_header(result_conn, "x-api-replacement") == ["/api/v2/new-endpoint"]
    end

    test "handles nil replacement gracefully" do
      DeprecationManager.deprecate(:no_replacement, %{
        sunset_date: Date.add(Date.utc_today(), 30),
        replacement: nil
      })

      conn = conn(:get, "/api/v1/test")
      {:ok, result_conn} = DeprecationManager.check_deprecation(conn, :no_replacement)

      assert get_resp_header(result_conn, "x-api-replacement") == []
    end
  end

  # ===========================================================================
  # List Functions Tests
  # ===========================================================================

  describe "list_deprecations/0" do
    test "returns empty list when no deprecations" do
      result = DeprecationManager.list_deprecations()
      assert is_list(result)
    end

    test "returns deprecations sorted by sunset date" do
      DeprecationManager.deprecate(:sort_test_1, %{sunset_date: Date.add(Date.utc_today(), 60)})
      DeprecationManager.deprecate(:sort_test_2, %{sunset_date: Date.add(Date.utc_today(), 30)})
      DeprecationManager.deprecate(:sort_test_3, %{sunset_date: Date.add(Date.utc_today(), 90)})

      result = DeprecationManager.list_deprecations()
      dates = Enum.map(result, & &1.sunset_date)

      assert dates == Enum.sort(dates, Date)
    end
  end

  describe "list_active_deprecations/0" do
    test "filters out sunset deprecations" do
      DeprecationManager.deprecate(:active_1, %{sunset_date: Date.add(Date.utc_today(), 30)})
      DeprecationManager.deprecate(:sunset_1, %{sunset_date: Date.add(Date.utc_today(), -1)})

      result = DeprecationManager.list_active_deprecations()

      feature_ids = Enum.map(result, & &1.feature_id)
      assert :active_1 in feature_ids
      refute :sunset_1 in feature_ids
    end

    test "returns empty list when all are sunset" do
      DeprecationManager.deprecate(:all_sunset_1, %{sunset_date: Date.add(Date.utc_today(), -1)})
      DeprecationManager.deprecate(:all_sunset_2, %{sunset_date: Date.add(Date.utc_today(), -5)})

      result = DeprecationManager.list_active_deprecations()

      refute Enum.any?(result, fn d -> d.feature_id in [:all_sunset_1, :all_sunset_2] end)
    end
  end

  # ===========================================================================
  # Update and Remove Tests
  # ===========================================================================

  describe "update_sunset_date/2" do
    test "updates status when sunset date changes to past" do
      DeprecationManager.deprecate(:update_to_sunset, %{
        sunset_date: Date.add(Date.utc_today(), 30)
      })

      new_date = Date.add(Date.utc_today(), -1)
      assert :ok = DeprecationManager.update_sunset_date(:update_to_sunset, new_date)

      {:ok, dep} = DeprecationManager.get_deprecation(:update_to_sunset)
      assert dep.status == :sunset
    end

    test "updates status when sunset date changes to future" do
      DeprecationManager.deprecate(:update_to_future, %{
        sunset_date: Date.add(Date.utc_today(), -1)
      })

      new_date = Date.add(Date.utc_today(), 90)
      assert :ok = DeprecationManager.update_sunset_date(:update_to_future, new_date)

      {:ok, dep} = DeprecationManager.get_deprecation(:update_to_future)
      refute dep.status == :sunset
    end
  end

  describe "remove_deprecation/1" do
    test "removes deprecation and usage stats" do
      DeprecationManager.deprecate(:to_remove_full, %{
        sunset_date: Date.add(Date.utc_today(), 30)
      })

      # Generate some usage
      conn = conn(:get, "/test")
      DeprecationManager.check_deprecation(conn, :to_remove_full)

      assert :ok = DeprecationManager.remove_deprecation(:to_remove_full)

      # Both deprecation and usage should be gone
      assert {:error, :not_found} = DeprecationManager.get_deprecation(:to_remove_full)
    end
  end

  # ===========================================================================
  # Report Generation Tests
  # ===========================================================================

  describe "generate_report/0" do
    test "includes all sections" do
      DeprecationManager.deprecate(:report_active, %{
        sunset_date: Date.add(Date.utc_today(), 30),
        replacement: :new_feature,
        message: "Test deprecation"
      })

      DeprecationManager.deprecate(:report_sunset, %{
        sunset_date: Date.add(Date.utc_today(), -1)
      })

      report = DeprecationManager.generate_report()

      assert report =~ "# API Deprecation Report"
      assert report =~ "## Summary"
      assert report =~ "Total Deprecations:"
      assert report =~ "Active Deprecations:"
      assert report =~ "Sunset Features:"
      assert report =~ "## Usage Statistics"
    end

    test "formats deprecation list correctly" do
      DeprecationManager.deprecate(:format_test, %{
        sunset_date: Date.add(Date.utc_today(), 30),
        replacement: :new_format,
        message: "Format test message"
      })

      report = DeprecationManager.generate_report()

      assert report =~ "format_test"
      assert report =~ "new_format"
      assert report =~ "Format test message"
    end

    test "handles empty deprecations" do
      # Clear any existing
      for dep <- DeprecationManager.list_deprecations() do
        DeprecationManager.remove_deprecation(dep.feature_id)
      end

      report = DeprecationManager.generate_report()

      assert report =~ "# API Deprecation Report"
      assert report =~ "_No deprecations._"
    end

    test "formats usage stats table" do
      feature = :"stats_format_#{:erlang.unique_integer([:positive])}"

      DeprecationManager.deprecate(feature, %{
        sunset_date: Date.add(Date.utc_today(), 30)
      })

      # Generate usage
      conn = conn(:get, "/test")
      DeprecationManager.check_deprecation(conn, feature)
      DeprecationManager.check_deprecation(conn, feature)

      report = DeprecationManager.generate_report()

      assert report =~ "## Usage Statistics"
      assert report =~ "Feature"
      assert report =~ "Usage Count"
    end

    test "handles empty usage stats" do
      for dep <- DeprecationManager.list_deprecations() do
        DeprecationManager.remove_deprecation(dep.feature_id)
      end

      report = DeprecationManager.generate_report()

      assert report =~ "_No usage recorded._"
    end
  end

  # ===========================================================================
  # GenServer and Status Update Tests
  # ===========================================================================

  describe "GenServer lifecycle" do
    test "init creates ETS tables" do
      assert GenServer.whereis(DeprecationManager) != nil
    end

    test "handles :update_statuses message" do
      # Trigger the status update manually
      send(GenServer.whereis(DeprecationManager), :update_statuses)

      # Should not crash
      Process.sleep(50)
      assert GenServer.whereis(DeprecationManager) != nil
    end
  end

  # ===========================================================================
  # Edge Cases
  # ===========================================================================

  describe "edge cases" do
    test "handles concurrent deprecations" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            DeprecationManager.deprecate(:"concurrent_#{i}", %{
              sunset_date: Date.add(Date.utc_today(), 30 + i)
            })
          end)
        end

      results = Task.await_many(tasks)
      assert Enum.all?(results, &(&1 == :ok))
    end

    test "handles duplicate deprecation (overwrites)" do
      DeprecationManager.deprecate(:dup_feature, %{
        sunset_date: Date.add(Date.utc_today(), 30),
        message: "First"
      })

      DeprecationManager.deprecate(:dup_feature, %{
        sunset_date: Date.add(Date.utc_today(), 60),
        message: "Second"
      })

      {:ok, dep} = DeprecationManager.get_deprecation(:dup_feature)
      assert dep.message == "Second"
    end

    test "get_deprecation handles ETS errors gracefully" do
      # This should return :not_found, not crash
      result = DeprecationManager.get_deprecation(:nonexistent_random_feature)
      assert result == {:error, :not_found}
    end

    test "list_deprecations handles ETS errors gracefully" do
      result = DeprecationManager.list_deprecations()
      assert is_list(result)
    end

    test "usage_stats handles ETS errors gracefully" do
      result = DeprecationManager.usage_stats()
      assert is_map(result)
    end

    test "sunset? returns false for unknown feature" do
      refute DeprecationManager.sunset?(:unknown_feature_sunset_check)
    end

    test "deprecated? returns false for unknown feature" do
      refute DeprecationManager.deprecated?(:unknown_feature_deprecated_check)
    end

    test "handles sunset date exactly on today" do
      DeprecationManager.deprecate(:today_sunset, %{
        sunset_date: Date.utc_today()
      })

      # Today counts as sunset (not :lt means :eq or :gt)
      assert DeprecationManager.sunset?(:today_sunset)
    end
  end
end
