defmodule Prismatic.Investigations.OsintEnrichment.JusticeTest do
  # doctest  Prismatic.Investigations.OsintEnrichment.Justice
  # (broken: %{...} placeholder in @doc)

  use Prismatic.DataCase, async: true

  import Mox

  alias Prismatic.Investigations.OsintEnrichment.Justice
  alias Prismatic.Investigations.OsintEnrichment.Pipeline
  alias Prismatic.Registries.JusticeClient

  # Setup mocks for dependencies
  setup :verify_on_exit!

  describe "search_isir/2" do
    test "successfully searches by valid IČO" do
      case_id = "550e8400-e29b-41d4-a716-446655440000"

      search_params = %{
        query: "12345678",
        type: :ico,
        case_id: case_id
      }

      # Mock JusticeClient response
      mock_justice_response = [
        %{
          case_number: "KSPH 45 INS 12345/2023",
          debtor: "ACME s.r.o.",
          status: "Probíhá",
          court: "Krajský soud v Praze",
          detail_url: "/public/detail.do?id=12345"
        }
      ]

      # Mock Pipeline response
      mock_entity = %{
        id: "ent_123",
        name: "ACME s.r.o.",
        identifier: "12345678",
        source: "isir",
        case_id: case_id
      }

      mock_raw_source = %{
        id: "raw_123",
        source: "isir",
        case_id: case_id,
        raw_payload: %{}
      }

      # Setup mocks
      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "12345678" ->
        {:ok, mock_justice_response}
      end)

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :process_isir_data, fn
        _raw_data, ^case_id, "isir", _opts ->
          {:ok, %{entity: mock_entity, raw_source: mock_raw_source}}
      end)

      assert {:ok, result} = Justice.search_isir(search_params)

      assert result.entities == [mock_entity]
      assert result.raw_sources == [mock_raw_source]
      assert result.search_metadata.query == "12345678"
      assert result.search_metadata.type == :ico
      assert result.search_metadata.case_id == case_id
      assert result.search_metadata.results_count == 1
      assert result.statistics.entities_created == 1
      assert result.statistics.processing_time_ms >= 0
    end

    test "successfully searches by company name" do
      case_id = "550e8400-e29b-41d4-a716-446655440001"

      search_params = %{
        query: "ACME s.r.o.",
        type: :name,
        case_id: case_id
      }

      mock_justice_response = [
        %{
          case_number: "KSPH 45 INS 54321/2023",
          debtor: "ACME s.r.o.",
          status: "Ukončeno",
          court: "Krajský soud v Brně"
        }
      ]

      mock_entity = %{
        id: "ent_456",
        name: "ACME s.r.o.",
        source: "isir",
        case_id: case_id
      }

      mock_raw_source = %{
        id: "raw_456",
        source: "isir",
        case_id: case_id
      }

      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "ACME s.r.o." ->
        {:ok, mock_justice_response}
      end)

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :process_isir_data, fn
        _raw_data, ^case_id, "isir", _opts ->
          {:ok, %{entity: mock_entity, raw_source: mock_raw_source}}
      end)

      assert {:ok, result} = Justice.search_isir(search_params)

      assert length(result.entities) == 1
      assert result.search_metadata.type == :name
      assert result.search_metadata.query == "ACME s.r.o."
    end

    test "handles no results found gracefully" do
      case_id = "550e8400-e29b-41d4-a716-446655440002"

      search_params = %{
        query: "NonexistentCompany",
        type: :name,
        case_id: case_id
      }

      expect(
        Prismatic.Registries.JusticeClientMock,
        :search_insolvency,
        fn "NonexistentCompany" ->
          {:ok, []}
        end
      )

      assert {:error, {:no_results, metadata}} = Justice.search_isir(search_params)
      assert metadata.query == "NonexistentCompany"
      assert metadata.type == :name
    end

    test "validates search parameters" do
      # Missing case_id
      invalid_params = %{
        query: "12345678",
        type: :ico
      }

      assert {:error, {:validation, :case_id_missing}} = Justice.search_isir(invalid_params)

      # Empty query
      invalid_params = %{
        query: "",
        type: :ico,
        case_id: "550e8400-e29b-41d4-a716-446655440000"
      }

      assert {:error, {:validation, :query_empty}} = Justice.search_isir(invalid_params)

      # Invalid case_id format
      invalid_params = %{
        query: "12345678",
        type: :ico,
        case_id: "invalid-uuid"
      }

      assert {:error, {:validation, :invalid_case_id_format}} =
               Justice.search_isir(invalid_params)

      # Invalid type
      invalid_params = %{
        query: "12345678",
        type: :invalid_type,
        case_id: "550e8400-e29b-41d4-a716-446655440000"
      }

      assert {:error, {:validation, :invalid_type}} = Justice.search_isir(invalid_params)
    end

    test "validates IČO checksum but continues with invalid checksums" do
      # Valid IČO with correct checksum
      case_id = "550e8400-e29b-41d4-a716-446655440003"

      valid_ico_params = %{
        # Valid IČO with correct checksum
        query: "25596641",
        type: :ico,
        case_id: case_id
      }

      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "25596641" ->
        {:ok, []}
      end)

      # Should proceed even with invalid checksum (as it might be a name search)
      assert {:error, {:no_results, _}} = Justice.search_isir(valid_ico_params)

      # Invalid IČO checksum should still proceed
      invalid_ico_params = %{
        # Invalid checksum but valid format
        query: "12345678",
        type: :ico,
        case_id: case_id
      }

      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "12345678" ->
        {:ok, []}
      end)

      # Should proceed despite invalid checksum
      assert {:error, {:no_results, _}} = Justice.search_isir(invalid_ico_params)
    end

    test "handles JusticeClient API errors" do
      case_id = "550e8400-e29b-41d4-a716-446655440004"

      search_params = %{
        query: "12345678",
        type: :ico,
        case_id: case_id
      }

      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "12345678" ->
        {:error, {:api_error, 500}}
      end)

      assert {:error, {:justice_client, {:api_error, 500}}} = Justice.search_isir(search_params)
    end

    test "handles JusticeClient request failures" do
      case_id = "550e8400-e29b-41d4-a716-446655440005"

      search_params = %{
        query: "12345678",
        type: :ico,
        case_id: case_id
      }

      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "12345678" ->
        {:error, {:request_failed, :timeout}}
      end)

      assert {:error, {:justice_client, {:request_failed, :timeout}}} =
               Justice.search_isir(search_params)
    end

    test "handles Pipeline processing errors" do
      case_id = "550e8400-e29b-41d4-a716-446655440006"

      search_params = %{
        query: "12345678",
        type: :ico,
        case_id: case_id
      }

      mock_justice_response = [
        %{
          case_number: "KSPH 45 INS 12345/2023",
          debtor: "ACME s.r.o.",
          status: "Probíhá",
          court: "Krajský soud v Praze"
        }
      ]

      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "12345678" ->
        {:ok, mock_justice_response}
      end)

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :process_isir_data, fn
        _raw_data, ^case_id, "isir", _opts ->
          {:error, {:normalization, :invalid_data}}
      end)

      assert {:error, {:pipeline, :all_processing_failed}} = Justice.search_isir(search_params)
    end

    test "respects max_results option" do
      case_id = "550e8400-e29b-41d4-a716-446655440007"

      search_params = %{
        query: "CommonName",
        type: :name,
        case_id: case_id
      }

      # Mock response with 5 results
      mock_justice_response =
        Enum.map(1..5, fn i ->
          %{
            case_number: "KSPH 45 INS #{12_345 + i}/2023",
            debtor: "Company #{i}",
            status: "Probíhá",
            court: "Krajský soud v Praze"
          }
        end)

      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "CommonName" ->
        {:ok, mock_justice_response}
      end)

      # Only 2 should be processed due to max_results
      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :process_isir_data, 2, fn
        _raw_data, ^case_id, "isir", _opts ->
          {:ok,
           %{
             entity: %{id: "ent_#{:rand.uniform(1000)}", case_id: case_id},
             raw_source: %{id: "raw_#{:rand.uniform(1000)}", case_id: case_id}
           }}
      end)

      assert {:ok, result} = Justice.search_isir(search_params, max_results: 2)
      assert length(result.entities) == 2
    end

    test "handles detailed results fetching" do
      case_id = "550e8400-e29b-41d4-a716-446655440008"

      search_params = %{
        query: "12345678",
        type: :ico,
        case_id: case_id
      }

      mock_search_response = [
        %{
          case_number: "KSPH 45 INS 12345/2023",
          debtor: "ACME s.r.o.",
          status: "Probíhá",
          court: "Krajský soud v Praze",
          detail_url: "/public/detail.do?id=12345"
        }
      ]

      mock_detail_response = %{
        case_info: %{case_number: "KSPH 45 INS 12345/2023"},
        debtor_info: %{name: "ACME s.r.o.", ico: "12345678"},
        creditors: [],
        assets: [],
        administrator: %{}
      }

      mock_entity = %{
        id: "ent_789",
        name: "ACME s.r.o.",
        case_id: case_id
      }

      mock_raw_source = %{
        id: "raw_789",
        case_id: case_id
      }

      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "12345678" ->
        {:ok, mock_search_response}
      end)

      expect(Prismatic.Registries.JusticeClientMock, :get_insolvency_details, fn "12345" ->
        {:ok, mock_detail_response}
      end)

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :process_isir_data, fn
        _raw_data, ^case_id, "isir", _opts ->
          {:ok, %{entity: mock_entity, raw_source: mock_raw_source}}
      end)

      assert {:ok, result} = Justice.search_isir(search_params, include_details: true)
      assert length(result.entities) == 1
    end

    test "skips detailed fetching when include_details is false" do
      case_id = "550e8400-e29b-41d4-a716-446655440009"

      search_params = %{
        query: "12345678",
        type: :ico,
        case_id: case_id
      }

      mock_search_response = [
        %{
          case_number: "KSPH 45 INS 12345/2023",
          debtor: "ACME s.r.o.",
          status: "Probíhá",
          court: "Krajský soud v Praze",
          detail_url: "/public/detail.do?id=12345"
        }
      ]

      mock_entity = %{id: "ent_990", case_id: case_id}
      mock_raw_source = %{id: "raw_990", case_id: case_id}

      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "12345678" ->
        {:ok, mock_search_response}
      end)

      # Should NOT call get_insolvency_details

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :process_isir_data, fn
        _raw_data, ^case_id, "isir", _opts ->
          {:ok, %{entity: mock_entity, raw_source: mock_raw_source}}
      end)

      assert {:ok, _result} = Justice.search_isir(search_params, include_details: false)
    end
  end

  describe "get_isir_details/3" do
    test "successfully fetches case details by case number" do
      case_id = "550e8400-e29b-41d4-a716-446655440010"
      case_number = "KSPH 45 INS 12345/2023"

      mock_detail_response = %{
        case_info: %{
          case_number: "KSPH 45 INS 12345/2023",
          court: "Krajský soud v Praze",
          status: "Probíhá"
        },
        debtor_info: %{
          name: "ACME s.r.o.",
          ico: "12345678"
        },
        creditors: [
          %{name: "Creditor 1", amount: "100000 CZK", type: "nezajištěný"}
        ],
        assets: [
          %{description: "Nemovitost", value: "500000 CZK", status: "prodáno"}
        ]
      }

      mock_entity = %{
        id: "ent_detail",
        name: "ACME s.r.o.",
        case_id: case_id
      }

      mock_raw_source = %{
        id: "raw_detail",
        case_id: case_id
      }

      expect(Prismatic.Registries.JusticeClientMock, :get_insolvency_details, fn ^case_number ->
        {:ok, mock_detail_response}
      end)

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :process_isir_data, fn
        _raw_data, ^case_id, "isir", _opts ->
          {:ok, %{entity: mock_entity, raw_source: mock_raw_source}}
      end)

      assert {:ok, result} = Justice.get_isir_details(case_number, case_id)

      assert result.entities == [mock_entity]
      assert result.raw_sources == [mock_raw_source]
      assert result.search_metadata.case_number == case_number
      assert result.search_metadata.case_id == case_id
      assert result.search_metadata.detail_fetch == true
    end

    test "handles case detail fetch errors" do
      case_id = "550e8400-e29b-41d4-a716-446655440011"
      case_number = "NONEXISTENT"

      expect(Prismatic.Registries.JusticeClientMock, :get_insolvency_details, fn "NONEXISTENT" ->
        {:error, {:api_error, 404}}
      end)

      assert {:error, {:justice_client, {:api_error, 404}}} =
               Justice.get_isir_details(case_number, case_id)
    end
  end

  describe "health_check/0" do
    test "returns :ok when all dependencies are healthy" do
      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "TEST" ->
        {:ok, []}
      end)

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :health_check, fn ->
        :ok
      end)

      assert :ok = Justice.health_check()
    end

    test "returns error when JusticeClient is unreachable" do
      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "TEST" ->
        {:error, {:request_failed, :timeout}}
      end)

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :health_check, fn ->
        :ok
      end)

      assert {:error, [:justice_client_unreachable]} = Justice.health_check()
    end

    test "returns error when Pipeline is unhealthy" do
      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "TEST" ->
        {:ok, []}
      end)

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :health_check, fn ->
        {:error, [:database_connection_failed]}
      end)

      assert {:error, [:database_connection_failed]} = Justice.health_check()
    end

    test "returns multiple errors when multiple dependencies are unhealthy" do
      expect(Prismatic.Registries.JusticeClientMock, :search_insolvency, fn "TEST" ->
        {:error, {:request_failed, :network_error}}
      end)

      expect(Prismatic.Investigations.OsintEnrichment.PipelineMock, :health_check, fn ->
        {:error, [:meilisearch_unavailable, :database_connection_failed]}
      end)

      assert {:error, issues} = Justice.health_check()
      assert :justice_client_unreachable in issues
      assert :meilisearch_unavailable in issues
    end
  end

  describe "private helper functions" do
    test "validate_ico_checksum/1 validates Czech IČO checksums correctly" do
      # Test valid IČO with correct checksum
      assert Justice.validate_ico_checksum("25596641") == true

      # Test invalid IČO with incorrect checksum
      assert Justice.validate_ico_checksum("12345678") == false

      # Test short IČO
      assert Justice.validate_ico_checksum("1234567") == false

      # Test long IČO
      assert Justice.validate_ico_checksum("123456789") == false

      # Test non-numeric IČO
      assert Justice.validate_ico_checksum("abcd1234") == false
    end

    test "extract_case_id_from_url/1 extracts case IDs from Justice URLs" do
      assert Justice.extract_case_id_from_url("/public/detail.do?id=12345") == {:ok, "12345"}

      assert Justice.extract_case_id_from_url("/public/detail.do?id=67890&other=param") ==
               {:ok, "67890"}

      assert Justice.extract_case_id_from_url("/invalid/url") == {:error, :cannot_extract_case_id}
      assert Justice.extract_case_id_from_url(nil) == {:error, :invalid_url}
      assert Justice.extract_case_id_from_url(123) == {:error, :invalid_url}
    end
  end
end
