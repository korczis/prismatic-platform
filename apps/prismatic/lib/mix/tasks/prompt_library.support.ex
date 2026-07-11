defmodule Prismatic.PromptLibrary.CLI.Support do
  @moduledoc """
  Shared helpers for the `mix prompt_library.*` command-line tasks.

  This module is intentionally NOT a `Mix.Task` (its name is not under the
  `Mix.Tasks.*` namespace), so it is never listed by `mix help`. It exists to
  keep a single source of truth for argument parsing, error rendering, exit-code
  selection and struct-to-map conversion across the six `prompt_library.*` tasks
  (CDUP pillar — no duplicated CLI plumbing).

  ## Injectable facade

  Every task calls `library/0` to resolve the `Prismatic.PromptLibrary` facade at
  RUNTIME (not compile time), so tests may override it via:

      Application.put_env(:prismatic, :prompt_library_module, MyStub)

  ## Output & exit codes

  Human output goes through `Mix.shell/0`. Every task accepts `--json`, which
  switches to a machine-readable envelope:

      {"ok": true, "data": ...}
      {"ok": false, "error": {"code": "...", "message": "...", "details": ...}}

  Failures halt the task with a deterministic non-zero exit code via
  `exit({:shutdown, code})` (mirrors the house style of `mix prompt.run`), which
  tests catch with `catch_exit/1`.
  """

  alias Prismatic.PromptLibrary.Error

  # CLI-level (argument/IO) failures use exit code 2 ("usage error").
  @cli_exit_code 2

  @doc """
  Resolves the `Prismatic.PromptLibrary` facade module at runtime.

  Overridable in tests via `Application.put_env(:prismatic,
  :prompt_library_module, Stub)`.
  """
  @spec library() :: module()
  def library do
    Application.get_env(:prismatic, :prompt_library_module, Prismatic.PromptLibrary)
  end

  @doc """
  Maps a domain error (or bare error code) to a deterministic non-zero exit code.

      not_found / version_not_found            -> 3
      variable / template / output validation   -> 4
      conflict / invalid_status_transition      -> 5
      anything else                             -> 1
  """
  @spec exit_code_for(Error.t() | atom()) :: pos_integer()
  def exit_code_for(%Error{code: code}), do: exit_code_for(code)

  def exit_code_for(code) when is_atom(code) do
    cond do
      code in [:not_found, :version_not_found] ->
        3

      code in [
        :missing_variable,
        :unknown_variable,
        :invalid_variable,
        :invalid_variable_schema,
        :template_parse_error,
        :template_render_error,
        :output_contract_error
      ] ->
        4

      code in [:conflict, :invalid_status_transition] ->
        5

      true ->
        1
    end
  end

  def exit_code_for(_), do: 1

  @doc """
  Emits a success payload.

  When `json?` is true, prints `{"ok": true, "data": data}` (pretty JSON).
  Otherwise invokes `human_fun` for human-friendly rendering.
  """
  @spec emit_success(boolean(), term(), (-> any())) :: :ok
  def emit_success(true, data, _human_fun) do
    Mix.shell().info(Jason.encode!(%{ok: true, data: data}, pretty: true))
  end

  def emit_success(false, _data, human_fun) when is_function(human_fun, 0) do
    human_fun.()
    :ok
  end

  @doc """
  Renders a domain `%Error{}` and halts with its mapped exit code.

  Never returns — always exits.
  """
  @spec fail_domain(boolean(), Error.t()) :: no_return()
  def fail_domain(json?, %Error{} = error) do
    code = error.code
    message = error.message || Atom.to_string(code)
    details = error.details

    if json? do
      Mix.shell().info(
        Jason.encode!(
          %{ok: false, error: %{code: code, message: message, details: sanitize(details)}},
          pretty: true
        )
      )
    else
      Mix.shell().error(message)
      maybe_print_details(details)
    end

    halt(exit_code_for(error))
  end

  @doc """
  Renders a CLI-level failure (bad arguments, missing/invalid input file) and
  halts with exit code 2. `code` is a machine-readable string for `--json`.

  Never returns — always exits.
  """
  @spec fail_cli(boolean(), String.t(), String.t()) :: no_return()
  def fail_cli(json?, code, message) when is_binary(code) and is_binary(message) do
    if json? do
      Mix.shell().info(
        Jason.encode!(%{ok: false, error: %{code: code, message: message}}, pretty: true)
      )
    else
      Mix.shell().error(message)
    end

    halt(@cli_exit_code)
  end

  @doc """
  Parses repeatable `--var KEY=VALUE` pairs into a string-valued map.

  Returns `{:ok, map}` or `{:error, offending_pair}` for the first malformed
  entry (missing `=` or empty key).
  """
  @spec parse_var_pairs([String.t()]) :: {:ok, map()} | {:error, String.t()}
  def parse_var_pairs(pairs) when is_list(pairs) do
    Enum.reduce_while(pairs, {:ok, %{}}, fn pair, {:ok, acc} ->
      case String.split(pair, "=", parts: 2) do
        [key, value] when key != "" ->
          {:cont, {:ok, Map.put(acc, key, value)}}

        _ ->
          {:halt, {:error, pair}}
      end
    end)
  end

  @doc """
  Reads and decodes a `--variables PATH` JSON file into a map.

  Returns `{:ok, map}` or `{:error, message}` for file-not-found, unreadable
  file, malformed JSON, or a JSON value that is not a top-level object.
  """
  @spec read_variables_file(String.t()) :: {:ok, map()} | {:error, String.t()}
  def read_variables_file(path) when is_binary(path) do
    case File.read(path) do
      {:ok, contents} ->
        decode_variables_json(path, contents)

      {:error, :enoent} ->
        {:error, "variables file not found: #{path}"}

      {:error, reason} ->
        {:error, "could not read variables file #{path}: #{:file.format_error(reason)}"}
    end
  end

  @doc """
  Reads and decodes a required JSON spec file into a map (used by
  `prompt_library.create`).

  Returns `{:ok, map}` or `{:error, message}`.
  """
  @spec read_json_object_file(String.t()) :: {:ok, map()} | {:error, String.t()}
  def read_json_object_file(path) when is_binary(path) do
    case File.read(path) do
      {:ok, contents} ->
        case Jason.decode(contents) do
          {:ok, map} when is_map(map) ->
            {:ok, map}

          {:ok, _other} ->
            {:error, "spec file #{path} must contain a JSON object"}

          {:error, %Jason.DecodeError{} = err} ->
            {:error, "invalid JSON in #{path}: #{Exception.message(err)}"}
        end

      {:error, :enoent} ->
        {:error, "spec file not found: #{path}"}

      {:error, reason} ->
        {:error, "could not read spec file #{path}: #{:file.format_error(reason)}"}
    end
  end

  @doc """
  Converts a `Prismatic.PromptLibrary.Definition` struct into a JSON-safe map of
  scalar fields (never touches unloaded associations).
  """
  @spec definition_to_map(struct()) :: map()
  def definition_to_map(definition) do
    %{
      id: field(definition, :id),
      slug: field(definition, :slug),
      name: field(definition, :name),
      description: field(definition, :description),
      category: field(definition, :category),
      tags: field(definition, :tags),
      status: field(definition, :status),
      visibility: field(definition, :visibility),
      owner_id: field(definition, :owner_id),
      tenant_id: field(definition, :tenant_id),
      default_version_id: field(definition, :default_version_id),
      inserted_at: iso(field(definition, :inserted_at)),
      updated_at: iso(field(definition, :updated_at))
    }
  end

  @doc """
  Converts a `Prismatic.PromptLibrary.Version` struct into a JSON-safe map.
  """
  @spec version_to_map(struct()) :: map()
  def version_to_map(version) do
    %{
      id: field(version, :id),
      prompt_definition_id: field(version, :prompt_definition_id),
      version: field(version, :version),
      schema_version: field(version, :schema_version),
      system_template: field(version, :system_template),
      developer_template: field(version, :developer_template),
      user_template: field(version, :user_template),
      assistant_prefill_template: field(version, :assistant_prefill_template),
      variable_schema: field(version, :variable_schema),
      defaults: field(version, :defaults),
      execution_defaults: field(version, :execution_defaults),
      output_contract: field(version, :output_contract),
      examples: field(version, :examples),
      changelog: field(version, :changelog),
      content_hash: field(version, :content_hash),
      state: field(version, :state),
      published_at: iso(field(version, :published_at)),
      published_by: field(version, :published_by),
      inserted_at: iso(field(version, :inserted_at))
    }
  end

  @doc "Converts rendered messages `[%{role:, content:}]` into JSON-safe maps."
  @spec messages_to_maps([map()]) :: [map()]
  def messages_to_maps(messages) when is_list(messages) do
    Enum.map(messages, fn msg ->
      %{role: Map.get(msg, :role), content: Map.get(msg, :content)}
    end)
  end

  # --- private ---

  # `halt/1` is factored out so it can conceptually be swapped; it uses the same
  # `exit({:shutdown, code})` idiom as `mix prompt.run`, catchable in tests.
  defp halt(code) when is_integer(code) and code > 0 do
    exit({:shutdown, code})
  end

  defp decode_variables_json(path, contents) do
    case Jason.decode(contents) do
      {:ok, map} when is_map(map) ->
        {:ok, map}

      {:ok, _other} ->
        {:error, "variables file #{path} must contain a JSON object"}

      {:error, %Jason.DecodeError{} = err} ->
        {:error, "invalid JSON in variables file #{path}: #{Exception.message(err)}"}
    end
  end

  defp maybe_print_details(nil), do: :ok
  defp maybe_print_details(details) when details == %{}, do: :ok

  defp maybe_print_details(details) when is_map(details) do
    Mix.shell().error("details: #{inspect(details)}")
  end

  defp maybe_print_details(_), do: :ok

  # Ensures `details` is JSON-encodable-ish; leaves plain maps untouched and
  # inspects anything unexpected.
  defp sanitize(nil), do: nil
  defp sanitize(details) when is_map(details), do: details
  defp sanitize(other), do: inspect(other)

  defp field(struct, key) when is_map(struct), do: Map.get(struct, key)

  defp iso(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp iso(%NaiveDateTime{} = dt), do: NaiveDateTime.to_iso8601(dt)
  defp iso(nil), do: nil
  defp iso(other), do: other
end
