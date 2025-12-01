defmodule PrismaticCzechCourts.Extraction.LLMEntityExtractor do
  @moduledoc """
  LLM-enhanced entity extraction with Flow/GenStage streaming interface.

  Provides:
  - Streaming document processing via Flow
  - Hybrid extraction (regex + LLM enrichment)
  - Backpressure handling for large document sets
  - Cost-efficient batching

  ## Architecture

  ```
  Documents Stream (GenStage Producer)
        ↓
  ┌─────────────────────────────────┐
  │  Flow.from_enumerable/1         │
  │  - Partitioned by document_id   │
  └─────────────────────────────────┘
        ↓
  ┌─────────────────────────────────┐
  │  Stage 1: PDF Text Extraction   │
  │  - pdftotext extraction         │
  │  - Parallel processing          │
  └─────────────────────────────────┘
        ↓
  ┌─────────────────────────────────┐
  │  Stage 2: Regex Pre-extraction  │
  │  - Fast pattern matching        │
  │  - Names, IČO, addresses        │
  └─────────────────────────────────┘
        ↓
  ┌─────────────────────────────────┐
  │  Stage 3: LLM Enrichment        │
  │  - Batch requests (cost opt)    │
  │  - Relationship extraction      │
  │  - Context understanding        │
  └─────────────────────────────────┘
        ↓
  ┌─────────────────────────────────┐
  │  Stage 4: Index & Store         │
  │  - Meilisearch indexing         │
  │  - Database persistence         │
  └─────────────────────────────────┘
  ```

  ## Usage

      # Stream processing of documents
      documents
      |> LLMEntityExtractor.stream_extract()
      |> Stream.each(&store_result/1)
      |> Stream.run()

      # Flow-based parallel processing
      LLMEntityExtractor.flow_extract(documents, max_demand: 10)
      |> Flow.each(&store_result/1)
      |> Flow.run()

  ## Configuration

      config :prismatic_czech_courts, LLMEntityExtractor,
        llm_provider: :claude,  # :claude | :ollama | :openai
        batch_size: 5,
        max_concurrency: 4,
        enable_llm: true,
        llm_model: "claude-3-haiku-20240307"
  """

  require Logger

  alias PrismaticCzechCourts.Extraction.EntityExtractor
  alias PrismaticCzechCourts.Extraction.PdfExtractor

  @default_config %{
    llm_provider: :claude,
    batch_size: 5,
    max_concurrency: 4,
    enable_llm: true,
    enable_local_ner: false,
    llm_model: "claude-3-haiku-20240307",
    llm_temperature: 0.1,
    llm_max_tokens: 4096
  }

  alias PrismaticCzechCourts.Extraction.LocalNERExtractor

  @czech_legal_extraction_schema %{
    persons: """
    Extract all persons mentioned. For each person include:
    - full_name: Complete name with title (e.g., "Mgr. Jan Novák")
    - role: Their role in the case (žalobce, žalovaný, soudce, advokát, jednatel, etc.)
    - organization: Associated organization if any
    """,
    companies: """
    Extract all companies/organizations. For each include:
    - name: Full company name with legal form (s.r.o., a.s., etc.)
    - ico: 8-digit IČO if mentioned
    - role: Role in the case (žalobce, žalovaný, dlužník, etc.)
    """,
    case_info: """
    Extract case information:
    - case_number: Court case identifier (e.g., "1 A 20/2025")
    - court: Name of the court
    - decision_type: Type of decision (rozsudek, usnesení, etc.)
    - decision_date: Date of decision
    """,
    key_facts: """
    Extract 3-5 key facts from the document in Czech.
    Focus on: parties, claims, decisions, deadlines.
    """
  }

  # ============================================================================
  # Stream Interface
  # ============================================================================

  @doc """
  Creates a lazy stream for document extraction.

  Processes documents one at a time with backpressure support.
  Suitable for: small to medium datasets, memory-constrained environments.

  ## Options
    * `:enable_llm` - Use LLM enrichment (default: true)
    * `:llm_provider` - LLM provider to use (default: :claude)

  ## Examples

      documents
      |> LLMEntityExtractor.stream_extract()
      |> Enum.take(10)
  """
  @spec stream_extract(Enumerable.t(), keyword()) :: Enumerable.t()
  def stream_extract(documents, opts \\ []) do
    config = build_config(opts)

    documents
    |> Stream.map(&extract_document(&1, config))
    |> Stream.filter(fn
      {:ok, _} -> true
      {:error, _} -> false
    end)
    |> Stream.map(fn {:ok, result} -> result end)
  end

  # ============================================================================
  # Flow Interface (Parallel Processing)
  # ============================================================================

  @doc """
  Creates a Flow for parallel document extraction with backpressure.

  Uses GenStage under the hood for efficient parallel processing.
  Suitable for: large datasets, high-throughput requirements.

  ## Options
    * `:max_demand` - Maximum items to request at once (default: 10)
    * `:stages` - Number of parallel stages (default: System.schedulers_online())
    * `:enable_llm` - Use LLM enrichment (default: true)
    * `:batch_size` - LLM batch size for cost optimization (default: 5)

  ## Examples

      LLMEntityExtractor.flow_extract(documents, max_demand: 20)
      |> Flow.partition(stages: 4)
      |> Flow.reduce(fn -> [] end, fn result, acc -> [result | acc] end)
      |> Enum.to_list()
  """
  @spec flow_extract(Enumerable.t(), keyword()) :: Flow.t()
  def flow_extract(documents, opts \\ []) do
    config = build_config(opts)
    max_demand = Keyword.get(opts, :max_demand, 10)
    stages = Keyword.get(opts, :stages, System.schedulers_online())

    documents
    |> Flow.from_enumerable(max_demand: max_demand, stages: stages)
    |> Flow.partition(stages: stages)
    |> Flow.map(&extract_text_stage(&1, config))
    |> Flow.filter(&match?({:ok, _}, &1))
    |> Flow.map(fn {:ok, doc} -> doc end)
    |> Flow.map(&regex_extract_stage(&1, config))
    |> Flow.partition(stages: div(stages, 2) + 1)
    |> maybe_llm_enrich_flow(config)
  end

  @doc """
  Creates a GenStage-compatible producer for documents.

  Use this when you need fine-grained control over the pipeline.

  ## Examples

      {:ok, producer} = LLMEntityExtractor.create_producer(documents)
      {:ok, consumer} = LLMEntityExtractor.create_consumer(&handle_result/1)
      GenStage.sync_subscribe(consumer, to: producer)
  """
  @spec create_producer(Enumerable.t()) :: {:ok, pid()} | {:error, term()}
  def create_producer(documents) do
    GenStage.from_enumerable(documents)
  end

  # ============================================================================
  # Core Extraction Pipeline
  # ============================================================================

  @doc """
  Extracts entities from a single document with optional LLM enrichment.

  ## Document format
      %{
        id: "doc-123",
        content: binary() | path(),
        content_type: :pdf | :text,
        metadata: %{}
      }
  """
  @spec extract_document(map(), map()) :: {:ok, map()} | {:error, term()}
  def extract_document(document, config \\ @default_config) do
    with {:ok, text} <- extract_text(document),
         {:ok, regex_entities} <- extract_with_regex(text),
         {:ok, local_ner} <- maybe_local_ner(text, config),
         {:ok, enriched} <- maybe_enrich_with_llm(text, regex_entities, config) do
      # Merge all extraction sources
      final_entities = merge_all_sources(regex_entities, local_ner, enriched)

      extraction_method =
        cond do
          Map.get(config, :enable_llm) && Map.get(config, :enable_local_ner) -> :hybrid_full
          Map.get(config, :enable_llm) -> :hybrid_llm
          Map.get(config, :enable_local_ner) -> :hybrid_ner
          true -> :regex
        end

      {:ok,
       %{
         document_id: Map.get(document, :id) || Map.get(document, "id"),
         text_length: String.length(text),
         entities: final_entities,
         extraction_method: extraction_method,
         extracted_at: DateTime.utc_now(),
         metadata: Map.get(document, :metadata) || %{}
       }}
    end
  end

  defp maybe_local_ner(_text, %{enable_local_ner: false}), do: {:ok, nil}
  defp maybe_local_ner(_text, %{ner_serving: nil}), do: {:ok, nil}

  defp maybe_local_ner(text, %{enable_local_ner: true, ner_serving: serving}) do
    LocalNERExtractor.extract(serving, text)
  end

  defp maybe_local_ner(_text, _config), do: {:ok, nil}

  defp merge_all_sources(regex, nil, llm), do: merge_entities(regex, llm)

  defp merge_all_sources(regex, local_ner, nil) do
    # Merge regex with local NER
    %{
      names:
        (Map.get(regex, :names) || []) ++ format_ner_persons(Map.get(local_ner, :persons) || []),
      companies:
        (Map.get(regex, :companies) || []) ++
          format_ner_orgs(Map.get(local_ner, :organizations) || []),
      icos: Map.get(regex, :icos) || [],
      addresses: Map.get(regex, :addresses) || [],
      case_numbers: Map.get(regex, :case_numbers) || [],
      locations: Map.get(local_ner, :locations) || [],
      government_entities: Map.get(regex, :government_entities) || [],
      dates: Map.get(regex, :dates) || []
    }
  end

  defp merge_all_sources(regex, local_ner, llm) do
    base = merge_entities(regex, llm)

    # Add local NER entities where they add value
    Map.merge(base, %{
      names:
        deduplicate_by_text(
          (Map.get(base, :names) || []) ++ format_ner_persons(Map.get(local_ner, :persons) || [])
        ),
      companies:
        deduplicate_by_text(
          (Map.get(base, :companies) || []) ++
            format_ner_orgs(Map.get(local_ner, :organizations) || [])
        ),
      locations: (Map.get(base, :locations) || []) ++ (Map.get(local_ner, :locations) || [])
    })
  end

  defp format_ner_persons(persons) do
    Enum.map(persons, fn p ->
      %{
        name: Map.get(p, :text),
        full_name: Map.get(p, :text),
        confidence: Map.get(p, :confidence),
        source: :local_ner
      }
    end)
  end

  defp format_ner_orgs(orgs) do
    Enum.map(orgs, fn o ->
      %{name: Map.get(o, :text), confidence: Map.get(o, :confidence), source: :local_ner}
    end)
  end

  defp deduplicate_by_text(entities) do
    entities
    |> Enum.uniq_by(fn e ->
      normalize_name(Map.get(e, :name) || Map.get(e, :full_name) || Map.get(e, :text))
    end)
  end

  # ============================================================================
  # Pipeline Stages
  # ============================================================================

  defp extract_text_stage(document, _config) do
    case extract_text(document) do
      {:ok, text} ->
        {:ok, Map.put(document, :extracted_text, text)}

      {:error, reason} ->
        Logger.warning("Text extraction failed for #{Map.get(document, :id)}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp regex_extract_stage(document, _config) do
    text = Map.get(document, :extracted_text)
    {:ok, entities} = extract_with_regex(text)

    document
    |> Map.put(:regex_entities, entities)
    |> Map.put(:text_length, String.length(text))
  end

  defp maybe_llm_enrich_flow(flow, %{enable_llm: false}) do
    # Skip LLM, just pass through regex results
    Flow.map(flow, fn doc ->
      %{
        document_id: Map.get(doc, :id),
        entities: Map.get(doc, :regex_entities),
        extraction_method: :regex,
        text_length: Map.get(doc, :text_length),
        extracted_at: DateTime.utc_now()
      }
    end)
  end

  defp maybe_llm_enrich_flow(flow, config) do
    # Batch documents for LLM processing (cost optimization)
    flow
    |> Flow.partition(window: Flow.Window.count(config.batch_size), stages: 1)
    |> Flow.reduce(fn -> [] end, fn doc, acc -> [doc | acc] end)
    |> Flow.emit(:state)
    |> Flow.flat_map(&batch_llm_enrich(&1, config))
  end

  # ============================================================================
  # Text Extraction
  # ============================================================================

  defp extract_text(%{content_type: :text, content: text}) when is_binary(text) do
    {:ok, text}
  end

  defp extract_text(%{content_type: :pdf, content: pdf_binary}) when is_binary(pdf_binary) do
    PdfExtractor.extract_text_from_binary(pdf_binary)
  end

  defp extract_text(%{content: path}) when is_binary(path) do
    cond do
      String.ends_with?(path, ".pdf") ->
        PdfExtractor.extract_text(path)

      File.exists?(path) ->
        File.read(path)

      true ->
        # Assume it's raw text
        {:ok, path}
    end
  end

  defp extract_text(%{"content" => content} = doc) do
    extract_text(%{content: content, content_type: Map.get(doc, "content_type")})
  end

  defp extract_text(text) when is_binary(text) do
    {:ok, text}
  end

  # ============================================================================
  # Regex Extraction (Fast, Local)
  # ============================================================================

  defp extract_with_regex(text) do
    entities = EntityExtractor.extract(text)
    government = EntityExtractor.extract_government_entities(text)

    {:ok, Map.put(entities, :government_entities, government)}
  end

  # ============================================================================
  # LLM Enrichment
  # ============================================================================

  defp maybe_enrich_with_llm(_text, regex_entities, %{enable_llm: false}) do
    {:ok, regex_entities}
  end

  defp maybe_enrich_with_llm(text, regex_entities, config) do
    case call_llm_for_extraction(text, config) do
      {:ok, llm_entities} ->
        {:ok, merge_entities(regex_entities, llm_entities)}

      {:error, reason} ->
        Logger.warning("LLM enrichment failed: #{inspect(reason)}, using regex only")
        {:ok, regex_entities}
    end
  end

  defp batch_llm_enrich(documents, config) when is_list(documents) do
    # Process batch of documents with LLM
    Enum.map(documents, fn doc ->
      text = Map.get(doc, :extracted_text)

      enriched =
        case call_llm_for_extraction(text, config) do
          {:ok, llm_entities} ->
            merge_entities(Map.get(doc, :regex_entities), llm_entities)

          {:error, _} ->
            Map.get(doc, :regex_entities)
        end

      %{
        document_id: Map.get(doc, :id),
        entities: enriched,
        extraction_method: :hybrid,
        text_length: Map.get(doc, :text_length),
        extracted_at: DateTime.utc_now()
      }
    end)
  end

  defp call_llm_for_extraction(text, config) do
    prompt = build_extraction_prompt(text)

    case config.llm_provider do
      :claude -> call_claude(prompt, config)
      :ollama -> call_ollama(prompt, config)
      :openai -> call_openai(prompt, config)
      _ -> {:error, :unknown_provider}
    end
  end

  defp build_extraction_prompt(text) do
    # Truncate for cost efficiency
    truncated_text = String.slice(text, 0, 8000)

    schema_instructions =
      @czech_legal_extraction_schema
      |> Enum.map(fn {field, instruction} ->
        "## #{field}\n#{instruction}"
      end)
      |> Enum.join("\n\n")

    """
    Analyzuj následující český právní dokument a extrahuj strukturovaná data.

    #{schema_instructions}

    Vrať POUZE platný JSON objekt s extrahovanými daty. Příklad formátu:
    {
      "persons": [{"full_name": "Mgr. Jan Novák", "role": "soudce", "organization": "Městský soud v Praze"}],
      "companies": [{"name": "ABC s.r.o.", "ico": "12345678", "role": "žalovaný"}],
      "case_info": {"case_number": "1 A 20/2025", "court": "Městský soud v Praze", "decision_type": "rozsudek"},
      "key_facts": ["Žalobce podal žalobu...", "Soud rozhodl..."]
    }

    DOKUMENT:
    #{truncated_text}
    """
  end

  defp call_claude(prompt, config) do
    # Use Anthropic adapter if available
    adapter = PrismaticWeb.LLM.Providers.AnthropicAdapter

    if Code.ensure_loaded?(adapter) and function_exported?(adapter, :chat, 2) do
      messages = [
        %{role: :user, content: prompt}
      ]

      case apply(adapter, :chat, [
             messages,
             [
               model: config.llm_model,
               temperature: config.llm_temperature,
               max_tokens: config.llm_max_tokens,
               stream?: false
             ]
           ]) do
        {:ok, %{content: content}} ->
          parse_llm_json_response(content)

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :anthropic_adapter_not_available}
    end
  end

  defp call_ollama(prompt, config) do
    adapter = Prismatic.LLM.Adapters.OllamaAdapter

    if Code.ensure_loaded?(adapter) and function_exported?(adapter, :generate, 2) do
      case apply(adapter, :generate, [
             prompt,
             [
               model: Map.get(config, :ollama_model, "llama3.2"),
               temperature: config.llm_temperature
             ]
           ]) do
        {:ok, response} ->
          parse_llm_json_response(response)

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :ollama_adapter_not_available}
    end
  end

  defp call_openai(prompt, config) do
    adapter = Prismatic.LLM.Adapters.OpenAIAdapter

    if Code.ensure_loaded?(adapter) and function_exported?(adapter, :chat, 2) do
      messages = [%{role: "user", content: prompt}]

      case apply(adapter, :chat, [
             messages,
             [
               model: Map.get(config, :openai_model, "gpt-4o-mini"),
               temperature: config.llm_temperature
             ]
           ]) do
        {:ok, %{content: content}} ->
          parse_llm_json_response(content)

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :openai_adapter_not_available}
    end
  end

  defp parse_llm_json_response(text) do
    # Extract JSON from response
    json_text =
      case Regex.run(~r/\{[\s\S]*\}/m, text) do
        [json] -> json
        nil -> text
      end

    case Jason.decode(json_text) do
      {:ok, data} -> {:ok, data}
      {:error, reason} -> {:error, {:json_parse_error, reason}}
    end
  end

  # ============================================================================
  # Entity Merging
  # ============================================================================

  defp merge_entities(regex_entities, llm_entities) do
    %{
      # Merge persons - LLM usually has better role detection
      names:
        merge_person_lists(
          Map.get(regex_entities, :names) || [],
          Map.get(llm_entities, :persons) || []
        ),

      # Merge companies
      companies:
        merge_company_lists(
          Map.get(regex_entities, :companies) || [],
          Map.get(llm_entities, :companies) || []
        ),

      # Keep regex IČOs but add any from LLM
      icos:
        Enum.uniq((Map.get(regex_entities, :icos) || []) ++ extract_icos_from_llm(llm_entities)),

      # Merge addresses
      addresses: Map.get(regex_entities, :addresses) || [],

      # Use regex case numbers but prefer LLM case_info
      case_numbers: Map.get(regex_entities, :case_numbers) || [],
      case_info: Map.get(llm_entities, :case_info),

      # LLM-only fields
      key_facts: Map.get(llm_entities, :key_facts) || [],
      relationships: Map.get(llm_entities, :relationships) || [],

      # Keep government entities from regex
      government_entities: Map.get(regex_entities, :government_entities) || [],

      # Dates from regex
      dates: Map.get(regex_entities, :dates) || []
    }
  end

  defp merge_person_lists(regex_names, llm_persons) do
    # Start with LLM persons (richer data)
    llm_persons
    |> Enum.map(fn person ->
      %{
        name: Map.get(person, :full_name) || Map.get(person, "full_name"),
        role: Map.get(person, :role) || Map.get(person, "role"),
        organization: Map.get(person, :organization) || Map.get(person, "organization"),
        source: :llm
      }
    end)
    |> Kernel.++(
      # Add regex names not in LLM list
      Enum.map(regex_names, fn name ->
        %{
          name: Map.get(name, :name) || Map.get(name, "name"),
          full_name: Map.get(name, :full_name) || Map.get(name, "full_name"),
          title: Map.get(name, :title),
          role: Map.get(name, :role),
          source: :regex
        }
      end)
    )
    |> Enum.uniq_by(fn p -> normalize_name(Map.get(p, :name) || Map.get(p, :full_name)) end)
  end

  defp merge_company_lists(regex_companies, llm_companies) do
    llm_companies
    |> Enum.map(fn company ->
      %{
        name: Map.get(company, :name) || Map.get(company, "name"),
        ico: Map.get(company, :ico) || Map.get(company, "ico"),
        role: Map.get(company, :role) || Map.get(company, "role"),
        source: :llm
      }
    end)
    |> Kernel.++(
      Enum.map(regex_companies, fn company ->
        %{
          name: Map.get(company, :name) || Map.get(company, :full_name),
          type: Map.get(company, :type),
          source: :regex
        }
      end)
    )
    |> Enum.uniq_by(fn c -> Map.get(c, :ico) || normalize_name(Map.get(c, :name)) end)
  end

  defp extract_icos_from_llm(llm_entities) do
    (Map.get(llm_entities, :companies) || [])
    |> Enum.map(fn c -> Map.get(c, :ico) || Map.get(c, "ico") end)
    |> Enum.reject(&is_nil/1)
  end

  defp normalize_name(nil), do: ""

  defp normalize_name(name) do
    name
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  # ============================================================================
  # Configuration
  # ============================================================================

  defp build_config(opts) do
    config = Application.get_env(:prismatic_czech_courts, __MODULE__, %{})

    @default_config
    |> Map.merge(config)
    |> Map.merge(Map.new(opts))
  end
end
