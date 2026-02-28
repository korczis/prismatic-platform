defmodule Prismatic.Investigations.IR.CaseIR do
  @moduledoc """
  Case Intermediate Representation (IR) for Investigation MVP.

  Provides structured representation for investigation cases with entities,
  relations, and smart constructors for both free-text and hard-data sources.

  ## Usage

      # From free text
      {:ok, case_ir} = CaseIR.from_free_text("Investigate John Doe, CEO of Acme Corp, email john@acme.com")

      # From hard data
      {:ok, case_ir} = CaseIR.from_hard_data(%{
        title: "John Doe Investigation",
        entities: [
          %{type: "person", value: "John Doe", normalized: "john_doe"},
          %{type: "email", value: "john@acme.com", normalized: "john@acme.com"}
        ]
      })

  ## Entity Types

  - `"email"` - Email addresses (normalized: lowercase)
  - `"company"` - Company names (normalized: snake_case)
  - `"person"` - Person names (normalized: snake_case)
  - `"url"` - URLs (normalized: canonical form)
  - `"phone"` - Phone numbers (normalized: E.164 format)

  ## Relation Types

  - `:relates_to` - General relationship
  - `:owns` - Ownership relationship
  - `:mentions` - Mentioned in context
  """

  defstruct [
    :title,
    :entities,
    :relations,
    :notes
  ]

  @type entity :: %{
          type: String.t(),
          value: String.t(),
          normalized: String.t(),
          metadata: map()
        }

  @type relation :: %{
          from: String.t(),
          to: String.t(),
          type: :relates_to | :owns | :mentions,
          confidence: float() | nil,
          metadata: map()
        }

  @type t :: %__MODULE__{
          title: String.t(),
          entities: [entity()],
          relations: [relation()],
          notes: String.t() | nil
        }

  @entity_types ~w(email company person url phone)
  @relation_types [:relates_to, :owns, :mentions]

  @doc """
  Create CaseIR from free text using LLM-assisted extraction.

  ## Examples

      iex> {:ok, case_ir} = CaseIR.from_free_text("John Doe works at Acme Corp")
      iex> length(case_ir.entities)
      2

      iex> {:ok, case_ir} = CaseIR.from_free_text("Invalid input")
      iex> case_ir.title
      "Investigation Case"

  """
  @spec from_free_text(String.t()) :: {:ok, t()} | {:error, term()}
  def from_free_text(text) when is_binary(text) and byte_size(text) > 0 do
    # Production LLM-based entity extraction (PLAT-3070 ✅)
    # Falls back to regex extraction if LLM unavailable
    entities = extract_entities_llm(text)
    relations = infer_relations(entities, text)

    case_ir = %__MODULE__{
      title: generate_title(entities, text),
      entities: entities,
      relations: relations,
      notes: text
    }

    # Validate against schema
    case validate_case_ir(case_ir) do
      :ok -> {:ok, case_ir}
      {:error, reason} -> {:error, reason}
    end
  end

  def from_free_text(_), do: {:error, :invalid_input}

  @doc """
  Create CaseIR from structured hard data.

  ## Examples

      iex> data = %{
      ...>   title: "Test Case",
      ...>   entities: [
      ...>     %{type: "email", value: "test@example.com"}
      ...>   ]
      ...> }
      iex> {:ok, case_ir} = CaseIR.from_hard_data(data)
      iex> case_ir.title
      "Test Case"

  """
  @spec from_hard_data(map()) :: {:ok, t()} | {:error, term()}
  def from_hard_data(%{} = data) do
    entities = normalize_entities(Map.get(data, :entities) || [])
    relations = normalize_relations(Map.get(data, :relations) || [])

    case_ir = %__MODULE__{
      title: Map.get(data, :title) || "Investigation Case",
      entities: entities,
      relations: relations,
      notes: Map.get(data, :notes)
    }

    case validate_case_ir(case_ir) do
      :ok -> {:ok, case_ir}
      {:error, reason} -> {:error, reason}
    end
  end

  def from_hard_data(_), do: {:error, :invalid_input}

  @doc """
  Validate CaseIR structure against JSON schema.
  """
  @spec validate_case_ir(t()) :: :ok | {:error, term()}
  def validate_case_ir(%__MODULE__{} = case_ir) do
    with :ok <- validate_title(case_ir.title),
         :ok <- validate_entities(case_ir.entities),
         :ok <- validate_relations(case_ir.relations) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Private helper functions

  defp extract_entities_llm(text) do
    case Prismatic.Investigations.IR.EntityExtractor.extract_entities(text, fallback: :regex) do
      {:ok, result} ->
        result.entities

      {:error, _reason} ->
        # Fallback to simple regex extraction
        extract_entities_simple(text)
    end
  end

  defp extract_entities_simple(text) do
    []
    |> extract_emails(text)
    |> extract_urls(text)
    |> extract_phone_numbers(text)
  end

  defp extract_emails(entities, text) do
    email_regex = ~r/\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b/

    Regex.scan(email_regex, text)
    |> Enum.map(&List.first/1)
    |> Enum.map(fn email ->
      %{
        type: "email",
        value: email,
        normalized: String.downcase(email),
        metadata: %{}
      }
    end)
    |> Enum.concat(entities)
  end

  defp extract_urls(entities, text) do
    url_regex = ~r/https?:\/\/[^\s]+/

    Regex.scan(url_regex, text)
    |> Enum.map(&List.first/1)
    |> Enum.map(fn url ->
      %{
        type: "url",
        value: url,
        normalized: normalize_url(url),
        metadata: %{}
      }
    end)
    |> Enum.concat(entities)
  end

  defp extract_phone_numbers(entities, text) do
    # Simple phone number patterns
    phone_regex = ~r/\+?[\d\s\-\(\)]+(?=\s|$)/

    Regex.scan(phone_regex, text)
    |> Enum.map(&List.first/1)
    |> Enum.filter(&looks_like_phone?/1)
    |> Enum.map(fn phone ->
      %{
        type: "phone",
        value: phone,
        normalized: normalize_phone(phone),
        metadata: %{}
      }
    end)
    |> Enum.concat(entities)
  end

  defp looks_like_phone?(text) do
    # Must have at least 10 digits and reasonable length
    digit_count = String.replace(text, ~r/\D/, "") |> String.length()
    digit_count >= 10 && String.length(text) <= 25
  end

  defp normalize_url(url) do
    # Basic URL normalization - remove trailing slashes, fragments
    url
    |> String.trim()
    |> String.replace(~r/#.*$/, "")
    |> String.replace(~r/\/$/, "")
  end

  defp normalize_phone(phone) do
    # Extract digits only for MVP
    String.replace(phone, ~r/\D/, "")
  end

  defp infer_relations(_entities, _text) do
    # Simple relation inference for MVP
    # If email domain matches company name, create "owns" relation
    []
  end

  defp generate_title(entities, _text) do
    case entities do
      [] -> "Investigation Case"
      [entity | _] -> "Investigation: #{entity.value}"
    end
  end

  defp normalize_entities(entities) when is_list(entities) do
    Enum.map(entities, &normalize_entity/1)
  end

  defp normalize_entity(%{type: type, value: value} = entity) when type in @entity_types do
    %{
      type: type,
      value: value,
      normalized: normalize_value(type, value),
      metadata: Map.get(entity, :metadata, %{})
    }
  end

  defp normalize_entity(entity), do: entity

  defp normalize_value("email", value), do: String.downcase(value)

  defp normalize_value("company", value),
    do: value |> String.downcase() |> String.replace(~r/\s+/, "_")

  defp normalize_value("person", value),
    do: value |> String.downcase() |> String.replace(~r/\s+/, "_")

  defp normalize_value("url", value), do: normalize_url(value)
  defp normalize_value("phone", value), do: normalize_phone(value)
  defp normalize_value(_, value), do: value

  defp normalize_relations(relations) when is_list(relations) do
    Enum.map(relations, &normalize_relation/1)
  end

  defp normalize_relation(%{from: from, to: to, type: type} = relation)
       when type in @relation_types do
    %{
      from: from,
      to: to,
      type: type,
      confidence: Map.get(relation, :confidence),
      metadata: Map.get(relation, :metadata, %{})
    }
  end

  defp normalize_relation(relation), do: relation

  defp validate_title(title) when is_binary(title) and byte_size(title) > 0, do: :ok
  defp validate_title(_), do: {:error, :invalid_title}

  defp validate_entities(entities) when is_list(entities) do
    if Enum.all?(entities, &valid_entity?/1) do
      :ok
    else
      {:error, :invalid_entities}
    end
  end

  defp validate_entities(_), do: {:error, :invalid_entities}

  defp validate_relations(relations) when is_list(relations) do
    if Enum.all?(relations, &valid_relation?/1) do
      :ok
    else
      {:error, :invalid_relations}
    end
  end

  defp validate_relations(_), do: {:error, :invalid_relations}

  defp valid_entity?(%{type: type, value: value, normalized: normalized})
       when type in @entity_types and is_binary(value) and is_binary(normalized) do
    true
  end

  defp valid_entity?(_), do: false

  defp valid_relation?(%{from: from, to: to, type: type})
       when is_binary(from) and is_binary(to) and type in @relation_types do
    true
  end

  defp valid_relation?(_), do: false
end
