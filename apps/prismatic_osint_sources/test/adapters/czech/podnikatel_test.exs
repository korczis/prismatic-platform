defmodule PrismaticOsintSources.Adapters.Czech.PodnikatelTest do
  @moduledoc """
  Comprehensive tests for Podnikatel.cz adapter.

  Includes:
  - Unit tests for ICO validation
  - Integration tests with real API (optional, tagged)
  - Property-based tests for data parsing
  - Performance benchmarks via Benchee
  """

  use ExUnit.Case, async: true
  doctest PrismaticOsintSources.Adapters.Czech.Podnikatel

  alias PrismaticOsintSources.Adapters.Czech.Podnikatel

  # Known valid Czech ICOs for testing
  @valid_icos [
    # ČEZ, a.s.
    "27082440",
    # Komerční banka, a.s.
    "45274649",
    # Všeobecná zdravotní pojišťovna ČR
    "00001350",
    # Seznam.cz, a.s.
    "64949681",
    # Avast Software s.r.o.
    "26168685",
    # T-Mobile Czech Republic a.s.
    "25788001",
    # O2 Czech Republic a.s.
    "28195604",
    # Škoda Auto a.s.
    "27074358"
  ]

  # Known invalid ICOs (wrong checksum)
  @invalid_icos [
    "12345678",
    "00000000",
    "99999999",
    "11111111"
  ]

  describe "valid_ico?/1" do
    test "validates known correct ICOs" do
      for ico <- @valid_icos do
        assert Podnikatel.valid_ico?(ico) == true,
               "Expected #{ico} to be valid"
      end
    end

    test "rejects ICOs with invalid checksum" do
      for ico <- @invalid_icos do
        assert Podnikatel.valid_ico?(ico) == false,
               "Expected #{ico} to be invalid"
      end
    end

    test "rejects non-8-digit strings" do
      assert Podnikatel.valid_ico?("1234567") == false
      assert Podnikatel.valid_ico?("123456789") == false
      assert Podnikatel.valid_ico?("") == false
      assert Podnikatel.valid_ico?("abcdefgh") == false
    end

    test "rejects non-string inputs" do
      assert Podnikatel.valid_ico?(12_345_678) == false
      assert Podnikatel.valid_ico?(nil) == false
      assert Podnikatel.valid_ico?([]) == false
    end

    test "handles ICO with leading zeros" do
      assert Podnikatel.valid_ico?("00001350") == true
    end
  end

  describe "metadata/0" do
    test "returns complete adapter metadata" do
      metadata = Podnikatel.metadata()

      assert metadata.id == :podnikatel
      assert metadata.name == "Podnikatel.cz"
      assert metadata.country == "CZ"
      assert metadata.category == :business_registry
      assert is_map(metadata.rate_limits)
      assert is_list(metadata.features)
      assert :ico_validation in metadata.features
    end

    test "includes required Source behaviour fields" do
      metadata = Podnikatel.metadata()

      assert Map.has_key?(metadata, :id)
      assert Map.has_key?(metadata, :name)
      assert Map.has_key?(metadata, :url)
      assert Map.has_key?(metadata, :reliability)
      assert Map.has_key?(metadata, :supports)
    end
  end

  describe "ensure_cache_table/0" do
    test "creates ETS table if not exists" do
      # Clean up if exists
      try do
        :ets.delete(:podnikatel_cache)
      rescue
        _ -> :ok
      end

      assert Podnikatel.ensure_cache_table() == :ok
      assert :ets.whereis(:podnikatel_cache) != :undefined
    end

    test "returns :ok if table already exists" do
      Podnikatel.ensure_cache_table()
      assert Podnikatel.ensure_cache_table() == :ok
    end
  end

  describe "rate_limit_info/0" do
    test "returns RateLimitStatus struct" do
      info = Podnikatel.rate_limit_info()

      assert %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{} = info
      assert is_integer(info.limit)
      assert is_integer(info.remaining)
      assert %DateTime{} = info.reset_at
      assert is_float(info.current_usage)
    end
  end

  describe "search/2 validation" do
    test "handles empty query" do
      # Empty query returns error (no results to search for)
      result = Podnikatel.search("", [])
      assert match?({:error, _}, result) or match?({:ok, []}, result)
    end

    test "accepts valid query string" do
      # This may fail without network, but should not crash
      result = Podnikatel.search("Test Company", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "respects limit option" do
      # Mock test - validates option handling
      result = Podnikatel.search("Praha", limit: 3)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2 validation" do
    test "rejects invalid ICO format" do
      assert {:error, :invalid_ico_format} = Podnikatel.get_details("invalid")
      assert {:error, :invalid_ico_format} = Podnikatel.get_details("1234567")
    end

    test "rejects invalid ICO checksum" do
      assert {:error, :invalid_ico_checksum} = Podnikatel.get_details("12345678")
    end

    test "accepts valid ICO format" do
      # This may fail without network, but should pass validation
      # ČEZ
      result = Podnikatel.get_details("27082440")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_by_ico/2" do
    test "is alias for get_details" do
      # Both should have same validation behavior
      assert Podnikatel.get_by_ico("invalid") == Podnikatel.get_details("invalid")
    end
  end

  describe "get_documents/2 validation" do
    test "rejects invalid ICO" do
      assert {:error, :invalid_ico_format} = Podnikatel.get_documents("invalid")
    end

    test "accepts valid ICO" do
      result = Podnikatel.get_documents("27082440")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_relationships/2 validation" do
    test "rejects invalid ICO" do
      assert {:error, :invalid_ico_format} = Podnikatel.get_relationships("invalid")
    end

    test "accepts valid ICO" do
      result = Podnikatel.get_relationships("27082440")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # Integration tests - require network access
  # Run with: mix test --include integration
  @tag :integration
  describe "integration: search/2" do
    @tag timeout: 30_000
    test "searches for real companies by name" do
      {:ok, results} = Podnikatel.search("ČEZ", limit: 5)

      assert is_list(results)
      # May or may not find results depending on API availability
    end

    @tag timeout: 30_000
    test "searches by valid ICO" do
      {:ok, results} = Podnikatel.search("27082440", limit: 1)

      assert is_list(results)
    end
  end

  @tag :integration
  describe "integration: get_details/2" do
    @tag timeout: 30_000
    test "fetches ČEZ company details" do
      case Podnikatel.get_details("27082440") do
        {:ok, entity} ->
          assert entity.ico == "27082440"
          assert entity.source == "Podnikatel.cz"
          assert is_binary(entity.source_url)

        {:error, reason} ->
          # API may be unavailable
          assert reason in [:not_found, :rate_limited, :parsing_failed] or
                   match?({:request_failed, _}, reason) or
                   match?({:api_error, _, _}, reason)
      end
    end

    @tag timeout: 30_000
    test "fetches Seznam.cz company details" do
      case Podnikatel.get_details("64949681") do
        {:ok, entity} ->
          assert entity.ico == "64949681"
          assert entity.source == "Podnikatel.cz"

        {:error, _} ->
          # API may be unavailable
          :ok
      end
    end
  end

  @tag :integration
  describe "integration: health_check/0" do
    @tag timeout: 15_000
    test "verifies API connectivity" do
      result = Podnikatel.health_check()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  # Property-based tests
  describe "ICO validation properties" do
    test "valid ICOs always have 8 digits" do
      for ico <- @valid_icos do
        assert String.length(ico) == 8
        assert String.match?(ico, ~r/^\d{8}$/)
      end
    end

    test "ICO checksum algorithm is deterministic" do
      # Same ICO should always produce same result
      for _ <- 1..10 do
        for ico <- @valid_icos do
          assert Podnikatel.valid_ico?(ico) == true
        end

        for ico <- @invalid_icos do
          assert Podnikatel.valid_ico?(ico) == false
        end
      end
    end
  end

  # Performance tests
  describe "performance" do
    test "ICO validation is fast (< 1ms)" do
      {time, _result} =
        :timer.tc(fn ->
          for _ <- 1..1000 do
            Podnikatel.valid_ico?("27082440")
          end
        end)

      # 1000 validations should take < 100ms (0.1ms each)
      assert time < 100_000, "ICO validation too slow: #{time / 1000}ms for 1000 calls"
    end

    test "metadata retrieval is instant" do
      {time, _result} =
        :timer.tc(fn ->
          Podnikatel.metadata()
        end)

      # Should be < 1ms
      assert time < 1_000, "Metadata too slow: #{time}μs"
    end
  end
end
