defmodule PrismaticClaude.SessionContext.Compressor do
  @moduledoc """
  Session context compression for long-running Claude sessions.

  Compresses verbose session markdown files while preserving 100% of critical facts:
  - Decisions (preserved completely)
  - File modifications (preserved completely)
  - # NMND_IMPLEMENTATION_REQUIRED: tickets (preserved completely)
  - Quality metrics (preserved completely)
  - Actions (reduced 80% verbosity)
  - Context (reduced 90% verbosity)

  Target compression ratio: 10:1

  ## Examples

      iex> session_md = File.read!(".claude/session-context/2025-11-17-session.md")
      iex> {:ok, compressed, meta} = Compressor.compress(session_md)
      iex> meta.compression_ratio
      10.5
      iex> meta.original_size
      50000
      iex> meta.compressed_size
      4762
  """

  alias PrismaticClaude.SessionContext.Compressor.{
    Extractor,
    Formatter,
    Parser,
    Summarizer
  }

  require Logger

  @type compression_result :: {:ok, String.t(), compression_metadata()}
                            | {:error, term()}

  @type compression_metadata :: %{
    compression_ratio: float(),
    original_size: non_neg_integer(),
    compressed_size: non_neg_integer(),
    sections_preserved: non_neg_integer(),
    decisions_count: non_neg_integer(),
    files_count: non_neg_integer(),
    tickets_count: non_neg_integer(),
    compressed_at: DateTime.t()
  }

  @doc """
  Compress a session markdown file.

  ## Parameters

  - `markdown` - Raw session markdown content
  - `opts` - Compression options (currently unused, reserved for future)

  ## Returns

  - `{:ok, compressed_markdown, metadata}` - Success with compressed content and stats
  - `{:error, reason}` - Compression failure

  ## Examples

      iex> markdown = \"""
      ...> # Session: 2025-11-17
      ...>
      ...> ## Objective
      ...> Implement feature X
      ...>
      ...> ## Actions
      ...> 1. Created file foo.ex with implementation
      ...> 2. Added tests in foo_test.exs
      ...> \"""
      iex> {:ok, compressed, meta} = Compressor.compress(markdown)
      iex> String.contains?(compressed, "feature X")
      true
  """
  @spec compress(String.t(), keyword()) :: compression_result()
  def compress(markdown, opts \\ []) when is_binary(markdown) do
    start_time = System.monotonic_time(:microsecond)

    with {:ok, sections} <- Parser.parse(markdown),
         {:ok, critical} <- Extractor.extract_critical(sections),
         {:ok, summarized} <- Summarizer.summarize_verbose(sections),
         {:ok, compressed} <- Formatter.format(critical, summarized, opts) do

      end_time = System.monotonic_time(:microsecond)
      latency_ms = (end_time - start_time) / 1000

      metadata = build_metadata(markdown, compressed, sections, critical, latency_ms)

      Logger.info("Session compressed: #{metadata.compression_ratio}:1 ratio (#{latency_ms}ms)")

      {:ok, compressed, metadata}
    else
      {:error, reason} = error ->
        Logger.error("Compression failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Validate that compression preserved all critical facts.

  ## Parameters

  - `original` - Original markdown
  - `compressed` - Compressed markdown
  - `metadata` - Compression metadata

  ## Returns

  - `:ok` - All critical facts preserved
  - `{:error, reason}` - Validation failed

  ## Examples

      iex> {:ok, compressed, meta} = Compressor.compress(original)
      iex> Compressor.validate_preservation(original, compressed, meta)
      :ok
  """
  @spec validate_preservation(String.t(), String.t(), compression_metadata()) ::
          :ok | {:error, term()}
  def validate_preservation(original, compressed, metadata) do
    with {:ok, orig_sections} <- Parser.parse(original),
         {:ok, comp_sections} <- Parser.parse(compressed),
         {:ok, orig_critical} <- Extractor.extract_critical(orig_sections),
         {:ok, comp_critical} <- Extractor.extract_critical(comp_sections) do

      # Verify all critical facts are present
      cond do
        length(orig_critical.decisions) != metadata.decisions_count ->
          {:error, :decision_count_mismatch}

        length(orig_critical.files) != metadata.files_count ->
          {:error, :files_count_mismatch}

        length(orig_critical.tickets) != metadata.tickets_count ->
          {:error, :tickets_count_mismatch}

        !all_decisions_preserved?(orig_critical.decisions, comp_critical.decisions) ->
          {:error, :decisions_not_preserved}

        !all_files_preserved?(orig_critical.files, comp_critical.files) ->
          {:error, :files_not_preserved}

        !all_tickets_preserved?(orig_critical.tickets, comp_critical.tickets) ->
          {:error, :tickets_not_preserved}

        true ->
          :ok
      end
    end
  end

  # Private Functions

  @spec build_metadata(String.t(), String.t(), map(), map(), float()) :: compression_metadata()
  defp build_metadata(original, compressed, sections, critical, latency_ms) do
    original_size = byte_size(original)
    compressed_size = byte_size(compressed)

    %{
      compression_ratio: Float.round(original_size / max(compressed_size, 1), 2),
      original_size: original_size,
      compressed_size: compressed_size,
      sections_preserved: map_size(sections),
      decisions_count: length(critical.decisions),
      files_count: length(critical.files),
      tickets_count: length(critical.tickets),
      compressed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      latency_ms: Float.round(latency_ms, 2)
    }
  end

  @spec all_decisions_preserved?([String.t()], [String.t()]) :: boolean()
  defp all_decisions_preserved?(orig, comp) do
    MapSet.new(orig) == MapSet.new(comp)
  end

  @spec all_files_preserved?([String.t()], [String.t()]) :: boolean()
  defp all_files_preserved?(orig, comp) do
    MapSet.new(orig) == MapSet.new(comp)
  end

  @spec all_tickets_preserved?([String.t()], [String.t()]) :: boolean()
  defp all_tickets_preserved?(orig, comp) do
    MapSet.new(orig) == MapSet.new(comp)
  end
end
