defmodule PrismaticPatterns.ContentDiff do
  @moduledoc """
  Content Hash Diff Detection Pattern - Skip unchanged data processing.

  Uses SHA256 content hashing to detect whether data has changed since the last
  processing. Prevents redundant operations and database writes for unchanged
  periodic data. Based on the pattern observed in PrismaticDD pipeline.

  ## Usage

  ```elixir
  # Basic diff detection
  content = "some data to process"
  previous_hash = get_stored_hash(:my_process)

  case ContentDiff.changed?(content, previous_hash) do
    {true, new_hash} ->
      # Content changed, process it
      process_data(content)
      store_hash(:my_process, new_hash)

    {false, _hash} ->
      # Content unchanged, skip processing
      :skipped
  end

  # Using the manager for persistent storage
  ContentDiff.Manager.start_link([])

  case ContentDiff.Manager.check_and_update(:my_source, content) do
    {:changed, old_hash, new_hash} -> process_content(content)
    {:unchanged, hash} -> :skipped
  end

  # Batch processing
  sources = [
    {:source1, "content1"},
    {:source2, "content2"},
    {:source3, "content3"}
  ]

  changed_sources = ContentDiff.batch_filter_changed(sources, previous_hashes)
  Enum.each(changed_sources, fn {source, content, new_hash} ->
    process_source(source, content)
  end)
  ```

  ## Storage Backends

  - `:memory` - In-memory storage (default, lost on restart)
  - `:ets` - ETS table storage (survives hot code reload)
  - `:file` - File-based storage (survives restarts)
  - Custom storage backend via behaviour
  """

  require Logger

  @type content :: binary() | iodata()
  @type hash :: binary()
  @type source_id :: atom() | binary()
  @type diff_result :: {true, hash()} | {false, hash()}
  @type storage_backend :: :memory | :ets | :file | module()

  @doc """
  Checks if content has changed compared to the previous hash.

  Returns `{true, new_hash}` if content changed, `{false, hash}` if unchanged.
  """
  @spec changed?(content(), hash() | nil) :: diff_result()
  def changed?(content, previous_hash) do
    new_hash = hash_content(content)

    if new_hash == previous_hash do
      {false, new_hash}
    else
      {true, new_hash}
    end
  end

  @doc """
  Computes SHA256 hash of content.

  Handles both binary and iodata inputs.
  """
  @spec hash_content(content()) :: hash()
  def hash_content(content) when is_binary(content) do
    :crypto.hash(:sha256, content)
    |> Base.encode16(case: :lower)
  end

  def hash_content(content) do
    content
    |> IO.iodata_to_binary()
    |> hash_content()
  end

  @doc """
  Computes hash and compares in a single operation.

  More efficient than separate hash + comparison when you only need the boolean result.
  """
  @spec content_changed?(content(), hash() | nil) :: boolean()
  def content_changed?(content, previous_hash) do
    case changed?(content, previous_hash) do
      {true, _new_hash} -> true
      {false, _hash} -> false
    end
  end

  @doc """
  Filters a list of sources to only those with changed content.
  """
  @spec batch_filter_changed([{source_id(), content()}], %{source_id() => hash()}) ::
          [{source_id(), content(), hash()}]
  def batch_filter_changed(sources, previous_hashes) when is_list(sources) and is_map(previous_hashes) do
    sources
    |> Enum.map(fn {source_id, content} ->
      previous_hash = Map.get(previous_hashes, source_id)

      case changed?(content, previous_hash) do
        {true, new_hash} -> {source_id, content, new_hash}
        {false, _hash} -> nil
      end
    end)
    |> Enum.filter(& &1)
  end

  @doc """
  Computes hashes for multiple sources in parallel.
  """
  @spec batch_hash([{source_id(), content()}]) :: %{source_id() => hash()}
  def batch_hash(sources) when is_list(sources) do
    sources
    |> Task.async_stream(
      fn {source_id, content} ->
        {source_id, hash_content(content)}
      end,
      timeout: 30_000
    )
    |> Enum.reduce(%{}, fn
      {:ok, {source_id, hash}}, acc -> Map.put(acc, source_id, hash)
      {:exit, _reason}, acc -> acc
    end)
  end

  @doc """
  Creates a diff report showing what changed.
  """
  @spec diff_report([{source_id(), content()}], %{source_id() => hash()}) :: %{
          changed: [{source_id(), hash(), hash()}],
          unchanged: [source_id()],
          new: [source_id()]
        }
  def diff_report(sources, previous_hashes) do
    sources
    |> Enum.reduce(%{changed: [], unchanged: [], new: []}, fn {source_id, content}, acc ->
      new_hash = hash_content(content)
      previous_hash = Map.get(previous_hashes, source_id)

      cond do
        previous_hash == nil ->
          %{acc | new: [source_id | acc.new]}

        previous_hash == new_hash ->
          %{acc | unchanged: [source_id | acc.unchanged]}

        true ->
          %{acc | changed: [{source_id, previous_hash, new_hash} | acc.changed]}
      end
    end)
    |> Map.update!(:changed, &Enum.reverse/1)
    |> Map.update!(:unchanged, &Enum.reverse/1)
    |> Map.update!(:new, &Enum.reverse/1)
  end

  @doc """
  Validates hash format.
  """
  @spec valid_hash?(term()) :: boolean()
  def valid_hash?(hash) when is_binary(hash) do
    String.length(hash) == 64 and String.match?(hash, ~r/^[0-9a-f]+$/)
  end

  def valid_hash?(_), do: false

  @doc """
  Gets statistics about content differences.
  """
  @spec diff_stats([{source_id(), content()}], %{source_id() => hash()}) :: %{
          total: non_neg_integer(),
          changed: non_neg_integer(),
          unchanged: non_neg_integer(),
          new: non_neg_integer(),
          change_rate: float()
        }
  def diff_stats(sources, previous_hashes) do
    report = diff_report(sources, previous_hashes)

    total = length(sources)
    changed = length(report.changed)
    unchanged = length(report.unchanged)
    new = length(report.new)

    change_rate =
      if total > 0 do
        (changed + new) / total
      else
        0.0
      end

    %{
      total: total,
      changed: changed,
      unchanged: unchanged,
      new: new,
      change_rate: change_rate
    }
  end
end
