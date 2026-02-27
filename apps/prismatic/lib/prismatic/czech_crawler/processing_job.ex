defmodule Prismatic.CzechCrawler.ProcessingJob do
  @moduledoc """
  Oban job for processing extracted Czech data.

  Processing includes:
  - Entity extraction (people, companies, addresses)
  - Relationship identification
  - Data enrichment and normalization
  - Search indexing
  - Graph database population

  Works with data already extracted by ExtractionJob.
  """

  use Oban.Worker, queue: :processing, max_attempts: 3

  require Logger
  alias Prismatic.Catch.Evidence
  alias Prismatic.Repo
  alias PrismaticStorage

  @impl Oban.Worker
  @spec perform(term()) :: term()
  def perform(%Oban.Job{args: %{"evidence_id" => evidence_id}}) do
    Logger.info("Starting processing job for evidence: #{evidence_id}")

    with {:ok, evidence} <- fetch_evidence(evidence_id),
         {:ok, processed_data} <- process_evidence(evidence),
         :ok <- store_processed_data(evidence, processed_data),
         :ok <- index_for_search(evidence, processed_data),
         :ok <- update_evidence_status(evidence_id, :completed) do
      Logger.info("Processing completed for evidence: #{evidence_id}")
      :ok
    else
      {:error, :evidence_not_found} ->
        Logger.error("Evidence not found: #{evidence_id}")
        {:error, :evidence_not_found}

      {:error, :no_extracted_text} ->
        Logger.warning("No extracted text for evidence: #{evidence_id}")
        update_evidence_status(evidence_id, :no_content)
        :ok

      {:error, reason} = error ->
        Logger.error("Processing failed for evidence #{evidence_id}: #{inspect(reason)}")
        update_evidence_status(evidence_id, :failed)
        error
    end
  end

  # Fetch evidence record with extracted text
  defp fetch_evidence(evidence_id) do
    case Repo.get(Evidence, evidence_id) do
      nil -> {:error, :evidence_not_found}
      %Evidence{extracted_text: nil} -> {:error, :no_extracted_text}
      %Evidence{extracted_text: ""} -> {:error, :no_extracted_text}
      evidence -> {:ok, evidence}
    end
  end

  # Process evidence based on source and type
  defp process_evidence(%Evidence{meta: meta, extracted_text: text} = evidence) do
    source = Map.get(meta, "crawler_source")
    data_classification = Map.get(meta, "data_classification")

    processed = %{
      entities: extract_entities(text, data_classification),
      summary: generate_summary(text, data_classification),
      keywords: extract_keywords(text),
      metadata: enhance_metadata(evidence),
      relationships: identify_relationships(text, source)
    }

    {:ok, processed}
  end

  # Extract entities based on data classification
  defp extract_entities(text, "legal") do
    %{
      court_cases: extract_court_cases(text),
      judges: extract_people(text, :judge),
      parties: extract_people(text, :party),
      legal_references: extract_legal_references(text),
      dates: extract_dates(text)
    }
  end

  defp extract_entities(text, "corporate") do
    %{
      companies: extract_companies(text),
      people: extract_people(text, :person),
      addresses: extract_addresses(text),
      business_ids: extract_business_ids(text),
      registration_dates: extract_dates(text)
    }
  end

  defp extract_entities(text, "financial") do
    %{
      amounts: extract_monetary_amounts(text),
      tax_ids: extract_tax_ids(text),
      companies: extract_companies(text),
      fiscal_periods: extract_fiscal_periods(text)
    }
  end

  defp extract_entities(text, "real_estate") do
    %{
      properties: extract_properties(text),
      cadastral_numbers: extract_cadastral_numbers(text),
      addresses: extract_addresses(text),
      owners: extract_people(text, :owner)
    }
  end

  defp extract_entities(text, _) do
    %{
      general_entities: extract_general_entities(text)
    }
  end

  # Entity extraction methods (simplified implementations)

  defp extract_court_cases(text) do
    # Extract court case references like "123 Cdo 456/2024"
    Regex.scan(~r/\d+\s*[A-Za-z]+\s*\d+\/\d{4}/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_people(text, type) do
    # Extract Czech names (simplified pattern)
    names =
      Regex.scan(
        ~r/\b[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+\s+[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+\b/,
        text
      )
      |> Enum.map(&List.first/1)
      |> Enum.uniq()

    Enum.map(names, fn name ->
      %{name: name, type: type, confidence: 0.8}
    end)
  end

  defp extract_companies(text) do
    # Extract Czech company names (ending with s.r.o., a.s., etc.)
    Regex.scan(~r/[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][^,\n]*\s+(s\.r\.o\.|a\.s\.|spol\.|v\.o\.s\.)/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_addresses(text) do
    # Extract Czech addresses (simplified)
    Regex.scan(
      ~r/[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][^,\n]*\d+[^,\n]*,\s*\d{3}\s*\d{2}\s+[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+/,
      text
    )
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_business_ids(text) do
    # Extract Czech IČO (8-digit business ID)
    Regex.scan(~r/\b\d{8}\b/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_dates(text) do
    # Extract various Czech date formats
    Regex.scan(~r/\d{1,2}\.\s*\d{1,2}\.\s*\d{4}/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_legal_references(text) do
    # Extract law references like "§ 123 občanského zákoníku"
    Regex.scan(~r/§\s*\d+[^,\n]*zákon[a-záčďéěíňóřšťúůýž]*/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_monetary_amounts(text) do
    # Extract amounts in CZK
    Regex.scan(~r/\d+(?:\s*\d{3})*(?:,\d{2})?\s*(?:Kč|CZK|korun)/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_tax_ids(text) do
    # Extract Czech DIČ (tax ID)
    Regex.scan(~r/CZ\d{8,10}/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_fiscal_periods(text) do
    # Extract fiscal years and periods
    Regex.scan(~r/\d{4}(?:\s*-\s*\d{4})?/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_properties(text) do
    # Extract property descriptions
    Regex.scan(~r/(?:parcela|pozemek|stavba|budova)\s+[^,\n]+/, text, capture: :first)
    |> List.flatten()
    |> Enum.uniq()
  end

  defp extract_cadastral_numbers(text) do
    # Extract cadastral numbers
    Regex.scan(~r/\d+\/\d+/, text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
  end

  defp extract_general_entities(text) do
    # Generic entity extraction for unclassified content
    words = String.split(text, ~r/\s+/) |> Enum.take(100)

    Enum.filter(words, fn word ->
      String.length(word) > 3 and String.match?(word, ~r/^[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ]/)
    end)
  end

  # Generate summary based on content type
  defp generate_summary(text, data_classification) do
    # Simplified summary generation - in production would use LLM
    summary_length = min(200, String.length(text))
    summary = String.slice(text, 0, summary_length)

    %{
      text: summary <> "...",
      classification: data_classification,
      word_count: text |> String.split() |> Enum.count(),
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # Extract keywords
  defp extract_keywords(text) do
    # Simple keyword extraction - remove common Czech words
    common_words = ~w[a an the je to na se za od do pro při mezi před po bez]

    text
    |> String.downcase()
    |> String.split(~r/\W+/)
    |> Enum.filter(fn word ->
      String.length(word) > 3 and word not in common_words
    end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> count end, :desc)
    |> Enum.take(20)
    |> Enum.map(fn {word, count} -> %{word: word, frequency: count} end)
  end

  # Enhance metadata with processing info
  defp enhance_metadata(%Evidence{meta: meta}) do
    Map.merge(meta, %{
      "processed_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "processor_version" => "1.0.0",
      # Would be measured in real implementation
      "processing_duration_ms" => 0
    })
  end

  # Identify relationships between entities
  defp identify_relationships(text, source) do
    # Simplified relationship identification
    # In production, would use more sophisticated NLP
    case source do
      "justice" -> identify_legal_relationships(text)
      "ares" -> identify_business_relationships(text)
      _ -> []
    end
  end

  defp identify_legal_relationships(_text) do
    # Would identify judge-case, plaintiff-defendant relationships
    []
  end

  defp identify_business_relationships(_text) do
    # Would identify company-owner, subsidiary relationships
    []
  end

  # Store processed data in appropriate storage adapters
  defp store_processed_data(%Evidence{id: evidence_id} = _evidence, processed_data) do
    storage_key = "czech_crawler:evidence:#{evidence_id}"

    with :ok <- PrismaticStorage.put(:database, storage_key, processed_data),
         :ok <- PrismaticStorage.put(:cache, storage_key, processed_data) do
      :ok
    else
      {:error, reason} ->
        Logger.error("Failed to store processed data for #{evidence_id}: #{inspect(reason)}")
        {:error, :storage_failed}
    end
  end

  # Index processed data for search
  defp index_for_search(%Evidence{id: evidence_id}, processed_data) do
    search_doc = %{
      id: evidence_id,
      content: processed_data.summary.text,
      entities: processed_data.entities,
      keywords: Enum.map(processed_data.keywords, & &1.word),
      metadata: processed_data.metadata
    }

    case PrismaticStorage.put(:search, "evidence:#{evidence_id}", search_doc) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.warning("Failed to index for search: #{inspect(reason)}")
        # Don't fail job for search indexing issues
        :ok
    end
  end

  # Update evidence status
  defp update_evidence_status(evidence_id, status) do
    case Repo.get(Evidence, evidence_id) do
      nil ->
        {:error, :evidence_not_found}

      evidence ->
        changeset = Evidence.changeset(evidence, %{status: status})

        case Repo.update(changeset) do
          {:ok, _} -> :ok
          {:error, _} -> {:error, :status_update_failed}
        end
    end
  end
end
