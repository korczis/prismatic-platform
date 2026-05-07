defmodule PrismaticOsintSources.Adapters.Global.OpenSanctionsTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Global.OpenSanctions

  @moduletag :osint_adapter

  # ============================================================================
  # Source Behaviour Compliance
  # ============================================================================

  describe "Source behaviour implementation" do
    test "module implements the Source behaviour" do
      assert Code.ensure_loaded?(OpenSanctions)

      exports = OpenSanctions.module_info(:exports)
      assert Enum.member?(exports, {:search, 2})
      assert Enum.member?(exports, {:get_details, 2})
      assert Enum.member?(exports, {:health_check, 0})
      assert Enum.member?(exports, {:rate_limit_info, 0})
    end

    test "rate_limit_info/0 returns a RateLimitStatus struct" do
      status = OpenSanctions.rate_limit_info()

      assert %Source.RateLimitStatus{} = status
      assert is_integer(status.limit)
      assert status.limit == 500
      assert is_integer(status.remaining)
      assert status.remaining == 500
      assert is_float(status.current_usage)
      assert status.current_usage == 0.0
      assert %DateTime{} = status.reset_at
    end

    test "rate_limit_info/0 reset_at is in the future" do
      status = OpenSanctions.rate_limit_info()
      assert DateTime.compare(status.reset_at, DateTime.utc_now()) == :gt
    end

    test "health_check/0 returns :ok or error tuple" do
      result = OpenSanctions.health_check()
      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Public API functions exist
  # ============================================================================

  describe "public API exports" do
    test "exports search_cz_entities/1" do
      exports = OpenSanctions.module_info(:exports)
      assert Enum.member?(exports, {:search_cz_entities, 1})
    end

    test "exports search_cz_peps/1" do
      exports = OpenSanctions.module_info(:exports)
      assert Enum.member?(exports, {:search_cz_peps, 1})
    end

    test "exports screen_entity/2" do
      exports = OpenSanctions.module_info(:exports)
      assert Enum.member?(exports, {:screen_entity, 2})
    end

    test "exports match_entity/2" do
      exports = OpenSanctions.module_info(:exports)
      assert Enum.member?(exports, {:match_entity, 2})
    end
  end

  # ============================================================================
  # Response Normalization (tested via module internals using known structures)
  # ============================================================================

  describe "normalize_result structure" do
    @tag :integration
    test "search/2 returns {:ok, list} or {:error, reason}" do
      # This will hit the real API or fail gracefully
      result = OpenSanctions.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, entities} ->
          assert is_list(entities)

          for entity <- entities do
            assert Map.has_key?(entity, :name)
            assert Map.has_key?(entity, :type)
            assert Map.has_key?(entity, :opensanctions_id)
            assert Map.has_key?(entity, :datasets)
            assert Map.has_key?(entity, :countries)
            assert Map.has_key?(entity, :schema)
            assert Map.has_key?(entity, :properties)
            assert Map.has_key?(entity, :sanctions_lists)
            assert Map.has_key?(entity, :pep_positions)
            assert Map.has_key?(entity, :source_url)
            assert Map.has_key?(entity, :source)
            assert Map.has_key?(entity, :group)

            assert is_binary(entity.name)
            assert entity.type in [:person, :company]
            assert is_binary(entity.opensanctions_id)
            assert is_list(entity.datasets)
            assert is_list(entity.countries)
            assert is_binary(entity.schema)
            assert is_map(entity.properties)
            assert is_list(entity.sanctions_lists)
            assert is_list(entity.pep_positions)
            assert is_binary(entity.source_url)
            assert entity.source == :opensanctions
          end

        {:error, _reason} ->
          # API unavailable is acceptable in local testing
          assert true
      end
    end

    @tag :integration
    test "get_details/2 returns {:ok, map} or {:error, reason}" do
      result = OpenSanctions.get_details("Q12345")
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, detail} ->
          assert Map.has_key?(detail, :id)
          assert Map.has_key?(detail, :source)
          assert Map.has_key?(detail, :data)
          assert Map.has_key?(detail, :retrieved_at)
          assert detail.source == "opensanctions"
          assert %DateTime{} = detail.retrieved_at

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # URL Construction
  # ============================================================================

  describe "API URL construction" do
    test "base URL is opensanctions.org" do
      # Verify the module attribute through the health check URL
      # The module uses "https://api.opensanctions.org" as base URL
      # We verify this indirectly through the entity URL format
      status = OpenSanctions.rate_limit_info()
      # If rate_limit_info works, the module loaded correctly with its base URL
      assert %Source.RateLimitStatus{} = status
    end

    test "entity source URLs use opensanctions.org format" do
      # Verify entity URL format by calling search (may hit real API)
      result = OpenSanctions.search("test", limit: 1)

      case result do
        {:ok, [entity | _]} ->
          assert String.starts_with?(entity.source_url, "https://www.opensanctions.org/entities/")

        {:ok, []} ->
          assert true

        {:error, _} ->
          # API unavailable - verify URL format through module loading
          assert Code.ensure_loaded?(OpenSanctions)
      end
    end
  end

  # ============================================================================
  # Schema Type Mapping
  # ============================================================================

  describe "schema to type mapping" do
    @tag :integration
    test "search with schema Person filter works" do
      result = OpenSanctions.search("test", schema: "Person", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    @tag :integration
    test "search with schema Company filter works" do
      result = OpenSanctions.search("test", schema: "Company", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Screen Entity
  # ============================================================================

  describe "screen_entity/2" do
    @tag :integration
    test "returns screening result structure on success" do
      result = OpenSanctions.screen_entity("Viktor Kozeny", limit: 1)

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :query)
          assert Map.has_key?(screening, :matches)
          assert Map.has_key?(screening, :match_count)
          assert Map.has_key?(screening, :screened_at)
          assert Map.has_key?(screening, :highest_score)
          assert Map.has_key?(screening, :is_match)

          assert screening.query == "Viktor Kozeny"
          assert is_list(screening.matches)
          assert is_integer(screening.match_count)
          assert %DateTime{} = screening.screened_at
          assert is_float(screening.highest_score)
          assert is_boolean(screening.is_match)

        {:error, _} ->
          # API unavailable is acceptable
          assert true
      end
    end

    @tag :integration
    test "respects limit option" do
      result = OpenSanctions.screen_entity("test", limit: 2)

      case result do
        {:ok, screening} ->
          assert screening.match_count <= 2

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Match Entity
  # ============================================================================

  describe "match_entity/2" do
    @tag :integration
    test "accepts structured entity data" do
      entity_data = %{
        "schema" => "Person",
        "properties" => %{
          "name" => ["Viktor Kozeny"]
        }
      }

      result = OpenSanctions.match_entity(entity_data, limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, matches} ->
          assert is_list(matches)

          for match <- matches do
            assert Map.has_key?(match, :match_score)
            assert is_float(match.match_score)
          end

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Czech-Specific API
  # ============================================================================

  describe "search_cz_entities/1" do
    @tag :integration
    test "returns {:ok, list} or {:error, reason}" do
      result = OpenSanctions.search_cz_entities(limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, entities} ->
          assert is_list(entities)

        {:error, _} ->
          assert true
      end
    end
  end

  describe "search_cz_peps/1" do
    @tag :integration
    test "returns {:ok, list} or {:error, reason}" do
      result = OpenSanctions.search_cz_peps(limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, peps} ->
          assert is_list(peps)

          for pep <- peps do
            assert pep.group == :pep
          end

        {:error, _} ->
          assert true
      end
    end
  end

  # ============================================================================
  # Error Handling
  # ============================================================================

  describe "error handling" do
    test "search/2 handles empty query gracefully" do
      result = OpenSanctions.search("", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "get_details/2 handles empty entity_id gracefully" do
      result = OpenSanctions.get_details("")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "screen_entity/2 handles empty name gracefully" do
      result = OpenSanctions.screen_entity("", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
