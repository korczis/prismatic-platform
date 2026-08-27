defmodule Prismatic.Dev.Cache.Store do
  @moduledoc """
  Immutable, content-addressed artifact store.

  Publish protocol (crash-safe, single visibility point):

    1. materialize `src_dir` into `tmp/<random>/payload`
    2. checksum the INSTALLED copy (never the source)
    3. write `manifest.json` + fsync
    4. `File.rename/2` the staging dir onto `artifacts/<kind>/<key>`

  Rename is atomic, so readers see either nothing or a complete artifact. A
  destination that already exists is never overwritten — the second publisher
  gets `{:ok, :already_published}`. Artifacts are never mutated afterwards,
  except for the `access.json` last-use touch file.
  """

  alias Prismatic.Dev.Cache.{Checksum, Layout, Lock, Manifest, Materialize}

  @install_lock_timeout_ms 60_000

  @typedoc "Result of `lookup/2`."
  @type lookup :: {:hit, Manifest.t()} | :miss | {:corrupt, term()}

  @doc """
  Publish `src_dir` as artifact `{kind, key}`.

  `manifest_fields` supplies `source`, `environment` and `producer`
  (`kind`, `key` and `payload` are filled by the store). Returns
  `{:ok, manifest}`, `{:ok, :already_published}` or `{:error, reason}`.
  `:already_published` means another producer won the race (or the key was
  published earlier); the staged copy is discarded and the caller that cares
  about provenance should `lookup/2` the winning manifest — it is authoritative
  by construction, since identical keys mean identical inputs.

  `opts`: `:strategy` (forwarded to `Materialize.materialize/3`),
  `:lock_timeout_ms` (how long to wait for the per-key install lock;
  defaults to 60 s — a caller that wants a fast-fail probe rather than a
  long wait, e.g. to distinguish "genuinely contended" from "worth
  retrying", should pass this explicitly).
  """
  @spec publish(String.t(), String.t(), Path.t(), map(), keyword()) ::
          {:ok, Manifest.t() | :already_published} | {:error, term()}
  def publish(kind, key, src_dir, manifest_fields, opts \\ []) do
    with :ok <- Layout.validate_ref(kind, key),
         :ok <- Layout.ensure(),
         true <- File.dir?(src_dir) || {:error, {:source_not_a_directory, src_dir}} do
      # Cheap early exit on a COMPLETE artifact only (manifest present); the
      # authoritative decision happens under the key lock in install/3, so a
      # claimed-but-empty or interrupted directory is replaced, not honoured.
      if File.regular?(Layout.manifest_path(kind, key)) do
        {:ok, :already_published}
      else
        stage_and_install(kind, key, src_dir, manifest_fields, opts)
      end
    end
  end

  @doc """
  Look an artifact up: `{:hit, manifest}` (touches `access.json`), `:miss`,
  or `{:corrupt, reason}` when the directory exists but the manifest is
  unreadable, invalid, or names a different kind/key. A schema mismatch is
  reported as `{:corrupt, :schema_mismatch}` — never a silent miss.
  """
  @spec lookup(String.t(), String.t()) :: lookup()
  def lookup(kind, key) do
    with :ok <- Layout.validate_ref(kind, key),
         :ok <- readable() do
      # The manifest is the visibility point. A claimed directory with no
      # payload yet is a publish in progress (or an interrupted claim): miss.
      # A payload without a manifest is corrupt — either an interrupted
      # install after the payload moved or a deleted manifest — and Doctor
      # must see it; publish replaces it under the key lock either way.
      cond do
        File.regular?(Layout.manifest_path(kind, key)) -> hit_or_corrupt(kind, key)
        File.dir?(Layout.payload_dir(kind, key)) -> hit_or_corrupt(kind, key)
        true -> :miss
      end
    else
      {:error, reason} -> {:corrupt, reason}
    end
  end

  @doc """
  Recompute the payload checksum and compare with the manifest.
  """
  @spec verify(String.t(), String.t()) :: :ok | :miss | {:corrupt, term()}
  def verify(kind, key) do
    case lookup(kind, key) do
      {:hit, manifest} ->
        case Checksum.compute(Layout.payload_dir(kind, key)) do
          {:ok, %{checksum: actual}} when actual == manifest.payload.checksum ->
            :ok

          {:ok, %{checksum: actual}} ->
            {:corrupt, {:checksum_mismatch, manifest.payload.checksum, actual}}

          {:error, reason} ->
            {:corrupt, {:payload_unreadable, reason}}
        end

      other ->
        other
    end
  end

  @doc """
  Restore the payload of `{kind, key}` into `dest_dir` (must not exist).

  The manifest is verified first and every payload entry is checked for path
  traversal: `..` components, absolute paths, and symlinks whose target
  resolves outside the payload are refused before anything is copied.

  AI-review P1: `recheck_destination/1` and `verify_destination/3` re-verify
  the COPIED BYTES against the `manifest` captured at the top of this
  function via `lookup/2`, but never re-confirmed that `{kind, key}` still
  names that same artifact by the time the copy finished. `lookup/2` is
  deliberately lock-free (readers never take the install/delete lock — see
  `delete/2`'s doc), so GC deleting this artifact and a publisher installing
  a DIFFERENT one at the same `{kind, key}` path can both happen while
  `Materialize.materialize/3` is mid-copy; the copy would then draw from
  whichever artifact happened to be on disk moment to moment, and a
  checksum-only recheck cannot detect that if the copy still landed as a
  self-consistent whole (its own checksum matches ITS OWN manifest, which is
  not the `manifest` this call captured). `verify_identity/3` closes that:
  it re-reads the manifest from disk fresh (not the pre-copy `manifest`
  variable) and confirms `kind`/`key` still match what this call asked for,
  before the checksum comparison in `verify_destination/3` is trusted.
  """
  @spec restore(String.t(), String.t(), Path.t(), keyword()) ::
          {:ok, %{manifest: Manifest.t(), materialize: Materialize.report()}} | {:error, term()}
  def restore(kind, key, dest_dir, opts \\ []) do
    payload = Layout.payload_dir(kind, key)

    with :ok <- verify_for_restore(kind, key),
         {:hit, manifest} <- lookup(kind, key),
         {:ok, entries} <- Checksum.entries(payload, hash: false),
         :ok <- check_entries_safe(entries, payload),
         {:ok, report} <- Materialize.materialize(payload, dest_dir, opts),
         :ok <- recheck_destination(dest_dir),
         :ok <- verify_identity(kind, key, dest_dir),
         :ok <- verify_destination(dest_dir, manifest, opts) do
      {:ok, %{manifest: manifest, materialize: report}}
    else
      :miss -> {:error, :miss}
      {:corrupt, reason} -> {:error, {:corrupt, reason}}
      {:error, _} = error -> error
    end
  end

  # A quick, bounded wait rather than `with_lock/4`'s 30 s default: `delete/2`
  # is documented to REFUSE while held, not to wait around for a publisher —
  # GC may be sweeping many stale keys in one pass and a 30 s stall per
  # contended key would make the sweep itself the slow path. Long enough to
  # close the real race window (mkdir + a few small renames), short enough
  # that a genuinely live publisher just makes this delete lose the race
  # cleanly, the same outcome the old `Lock.held?/2` check produced for that
  # case.
  @delete_lock_timeout_ms 200

  @doc """
  Remove an artifact. Intended to be called by `Prismatic.Dev.Cache.GC` only;
  it refuses while the artifact's lock is held by a live owner.

  AI-review P0: the previous form checked `Lock.held?/2` and then called
  `File.rm_rf/1` with no lock actually HELD in between — a plain
  check-then-act TOCTOU. A publisher could win `install/3`'s lock and start
  claiming/moving payload into `dest` in the gap between this function's
  check and its `rm_rf`, and the delete would then remove all or part of a
  publish that was never stale to begin with. Delete now acquires the SAME
  per-key lock `install/3` uses via `Lock.with_lock/4`, so a delete and a
  concurrent publish for the same key are now mutually exclusive, not just
  sequentially checked. This closes the writer-vs-deleter race; it does NOT
  by itself close a reader-vs-deleter race, because `lookup/2`/`restore/4`
  are deliberately lock-free (see the module's "Readers never take the
  lock" note) — `restore/4`'s post-copy manifest-identity recheck is the
  complementary defense for that side (see `verify_destination/3`).
  """
  @spec delete(String.t(), String.t()) :: :ok | {:error, term()}
  def delete(kind, key) do
    with :ok <- Layout.validate_ref(kind, key) do
      Lock.with_lock(kind, key, [timeout_ms: @delete_lock_timeout_ms], fn ->
        case File.rm_rf(Layout.artifact_dir(kind, key)) do
          {:ok, _} -> :ok
          {:error, posix, path} -> {:error, {:rm, path, posix}}
        end
      end)
      |> case do
        {:ok, inner} -> inner
        {:error, :timeout} -> {:error, :locked}
        {:error, _} = error -> error
      end
    end
  end

  @doc "List `{kind, key}` pairs present under `artifacts/` (no validation)."
  @spec list() :: [{String.t(), String.t()}]
  def list do
    case File.ls(Layout.artifacts_dir()) do
      {:ok, kinds} ->
        kinds
        |> Enum.sort()
        |> Enum.filter(&Layout.valid_kind?/1)
        |> Enum.flat_map(fn kind ->
          case File.ls(Layout.kind_dir(kind)) do
            {:ok, keys} ->
              keys
              |> Enum.sort()
              |> Enum.filter(&Layout.valid_key?/1)
              |> Enum.map(&{kind, &1})

            {:error, _} ->
              []
          end
        end)

      {:error, _} ->
        []
    end
  end

  @doc "List the keys present under `artifacts/<kind>/` (sorted, no validation)."
  @spec list(String.t()) :: [String.t()]
  def list(kind) do
    if Layout.valid_kind?(kind) do
      case File.ls(Layout.kind_dir(kind)) do
        {:ok, keys} -> keys |> Enum.filter(&Layout.valid_key?/1) |> Enum.sort()
        {:error, _} -> []
      end
    else
      []
    end
  end

  @doc "Read and validate the manifest of an artifact directory."
  @spec read_manifest(String.t(), String.t()) :: {:ok, Manifest.t()} | {:error, term()}
  def read_manifest(kind, key) do
    case File.read(Layout.manifest_path(kind, key)) do
      {:ok, json} ->
        with {:ok, manifest} <- Manifest.decode(json) do
          if manifest.kind == kind and manifest.key == key,
            do: {:ok, manifest},
            else: {:error, {:manifest_identity_mismatch, manifest.kind, manifest.key}}
        end

      {:error, posix} ->
        {:error, {:manifest_unreadable, posix}}
    end
  end

  @doc "Last-use timestamp (ISO 8601) from `access.json`, falling back to the manifest."
  @spec last_used_at(String.t(), String.t()) :: String.t() | nil
  def last_used_at(kind, key) do
    with {:ok, json} <- File.read(Layout.access_path(kind, key)),
         {:ok, %{"accessed_at" => at}} when is_binary(at) <- JSON.decode(json) do
      at
    else
      _ ->
        case read_manifest(kind, key) do
          {:ok, manifest} -> manifest.producer.created_at
          _ -> nil
        end
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  # Readers never take the lock. The only writer that removes a directory a
  # reader may be inspecting is install/3 replacing an INTERRUPTED publish
  # (no manifest yet), under the key lock; a complete artifact is never
  # removed by install. A reader racing that replacement sees either `:miss`
  # (manifest not there yet) or `{:corrupt, {:manifest_unreadable, :enoent}}`
  # — never a torn manifest, because the manifest is written to staging and
  # moved into place with a single rename. Covered by a concurrent test.
  defp hit_or_corrupt(kind, key) do
    case read_manifest(kind, key) do
      {:ok, manifest} ->
        touch_access(kind, key)
        {:hit, manifest}

      {:error, reason} ->
        {:corrupt, reason}
    end
  end

  defp readable do
    case Layout.check_schema() do
      :ok -> :ok
      {:error, :no_root} -> :ok
      {:error, :schema_mismatch} -> {:error, :schema_mismatch}
    end
  end

  defp stage_and_install(kind, key, src_dir, fields, opts) do
    staging = Layout.new_tmp_path("publish")

    result =
      with :ok <- File.mkdir_p(staging),
           :ok <- Lock.write_owner(staging, key),
           {:ok, report} <- Materialize.materialize(src_dir, Path.join(staging, "payload"), opts),
           {:ok, summary} <- Checksum.compute(Path.join(staging, "payload")),
           {:ok, manifest} <- build_manifest(kind, key, fields, summary),
           :ok <- write_synced(Path.join(staging, "manifest.json"), Manifest.encode(manifest)),
           :ok <- File.rm(Path.join(staging, "owner.json")),
           :ok <- install(staging, kind, key, opts) do
        {:ok, manifest, report}
      end

    case result do
      {:ok, manifest, _report} ->
        {:ok, manifest}

      {:error, :already_published} ->
        _ = File.rm_rf(staging)
        {:ok, :already_published}

      {:error, reason} ->
        _ = File.rm_rf(staging)
        {:error, reason}
    end
  end

  defp build_manifest(kind, key, fields, summary) do
    fields
    |> Map.new(fn {k, v} -> {to_string(k), v} end)
    |> Map.merge(%{
      "kind" => kind,
      "key" => key,
      "payload" => %{
        checksum: summary.checksum,
        logical_bytes: summary.logical_bytes,
        file_count: summary.file_count
      }
    })
    |> Manifest.new()
    |> Manifest.validate()
  end

  defp write_synced(path, content) do
    case File.open(path, [:write, :binary]) do
      {:ok, io} ->
        try do
          with :ok <- IO.binwrite(io, content) do
            :file.sync(io)
          end
        after
          File.close(io)
        end

      {:error, posix} ->
        {:error, {:manifest_write, posix}}
    end
  end

  # Visibility protocol. POSIX `rename` succeeds onto an EMPTY existing
  # directory, so renaming the staging dir over `dest` does not enforce
  # immutability (a review proved it by renaming onto an empty artifact dir).
  # Instead: the key lock serialises publishers; `mkdir(dest)` is the claim;
  # payload moves in first and `manifest.json` last — the manifest is the
  # single visibility point, which is what `lookup/2` keys on. A claimed dir
  # without a manifest is an interrupted publish: with the lock held it is
  # removed and re-published; without the lock, Doctor reports it.
  defp install(staging, kind, key, opts) do
    dest = Layout.artifact_dir(kind, key)
    timeout_ms = Keyword.get(opts, :lock_timeout_ms, @install_lock_timeout_ms)

    Lock.with_lock(kind, key, [timeout_ms: timeout_ms], fn ->
      cond do
        File.regular?(Layout.manifest_path(kind, key)) ->
          {:error, :already_published}

        File.dir?(dest) ->
          _ = File.rm_rf(dest)
          claim_and_move(staging, dest, kind)

        true ->
          claim_and_move(staging, dest, kind)
      end
    end)
    |> case do
      {:ok, inner} ->
        inner

      # `Lock.with_lock/4` returns its own `{:error, reason}` unwrapped only
      # when acquiring the lock itself failed (never from the locked
      # function above, which is always rewrapped as `{:ok, inner}` even on
      # an inner `{:error, ...}` — see `inner` above). `:timeout` here is
      # therefore always "could not acquire the install lock in time," so
      # it is safe to tag unconditionally, matching `Publish.publish/2`'s
      # own documented `{:error, {:lock, :timeout}}` contract.
      {:error, :timeout} ->
        {:error, {:lock, :timeout}}

      {:error, _} = error ->
        error
    end
  end

  defp claim_and_move(staging, dest, kind) do
    with :ok <- File.mkdir_p(Layout.kind_dir(kind)),
         :ok <- claim(dest),
         :ok <- File.rename(Path.join(staging, "payload"), Path.join(dest, "payload")),
         :ok <- File.rename(Path.join(staging, "manifest.json"), Path.join(dest, "manifest.json")) do
      _ = File.rmdir(staging)
      :ok
    else
      {:error, :eexist} -> {:error, :already_published}
      {:error, posix} -> {:error, {:install, posix}}
    end
  end

  defp claim(dest) do
    case File.mkdir(dest) do
      :ok -> :ok
      {:error, :eexist} -> {:error, :eexist}
      {:error, posix} -> {:error, posix}
    end
  end

  defp touch_access(kind, key) do
    payload = %{accessed_at: DateTime.to_iso8601(DateTime.utc_now()), pid: System.pid()}
    _ = File.write(Layout.access_path(kind, key), JSON.encode!(payload))
    :ok
  end

  defp verify_for_restore(kind, key) do
    case verify(kind, key) do
      :ok -> :ok
      :miss -> {:error, :miss}
      {:corrupt, reason} -> {:error, {:corrupt, reason}}
    end
  end

  # Published artifacts are immutable, so the pre-copy check over the payload
  # is the primary guarantee. The copy is re-validated against the destination
  # anyway: if `cp`'s symlink handling ever disagreed with the checksum walk,
  # or the payload changed under us, nothing unsafe may remain at `dest`.
  # On violation the partially materialized destination is removed.
  defp recheck_destination(dest_dir) do
    with {:ok, entries} <- Checksum.entries(dest_dir, hash: false),
         :ok <- check_entries_safe(entries, dest_dir) do
      :ok
    else
      {:error, _} = error ->
        _ = File.rm_rf(dest_dir)
        error
    end
  end

  # AI-review P1 (restore/4 doc above): re-reads the manifest from disk AT
  # THIS MOMENT — not the `manifest` variable `restore/4` captured before the
  # copy — and confirms it still names `{kind, key}`. `read_manifest/2`
  # already refuses a manifest whose OWN kind/key fields disagree with what
  # was asked of it (see its own identity check), so this reduces to: was
  # there still a valid, matching manifest on disk right after the copy
  # finished. If a delete-then-different-publish raced the copy, the
  # freshly-read manifest is either gone (`{:error, :manifest_unreadable}`)
  # or, in the vanishingly unlikely case a new artifact was installed under
  # the exact same key before this check ran, would already have been
  # rejected by `read_manifest/2`'s own identity guard were it for a
  # DIFFERENT key — same key genuinely means same content by construction
  # (content-addressed keys), so this check's real job is catching the
  # "artifact vanished/was replaced during the copy window" case, not a
  # same-key content collision, which content-addressing rules out by
  # design.
  #
  # Testing note: this function's own race window (between
  # Materialize.materialize/3 finishing and this re-read) could not be
  # forced deterministically in a black-box test — Materialize uses an O(1)
  # macOS clonefile copy, so no fixture size creates an observable "mid-copy"
  # window, and polling for `dest` to appear then racing a tamper landed
  # after this check on every attempt tried. What IS covered: the store's
  # "never report success without a verified copy" invariant is exercised
  # under 100 iterations of real concurrent delete-vs-restore pressure (see
  # the store test's "racing a concurrent delete" describe block), and
  # `read_manifest/2`'s own identity guard — the sole primitive this
  # function's correctness rests on — already has direct coverage
  # ("a manifest naming a different key is corrupt"). This function is
  # legitimate defense-in-depth whose marginal contribution over the
  # pre-existing lookup/2 + checksum checks was not independently
  # falsifiable without exposing internals for testing, which was judged
  # not worth doing for a private three-line guard.
  defp verify_identity(kind, key, dest_dir) do
    case read_manifest(kind, key) do
      {:ok, %{kind: ^kind, key: ^key}} ->
        :ok

      {:ok, other} ->
        _ = File.rm_rf(dest_dir)

        {:error,
         {:restore_identity_mismatch, expected: {kind, key}, found: {other.kind, other.key}}}

      {:error, reason} ->
        _ = File.rm_rf(dest_dir)
        {:error, {:restore_identity_lost, reason}}
    end
  end

  # Integrity of the restored bytes: the payload was verified before the copy,
  # but a copy strategy could still corrupt content without breaking any path
  # rule. Re-hash the destination against the manifest unless the caller opts
  # out (`verify_restore: false`, for callers that measure materialization
  # alone); a mismatch removes the destination so a broken build never looks
  # ready.
  defp verify_destination(dest_dir, manifest, opts) do
    if Keyword.get(opts, :verify_restore, true) do
      case Checksum.compute(dest_dir) do
        {:ok, %{checksum: sum}} when sum == manifest.payload.checksum ->
          :ok

        {:ok, %{checksum: sum}} ->
          _ = File.rm_rf(dest_dir)
          {:error, {:restore_corrupt, expected: manifest.payload.checksum, actual: sum}}

        {:error, _} = error ->
          _ = File.rm_rf(dest_dir)
          error
      end
    else
      :ok
    end
  end

  @doc """
  Path-traversal guard used by `restore/4`: rejects entries with absolute
  paths, `..` components, absolute symlink targets, or relative symlink
  targets that resolve outside `payload_root`.
  """
  @spec check_entries_safe([Checksum.entry()], Path.t()) ::
          :ok | {:error, {:unsafe_entry, String.t(), atom()}}
  def check_entries_safe(entries, payload_root) do
    root = Path.expand(payload_root)

    Enum.reduce_while(entries, :ok, fn entry, :ok ->
      case entry_problem(entry, root) do
        nil -> {:cont, :ok}
        problem -> {:halt, {:error, {:unsafe_entry, entry.path, problem}}}
      end
    end)
  end

  defp entry_problem(%{path: path} = entry, root) do
    segments = Path.split(path)

    cond do
      String.starts_with?(path, "/") -> :absolute_path
      ".." in segments -> :dotdot_component
      entry.type == :symlink -> symlink_problem(entry, root)
      true -> nil
    end
  end

  defp symlink_problem(%{path: path, target: target}, root) do
    if String.starts_with?(target, "/") do
      :absolute_symlink
    else
      resolved = Path.expand(Path.join(Path.dirname(path), target), root)

      if inside?(resolved, root), do: nil, else: :symlink_escapes_payload
    end
  end

  # Exact containment by path segments, never by string prefix: a prefix test
  # would accept `/cache/payload-evil` for root `/cache/payload` (a review
  # caught exactly that after a string-concat refactor dropped the separator).
  defp inside?(candidate, root) do
    root_segments = Path.split(root)
    candidate_segments = Path.split(candidate)

    length(candidate_segments) >= length(root_segments) and
      Enum.take(candidate_segments, length(root_segments)) == root_segments
  end
end
