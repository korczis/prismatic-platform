defmodule Mix.Tasks.PromptLibrary.Render do
  @shortdoc "Renders a Prompt Library version with variables"

  @moduledoc """
  Renders a canonical Prompt Library version into its message list, substituting
  variables.

  ## Usage

      mix prompt_library.render osint-company-profile --var company="Acme s.r.o." --var ico=12345678
      mix prompt_library.render osint-company-profile --variables ./vars.json
      mix prompt_library.render osint-company-profile --version 2.1.0 --json

  ## Arguments

    * `SLUG_OR_ID` (required) — the definition slug or binary id

  ## Flags

    * `--variables PATH` — JSON file (a top-level object) of variable values
    * `--var KEY=VALUE`  — a single string variable (repeatable); overrides file values
    * `--version VERSION`— render this version instead of the default
    * `--json`           — machine-readable output

  On a variable-validation error the per-variable problems carried in
  `Error.details.errors` are printed individually (not just the top-level
  message). Rendered content is printed as-is and is NOT treated as secret, but
  no credentials are ever emitted by this task.
  """

  use Mix.Task

  alias Prismatic.PromptLibrary.CLI.Support

  @requirements ["app.start"]

  @switches [
    variables: :string,
    var: :keep,
    version: :string,
    json: :boolean
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(argv) do
    {opts, args, _invalid} = OptionParser.parse(argv, switches: @switches)
    json? = Keyword.get(opts, :json, false)

    ref =
      case args do
        [ref | _] ->
          ref

        [] ->
          Support.fail_cli(
            json?,
            "invalid_arguments",
            "usage: mix prompt_library.render SLUG_OR_ID [--var K=V] [--variables PATH] [--json]"
          )
      end

    variables = build_variables(opts, json?)
    render_opts = build_render_opts(opts)

    case Support.library().render(ref, variables, render_opts) do
      {:ok, messages} ->
        Support.emit_success(json?, %{messages: Support.messages_to_maps(messages)}, fn ->
          print_messages(messages)
        end)

      {:error, error} ->
        fail_render(json?, error)
    end
  end

  # Combine --variables (file) as the base, then overlay --var KEY=VALUE pairs.
  defp build_variables(opts, json?) do
    file_vars =
      case Keyword.get(opts, :variables) do
        nil ->
          %{}

        path ->
          case Support.read_variables_file(path) do
            {:ok, map} -> map
            {:error, message} -> Support.fail_cli(json?, "invalid_variables_file", message)
          end
      end

    cli_vars =
      case Support.parse_var_pairs(Keyword.get_values(opts, :var)) do
        {:ok, map} ->
          map

        {:error, bad} ->
          Support.fail_cli(
            json?,
            "invalid_var",
            "malformed --var #{inspect(bad)}; expected KEY=VALUE"
          )
      end

    Map.merge(file_vars, cli_vars)
  end

  defp build_render_opts(opts) do
    case Keyword.get(opts, :version) do
      nil -> []
      version -> [version: version]
    end
  end

  # Variable-validation errors carry a per-variable `details.errors` list; render
  # those individually before halting.
  defp fail_render(json?, %{details: %{errors: errors}} = error)
       when is_list(errors) and not json? do
    Mix.shell().error(error.message || "variable validation failed")

    Enum.each(errors, fn entry -> Mix.shell().error("  - #{format_var_error(entry)}") end)

    exit({:shutdown, Support.exit_code_for(error)})
  end

  defp fail_render(json?, error), do: Support.fail_domain(json?, error)

  defp format_var_error(entry) when is_map(entry) do
    name = Map.get(entry, :name) || Map.get(entry, "name")
    message = Map.get(entry, :message) || Map.get(entry, "message") || inspect(entry)

    if name, do: "#{name}: #{message}", else: message
  end

  defp format_var_error(entry) when is_binary(entry), do: entry
  defp format_var_error(entry), do: inspect(entry)

  defp print_messages(messages) do
    Enum.each(messages, fn msg ->
      role = Map.get(msg, :role)
      content = Map.get(msg, :content)
      Mix.shell().info("[#{role}]")
      Mix.shell().info(to_string(content))
      Mix.shell().info("")
    end)
  end
end
