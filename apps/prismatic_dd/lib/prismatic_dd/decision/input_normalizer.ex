defmodule PrismaticDd.Decision.InputNormalizer do
  @moduledoc """
  Input normalization layer for the Decision Engine runtime pipeline.

  Transforms raw multi-source input (text, OSINT signals, structured/unstructured data)
  into a canonical normalized representation with source metadata tracking.

  ## Normalization Steps

  1. **Source Classification**: Categorize each input by origin type
  2. **Temporal Normalization**: Convert all timestamps to UTC DateTime
  3. **Text Normalization**: Standardize text encoding, strip control chars
  4. **Deduplication**: Detect and merge duplicate signals across sources
  5. **Metadata Extraction**: Extract origin, timestamp, type, reliability hints

  ## Input Types Supported

  - `:text` - Free-form text (reports, notes, articles)
  - `:osint_finding` - Structured OSINT findings from adapters
  - `:structured` - Key-value structured data (financial records, registry entries)
  - `:unstructured` - Binary/document data with extracted text
  - `:evidence` - Pre-existing DD evidence items

  ## Design Principles

  - Deterministic: same input always produces same output
  - No LLM: pure algorithmic normalization
  - Source tracking: full provenance chain preserved
  - Fail-fast: invalid inputs produce structured errors

  ## Examples

      iex> inputs = [%{type: :text, content: "Company ABC reported revenue.", origin: "report"}]
      iex> {:ok, [normalized]} = PrismaticDd.Decision.InputNormalizer.normalize(inputs)
      iex> normalized.original_type
      :text
      iex> is_binary(normalized.content_hash)
      true
  """

  require Logger

  @type input_type :: :text | :osint_finding | :structured | :unstructured | :evidence

  @type source_metadata :: %{
          origin: String.t(),
          origin_type: input_type(),
          timestamp: DateTime.t(),
          reliability_hint: float(),
          freshness: float(),
          provenance_chain: [String.t()]
        }

  @type normalized_input :: %{
          id: String.t(),
          original_type: input_type(),
          normalized_text: String.t() | nil,
          structured_data: map(),
          source_metadata: source_metadata(),
          temporal_marker: DateTime.t(),
          content_hash: String.t(),
          normalization_trace: [map()]
        }

  @valid_types ~w(text osint_finding structured unstructured evidence)a

  @reliability_hints %{
    structured: 0.8,
    evidence: 0.7,
    osint_finding: 0.6,
    text: 0.4,
    unstructured: 0.3
  }

  @freshness_half_life_days 90

  @doc """
  Normalizes a list of raw input maps into canonical normalized representations.

  Each input map must have at minimum `:type` and `:content` keys. Optional keys
  include `:origin`, `:timestamp`, `:metadata`, `:source_module`, `:title`,
  `:description`, and `:inserted_at`.

  Returns `{:ok, normalized_inputs}` on success or `{:error, reason}` on failure.

  ## Options

  - `:reference_time` - `DateTime.t()` used for freshness calculation. Defaults to `DateTime.utc_now/0`.
  - `:deduplicate` - boolean, whether to merge duplicate signals. Defaults to `true`.

  ## Examples

      iex> inputs = [
      ...>   %{type: :structured, content: %{"revenue" => 1_000_000, "year" => 2025}, origin: "annual_report"},
      ...>   %{type: :text, content: "Revenue was one million.", origin: "summary"}
      ...> ]
      iex> {:ok, results} = PrismaticDd.Decision.InputNormalizer.normalize(inputs)
      iex> length(results)
      2

  @spec normalize(list(map()), keyword()) :: {:ok, list(normalized_input())} | {:error, term()}
  """
  @spec normalize(list(map()), keyword()) :: {:ok, list(normalized_input())} | {:error, term()}
  def normalize(inputs, opts \\ []) when is_list(inputs) do
    reference_time = Keyword.get(opts, :reference_time, DateTime.utc_now())
    should_dedup = Keyword.get(opts, :deduplicate, true)

    case validate_inputs(inputs) do
      :ok ->
        normalized =
          inputs
          |> Enum.with_index()
          |> Enum.map(fn {input, idx} -> normalize_single(input, idx, reference_time) end)

        result = if should_dedup, do: deduplicate(normalized), else: normalized

        Logger.debug("InputNormalizer: normalized #{length(inputs)} inputs into #{length(result)} signals")
        {:ok, result}

      {:error, _reason} = err ->
        err
    end
  end

  @doc """
  Deduplicates a list of normalized inputs by content hash.

  Inputs sharing the same `content_hash` are merged: provenance chains are
  concatenated, reliability hints are averaged, and the earliest temporal
  marker is kept.

  ## Examples

      iex> a = %{
      ...>   id: "a", original_type: :text, normalized_text: "hello",
      ...>   structured_data: %{}, content_hash: "abc123",
      ...>   source_metadata: %{
      ...>     origin: "src1", origin_type: :text,
      ...>     timestamp: ~U[2026-01-01 00:00:00Z],
      ...>     reliability_hint: 0.4, freshness: 0.9,
      ...>     provenance_chain: ["src1"]
      ...>   },
      ...>   temporal_marker: ~U[2026-01-01 00:00:00Z],
      ...>   normalization_trace: []
      ...> }
      iex> b = %{a | id: "b", source_metadata: %{a.source_metadata | origin: "src2", provenance_chain: ["src2"]}}
      iex> result = PrismaticDd.Decision.InputNormalizer.deduplicate([a, b])
      iex> length(result)
      1
      iex> length(hd(result).source_metadata.provenance_chain)
      2

  @spec deduplicate(list(normalized_input())) :: list(normalized_input())
  """
  @spec deduplicate(list(normalized_input())) :: list(normalized_input())
  def deduplicate(inputs) when is_list(inputs) do
    inputs
    |> Enum.group_by(& &1.content_hash)
    |> Enum.map(fn {_hash, group} -> merge_group(group) end)
    |> Enum.sort_by(& &1.temporal_marker, {:asc, DateTime})
  end

  @doc """
  Extracts temporal markers (dates) from text content using regex patterns.

  Supports ISO 8601 dates (`YYYY-MM-DD`, `YYYY-MM-DDTHH:MM:SSZ`) and
  common European date formats (`DD.MM.YYYY`, `DD/MM/YYYY`).

  Returns a list of parsed `DateTime` structs (midnight UTC for date-only matches).

  ## Examples

      iex> PrismaticDd.Decision.InputNormalizer.extract_temporal_markers("Filed on 2025-03-15 and updated 2025-06-01.")
      [~U[2025-03-15 00:00:00Z], ~U[2025-06-01 00:00:00Z]]

      iex> PrismaticDd.Decision.InputNormalizer.extract_temporal_markers("No dates here.")
      []

  @spec extract_temporal_markers(String.t()) :: list(DateTime.t())
  """
  @spec extract_temporal_markers(String.t()) :: list(DateTime.t())
  def extract_temporal_markers(text) when is_binary(text) do
    iso_dates = extract_iso_dates(text)
    iso_datetimes = extract_iso_datetimes(text)
    european_dates = extract_european_dates(text)

    (iso_datetimes ++ iso_dates ++ european_dates)
    |> Enum.uniq()
    |> Enum.sort({:asc, DateTime})
  end

  # --- Private Implementation ---

  defp validate_inputs(inputs) do
    invalid =
      inputs
      |> Enum.with_index()
      |> Enum.reject(fn {input, _idx} -> valid_input?(input) end)

    case invalid do
      [] ->
        :ok

      [{_input, idx} | _rest] ->
        {:error, {:invalid_input, index: idx, reason: "input must have :type and :content keys with valid type"}}
    end
  end

  defp valid_input?(%{type: type, content: _content}) when type in @valid_types, do: true
  defp valid_input?(%{"type" => type, "content" => _content}) when is_binary(type), do: type in Enum.map(@valid_types, &Atom.to_string/1)
  defp valid_input?(_), do: false

  defp normalize_single(input, idx, reference_time) do
    type = resolve_type(input)
    content = Map.get(input, :content) || Map.get(input, "content")
    origin = Map.get(input, :origin) || Map.get(input, "origin", "unknown")
    timestamp = resolve_timestamp(input, reference_time)

    {normalized_text, structured_data, trace} = normalize_by_type(type, content)

    content_hash = compute_content_hash(normalized_text, structured_data)
    freshness = compute_freshness(timestamp, reference_time)

    %{
      id: generate_id(idx, content_hash),
      original_type: type,
      normalized_text: normalized_text,
      structured_data: structured_data,
      source_metadata: %{
        origin: to_string(origin),
        origin_type: type,
        timestamp: timestamp,
        reliability_hint: Map.fetch!(@reliability_hints, type),
        freshness: freshness,
        provenance_chain: [to_string(origin)]
      },
      temporal_marker: timestamp,
      content_hash: content_hash,
      normalization_trace: trace
    }
  end

  defp resolve_type(%{type: type}) when type in @valid_types, do: type

  defp resolve_type(%{"type" => type_str}) when is_binary(type_str) do
    case Enum.find(@valid_types, fn t -> Atom.to_string(t) == type_str end) do
      nil -> :text
      type -> type
    end
  end

  defp resolve_type(_), do: :text

  defp resolve_timestamp(input, fallback) do
    raw =
      Map.get(input, :timestamp) ||
        Map.get(input, "timestamp") ||
        Map.get(input, :inserted_at) ||
        Map.get(input, "inserted_at")

    parse_timestamp(raw, fallback)
  end

  defp parse_timestamp(%DateTime{} = dt, _fallback), do: dt

  defp parse_timestamp(%NaiveDateTime{} = ndt, _fallback) do
    DateTime.from_naive!(ndt, "Etc/UTC")
  end

  defp parse_timestamp(str, fallback) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _offset} -> dt
      {:error, _} -> parse_date_string(str, fallback)
    end
  end

  defp parse_timestamp(_other, fallback), do: fallback

  defp parse_date_string(str, fallback) do
    case Date.from_iso8601(str) do
      {:ok, date} -> DateTime.new!(date, ~T[00:00:00], "Etc/UTC")
      {:error, _} -> fallback
    end
  end

  defp normalize_by_type(:text, content) when is_binary(content) do
    cleaned = normalize_text(content)
    trace = [%{step: :text_normalization, action: :strip_html_normalize_whitespace}]
    {cleaned, %{}, trace}
  end

  defp normalize_by_type(:text, content) do
    text = inspect(content)
    trace = [%{step: :text_normalization, action: :coerced_to_string}]
    {normalize_text(text), %{}, trace}
  end

  defp normalize_by_type(:osint_finding, content) when is_map(content) do
    title = Map.get(content, :title) || Map.get(content, "title", "")
    description = Map.get(content, :description) || Map.get(content, "description", "")
    source_module = Map.get(content, :source_module) || Map.get(content, "source_module")
    metadata = Map.get(content, :metadata) || Map.get(content, "metadata", %{})

    text = normalize_text("#{title} #{description}")

    structured = %{
      "title" => to_string(title),
      "description" => to_string(description),
      "source_module" => to_string(source_module || "unknown"),
      "metadata" => stringify_map(metadata)
    }

    trace = [%{step: :osint_normalization, action: :extract_title_description_metadata}]
    {text, structured, trace}
  end

  defp normalize_by_type(:osint_finding, content) do
    normalize_by_type(:text, content)
  end

  defp normalize_by_type(:structured, content) when is_map(content) do
    normalized = stringify_map(content)
    text_repr = structured_to_text(normalized)
    trace = [%{step: :structured_normalization, action: :validate_and_stringify_keys}]
    {text_repr, normalized, trace}
  end

  defp normalize_by_type(:structured, content) do
    normalize_by_type(:text, content)
  end

  defp normalize_by_type(:unstructured, content) when is_binary(content) do
    cleaned = normalize_text(content)
    trace = [%{step: :unstructured_normalization, action: :extract_text_strip_binary}]
    {cleaned, %{}, trace}
  end

  defp normalize_by_type(:unstructured, content) do
    normalize_by_type(:text, content)
  end

  defp normalize_by_type(:evidence, content) when is_map(content) do
    description = Map.get(content, :description) || Map.get(content, "description", "")
    evidence_type = Map.get(content, :evidence_type) || Map.get(content, "evidence_type", "unknown")
    data = Map.get(content, :data) || Map.get(content, "data", %{})

    text = normalize_text(to_string(description))

    structured = %{
      "evidence_type" => to_string(evidence_type),
      "description" => to_string(description),
      "data" => stringify_map(data)
    }

    trace = [%{step: :evidence_normalization, action: :extract_evidence_fields}]
    {text, structured, trace}
  end

  defp normalize_by_type(:evidence, content) do
    normalize_by_type(:text, content)
  end

  defp normalize_text(text) when is_binary(text) do
    text
    |> strip_html_tags()
    |> strip_control_chars()
    |> normalize_whitespace()
    |> String.trim()
  end

  defp strip_html_tags(text) do
    Regex.replace(~r/<[^>]*>/, text, " ")
  end

  defp strip_control_chars(text) do
    Regex.replace(~r/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/, text, "")
  end

  defp normalize_whitespace(text) do
    Regex.replace(~r/\s+/, text, " ")
  end

  defp compute_content_hash(nil, structured_data) do
    data = :erlang.term_to_binary(structured_data)
    :crypto.hash(:sha256, data) |> Base.hex_encode32(case: :lower, padding: false)
  end

  defp compute_content_hash(text, structured_data) do
    data = text <> :erlang.term_to_binary(structured_data)
    :crypto.hash(:sha256, data) |> Base.hex_encode32(case: :lower, padding: false)
  end

  defp compute_freshness(timestamp, reference_time) do
    age_seconds = DateTime.diff(reference_time, timestamp, :second)
    age_days = max(age_seconds / 86_400.0, 0.0)

    freshness = :math.pow(2.0, -age_days / @freshness_half_life_days)
    Float.round(min(max(freshness, 0.0), 1.0), 6)
  end

  defp generate_id(idx, content_hash) do
    "inp_#{idx}_#{String.slice(content_hash, 0, 12)}"
  end

  defp merge_group([single]), do: single

  defp merge_group([primary | rest]) do
    merged_provenance =
      [primary | rest]
      |> Enum.flat_map(fn input -> input.source_metadata.provenance_chain end)
      |> Enum.uniq()

    avg_reliability =
      [primary | rest]
      |> Enum.map(fn input -> input.source_metadata.reliability_hint end)
      |> then(fn hints -> Enum.sum(hints) / length(hints) end)
      |> Float.round(4)

    earliest_marker =
      [primary | rest]
      |> Enum.map(& &1.temporal_marker)
      |> Enum.min(DateTime)

    max_freshness =
      [primary | rest]
      |> Enum.map(fn input -> input.source_metadata.freshness end)
      |> Enum.max()

    merged_structured =
      [primary | rest]
      |> Enum.map(& &1.structured_data)
      |> Enum.reduce(%{}, &Map.merge(&2, &1))

    merged_trace =
      [primary | rest]
      |> Enum.flat_map(& &1.normalization_trace)
      |> Kernel.++([%{step: :deduplication, action: :merged, source_count: length([primary | rest])}])

    %{
      primary
      | source_metadata: %{
          primary.source_metadata
          | provenance_chain: merged_provenance,
            reliability_hint: avg_reliability,
            freshness: max_freshness
        },
        temporal_marker: earliest_marker,
        structured_data: merged_structured,
        normalization_trace: merged_trace
    }
  end

  defp stringify_map(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_map(v) -> {to_string(k), stringify_map(v)}
      {k, v} when is_list(v) -> {to_string(k), Enum.map(v, &stringify_value/1)}
      {k, v} -> {to_string(k), stringify_value(v)}
    end)
  end

  defp stringify_map(other), do: %{"value" => stringify_value(other)}

  defp stringify_value(v) when is_binary(v), do: v
  defp stringify_value(v) when is_number(v), do: v
  defp stringify_value(v) when is_boolean(v), do: v
  defp stringify_value(nil), do: nil
  defp stringify_value(v) when is_atom(v), do: Atom.to_string(v)
  defp stringify_value(v) when is_map(v), do: stringify_map(v)
  defp stringify_value(v) when is_list(v), do: Enum.map(v, &stringify_value/1)
  defp stringify_value(v), do: inspect(v)

  defp structured_to_text(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} -> "#{k}: #{inspect(v)}" end)
    |> Enum.join("; ")
  end

  defp extract_iso_dates(text) do
    ~r/\b(\d{4})-(\d{2})-(\d{2})\b/
    |> Regex.scan(text, capture: :all_but_first)
    |> Enum.flat_map(fn [year, month, day] ->
      case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
        {:ok, date} -> [DateTime.new!(date, ~T[00:00:00], "Etc/UTC")]
        {:error, _} -> []
      end
    end)
  end

  defp extract_iso_datetimes(text) do
    ~r/\b(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2}))\b/
    |> Regex.scan(text, capture: :all_but_first)
    |> Enum.flat_map(fn [dt_str] ->
      case DateTime.from_iso8601(dt_str) do
        {:ok, dt, _offset} -> [dt]
        {:error, _} -> []
      end
    end)
  end

  defp extract_european_dates(text) do
    ~r/\b(\d{1,2})[.\/](\d{1,2})[.\/](\d{4})\b/
    |> Regex.scan(text, capture: :all_but_first)
    |> Enum.flat_map(fn [day, month, year] ->
      case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
        {:ok, date} -> [DateTime.new!(date, ~T[00:00:00], "Etc/UTC")]
        {:error, _} -> []
      end
    end)
  end
end
