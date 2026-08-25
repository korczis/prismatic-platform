defmodule Knowledge.Manifest.CorruptError do
  @moduledoc """
  Raised when `manifest.json` exists but cannot be parsed as valid
  manifest JSON — distinct from the file simply not existing yet (a
  legitimate first-sync state, which `Manifest.load/1` still treats as an
  empty manifest with no error).

  This distinction matters: a manifest file that exists but is corrupt
  (truncated by a crashed prior sync, hand-edited into invalid JSON, etc.)
  silently collapsing to an empty manifest would make EVERY node
  reclassify as `:create` on the next sync — with no `source_hash` on
  record to compare against, `Knowledge.Manifest.manual_modification?/3`
  can never detect a conflict, so the "never silently overwrite a human
  edit" guarantee this module exists to provide would quietly stop
  holding. Caught by an AI review pass.
  """
  defexception [:path, :reason]

  @impl true
  def message(%__MODULE__{path: path, reason: reason}) do
    "manifest.json at #{path} exists but could not be parsed (#{inspect(reason)}) — " <>
      "refusing to silently treat it as an empty manifest, since that would disable " <>
      "manual-modification conflict detection for every node. Investigate or remove it explicitly."
  end
end

defmodule Knowledge.Manifest do
  @moduledoc """
  Tracks `source path -> generated note path` mapping plus content hashes,
  enabling incremental rebuilds and conflict detection (spec §6, §15, §24).

  Persisted as `obsidian/_system/manifest.json`. This module owns
  read/write/diff of that file; it is the single source of truth for
  "has this source changed since the last sync" and "did a human edit a
  generated file outside its allowed manual region".
  """

  @schema_version 1
  @generator_version "0.1.0"

  defstruct schema_version: @schema_version,
            generator_version: @generator_version,
            entries: %{}

  @type entry :: %{
          source_hash: String.t(),
          note: String.t(),
          note_hash: String.t() | nil,
          generated_at: String.t() | nil
        }

  @type t :: %__MODULE__{
          schema_version: integer(),
          generator_version: String.t(),
          entries: %{String.t() => entry()}
        }

  @doc """
  Load a manifest from disk, or return an empty one if it doesn't exist
  yet (a legitimate first-sync state).

  Raises `Knowledge.Manifest.CorruptError` if the file exists but is not
  parseable as manifest JSON — this is NOT the same as "doesn't exist",
  and must not be silently treated as an empty manifest (see that
  exception's moduledoc for why).
  """
  @spec load(String.t()) :: t()
  def load(path) do
    case File.read(path) do
      {:ok, content} ->
        parse(path, content)

      {:error, :enoent} ->
        %__MODULE__{}

      {:error, reason} ->
        raise Knowledge.Manifest.CorruptError, path: path, reason: reason
    end
  end

  defp parse(path, content) do
    case Jason.decode(content) do
      {:ok, %{"entries" => entries} = data} ->
        %__MODULE__{
          schema_version: Map.get(data, "schema_version", @schema_version),
          generator_version: Map.get(data, "generator_version", @generator_version),
          entries: atomize_entries(path, entries)
        }

      {:ok, _valid_json_but_no_entries_key} ->
        raise Knowledge.Manifest.CorruptError, path: path, reason: :missing_entries_key

      {:error, %Jason.DecodeError{} = reason} ->
        raise Knowledge.Manifest.CorruptError, path: path, reason: reason
    end
  end

  # Wraps per-entry parsing so a malformed individual entry (missing
  # source_hash/note — hand-edited or truncated manifest.json) raises the
  # same explicit Knowledge.Manifest.CorruptError as a top-level parse
  # failure, rather than an opaque FunctionClauseError from
  # atomize_entry/1's single valid-shape clause.
  defp atomize_entries(path, entries) do
    Map.new(entries, fn {k, v} -> {k, atomize_entry(v)} end)
  rescue
    e in [FunctionClauseError, MatchError, ArgumentError] ->
      reraise Knowledge.Manifest.CorruptError,
              [path: path, reason: {:malformed_entry, e}],
              __STACKTRACE__
  end

  defp atomize_entry(%{"source_hash" => sh, "note" => note} = v) do
    %{
      source_hash: sh,
      note: note,
      note_hash: Map.get(v, "note_hash"),
      generated_at: Map.get(v, "generated_at")
    }
  end

  @doc "Persist the manifest to disk as pretty-printed JSON."
  @spec save(t(), String.t()) :: :ok | {:error, term()}
  def save(%__MODULE__{} = manifest, path) do
    File.mkdir_p!(Path.dirname(path))

    content =
      Jason.encode!(
        %{
          schema_version: manifest.schema_version,
          generator_version: manifest.generator_version,
          entries: manifest.entries
        },
        pretty: true
      )

    File.write(path, content <> "\n")
  end

  @doc """
  Classify one source path against the manifest: `:create` (never seen),
  `:skip` (hash unchanged), or `:update` (hash changed).
  """
  @spec classify(t(), String.t(), String.t()) :: :create | :skip | :update
  def classify(%__MODULE__{entries: entries}, source_path, current_hash) do
    case Map.get(entries, source_path) do
      nil -> :create
      %{source_hash: ^current_hash} -> :skip
      %{source_hash: _different} -> :update
    end
  end

  @doc "Source paths present in the manifest but no longer discovered (orphaned sources)."
  @spec orphaned_sources(t(), [String.t()]) :: [String.t()]
  def orphaned_sources(%__MODULE__{entries: entries}, current_paths) do
    current = MapSet.new(current_paths)

    entries
    |> Map.keys()
    |> Enum.reject(&MapSet.member?(current, &1))
  end

  @doc "Record/update one entry."
  @spec put(t(), String.t(), entry()) :: t()
  def put(%__MODULE__{entries: entries} = manifest, source_path, entry) do
    %{manifest | entries: Map.put(entries, source_path, entry)}
  end

  @doc """
  Detect whether an on-disk generated file was modified outside its
  allowed manual region since the manifest last recorded it — i.e. its
  current hash no longer matches `note_hash` even though nothing regenerated
  it. Returns `true` when a conflict is present (do not silently overwrite).
  """
  @spec manual_modification?(t(), String.t(), String.t()) :: boolean()
  def manual_modification?(%__MODULE__{entries: entries}, source_path, on_disk_hash) do
    case Map.get(entries, source_path) do
      %{note_hash: expected} when is_binary(expected) -> expected != on_disk_hash
      _ -> false
    end
  end
end
