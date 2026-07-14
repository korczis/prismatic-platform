defmodule Prismatic.PromptLibrary.Renderer do
  @moduledoc """
  Safe template renderer for canonical Prompt Library versions (Phase 2).

  Takes a `Prismatic.PromptLibrary.Version` plus a map of supplied variables,
  validates/coerces the variables via `Prismatic.PromptLibrary.VariableValidator`,
  then renders each present template field into an ordered list of role/content
  messages:

      [
        %{role: :system, content: "..."},     # only if system_template present
        %{role: :developer, content: "..."},   # only if developer_template present
        %{role: :user, content: "..."},        # always (user_template is required)
        %{role: :assistant, content: "..."}    # only if assistant_prefill_template present
      ]

  Roles always appear in that fixed order; a role is omitted only when its
  template field is `nil`/absent. A present template field is **never** silently
  dropped.

  ## Template syntax

  Only `{{identifier}}` substitution is supported, where `identifier` matches
  `[a-zA-Z_][a-zA-Z0-9_]*` (surrounding whitespace inside the braces is allowed
  and trimmed). The resolved value is converted to string form (`to_string/1`
  for scalars; `Jason.encode!/1` for `list`/`map`/`json` values so a map renders
  as JSON, not Elixir inspect syntax).

  Rejected as `:template_parse_error`:

    * unbalanced braces (an opening `{{` with no closing `}}`);
    * anything inside `{{ }}` that is not a bare identifier (code, function
      calls, `<%`/`%>`, pipes, ...) — nothing is ever evaluated;
    * a reference to a variable name that is not declared in the version's
      `variable_schema`;
    * a template field exceeding #{100_000} bytes (a cheap DoS guard).

  This module never evaluates author-supplied template text as code and never
  raises for a recoverable condition: failures return
  `{:error, %Prismatic.PromptLibrary.Error{}}` whose `path` identifies the
  failing template field (e.g. `[:system_template]`).
  """

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.VariableValidator
  alias Prismatic.PromptLibrary.Version

  @max_template_bytes 100_000

  # Resource limit (mission §16.3): bounds the total rendered output across all
  # roles, independent of the per-template cap above (a template near the cap
  # on every one of the 4 roles could otherwise sum to an unbounded prompt).
  @max_rendered_bytes 500_000

  # {role atom in output, Version struct field}, in canonical output order.
  @template_fields [
    {:system, :system_template},
    {:developer, :developer_template},
    {:user, :user_template},
    {:assistant, :assistant_prefill_template}
  ]

  @identifier_regex ~r/\A[a-zA-Z_][a-zA-Z0-9_]*\z/

  @doc """
  Validates `variables` and renders `version` into an ordered list of
  role/content messages.

  ## Options

    * `:permissive` — passed through to
      `Prismatic.PromptLibrary.VariableValidator.validate/3`.
  """
  @spec render(Version.t(), map(), keyword()) ::
          {:ok, [%{role: atom(), content: String.t()}]} | {:error, Error.t()}
  def render(version, variables, opts \\ [])

  def render(%Version{} = version, variables, opts) when is_map(variables) do
    schema = version.variable_schema || %{}

    with {:ok, resolved} <- VariableValidator.validate(schema, variables, opts) do
      keys = MapSet.new(Map.keys(schema))
      render_fields(version, resolved, keys)
    end
  end

  def render(%Version{}, _variables, _opts) do
    {:error, Error.new(:template_render_error, "variables must be a map")}
  end

  def render(_version, _variables, _opts) do
    {:error, Error.new(:template_render_error, "expected a %Prismatic.PromptLibrary.Version{}")}
  end

  # --- rendering ---

  defp render_fields(version, resolved, keys) do
    result =
      Enum.reduce_while(@template_fields, {:ok, []}, fn {role, field}, {:ok, acc} ->
        case Map.get(version, field) do
          nil ->
            {:cont, {:ok, acc}}

          template ->
            case render_template(template, resolved, keys, field) do
              {:ok, content} -> {:cont, {:ok, [%{role: role, content: content} | acc]}}
              {:error, _} = err -> {:halt, err}
            end
        end
      end)

    case result do
      {:ok, messages} -> check_total_size(Enum.reverse(messages))
      err -> err
    end
  end

  defp check_total_size(messages) do
    total = Enum.reduce(messages, 0, fn %{content: content}, acc -> acc + byte_size(content) end)

    if total > @max_rendered_bytes do
      {:error,
       Error.new(
         :template_parse_error,
         "rendered prompt totals #{total} bytes, exceeding the maximum of #{@max_rendered_bytes}",
         details: %{max_bytes: @max_rendered_bytes, actual: total}
       )}
    else
      {:ok, messages}
    end
  end

  defp render_template(template, _resolved, _keys, field)
       when byte_size(template) > @max_template_bytes do
    {:error,
     Error.new(
       :template_parse_error,
       "template exceeds the maximum size of #{@max_template_bytes} bytes",
       path: [field],
       details: %{max_bytes: @max_template_bytes}
     )}
  end

  defp render_template(template, resolved, keys, field) when is_binary(template) do
    scan(template, resolved, keys, field, [])
  end

  defp render_template(_template, _resolved, _keys, field) do
    {:error, Error.new(:template_parse_error, "template field must be a string", path: [field])}
  end

  defp scan(<<>>, _resolved, _keys, _field, acc), do: {:ok, IO.iodata_to_binary(acc)}

  defp scan(<<"{{", rest::binary>>, resolved, keys, field, acc) do
    case split_on_close(rest) do
      {:ok, inner, after_close} ->
        case substitute(inner, resolved, keys, field) do
          {:ok, str} -> scan(after_close, resolved, keys, field, [acc, str])
          {:error, _} = err -> err
        end

      :error ->
        {:error,
         Error.new(:template_parse_error, "unbalanced '{{' with no matching '}}'", path: [field])}
    end
  end

  defp scan(<<c::utf8, rest::binary>>, resolved, keys, field, acc) do
    scan(rest, resolved, keys, field, [acc, <<c::utf8>>])
  end

  defp split_on_close(binary) do
    case :binary.split(binary, "}}") do
      [inner, rest] -> {:ok, inner, rest}
      [_no_close] -> :error
    end
  end

  defp substitute(inner, resolved, keys, field) do
    name = String.trim(inner)

    cond do
      not Regex.match?(@identifier_regex, name) ->
        {:error,
         Error.new(
           :template_parse_error,
           "invalid template expression; only {{identifier}} substitution is allowed",
           path: [field]
         )}

      not MapSet.member?(keys, name) ->
        {:error,
         Error.new(
           :template_parse_error,
           "template references undefined variable #{inspect(name)}",
           path: [field],
           details: %{variable: name}
         )}

      true ->
        {:ok, stringify(Map.get(resolved, name))}
    end
  end

  defp stringify(nil), do: ""
  defp stringify(v) when is_binary(v), do: v
  defp stringify(%Decimal{} = d), do: Decimal.to_string(d)
  defp stringify(%Date{} = d), do: Date.to_iso8601(d)
  defp stringify(%DateTime{} = d), do: DateTime.to_iso8601(d)
  defp stringify(v) when is_map(v) or is_list(v), do: Jason.encode!(v)
  defp stringify(v), do: to_string(v)
end
