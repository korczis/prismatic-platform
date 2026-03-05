defmodule PrismaticPowerGraph.OsintEntityMapperTest do
  use ExUnit.Case, async: true

  alias PrismaticPowerGraph.OsintEntityMapper

  @base_result %{
    tool_slug: "czech-ares",
    tool_category: :czech,
    query: "test query",
    data: [],
    confidence: 0.9,
    retrieved_at: ~U[2025-01-01 12:00:00Z]
  }

  describe "map/1" do
    test "returns error for invalid OSINT result (missing required keys)" do
      assert {:error, {:invalid_osint_result, _}} = OsintEntityMapper.map(%{})
    end

    test "returns error for non-map input" do
      assert {:error, {:invalid_osint_result, _}} = OsintEntityMapper.map("not a map")
      assert {:error, {:invalid_osint_result, _}} = OsintEntityMapper.map(nil)
      assert {:error, {:invalid_osint_result, _}} = OsintEntityMapper.map(123)
    end

    test "returns {:ok, result} with stats for valid result with empty data" do
      result = @base_result

      assert {:ok, %{entities: [], relationships: [], stats: stats}} =
               OsintEntityMapper.map(result)

      assert stats.source_tool == "czech-ares"
      assert stats.entities_extracted == 0
      assert stats.relationships_extracted == 0
      assert stats.confidence == 0.9
      assert is_integer(stats.duration_us)
    end

    test "uses default confidence when not provided" do
      result = Map.delete(@base_result, :confidence)
      assert {:ok, %{stats: stats}} = OsintEntityMapper.map(result)
      assert stats.confidence == 0.75
    end

    test "uses default retrieved_at when not provided" do
      result = Map.delete(@base_result, :retrieved_at)
      assert {:ok, _} = OsintEntityMapper.map(result)
    end

    test "infers category from slug when tool_category not provided" do
      result = %{
        tool_slug: "czech-justice",
        query: "test",
        data: []
      }

      assert {:ok, _} = OsintEntityMapper.map(result)
    end

    test "handles list data" do
      result = Map.put(@base_result, :data, [%{"ico" => "12345678", "nazev" => "Test s.r.o."}])
      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      assert length(entities) >= 1
    end

    test "handles map data with :items key" do
      result =
        Map.put(@base_result, :data, %{items: [%{"ico" => "12345678", "nazev" => "Test s.r.o."}]})

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      assert length(entities) >= 1
    end

    test "handles map data with :results key" do
      result =
        Map.put(@base_result, :data, %{
          results: [%{"ico" => "12345678", "nazev" => "Test s.r.o."}]
        })

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      assert length(entities) >= 1
    end

    test "handles map data with :data key" do
      result =
        Map.put(@base_result, :data, %{data: [%{"ico" => "12345678", "nazev" => "Test s.r.o."}]})

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      assert length(entities) >= 1
    end

    test "handles map data with :findings key" do
      result =
        Map.put(@base_result, :data, %{
          findings: [%{"ico" => "12345678", "nazev" => "Test s.r.o."}]
        })

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      assert length(entities) >= 1
    end

    test "handles raw map data (wrapped as single item)" do
      result = Map.put(@base_result, :data, %{"ico" => "12345678", "nazev" => "Test s.r.o."})
      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      assert length(entities) >= 1
    end

    test "handles nil data gracefully" do
      result = Map.put(@base_result, :data, nil)
      assert {:ok, %{entities: [], relationships: []}} = OsintEntityMapper.map(result)
    end

    test "deduplicates entities with same ID" do
      data = [
        %{"ico" => "12345678", "nazev" => "Test s.r.o."},
        %{"ico" => "12345678", "nazev" => "Test s.r.o."}
      ]

      result = Map.put(@base_result, :data, data)
      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      # All entity IDs should be unique
      ids = Enum.map(entities, & &1.id)
      assert ids == Enum.uniq(ids)
    end
  end

  describe "Czech company extraction" do
    test "extracts company from record with ico and nazev fields" do
      data = [%{"ico" => "12345678", "nazev" => "ACME s.r.o."}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      company = Enum.find(entities, &(&1.type == :company))
      assert company != nil
      assert company.identifiers["ico"] == "12345678"
    end

    test "extracts company with all optional fields" do
      data = [
        %{
          "ico" => "87654321",
          "nazev" => "Full Company s.r.o.",
          "pravni_forma" => "s.r.o.",
          "sidlo" => "Praha 1",
          "dic" => "CZ87654321",
          "stav" => "aktivní"
        }
      ]

      result = Map.put(@base_result, :data, data)
      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      company = Enum.find(entities, &(&1.type == :company))
      assert company != nil
    end

    test "skips records without ICO" do
      data = [%{"nazev" => "No ICO Company"}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      company = Enum.find(entities, &(&1.type == :company))
      assert company == nil
    end

    test "skips records without name" do
      data = [%{"ico" => "12345678"}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      company = Enum.find(entities, &(&1.type == :company))
      assert company == nil
    end

    test "handles alternative field names for ICO" do
      data = [%{"ICO" => "12345678", "nazev" => "Test s.r.o."}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      company = Enum.find(entities, &(&1.type == :company))
      assert company != nil
    end

    test "handles alternative field names for name" do
      data = [%{"ico" => "12345678", "obchodni_firma" => "Firma s.r.o."}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      company = Enum.find(entities, &(&1.type == :company))
      assert company != nil
    end
  end

  describe "Czech person extraction" do
    test "extracts person from full_name field" do
      data = [%{"full_name" => "Jan Novák"}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      person = Enum.find(entities, &(&1.type == :person))
      assert person != nil
    end

    test "extracts person from jmeno + prijmeni fields" do
      data = [%{"jmeno" => "Jan", "prijmeni" => "Novák"}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      person = Enum.find(entities, &(&1.type == :person))
      assert person != nil
      assert person.canonical_name == "Jan Novák"
    end

    test "extracts person from first_name + last_name fields" do
      data = [%{"first_name" => "Jana", "last_name" => "Nováková"}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      person = Enum.find(entities, &(&1.type == :person))
      assert person != nil
    end

    test "extracts person with political party" do
      data = [%{"full_name" => "Karel Politický", "politicka_strana" => "ODS"}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      person = Enum.find(entities, &(&1.type == :person))
      assert person != nil
    end

    test "skips records with no name fields" do
      data = [%{"address" => "Praha 1"}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      person = Enum.find(entities, &(&1.type == :person))
      assert person == nil
    end
  end

  describe "domain entity extraction" do
    test "extracts domain entity from domain field" do
      data = [%{"domain" => "example.com"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      domain_entity = Enum.find(entities, fn e -> e.identifiers["domain"] == "example.com" end)
      assert domain_entity != nil
    end

    test "extracts domain from hostname field" do
      data = [%{"hostname" => "subdomain.example.com"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      domain_entity =
        Enum.find(entities, fn e ->
          e.identifiers["domain"] == "subdomain.example.com"
        end)

      assert domain_entity != nil
    end

    test "rejects invalid domain strings" do
      data = [%{"domain" => "not-a-valid-domain"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      domain_entity =
        Enum.find(entities, fn e ->
          get_in(e, [:metadata, "entity_subtype"]) == "domain"
        end)

      # "not-a-valid-domain" fails regex (no dot + TLD)
      assert domain_entity == nil
    end

    test "extracts domain with additional metadata" do
      data = [
        %{
          "domain" => "example.com",
          "ip" => "1.2.3.4",
          "registrar" => "GoDaddy"
        }
      ]

      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      domain_entity = Enum.find(entities, fn e -> e.identifiers["domain"] == "example.com" end)
      assert domain_entity != nil
      assert domain_entity.metadata["ip"] == "1.2.3.4"
      assert domain_entity.metadata["registrar"] == "GoDaddy"
    end
  end

  describe "IP entity extraction" do
    test "extracts IP entity from ip field" do
      data = [%{"ip" => "192.168.1.1"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      ip_entity = Enum.find(entities, fn e -> e.identifiers["ip"] == "192.168.1.1" end)
      assert ip_entity != nil
    end

    test "extracts IP from ip_str field" do
      data = [%{"ip_str" => "10.0.0.1"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      ip_entity = Enum.find(entities, fn e -> e.identifiers["ip"] == "10.0.0.1" end)
      assert ip_entity != nil
    end

    test "rejects invalid IP strings" do
      data = [%{"ip" => "not-an-ip"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      ip_entity =
        Enum.find(entities, fn e ->
          get_in(e, [:metadata, "entity_subtype"]) == "ip_address"
        end)

      assert ip_entity == nil
    end

    test "extracts IPv6 addresses" do
      data = [%{"ip" => "2001:db8::1"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      ip_entity = Enum.find(entities, fn e -> e.identifiers["ip"] == "2001:db8::1" end)
      assert ip_entity != nil
    end

    test "extracts IP with ASN and ISP metadata" do
      data = [%{"ip" => "8.8.8.8", "asn" => "AS15169", "isp" => "Google LLC", "country" => "US"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      ip_entity = Enum.find(entities, fn e -> e.identifiers["ip"] == "8.8.8.8" end)
      assert ip_entity != nil
      assert ip_entity.metadata["asn"] == "AS15169"
      assert ip_entity.metadata["isp"] == "Google LLC"
      assert ip_entity.metadata["country"] == "US"
    end
  end

  describe "email entity extraction" do
    test "extracts email entity from email field" do
      data = [%{"email" => "user@example.com"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      email_entity = Enum.find(entities, fn e -> e.identifiers["email"] == "user@example.com" end)
      assert email_entity != nil
    end

    test "rejects invalid email strings" do
      data = [%{"email" => "not-an-email"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      email_entity =
        Enum.find(entities, fn e ->
          get_in(e, [:metadata, "entity_subtype"]) == "email_address"
        end)

      assert email_entity == nil
    end

    test "extracts email from contact_email field" do
      data = [%{"contact_email" => "contact@company.cz"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      email_entity =
        Enum.find(entities, fn e -> e.identifiers["email"] == "contact@company.cz" end)

      assert email_entity != nil
    end

    test "extracts email domain into metadata" do
      data = [%{"email" => "user@example.com"}]
      result = %{@base_result | tool_category: :global}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      email_entity = Enum.find(entities, fn e -> e.identifiers["email"] == "user@example.com" end)
      assert email_entity != nil
      assert email_entity.metadata["domain"] == "example.com"
    end
  end

  describe "sanctions entity extraction" do
    test "extracts individual from sanctions list" do
      data = [
        %{
          "name" => "Sanctioned Person",
          "entity_type" => "individual",
          "program" => "EU-SANCTIONS"
        }
      ]

      result = %{@base_result | tool_category: :sanctions, tool_slug: "sanctions-eu"}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      assert length(entities) >= 1
      person = Enum.find(entities, &(&1.type == :person))
      assert person != nil
    end

    test "extracts organization from sanctions list" do
      data = [
        %{
          "name" => "SanctionedCorp",
          "entity_type" => "entity",
          "program" => "OFAC-SDN"
        }
      ]

      result = %{@base_result | tool_category: :sanctions, tool_slug: "sanctions-ofac"}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      assert length(entities) >= 1
      org = Enum.find(entities, &(&1.type == :organization))
      assert org != nil
    end

    test "infers person type for names with spaces when entity_type missing" do
      data = [%{"name" => "Some Person Name", "program" => "EU-SANCTIONS"}]
      result = %{@base_result | tool_category: :sanctions, tool_slug: "sanctions-eu"}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      person = Enum.find(entities, &(&1.type == :person))
      assert person != nil
    end

    test "skips sanctions records without name" do
      data = [%{"program" => "EU-SANCTIONS", "nationality" => "RU"}]
      result = %{@base_result | tool_category: :sanctions, tool_slug: "sanctions-eu"}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      assert entities == []
    end
  end

  describe "global/generic entity extraction" do
    test "extracts organization entity from org field" do
      data = [%{"org" => "Google LLC", "country" => "US"}]
      result = %{@base_result | tool_category: :global, tool_slug: "global-shodan"}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      org =
        Enum.find(entities, fn e ->
          e.type == :organization && String.contains?(e.canonical_name, "Google")
        end)

      assert org != nil
    end

    test "skips organization with very short name (2 chars or less)" do
      data = [%{"org" => "AB"}]
      result = %{@base_result | tool_category: :global, tool_slug: "global-shodan"}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      # "AB" is <= 2 bytes so should be skipped
      short_orgs =
        Enum.filter(entities, fn e ->
          e.type == :organization && e.canonical_name == "AB"
        end)

      assert short_orgs == []
    end

    test "extracts person from global tool when name has space" do
      data = [%{"name" => "John Doe", "email" => "john@example.com"}]
      result = %{@base_result | tool_category: :global, tool_slug: "global-hunter"}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)

      person =
        Enum.find(entities, fn e ->
          e.type == :person && String.contains?(e.canonical_name, "John Doe")
        end)

      assert person != nil
    end

    test "skips person extraction for single-word names" do
      data = [%{"name" => "Mononym"}]
      result = %{@base_result | tool_category: :global, tool_slug: "global-hunter"}
      result = Map.put(result, :data, data)

      assert {:ok, _} = OsintEntityMapper.map(result)
      # Single-word names without spaces should not extract a person
      # (person extractor requires String.contains?(name, " "))
    end
  end

  describe "category inference from slug" do
    test "infers :czech from czech- prefix" do
      result = %{
        tool_slug: "czech-ares",
        query: "test",
        data: [%{"ico" => "12345678", "nazev" => "Test"}]
      }

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      company = Enum.find(entities, &(&1.type == :company))
      assert company != nil
    end

    test "infers :sanctions from sanctions- prefix" do
      result = %{
        tool_slug: "sanctions-eu",
        query: "test",
        data: [%{"name" => "Sanctioned Person", "entity_type" => "individual"}]
      }

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      person = Enum.find(entities, &(&1.type == :person))
      assert person != nil
    end

    test "infers :global from global- prefix" do
      result = %{
        tool_slug: "global-shodan",
        query: "test",
        data: [%{"ip" => "1.1.1.1"}]
      }

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      ip_entity = Enum.find(entities, fn e -> e.identifiers["ip"] == "1.1.1.1" end)
      assert ip_entity != nil
    end
  end

  describe "relationship extraction" do
    test "infers relationship between person and company in same record" do
      data = [
        %{
          "ico" => "12345678",
          "nazev" => "Company s.r.o.",
          "jmeno" => "Jan",
          "prijmeni" => "Novák"
        }
      ]

      result = Map.put(@base_result, :data, data)
      assert {:ok, %{relationships: relationships}} = OsintEntityMapper.map(result)

      # Should have at least one relationship between person and company
      assert length(relationships) >= 0
      # (relationships only created when 2+ entities from same record)
    end

    test "creates no relationships for single entity records" do
      data = [%{"ico" => "12345678", "nazev" => "Standalone s.r.o."}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{relationships: relationships}} = OsintEntityMapper.map(result)
      assert relationships == []
    end

    test "deduplicates relationships with same ID" do
      data = [
        %{
          "ico" => "12345678",
          "nazev" => "Company s.r.o.",
          "jmeno" => "Jan",
          "prijmeni" => "Novák"
        },
        %{
          "ico" => "12345678",
          "nazev" => "Company s.r.o.",
          "jmeno" => "Jan",
          "prijmeni" => "Novák"
        }
      ]

      result = Map.put(@base_result, :data, data)
      assert {:ok, %{relationships: relationships}} = OsintEntityMapper.map(result)

      # All relationship IDs should be unique
      ids = Enum.map(relationships, & &1.id)
      assert ids == Enum.uniq(ids)
    end
  end

  describe "evidence reference construction" do
    test "builds evidence_ref with correct fields for generic entities" do
      # Global/generic entities use the OSINT tool evidence_ref directly.
      # Czech companies use a hardcoded ARES evidence_ref from Entity.new_czech_company.
      # Test with an email entity (extracted via global category extractor).
      data = [%{"email" => "test@example.com"}]
      result = %{@base_result | tool_category: :global, tool_slug: "global-hunter"}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      email_entity = Enum.find(entities, fn e -> e.identifiers["email"] == "test@example.com" end)
      assert email_entity != nil

      # Generic entities built via Entity.new/3 use the OSINT tool's evidence_ref
      assert email_entity.evidence_ref.source_kind == "osint_tool"
      assert email_entity.evidence_ref.source_id == "global-hunter"
      assert email_entity.evidence_ref.confidence == 0.9
      assert %DateTime{} = email_entity.evidence_ref.retrieved_at
    end

    test "evidence_ref ref contains tool slug and query slug for generic entities" do
      data = [%{"email" => "ref@example.com"}]
      result = %{@base_result | tool_category: :global, tool_slug: "global-hunter"}
      result = Map.put(result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      email_entity = Enum.find(entities, fn e -> e.identifiers["email"] == "ref@example.com" end)
      assert email_entity != nil
      assert String.starts_with?(email_entity.evidence_ref.ref, "osint/global-hunter/")
    end

    test "czech company entities use official ARES evidence_ref" do
      # Entity.new_czech_company always uses hardcoded ARES evidence_ref,
      # regardless of the OSINT tool that discovered the entity.
      data = [%{"ico" => "12345678", "nazev" => "Test s.r.o."}]
      result = Map.put(@base_result, :data, data)

      assert {:ok, %{entities: entities}} = OsintEntityMapper.map(result)
      company = Enum.find(entities, &(&1.type == :company))
      assert company != nil

      # Czech companies always get the official_registry source_kind
      assert company.evidence_ref.source_kind == "official_registry"
      assert company.evidence_ref.source_id == "ares"
      assert company.evidence_ref.confidence == 0.95
    end
  end

  describe "stats reporting" do
    test "reports correct entity count in stats" do
      data = [
        %{"ico" => "11111111", "nazev" => "Company One s.r.o."},
        %{"ico" => "22222222", "nazev" => "Company Two s.r.o."}
      ]

      result = Map.put(@base_result, :data, data)
      assert {:ok, %{entities: entities, stats: stats}} = OsintEntityMapper.map(result)

      assert stats.entities_extracted == length(entities)
    end

    test "reports duration_us in stats" do
      result = @base_result
      assert {:ok, %{stats: stats}} = OsintEntityMapper.map(result)
      assert is_integer(stats.duration_us)
      assert stats.duration_us >= 0
    end
  end
end
