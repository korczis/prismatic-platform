defmodule PrismaticStorageCore.Canonical.BusinessProfileTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Canonical
  alias PrismaticStorageCore.Canonical.BusinessProfile

  describe "new/1" do
    test "creates business profile with minimal data" do
      data = %{
        business_name: "ACME Corporation"
      }

      {:ok, profile} = BusinessProfile.new(data)

      assert %BusinessProfile{} = profile
      assert profile.business_name == "ACME Corporation"
      assert profile.canonical_type == "business_profile"
      assert String.starts_with?(profile.canonical_id, "canonical:business:")
    end

    test "creates profile with registration number as primary key" do
      data = %{
        business_name: "ACME Corp",
        registration_number: "12345678"
      }

      {:ok, profile} = BusinessProfile.new(data)

      assert profile.primary_key == "12345678"
      assert "12345678" in profile.alternate_keys
    end

    test "sets initial version to 1 with create change type" do
      data = %{business_name: "Test Corp"}

      {:ok, profile} = BusinessProfile.new(data)

      assert profile.version_info.version == 1
      assert profile.version_info.change_type == :create
      assert profile.version_info.previous_version == nil
    end

    test "creates timestamps on initialization" do
      data = %{business_name: "Test Corp"}

      {:ok, profile} = BusinessProfile.new(data)

      assert %{utc: %DateTime{}} = profile.created_at
      assert %{utc: %DateTime{}} = profile.updated_at
      assert profile.created_at.timezone == "UTC"
      assert profile.updated_at.timezone == "UTC"
    end

    test "initializes with unverified verification status" do
      data = %{business_name: "Test Corp"}

      {:ok, profile} = BusinessProfile.new(data)

      assert profile.verification_status == :unverified
    end

    test "calculates initial intelligence score" do
      data = %{business_name: "Test Corp"}

      {:ok, profile} = BusinessProfile.new(data)

      assert is_float(profile.intelligence_score)
      assert profile.intelligence_score >= 0.0
      assert profile.intelligence_score <= 1.0
    end

    test "uses tax_id as primary key when registration_number absent" do
      data = %{
        business_name: "Test Corp",
        tax_id: "CZ12345678"
      }

      {:ok, profile} = BusinessProfile.new(data)

      assert profile.primary_key == "CZ12345678"
    end

    test "uses business_name as fallback primary key" do
      data = %{
        business_name: "Unique Business Name"
      }

      {:ok, profile} = BusinessProfile.new(data)

      assert profile.primary_key == "Unique Business Name"
    end

    test "generates fallback primary key if nothing provided" do
      data = %{}

      {:ok, profile} = BusinessProfile.new(data)

      assert String.starts_with?(profile.primary_key, "unknown_")
    end

    test "populates alternate keys from identifiers" do
      data = %{
        business_name: "Test Corp",
        registration_number: "12345678",
        tax_id: "CZ12345678",
        vat_number: "CZ98765432"
      }

      {:ok, profile} = BusinessProfile.new(data)

      assert "12345678" in profile.alternate_keys
      assert "CZ12345678" in profile.alternate_keys
      assert "CZ98765432" in profile.alternate_keys
    end

    test "sets business status to unknown by default" do
      data = %{business_name: "Test Corp"}

      {:ok, profile} = BusinessProfile.new(data)

      assert profile.business_status == :unknown
    end

    test "accepts explicit business status" do
      data = %{
        business_name: "Active Corp",
        business_status: :active
      }

      {:ok, profile} = BusinessProfile.new(data)

      assert profile.business_status == :active
    end

    test "initializes storage hints for hot data" do
      data = %{business_name: "Test Corp"}

      {:ok, profile} = BusinessProfile.new(data)

      assert profile.storage_hints.hot_data == true
      assert profile.storage_hints.cache_ttl == 3600
      assert profile.storage_hints.search_priority == :high
      assert profile.storage_hints.compression_level == :light
    end
  end

  describe "update/2" do
    setup do
      {:ok, profile} =
        BusinessProfile.new(%{
          business_name: "Original Corp",
          registration_number: "12345678"
        })

      {:ok, profile: profile}
    end

    test "updates profile with new data", %{profile: profile} do
      updates = %{
        description: "Updated description"
      }

      {:ok, updated_profile} = BusinessProfile.update(profile, updates)

      assert %BusinessProfile{} = updated_profile
    end

    test "preserves canonical_id during update", %{profile: profile} do
      original_id = profile.canonical_id

      {:ok, updated} = BusinessProfile.update(profile, %{description: "New desc"})

      assert updated.canonical_id == original_id
    end
  end

  describe "calculate_intelligence_score/1" do
    test "returns score between 0 and 1" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Test Corp"})

      score = BusinessProfile.calculate_intelligence_score(profile)

      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "score considers completeness, quality, and verification" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Test Corp"})

      score = BusinessProfile.calculate_intelligence_score(profile)

      # Score formula: completeness * 0.4 + quality * 0.4 + verification * 0.2
      # With defaults (0.5, 0.5, 0.3 for unverified): 0.5*0.4 + 0.5*0.4 + 0.3*0.2 = 0.46
      assert score == 0.46
    end

    test "verified status increases score" do
      {:ok, unverified} = BusinessProfile.new(%{business_name: "Unverified Corp"})
      {:ok, verified} = BusinessProfile.new(%{business_name: "Verified Corp"})

      verified = %{verified | verification_status: :verified}

      score_unverified = BusinessProfile.calculate_intelligence_score(unverified)
      score_verified = BusinessProfile.calculate_intelligence_score(verified)

      assert score_verified > score_unverified
    end

    test "handles different verification statuses" do
      {:ok, base_profile} = BusinessProfile.new(%{business_name: "Corp"})

      verified = %{base_profile | verification_status: :verified}
      partial = %{base_profile | verification_status: :partial}
      unverified = %{base_profile | verification_status: :unverified}
      disputed = %{base_profile | verification_status: :disputed}

      scores = %{
        verified: BusinessProfile.calculate_intelligence_score(verified),
        partial: BusinessProfile.calculate_intelligence_score(partial),
        unverified: BusinessProfile.calculate_intelligence_score(unverified),
        disputed: BusinessProfile.calculate_intelligence_score(disputed)
      }

      assert scores.verified > scores.partial
      assert scores.partial > scores.unverified
      assert scores.unverified > scores.disputed
    end
  end

  describe "extract_searchable_content/1" do
    test "extracts business name" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Searchable Corporation"})

      content = BusinessProfile.extract_searchable_content(profile)

      assert String.contains?(content, "Searchable Corporation")
    end

    test "extracts description when present" do
      {:ok, profile} =
        BusinessProfile.new(%{
          business_name: "Corp",
          description: "Software development company"
        })

      content = BusinessProfile.extract_searchable_content(profile)

      assert String.contains?(content, "Software development company")
    end

    test "handles missing optional fields" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Minimal Corp"})

      content = BusinessProfile.extract_searchable_content(profile)

      assert is_binary(content)
      assert String.contains?(content, "Minimal Corp")
    end

    test "returns non-empty string for populated profile" do
      {:ok, profile} =
        BusinessProfile.new(%{
          business_name: "Full Corp",
          description: "Complete business profile"
        })

      content = BusinessProfile.extract_searchable_content(profile)

      assert String.length(content) > 0
      assert String.trim(content) != ""
    end

    test "joins multiple text fields with spaces" do
      {:ok, profile} =
        BusinessProfile.new(%{
          business_name: "Primary Name",
          description: "Business description"
        })

      content = BusinessProfile.extract_searchable_content(profile)

      # Content should be joined with spaces
      assert content =~ "Primary Name"
      assert content =~ "Business description"
    end
  end

  describe "canonical structure compliance" do
    test "includes all required canonical base fields" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Test Corp"})

      # Base canonical fields from Canonical.base_canonical type
      assert is_binary(profile.canonical_id)
      assert is_binary(profile.canonical_type)
      assert is_binary(profile.primary_key)
      assert is_list(profile.alternate_keys)
      assert %{utc: %DateTime{}} = profile.created_at
      assert %{utc: %DateTime{}} = profile.updated_at
      assert is_map(profile.version_info)
      assert is_list(profile.sources)
      assert is_map(profile.semantic_tags)
      assert is_map(profile.relationships)
      assert is_map(profile.storage_hints)
      assert is_map(profile.quality_metrics)
    end

    test "canonical_id follows expected format" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Test Corp"})

      assert String.starts_with?(profile.canonical_id, "canonical:business:")
      # Should have hash portion
      assert String.length(profile.canonical_id) > String.length("canonical:business:")
    end

    test "version_info has correct structure" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Test Corp"})

      assert profile.version_info.version == 1
      assert profile.version_info.change_type == :create
      assert profile.version_info.previous_version == nil
      assert is_list(profile.version_info.changed_fields)
      assert %{utc: %DateTime{}} = profile.version_info.timestamp
    end

    test "sources list is initialized" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Test Corp"})

      assert is_list(profile.sources)
      assert length(profile.sources) >= 1

      [source | _] = profile.sources
      assert is_map(source)
      assert Map.has_key?(source, :source_type)
      assert Map.has_key?(source, :confidence_score)
    end

    test "semantic_tags has expected structure" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Test Corp"})

      assert is_list(profile.semantic_tags.categories)
      assert is_list(profile.semantic_tags.keywords)
      assert is_list(profile.semantic_tags.entities)
      assert is_list(profile.semantic_tags.topics)
      assert is_float(profile.semantic_tags.relevance_score)
    end

    test "relationships map is initialized" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Test Corp"})

      assert is_map(profile.relationships)
      assert profile.relationships == %{}
    end
  end

  describe "business-specific fields" do
    test "stores business name variants" do
      {:ok, profile} =
        BusinessProfile.new(%{
          business_name: "ACME Corporation",
          business_name_variants: ["ACME Corp", "ACME Inc"]
        })

      assert profile.business_name_variants == ["ACME Corp", "ACME Inc"]
    end

    test "stores trading names" do
      {:ok, profile} =
        BusinessProfile.new(%{
          business_name: "Main Corp",
          trading_names: ["Trade Name 1", "Trade Name 2"]
        })

      assert profile.trading_names == ["Trade Name 1", "Trade Name 2"]
    end

    test "defaults to empty lists for optional collections" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Minimal Corp"})

      assert profile.business_name_variants == []
      assert profile.trading_names == []
      assert profile.addresses == []
    end

    test "intelligence_score is calculated automatically" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Corp"})

      assert profile.intelligence_score > 0.0
      # Should match manual calculation result
      expected = BusinessProfile.calculate_intelligence_score(profile)
      assert profile.intelligence_score == expected
    end
  end

  describe "data completeness tracking" do
    test "tracks data_completeness metric" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Test Corp"})

      assert is_float(profile.data_completeness)
      assert profile.data_completeness >= 0.0
      assert profile.data_completeness <= 1.0
    end

    test "data_completeness is initially set" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Corp"})

      # Default is 0.5 per implementation
      assert profile.data_completeness == 0.5
    end
  end

  describe "performance characteristics" do
    test "creates profiles efficiently in batch" do
      {time_us, profiles} =
        :timer.tc(fn ->
          for i <- 1..100 do
            {:ok, profile} =
              BusinessProfile.new(%{
                business_name: "Business #{i}",
                registration_number: "REG#{i}"
              })

            profile
          end
        end)

      assert length(profiles) == 100
      # Should create 100 profiles in under 100ms
      assert time_us < 100_000
    end

    test "intelligence score calculation is fast" do
      {:ok, profile} = BusinessProfile.new(%{business_name: "Corp"})

      {time_us, scores} =
        :timer.tc(fn ->
          for _ <- 1..1000 do
            BusinessProfile.calculate_intelligence_score(profile)
          end
        end)

      assert length(scores) == 1000
      # Should calculate 1000 scores in under 10ms
      assert time_us < 10_000
    end

    test "searchable content extraction is fast" do
      {:ok, profile} =
        BusinessProfile.new(%{
          business_name: "Corp",
          description: String.duplicate("text ", 100)
        })

      {time_us, contents} =
        :timer.tc(fn ->
          for _ <- 1..100 do
            BusinessProfile.extract_searchable_content(profile)
          end
        end)

      assert length(contents) == 100
      # Should extract 100 times in under 10ms
      assert time_us < 10_000
    end
  end

  describe "edge cases" do
    test "handles empty data map" do
      {:ok, profile} = BusinessProfile.new(%{})

      assert %BusinessProfile{} = profile
      assert profile.business_name == ""
      assert String.starts_with?(profile.primary_key, "unknown_")
    end

    test "handles very long business names" do
      long_name = String.duplicate("A", 1000)

      {:ok, profile} = BusinessProfile.new(%{business_name: long_name})

      assert profile.business_name == long_name
    end

    test "handles special characters in business name" do
      special_name = "ACME & Co. (Pty) Ltd. - #1 Provider!"

      {:ok, profile} = BusinessProfile.new(%{business_name: special_name})

      assert profile.business_name == special_name
    end

    test "handles unicode in business data" do
      {:ok, profile} =
        BusinessProfile.new(%{
          business_name: "Česká společnost s.r.o.",
          description: "Poskytovatel služeb v České republice"
        })

      assert profile.business_name == "Česká společnost s.r.o."
      assert String.contains?(profile.description, "Poskytovatel")
    end

    test "handles nil values in optional fields gracefully" do
      {:ok, profile} =
        BusinessProfile.new(%{
          business_name: "Corp",
          description: nil,
          short_description: nil
        })

      assert profile.description == nil
      assert profile.short_description == nil
    end
  end
end
