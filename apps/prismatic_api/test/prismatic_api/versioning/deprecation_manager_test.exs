defmodule PrismaticApi.Versioning.DeprecationManagerTest do
  @moduledoc """
  Comprehensive tests for Deprecation Manager.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Versioning.DeprecationManager

  setup do
    case GenServer.whereis(DeprecationManager) do
      nil -> start_supervised!(DeprecationManager)
      _pid -> :ok
    end

    :ok
  end

  describe "deprecate/2" do
    test "deprecates a feature" do
      result =
        DeprecationManager.deprecate(:test_feature, %{
          sunset_date: Date.add(Date.utc_today(), 90),
          replacement: :new_feature,
          message: "Use new_feature instead"
        })

      assert result == :ok
    end
  end

  describe "get_deprecation/1" do
    test "returns deprecation info for existing feature" do
      DeprecationManager.deprecate(:existing_feature, %{
        sunset_date: Date.add(Date.utc_today(), 90),
        message: "Test deprecation"
      })

      result = DeprecationManager.get_deprecation(:existing_feature)
      assert {:ok, deprecation} = result
      assert deprecation.feature_id == :existing_feature
    end

    test "returns error for non-existent feature" do
      result = DeprecationManager.get_deprecation(:nonexistent_feature)
      assert result == {:error, :not_found}
    end
  end

  describe "deprecated?/1" do
    test "returns true for deprecated feature" do
      DeprecationManager.deprecate(:deprecated_check, %{
        sunset_date: Date.add(Date.utc_today(), 90)
      })

      assert DeprecationManager.deprecated?(:deprecated_check) == true
    end

    test "returns false for non-deprecated feature" do
      assert DeprecationManager.deprecated?(:not_deprecated) == false
    end
  end

  describe "sunset?/1" do
    test "returns false for feature with future sunset date" do
      DeprecationManager.deprecate(:future_sunset, %{
        sunset_date: Date.add(Date.utc_today(), 90)
      })

      assert DeprecationManager.sunset?(:future_sunset) == false
    end

    test "returns true for feature with past sunset date" do
      DeprecationManager.deprecate(:past_sunset, %{
        sunset_date: Date.add(Date.utc_today(), -1)
      })

      assert DeprecationManager.sunset?(:past_sunset) == true
    end

    test "returns false for non-deprecated feature" do
      assert DeprecationManager.sunset?(:non_deprecated_sunset) == false
    end
  end

  describe "list_deprecations/0" do
    test "returns list of deprecations" do
      result = DeprecationManager.list_deprecations()
      assert is_list(result)
    end
  end

  describe "list_active_deprecations/0" do
    test "returns list of active deprecations" do
      result = DeprecationManager.list_active_deprecations()
      assert is_list(result)
    end
  end

  describe "remove_deprecation/1" do
    test "removes a deprecation" do
      DeprecationManager.deprecate(:to_remove, %{
        sunset_date: Date.add(Date.utc_today(), 90)
      })

      result = DeprecationManager.remove_deprecation(:to_remove)
      assert result == :ok

      assert DeprecationManager.get_deprecation(:to_remove) == {:error, :not_found}
    end
  end

  describe "update_sunset_date/2" do
    test "updates sunset date for existing deprecation" do
      DeprecationManager.deprecate(:update_sunset, %{
        sunset_date: Date.add(Date.utc_today(), 90)
      })

      new_date = Date.add(Date.utc_today(), 180)
      result = DeprecationManager.update_sunset_date(:update_sunset, new_date)
      assert result == :ok

      {:ok, deprecation} = DeprecationManager.get_deprecation(:update_sunset)
      assert deprecation.sunset_date == new_date
    end

    test "returns error for non-existent deprecation" do
      result = DeprecationManager.update_sunset_date(:nonexistent, Date.utc_today())
      assert result == {:error, :not_found}
    end
  end

  describe "usage_stats/0" do
    test "returns usage statistics map" do
      result = DeprecationManager.usage_stats()
      assert is_map(result)
    end
  end

  describe "generate_report/0" do
    test "generates deprecation report string" do
      result = DeprecationManager.generate_report()
      assert is_binary(result)
      assert String.contains?(result, "# API Deprecation Report")
    end
  end
end
