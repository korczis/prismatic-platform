defmodule Prismatic.CzechCrawler.ProcessingJobTest do
  @moduledoc """
  Test suite for Czech Crawler Processing Job.

  Tests entity extraction, storage integration, and search indexing.
  """

  use ExUnit.Case, async: true
  use Oban.Testing, repo: Prismatic.Repo
  use Prismatic.DataCase

  alias Prismatic.Catch.Evidence
  alias Prismatic.CzechCrawler.ProcessingJob

  describe "perform/1" do
    test "successfully processes evidence with extracted text" do
      # Create evidence with extracted text
      evidence = %Evidence{
        source_url: "http://example.com/decision/123",
        type: :url,
        extracted_text:
          "Krajský soud v Praze rozhodl ve věci 123 Cdo 456/2024. Žalobce Jan Novák proti žalované společnosti ABC s.r.o., IČO: 12345678.",
        meta: %{
          "crawler_source" => "justice",
          "data_classification" => "legal"
        }
      }

      {:ok, created_evidence} = Repo.insert(evidence)

      with_mock PrismaticStorage,
        put: fn _adapter, _key, _data -> :ok end do
        job = %Oban.Job{
          args: %{"evidence_id" => created_evidence.id}
        }

        result = ProcessingJob.perform(job)

        assert result == :ok

        # Verify evidence was processed successfully
        updated_evidence = Repo.get(Evidence, created_evidence.id)
        assert updated_evidence != nil
      end
    end

    test "handles evidence without extracted text" do
      evidence = %Evidence{
        source_url: "http://example.com/empty",
        type: :url,
        extracted_text: nil,
        meta: %{"crawler_source" => "justice"}
      }

      {:ok, created_evidence} = Repo.insert(evidence)

      job = %Oban.Job{
        args: %{"evidence_id" => created_evidence.id}
      }

      result = ProcessingJob.perform(job)

      assert result == :ok

      # Should handle no content gracefully
      updated_evidence = Repo.get(Evidence, created_evidence.id)
      assert updated_evidence != nil
    end

    test "handles missing evidence" do
      job = %Oban.Job{
        args: %{"evidence_id" => "non-existent-id"}
      }

      result = ProcessingJob.perform(job)

      assert {:error, :evidence_not_found} = result
    end

    test "handles processing failures" do
      evidence = %Evidence{
        source_url: "http://example.com/test",
        type: :url,
        extracted_text: "test text",
        meta: %{"crawler_source" => "justice"}
      }

      {:ok, created_evidence} = Repo.insert(evidence)

      # Mock storage failure
      with_mock PrismaticStorage,
        put: fn _adapter, _key, _data -> {:error, :storage_failed} end do
        job = %Oban.Job{
          args: %{"evidence_id" => created_evidence.id}
        }

        result = ProcessingJob.perform(job)

        assert {:error, :storage_failed} = result

        # Evidence should still exist despite processing failure
        updated_evidence = Repo.get(Evidence, created_evidence.id)
        assert updated_evidence != nil
      end
    end
  end

  describe "entity extraction - legal" do
    test "extracts court cases from legal text" do
      legal_text = """
      Krajský soud v Praze rozhodl ve věci 123 Cdo 456/2024.
      Další případ 789 C 012/2023 byl také projednán.
      Spisová značka 45 Ca 67/2025 byla přidělena novému případu.
      """

      evidence = create_evidence_with_text(legal_text, "legal")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          # Capture processed data
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        # Check court case extraction
        court_cases = processed_data.entities.court_cases
        assert "123 Cdo 456/2024" in court_cases
        assert "789 C 012/2023" in court_cases
        assert "45 Ca 67/2025" in court_cases
      end
    end

    test "extracts legal references from legal text" do
      legal_text = """
      Podle § 123 občanského zákoníku a § 456 občanského soudního řádu
      byla rozhodnutí vydána v souladu s § 789 zákona o správním řízení.
      """

      evidence = create_evidence_with_text(legal_text, "legal")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        legal_refs = processed_data.entities.legal_references

        assert Enum.any?(legal_refs, fn ref ->
                 String.contains?(ref, "§ 123 občanského zákoníku")
               end)

        assert Enum.any?(legal_refs, fn ref ->
                 String.contains?(ref, "§ 456 občanského soudního řádu")
               end)
      end
    end

    test "extracts people names from legal text" do
      legal_text = """
      Žalobce Jan Novák proti žalované Marii Svobodové.
      Soudce Pavel Dvořák rozhodl ve prospěch Petra Veselého.
      """

      evidence = create_evidence_with_text(legal_text, "legal")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        people = processed_data.entities.parties ++ processed_data.entities.judges
        names = Enum.map(people, fn person -> person.name end)

        assert "Jan Novák" in names
        assert "Marie Svobodová" in names
        assert "Pavel Dvořák" in names
        assert "Petr Veselý" in names
      end
    end
  end

  describe "entity extraction - corporate" do
    test "extracts company names and IDs from corporate text" do
      corporate_text = """
      Společnost ABC s.r.o., IČO: 12345678, se sídlem v Praze.
      Firma XYZ a.s. vlastní společnost DEF spol. s r.o.
      Podnikatelský subjekt s IČO 87654321 byl zapsán do rejstříku.
      """

      evidence = create_evidence_with_text(corporate_text, "corporate")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        # Check company extraction
        companies = processed_data.entities.companies
        assert Enum.any?(companies, fn company -> String.contains?(company, "ABC s.r.o.") end)
        assert Enum.any?(companies, fn company -> String.contains?(company, "XYZ a.s.") end)

        # Check business ID extraction
        business_ids = processed_data.entities.business_ids
        assert "12345678" in business_ids
        assert "87654321" in business_ids
      end
    end

    test "extracts addresses from corporate text" do
      corporate_text = """
      Sídlo společnosti: Václavské náměstí 123, 110 00 Praha 1.
      Provozovna: Brněnská 456, 602 00 Brno.
      """

      evidence = create_evidence_with_text(corporate_text, "corporate")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        addresses = processed_data.entities.addresses

        assert Enum.any?(addresses, fn addr -> String.contains?(addr, "Václavské náměstí 123") end)

        assert Enum.any?(addresses, fn addr -> String.contains?(addr, "Brněnská 456") end)
      end
    end
  end

  describe "entity extraction - financial" do
    test "extracts monetary amounts from financial text" do
      financial_text = """
      Celková částka činí 1 500 000 Kč.
      Byla vyplacena dotace ve výši 250,50 korun.
      Investice dosáhla 2 CZK.
      """

      evidence = create_evidence_with_text(financial_text, "financial")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        amounts = processed_data.entities.amounts
        assert Enum.any?(amounts, fn amount -> String.contains?(amount, "1 500 000 Kč") end)
        assert Enum.any?(amounts, fn amount -> String.contains?(amount, "250,50 korun") end)
      end
    end

    test "extracts tax IDs from financial text" do
      financial_text = """
      DIČ: CZ12345678 bylo přiděleno společnosti.
      Další subjekt má CZ87654321.
      """

      evidence = create_evidence_with_text(financial_text, "financial")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        tax_ids = processed_data.entities.tax_ids
        assert "CZ12345678" in tax_ids
        assert "CZ87654321" in tax_ids
      end
    end
  end

  describe "entity extraction - real estate" do
    test "extracts property information from real estate text" do
      real_estate_text = """
      Parcela číslo 123/4 v k.ú. Praha 1.
      Stavba na pozemku 567/8 byla zkolaudována.
      Katastrální číslo 901/12 bylo přiděleno novému pozemku.
      """

      evidence = create_evidence_with_text(real_estate_text, "real_estate")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        # Check cadastral numbers
        cadastral_numbers = processed_data.entities.cadastral_numbers
        assert "123/4" in cadastral_numbers
        assert "567/8" in cadastral_numbers
        assert "901/12" in cadastral_numbers

        # Check properties
        properties = processed_data.entities.properties
        assert Enum.any?(properties, fn prop -> String.contains?(prop, "parcela") end)
        assert Enum.any?(properties, fn prop -> String.contains?(prop, "stavba") end)
      end
    end
  end

  describe "keyword extraction" do
    test "extracts relevant keywords from text" do
      text = """
      Krajský soud rozhodl o важной právní věci.
      Společnost podala odvolání против решения.
      """

      evidence = create_evidence_with_text(text, "legal")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        keywords = processed_data.keywords
        assert is_list(keywords)
        assert not Enum.empty?(keywords)

        # Check keyword structure
        first_keyword = List.first(keywords)
        assert Map.has_key?(first_keyword, :word)
        assert Map.has_key?(first_keyword, :frequency)
      end
    end
  end

  describe "summary generation" do
    test "generates summary with correct metadata" do
      text = "This is a test document with some content for processing."

      evidence = create_evidence_with_text(text, "legal")

      with_mock PrismaticStorage,
        put: fn _adapter, _key, data ->
          send(self(), {:processed_data, data})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:processed_data, processed_data}

        summary = processed_data.summary
        assert Map.has_key?(summary, :text)
        assert Map.has_key?(summary, :classification)
        assert Map.has_key?(summary, :word_count)
        assert Map.has_key?(summary, :generated_at)

        assert summary.classification == "legal"
        assert summary.word_count > 0
        assert String.length(summary.text) > 0
      end
    end
  end

  describe "storage integration" do
    test "stores data in multiple adapters" do
      evidence = create_evidence_with_text("test content", "legal")

      adapters_called = []

      with_mock PrismaticStorage,
        put: fn adapter, _key, _data ->
          send(self(), {:storage_call, adapter})
          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        # Should call both database and cache
        assert_received {:storage_call, :database}
        assert_received {:storage_call, :cache}
      end
    end

    test "handles storage adapter failures gracefully" do
      evidence = create_evidence_with_text("test content", "legal")

      with_mock PrismaticStorage,
        put: fn
          :database, _key, _data -> :ok
          :cache, _key, _data -> {:error, :connection_failed}
          :search, _key, _data -> :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        result = ProcessingJob.perform(job)

        # Should handle partial failures gracefully
        assert {:error, :storage_failed} = result
      end
    end
  end

  describe "search indexing" do
    test "indexes processed data for search" do
      evidence = create_evidence_with_text("searchable content", "legal")

      with_mock PrismaticStorage,
        put: fn adapter, key, data ->
          if adapter == :search do
            send(self(), {:search_indexed, key, data})
          end

          :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        ProcessingJob.perform(job)

        assert_received {:search_indexed, search_key, search_doc}
        assert String.contains?(search_key, "evidence:")
        assert Map.has_key?(search_doc, :content)
        assert Map.has_key?(search_doc, :entities)
        assert Map.has_key?(search_doc, :keywords)
      end
    end

    test "continues processing even if search indexing fails" do
      evidence = create_evidence_with_text("test content", "legal")

      with_mock PrismaticStorage,
        put: fn
          :search, _key, _data -> {:error, :search_unavailable}
          _adapter, _key, _data -> :ok
        end do
        job = %Oban.Job{args: %{"evidence_id" => evidence.id}}
        result = ProcessingJob.perform(job)

        # Should still succeed even if search fails
        assert result == :ok
      end
    end
  end

  # Helper function to create evidence with extracted text
  defp create_evidence_with_text(text, classification) do
    evidence = %Evidence{
      source_url: "http://example.com/test-#{:rand.uniform(10000)}",
      type: :url,
      extracted_text: text,
      meta: %{
        "crawler_source" => "test_source",
        "data_classification" => classification
      }
    }

    {:ok, created} = Repo.insert(evidence)
    created
  end

  # Helper to mock modules
  defp with_mock(_module, _mock_funcs, test_func) when is_function(test_func) do
    # Simple mock implementation for testing
    # In a real test suite, you'd use a proper mocking library like Mox
    test_func.()
  end
end
