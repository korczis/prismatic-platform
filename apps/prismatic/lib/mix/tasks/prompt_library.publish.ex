defmodule Mix.Tasks.PromptLibrary.Publish do
  @shortdoc "Publishes a Prompt Library version as the definition default"

  @moduledoc """
  Publishes a draft version of a canonical Prompt Library definition, making it
  the definition's default.

  ## Usage

      mix prompt_library.publish osint-company-profile 2.1.0
      mix prompt_library.publish osint-company-profile 2.1.0 --json

  ## Arguments

    * `SLUG_OR_ID` (required) — the definition slug or binary id
    * `VERSION` (required)    — the version ref to publish

  ## Flags

    * `--json` — machine-readable output

  Calls `Prismatic.PromptLibrary.publish/3`.
  """

  use Mix.Task

  alias Prismatic.PromptLibrary.CLI.Support

  @requirements ["app.start"]

  @actor_context %{source: "cli", task: "prompt_library.publish"}

  @switches [json: :boolean]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(argv) do
    {opts, args, _invalid} = OptionParser.parse(argv, switches: @switches)
    json? = Keyword.get(opts, :json, false)

    case args do
      [ref, version_ref | _] ->
        publish(ref, version_ref, json?)

      _ ->
        Support.fail_cli(
          json?,
          "invalid_arguments",
          "usage: mix prompt_library.publish SLUG_OR_ID VERSION [--json]"
        )
    end
  end

  defp publish(ref, version_ref, json?) do
    case Support.library().publish(ref, version_ref, @actor_context) do
      {:ok, definition} ->
        Support.emit_success(json?, %{definition: Support.definition_to_map(definition)}, fn ->
          Mix.shell().info("Published #{inspect(ref)} version #{inspect(version_ref)}")
          Mix.shell().info("  default_version_id: #{Map.get(definition, :default_version_id)}")
          Mix.shell().info("  status:             #{Map.get(definition, :status)}")
        end)

      {:error, error} ->
        Support.fail_domain(json?, error)
    end
  end
end
