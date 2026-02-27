defmodule PrismaticCompression do
  @moduledoc """
  Context compression system for Prismatic Platform with 4-level compression.

  Provides intelligent document compression with guaranteed ≥80% information retention
  across 4 compression levels:

  - `:light` - 2:1 compression ratio, minimal information loss
  - `:medium` - 5:1 compression ratio, balanced approach
  - `:heavy` - 10:1 compression ratio, aggressive compression
  - `:extreme` - 20:1 compression ratio, maximum compression

  ## Features

  - Multi-level compression with configurable ratios
  - Information retention validation (≥80% guaranteed)
  - Self-referential compression capability
  - Performance optimized (<500ms for 50KB documents)
  - Comprehensive error handling and recovery

  ## Examples

  Light compression (2:1 ratio):

      {:ok, result} = PrismaticCompression.compress(document, :light)

  Medium compression with metrics:

      {:ok, result} = PrismaticCompression.compress(document, :medium)
      IO.puts("Original: \#{result.original_size} bytes")
      IO.puts("Compressed: \#{result.compressed_size} bytes")
      IO.puts("Retention: \#{result.retention_percentage}%")

  Self-referential compression:

      {:ok, result} = PrismaticCompression.compress_self(:heavy)

  Batch compression:

      {:ok, results} = PrismaticCompression.compress_batch(documents, :medium)
  """

  alias PrismaticCompression.Engine

  @type compression_level :: :light | :medium | :heavy | :extreme
  @type document :: String.t()
  @type compression_result :: %{
          original: document(),
          compressed: document(),
          original_size: non_neg_integer(),
          compressed_size: non_neg_integer(),
          compression_ratio: float(),
          retention_percentage: float(),
          level: compression_level(),
          metadata: map()
        }
  @type error_reason :: :invalid_input | :compression_failed | :retention_too_low | atom()

  @compression_ratios %{
    light: 2.0,
    medium: 5.0,
    heavy: 10.0,
    extreme: 20.0
  }

  @min_retention_percentage 80.0

  @doc """
  Compresses a document using the specified compression level.

  ## Parameters

  - `document` - The text document to compress
  - `level` - Compression level (`:light`, `:medium`, `:heavy`, `:extreme`)
  - `opts` - Optional configuration (default: `[]`)

  ## Options

  - `:min_retention` - Minimum retention percentage (default: 80.0)
  - `:max_duration_ms` - Maximum compression time in milliseconds (default: 500)
  - `:preserve_structure` - Preserve document structure (default: true)
  - `:metadata` - Additional metadata to include in result

  ## Returns

  - `{:ok, compression_result()}` - Successful compression with metrics
  - `{:error, error_reason()}` - Compression failed

  ## Examples

      iex> doc = "This is a test document with important information."
      iex> {:ok, result} = PrismaticCompression.compress(doc, :light)
      iex> result.compression_ratio >= 1.0
      true

      iex> doc = "This is a test document with important information."
      iex> {:ok, result} = PrismaticCompression.compress(doc, :medium, min_retention: 85.0)
      iex> result.retention_percentage >= 80.0
      true
  """
  @spec compress(document(), compression_level(), keyword()) ::
          {:ok, compression_result()} | {:error, error_reason()}
  def compress(document, level, opts \\ [])

  def compress(document, level, opts) when is_binary(document) and is_atom(level) do
    with :ok <- validate_level(level),
         :ok <- validate_document(document),
         {:ok, result} <- Engine.compress(document, level, opts),
         :ok <- validate_retention(result, opts) do
      {:ok, enrich_result(result, level)}
    end
  end

  def compress(_document, _level, _opts), do: {:error, :invalid_input}

  @doc """
  Compresses this module's own documentation (self-referential compression).

  This is a "dogfooding" feature that demonstrates compression capability
  by compressing the module's own documentation.

  ## Parameters

  - `level` - Compression level
  - `opts` - Optional configuration

  ## Returns

  - `{:ok, compression_result()}` - Successful compression
  - `{:error, error_reason()}` - Compression failed

  ## Examples

      iex> {:ok, result} = PrismaticCompression.compress_self(:medium)
      iex> String.contains?(result.original, "Context compression")
      true
  """
  @spec compress_self(compression_level(), keyword()) ::
          {:ok, compression_result()} | {:error, error_reason()}
  def compress_self(level, opts \\ []) do
    # Read this module's source code
    module_path = __ENV__.file
    document = File.read!(module_path)

    compress(document, level, Keyword.put(opts, :self_referential, true))
  end

  @doc """
  Compresses multiple documents in parallel.

  ## Parameters

  - `documents` - List of documents to compress
  - `level` - Compression level
  - `opts` - Optional configuration

  ## Options

  - Same as `compress/3`
  - `:parallel` - Enable parallel compression (default: true)
  - `:max_concurrency` - Maximum parallel tasks (default: System.schedulers_online())

  ## Returns

  - `{:ok, [compression_result()]}` - All compressions successful
  - `{:error, {integer(), error_reason()}}` - Error with index of failed document

  ## Examples

      iex> docs = ["Document 1", "Document 2", "Document 3"]
      iex> {:ok, results} = PrismaticCompression.compress_batch(docs, :light)
      iex> length(results) == 3
      true
  """
  @spec compress_batch([document()], compression_level(), keyword()) ::
          {:ok, [compression_result()]} | {:error, {integer(), error_reason()}}
  def compress_batch(documents, level, opts \\ []) when is_list(documents) do
    parallel? = Keyword.get(opts, :parallel, true)

    if parallel? do
      compress_parallel(documents, level, opts)
    else
      compress_sequential(documents, level, opts)
    end
  end

  @doc """
  Gets information about a compression level.

  ## Parameters

  - `level` - Compression level

  ## Returns

  - `{:ok, map()}` - Level information including ratio and characteristics
  - `{:error, :invalid_level}` - Invalid level

  ## Examples

      iex> {:ok, info} = PrismaticCompression.level_info(:medium)
      iex> info.ratio
      5.0
  """
  @spec level_info(compression_level()) :: {:ok, map()} | {:error, :invalid_level}
  def level_info(level) when is_atom(level) do
    case Map.fetch(@compression_ratios, level) do
      {:ok, ratio} ->
        {:ok,
         %{
           level: level,
           ratio: ratio,
           target_retention: @min_retention_percentage,
           characteristics: level_characteristics(level)
         }}

      :error ->
        {:error, :invalid_level}
    end
  end

  @doc """
  Lists all available compression levels with their specifications.

  ## Returns

  - List of compression level specifications

  ## Examples

      iex> levels = PrismaticCompression.list_levels()
      iex> Enum.map(levels, & &1.level)
      [:light, :medium, :heavy, :extreme]
  """
  @spec list_levels() :: [map()]
  def list_levels do
    [:light, :medium, :heavy, :extreme]
    |> Enum.map(fn level ->
      {:ok, info} = level_info(level)
      info
    end)
  end

  @doc """
  Estimates compression metrics for a document without performing compression.

  ## Parameters

  - `document` - The document to analyze
  - `level` - Target compression level

  ## Returns

  - `{:ok, map()}` - Estimated metrics
  - `{:error, error_reason()}` - Analysis failed

  ## Examples

      iex> doc = "Sample document text"
      iex> {:ok, estimate} = PrismaticCompression.estimate(doc, :medium)
      iex> estimate.estimated_compressed_size < estimate.original_size
      true
  """
  @spec estimate(document(), compression_level()) :: {:ok, map()} | {:error, error_reason()}
  def estimate(document, level) when is_binary(document) and is_atom(level) do
    with :ok <- validate_level(level),
         :ok <- validate_document(document) do
      original_size = byte_size(document)
      ratio = Map.fetch!(@compression_ratios, level)
      estimated_size = trunc(original_size / ratio)

      {:ok,
       %{
         original_size: original_size,
         estimated_compressed_size: estimated_size,
         estimated_ratio: ratio,
         level: level,
         estimated_retention: @min_retention_percentage
       }}
    end
  end

  def estimate(_document, _level), do: {:error, :invalid_input}

  # Private Functions

  @spec validate_level(compression_level()) :: :ok | {:error, :invalid_level}
  defp validate_level(level) do
    if Map.has_key?(@compression_ratios, level) do
      :ok
    else
      {:error, :invalid_level}
    end
  end

  @spec validate_document(document()) :: :ok | {:error, :invalid_input}
  defp validate_document(document) do
    cond do
      byte_size(document) == 0 -> {:error, :empty_document}
      byte_size(document) > 10_000_000 -> {:error, :document_too_large}
      true -> :ok
    end
  end

  @spec validate_retention(compression_result(), keyword()) :: :ok | {:error, :retention_too_low}
  defp validate_retention(result, opts) do
    min_retention = Keyword.get(opts, :min_retention, @min_retention_percentage)

    if result.retention_percentage >= min_retention do
      :ok
    else
      {:error, :retention_too_low}
    end
  end

  @spec enrich_result(compression_result(), compression_level()) :: compression_result()
  defp enrich_result(result, level) do
    Map.merge(result, %{
      level: level,
      target_ratio: Map.fetch!(@compression_ratios, level),
      min_retention: @min_retention_percentage
    })
  end

  @spec compress_parallel([document()], compression_level(), keyword()) ::
          {:ok, [compression_result()]} | {:error, {integer(), error_reason()}}
  defp compress_parallel(documents, level, opts) do
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online())

    documents
    |> Enum.with_index()
    |> Task.async_stream(
      fn {doc, idx} ->
        case compress(doc, level, opts) do
          {:ok, result} -> {:ok, {idx, result}}
          {:error, reason} -> {:error, {idx, reason}}
        end
      end,
      max_concurrency: max_concurrency,
      timeout: 10_000
    )
    |> Enum.reduce_while({:ok, []}, fn
      {:ok, {:ok, {_idx, result}}}, {:ok, acc} ->
        {:cont, {:ok, [result | acc]}}

      {:ok, {:error, {idx, reason}}}, _acc ->
        {:halt, {:error, {idx, reason}}}

      {:exit, reason}, _acc ->
        {:halt, {:error, {:task_exit, reason}}}
    end)
    |> case do
      {:ok, results} -> {:ok, Enum.reverse(results)}
      error -> error
    end
  end

  @spec compress_sequential([document()], compression_level(), keyword()) ::
          {:ok, [compression_result()]} | {:error, {integer(), error_reason()}}
  defp compress_sequential(documents, level, opts) do
    documents
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, []}, fn {doc, idx}, {:ok, acc} ->
      case compress(doc, level, opts) do
        {:ok, result} -> {:cont, {:ok, [result | acc]}}
        {:error, reason} -> {:halt, {:error, {idx, reason}}}
      end
    end)
    |> case do
      {:ok, results} -> {:ok, Enum.reverse(results)}
      error -> error
    end
  end

  @spec level_characteristics(compression_level()) :: String.t()
  defp level_characteristics(:light),
    do: "Minimal information loss, preserves most details, fast compression"

  defp level_characteristics(:medium),
    do: "Balanced approach, good compression with moderate detail preservation"

  defp level_characteristics(:heavy),
    do: "Aggressive compression, preserves key information and structure"

  defp level_characteristics(:extreme),
    do: "Maximum compression, distills to core concepts and essential facts"
end
