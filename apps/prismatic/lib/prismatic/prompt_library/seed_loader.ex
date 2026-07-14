defmodule Prismatic.PromptLibrary.SeedLoader do
  @moduledoc """
  Idempotent loader for the canonical Prompt Library seed corpus (Phase 6).

  The seed corpus lives as one JSON file per prompt under
  `priv/prompt_library_seeds/*.json`. Each file has exactly this top-level shape:

      {
        "definition": { "slug": ..., "name": ..., "category": ..., ... },
        "version":    { "version": "1.0.0", "system_template": ..., ... }
      }

  This module is **pure orchestration**: it discovers, parses and shape-validates
  the seed files, and then calls an *injectable sink* (`opts[:create_fn]`) once per
  seed to persist it. It deliberately does NOT depend on the DB-backed
  `Prismatic.PromptLibrary` context (built by a separate track) — that decoupling
  is what lets it be unit-tested in isolation and reused by a future
  `mix prompt_library.seed` task, which would simply pass a `create_fn` that calls
  the real context.

  ## `intended_use` / `non_goals` folding

  The `Version` schema has no `intended_use` / `non_goals` columns, so each seed
  JSON carries them as sibling keys next to `"changelog"`. `load_seed_file/1`
  folds them into a single formatted `changelog` string (see
  `fold_changelog/1`) so the documentation requirement is satisfied without
  inventing schema columns. The original `changelog` text is preserved verbatim
  at the top; `Intended use:` / `Non-goals:` sections are appended.

  ## The sink (`create_fn`) contract

  `create_fn` is `(definition_attrs, version_attrs -> {:ok, term()} | {:error, term()})`
  where both args are string-keyed maps taken straight from the JSON. Its return
  value is classified as follows:

    * `{:ok, _}`                       -> counted as **created**
    * a "conflict"/"already exists" error -> counted as **skipped** (idempotency)
    * any other `{:error, _}`          -> counted as an **error** (with file context)

  ### Conflict detection (idempotency)

  Because the real context module's conflict error shape is not knowable to this
  track yet, `conflict?/1` recognizes a conflict *permissively* — a return is
  treated as "already seeded, skip" when it matches any of:

    * `{:error, %{code: :conflict}}` (the documented preferred shape),
    * `{:error, :already_exists}` / `{:error, :conflict}`,
    * `{:error, term}` where `term` (or its `:message`/`"message"`/`:reason`)
      stringifies to something containing `"already exists"`, `"conflict"`,
      `"duplicate"`, or `"has already been taken"` (the Ecto unique-constraint
      phrasing).

  Everything else that is an `{:error, _}` is a genuine error.

  ## Default (dry-run) sink

  When `opts[:create_fn]` is absent, `load_all/1` uses a no-op sink that persists
  nothing. In that mode nothing is actually "created", so the return map sets
  `dry_run?: true` and reports `created: 0`, while `parsed` reflects the number of
  files that parsed and shape-validated successfully. This makes the default safe
  for `--dry-run` semantics: it validates the whole corpus without a database.

  ## Return shape

      {:ok, %{
        created: non_neg_integer(),   # successful create_fn {:ok, _} calls (0 in dry-run)
        skipped: non_neg_integer(),   # create_fn conflicts (0 in dry-run)
        parsed:  non_neg_integer(),   # files that parsed + shape-validated OK
        errors:  [%{file: Path.t(), reason: term()}],
        dry_run?: boolean()
      }}
  """

  @seed_glob "*.json"
  @priv_subdir "prompt_library_seeds"

  @type seed :: %{definition: map(), version: map()}
  @type create_fn :: (map(), map() -> {:ok, term()} | {:error, term()})

  @doc """
  Lists the absolute paths of every seed JSON file, sorted for determinism.

  Uses `Application.app_dir(:prismatic, "priv")` so it resolves correctly both in
  the dev checkout and inside an OTP release (never a hardcoded relative path).
  """
  @spec list_seed_files() :: [Path.t()]
  def list_seed_files do
    seeds_dir()
    |> Path.join(@seed_glob)
    |> Path.wildcard()
    |> Enum.sort()
  end

  @doc "Absolute path of the seed directory."
  @spec seeds_dir() :: Path.t()
  def seeds_dir do
    :prismatic
    |> Application.app_dir("priv")
    |> Path.join(@priv_subdir)
  end

  @doc """
  Parses and shape-validates a single seed file.

  Returns `{:ok, %{definition: map(), version: map()}}` when the file is valid
  JSON whose top level has both a `"definition"` map and a `"version"` map (with
  the `version` map's `changelog` folded per `fold_changelog/1`). Otherwise
  returns `{:error, reason}` — never raises for a recoverable condition.
  """
  @spec load_seed_file(Path.t()) :: {:ok, seed()} | {:error, term()}
  def load_seed_file(path) do
    with {:ok, body} <- read_file(path),
         {:ok, decoded} <- decode(body),
         {:ok, definition, version} <- validate_shape(decoded) do
      {:ok, %{definition: definition, version: fold_version_changelog(version)}}
    end
  end

  @doc """
  Loads every seed file and passes each through the sink.

  ## Options

    * `:create_fn` — `(definition_attrs, version_attrs -> {:ok, term()} | {:error, term()})`.
      When omitted, a no-op dry-run sink is used (see the moduledoc); the returned
      map then carries `dry_run?: true` and `created: 0`.

  A malformed/invalid seed file is collected into `errors` and never aborts the
  batch — the other files are still processed.
  """
  @spec load_all(keyword()) ::
          {:ok,
           %{
             created: non_neg_integer(),
             skipped: non_neg_integer(),
             parsed: non_neg_integer(),
             errors: [%{file: Path.t(), reason: term()}],
             dry_run?: boolean()
           }}
  def load_all(opts \\ []) do
    {sink, dry_run?} =
      case Keyword.get(opts, :create_fn) do
        nil -> {&noop_sink/2, true}
        fun when is_function(fun, 2) -> {fun, false}
      end

    acc0 = %{created: 0, skipped: 0, parsed: 0, errors: [], dry_run?: dry_run?}

    result =
      list_seed_files()
      |> Enum.reduce(acc0, fn path, acc ->
        case load_seed_file(path) do
          {:ok, %{definition: definition, version: version}} ->
            acc = %{acc | parsed: acc.parsed + 1}
            apply_sink(sink, definition, version, path, acc)

          {:error, reason} ->
            add_error(acc, path, reason)
        end
      end)

    {:ok, %{result | errors: Enum.reverse(result.errors)}}
  end

  # --- sink application ---

  # In dry-run the sink is a no-op that returns {:ok, :dry_run}; we do not count
  # it as "created" (nothing was persisted) — `parsed` already reflects success.
  defp apply_sink(sink, definition, version, path, %{dry_run?: true} = acc) do
    case sink.(definition, version) do
      {:ok, _} -> acc
      {:error, reason} -> add_error(acc, path, reason)
    end
  end

  defp apply_sink(sink, definition, version, path, acc) do
    case sink.(definition, version) do
      {:ok, _} ->
        %{acc | created: acc.created + 1}

      {:error, _} = err ->
        if conflict?(err) do
          %{acc | skipped: acc.skipped + 1}
        else
          add_error(acc, path, elem(err, 1))
        end
    end
  end

  defp noop_sink(_definition, _version), do: {:ok, :dry_run}

  defp add_error(acc, path, reason) do
    %{acc | errors: [%{file: path, reason: reason} | acc.errors]}
  end

  # --- conflict classification (see moduledoc) ---

  @conflict_substrings ["already exists", "conflict", "duplicate", "has already been taken"]

  @doc """
  Classifies a sink return value as an idempotency conflict (skip) vs. a genuine
  error. See the moduledoc "Conflict detection" section for the recognized shapes.
  """
  @spec conflict?({:error, term()} | term()) :: boolean()
  def conflict?({:error, %{code: :conflict}}), do: true
  def conflict?({:error, :conflict}), do: true
  def conflict?({:error, :already_exists}), do: true
  def conflict?({:error, reason}), do: reason_conflict?(reason)
  def conflict?(_), do: false

  defp reason_conflict?(reason) do
    reason
    |> conflict_text()
    |> String.downcase()
    |> then(fn text -> Enum.any?(@conflict_substrings, &String.contains?(text, &1)) end)
  end

  defp conflict_text(reason) when is_binary(reason), do: reason
  defp conflict_text(reason) when is_atom(reason), do: Atom.to_string(reason)

  defp conflict_text(%{} = reason) do
    reason
    |> Map.get(:message, Map.get(reason, "message", Map.get(reason, :reason)))
    |> case do
      nil -> inspect(reason)
      inner -> conflict_text(inner)
    end
  end

  defp conflict_text(reason), do: inspect(reason)

  # --- parsing / validation ---

  defp read_file(path) do
    case File.read(path) do
      {:ok, body} -> {:ok, body}
      {:error, posix} -> {:error, {:read_error, posix}}
    end
  end

  defp decode(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, %Jason.DecodeError{} = err} -> {:error, {:invalid_json, Exception.message(err)}}
    end
  end

  defp validate_shape(%{"definition" => definition, "version" => version})
       when is_map(definition) and is_map(version) do
    {:ok, definition, version}
  end

  defp validate_shape(%{"definition" => _, "version" => _}) do
    {:error, {:invalid_shape, "\"definition\" and \"version\" must both be JSON objects"}}
  end

  defp validate_shape(decoded) when is_map(decoded) do
    missing =
      ["definition", "version"]
      |> Enum.reject(&Map.has_key?(decoded, &1))

    {:error, {:invalid_shape, "missing top-level keys: #{Enum.join(missing, ", ")}"}}
  end

  defp validate_shape(_other) do
    {:error, {:invalid_shape, "top-level value must be a JSON object"}}
  end

  # --- changelog folding ---

  defp fold_version_changelog(version) do
    folded = fold_changelog(version)

    version
    |> Map.put("changelog", folded)
    |> Map.drop(["intended_use", "non_goals"])
  end

  @doc """
  Folds the optional `intended_use` / `non_goals` sibling keys of a seed's
  `version` map into a single formatted `changelog` string. Public for testing.
  """
  @spec fold_changelog(map()) :: String.t()
  def fold_changelog(version) when is_map(version) do
    base = version |> Map.get("changelog", "") |> to_string()
    intended = version |> Map.get("intended_use") |> section("Intended use")
    non_goals = version |> Map.get("non_goals") |> section("Non-goals")

    [base, intended, non_goals]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n\n")
  end

  defp section(nil, _label), do: nil
  defp section("", _label), do: nil
  defp section(value, label) when is_binary(value), do: "#{label}: #{value}"
  defp section(value, label), do: "#{label}: #{inspect(value)}"
end
