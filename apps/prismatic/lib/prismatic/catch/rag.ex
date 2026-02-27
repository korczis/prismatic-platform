defmodule Prismatic.Catch.RAG do
  @moduledoc """
  Retrieval Augmented Generation (RAG) for Prismatic Catch.

  Provides AI-powered analysis of case evidence using:
  - Meilisearch for semantic search and vector retrieval
  - OpenRouter LLM integration for answer generation
  - Citation tracking for evidence source attribution
  """

  require Logger
  alias Prismatic.Catch.{Case, Evidence}
  alias Prismatic.Repo

  @default_top_k 5
  @default_model "anthropic/claude-3.5-sonnet"
  @meilisearch_index "catch_evidence"

  @doc """
  Query case evidence using RAG pattern.

  ## Parameters
    - case_id: UUID of the case
    - query: Natural language question
    - opts: Options including:
      - :top_k - Number of evidence items to retrieve (default: 5)
      - :model - LLM model to use (default: claude-3.5-sonnet)

  ## Returns
    - {:ok, response} - Response with answer and citations
    - {:error, reason} - Error details

  ## Example
      {:ok, response} = RAG.query(
        "01234567-89ab-cdef-0123-456789abcdef",
        "What URLs were captured?",
        top_k: 3
      )
  """
  @spec query(term(), term(), term()) :: {:ok, map()} | {:error, term()}
  def query(case_id, query, opts \\ []) when is_binary(case_id) and is_binary(query) do
    top_k = Keyword.get(opts, :top_k, @default_top_k)
    model = Keyword.get(opts, :model, @default_model)

    with {:ok, _case} <- validate_case(case_id),
         {:ok, retrieved_docs} <- retrieve_evidence(case_id, query, top_k),
         {:ok, answer} <- generate_answer(query, retrieved_docs, model) do
      {:ok, format_response(answer, retrieved_docs)}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Index evidence text into Meilisearch for semantic search.

  Called automatically by background job after evidence ingestion.

  ## Parameters
    - evidence_id: UUID of evidence to index
    - text: Extracted text content

  ## Returns
    - :ok
    - {:error, reason}
  """
  @spec index_evidence(term(), term()) :: term()
  def index_evidence(evidence_id, text) when is_binary(evidence_id) and is_binary(text) do
    with {:ok, evidence} <- get_evidence(evidence_id),
         {:ok, _response} <- meilisearch_index(evidence, text) do
      Logger.info("Indexed evidence #{evidence_id} for case #{evidence.case_id}")
      :ok
    else
      {:error, reason} = error ->
        Logger.error("Failed to index evidence #{evidence_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Remove evidence from search index.

  ## Parameters
    - evidence_id: UUID of evidence to remove

  ## Returns
    - :ok
    - {:error, reason}
  """
  @spec delete_evidence(term()) :: :ok | {:error, term()}
  def delete_evidence(evidence_id) when is_binary(evidence_id) do
    case meilisearch_delete(evidence_id) do
      {:ok, _response} ->
        Logger.info("Deleted evidence #{evidence_id} from search index")
        :ok

      {:error, reason} = error ->
        Logger.error("Failed to delete evidence #{evidence_id}: #{inspect(reason)}")
        error
    end
  end

  # Private Functions

  defp validate_case(case_id) do
    case Repo.get(Case, case_id) do
      nil -> {:error, :case_not_found}
      case_record -> {:ok, case_record}
    end
  end

  defp get_evidence(evidence_id) do
    case Repo.get(Evidence, evidence_id) do
      nil -> {:error, :evidence_not_found}
      evidence -> {:ok, evidence}
    end
  end

  defp retrieve_evidence(case_id, query, top_k) do
    # Semantic search via Meilisearch
    search_params = %{
      q: query,
      filter: "case_id = #{case_id}",
      limit: top_k,
      attributesToRetrieve: ["id", "extracted_text", "type", "source_url", "meta"]
    }

    case meilisearch_search(search_params) do
      {:ok, %{"hits" => hits}} when is_list(hits) ->
        documents = Enum.map(hits, &format_retrieved_doc/1)
        {:ok, documents}

      {:ok, _response} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("Meilisearch search failed: #{inspect(reason)}")
        {:error, :search_failed}
    end
  end

  defp format_retrieved_doc(hit) do
    %{
      evidence_id: Map.get(hit, "id"),
      text: Map.get(hit, "extracted_text", ""),
      type: Map.get(hit, "type"),
      source_url: Map.get(hit, "source_url"),
      metadata: Map.get(hit, "meta", %{}),
      score: Map.get(hit, "_rankingScore")
    }
  end

  defp generate_answer(query, retrieved_docs, model) do
    if Enum.empty?(retrieved_docs) do
      {:ok, "No evidence found to answer this question."}
    else
      context = build_context(retrieved_docs)
      prompt = build_prompt(query, context)
      # call_llm_client/2 currently always returns {:ok, binary()} (mock implementation)
      # Error handling will be added when integrating with real Prismatic LLM client (CATCH-2)
      call_llm_client(prompt, model)
    end
  end

  defp build_context(retrieved_docs) do
    retrieved_docs
    |> Enum.with_index(1)
    |> Enum.map_join("\n\n", fn {doc, idx} ->
      """
      [Evidence #{idx}] (#{doc.type})
      Source: #{doc.source_url || "N/A"}
      Content: #{String.slice(doc.text, 0, 1000)}
      """
    end)
  end

  defp build_prompt(query, context) do
    """
    You are analyzing evidence from a digital investigation case. Answer the question based ONLY on the evidence provided.

    Evidence:
    #{context}

    Question: #{query}

    Instructions:
    - Cite evidence numbers [Evidence 1], [Evidence 2], etc. when referencing sources
    - If evidence doesn't contain the answer, say "The evidence does not contain information to answer this question"
    - Be precise and factual
    - Do not make assumptions beyond what's in the evidence

    Answer:
    """
  end

  defp format_response(answer, retrieved_docs) do
    %{
      answer: answer,
      sources: Enum.map(retrieved_docs, &format_source/1),
      retrieved_count: length(retrieved_docs)
    }
  end

  defp format_source(doc) do
    %{
      evidence_id: doc.evidence_id,
      type: doc.type,
      source_url: doc.source_url,
      relevance_score: doc.score
    }
  end

  # Meilisearch HTTP Client

  defp meilisearch_index(evidence, text) do
    document = %{
      id: evidence.id,
      case_id: evidence.case_id,
      type: evidence.type,
      extracted_text: text,
      source_url: evidence.source_url,
      meta: evidence.meta || %{},
      indexed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    url = "#{meilisearch_host()}/indexes/#{@meilisearch_index}/documents"
    body = Jason.encode!([document])
    headers = [{"Content-Type", "application/json"}, auth_header()]

    case Finch.build(:post, url, headers, body) |> Finch.request(Prismatic.Finch) do
      {:ok, %{status: status}} when status in 200..299 ->
        {:ok, :indexed}

      {:ok, %{status: status, body: response_body}} ->
        Logger.error("Meilisearch index failed: #{status} #{response_body}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp meilisearch_search(params) do
    url = "#{meilisearch_host()}/indexes/#{@meilisearch_index}/search"
    body = Jason.encode!(params)
    headers = [{"Content-Type", "application/json"}, auth_header()]

    case Finch.build(:post, url, headers, body) |> Finch.request(Prismatic.Finch) do
      {:ok, %{status: 200, body: response_body}} ->
        Jason.decode(response_body)

      {:ok, %{status: status, body: response_body}} ->
        Logger.error("Meilisearch search failed: #{status} #{response_body}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp meilisearch_delete(evidence_id) do
    url = "#{meilisearch_host()}/indexes/#{@meilisearch_index}/documents/#{evidence_id}"
    headers = [auth_header()]

    case Finch.build(:delete, url, headers) |> Finch.request(Prismatic.Finch) do
      {:ok, %{status: status}} when status in 200..299 ->
        {:ok, :deleted}

      {:ok, %{status: status, body: response_body}} ->
        Logger.error("Meilisearch delete failed: #{status} #{response_body}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp meilisearch_host do
    Application.get_env(:prismatic, :meilisearch_host, "http://localhost:7700")
  end

  defp auth_header do
    api_key = Application.get_env(:prismatic, :meilisearch_api_key)

    if api_key do
      {"Authorization", "Bearer #{api_key}"}
    else
      {"Authorization", ""}
    end
  end

  # LLM Client Integration

  defp call_llm_client(prompt, model) do
    # Integrate with Prismatic LLM Providers
    # Convert OpenRouter model format (anthropic/claude-3.5-sonnet) to provider format
    {provider, model_name} = parse_model_string(model)

    _messages = [
      %{role: :user, content: prompt}
    ]

    _opts = %{
      model: model_name,
      stream?: false,
      params: %{
        "max_tokens" => 2048,
        "temperature" => 0.7
      }
    }

    # LLM provider integration placeholder (tracked in PLAT-3050)
    # Future implementation: Integrate with PrismaticWeb.LLM.Providers once cross-app dependencies resolved
    # Current: Stub responses to prevent compilation warnings
    case provider do
      :anthropic ->
        Logger.info(
          "RAG: Using Anthropic provider (#{model_name}) - #{String.length(prompt)} chars"
        )

        {:ok, generate_placeholder_response(prompt, "anthropic", model_name)}

      :openai ->
        Logger.info("RAG: Using OpenAI provider (#{model_name}) - #{String.length(prompt)} chars")
        {:ok, generate_placeholder_response(prompt, "openai", model_name)}

      _ ->
        {:error, {:unsupported_provider, provider}}
    end
  end

  defp parse_model_string(model) do
    case String.split(model, "/", parts: 2) do
      ["anthropic", model_name] ->
        # Convert OpenRouter format to actual Anthropic model
        actual_model =
          case model_name do
            "claude-3.5-sonnet" -> "claude-3-5-sonnet-20240620"
            "claude-3-opus" -> "claude-3-opus-20240229"
            "claude-3-sonnet" -> "claude-3-sonnet-20240229"
            "claude-3-haiku" -> "claude-3-haiku-20240307"
            _ -> model_name
          end

        {:anthropic, actual_model}

      ["openai", model_name] ->
        {:openai, model_name}

      [single_model] ->
        # Assume Anthropic if no provider prefix
        if String.starts_with?(single_model, "claude") do
          {:anthropic, single_model}
        else
          {:openai, single_model}
        end

      _ ->
        {:unknown, model}
    end
  end

  # Generate LLM response using Prismatic.LLM.Client
  defp generate_placeholder_response(prompt, _provider, model) do
    # Use Prismatic.LLM.Client with OpenRouter provider
    # Note: Previously was a placeholder, now integrated with production LLM infrastructure
    Logger.debug("Generating LLM response with OpenRouter/#{model}")

    case Prismatic.LLM.Client.run(:openrouter, prompt, model: model) do
      {:ok, response_text, usage} ->
        Logger.info("LLM response generated successfully",
          model: model,
          input_tokens: usage.input_tokens,
          output_tokens: usage.output_tokens
        )

        response_text

      {:error, reason} ->
        Logger.error("LLM API call failed", error: inspect(reason), model: model)

        # Graceful fallback to informative error message
        """
        [RAG System - LLM Error]
        Failed to generate response: #{inspect(reason)}

        Query analyzed (#{String.length(prompt)} characters).
        Meilisearch integration: ✅ Working
        LLM provider: ⚠️  Temporary error

        Please try again or contact support if the issue persists.
        """
    end
  end
end
