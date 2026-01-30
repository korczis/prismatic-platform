defmodule Mix.Tasks.Sparkline.Contracts.Validate do
  @moduledoc """
  Mix task to validate all SPARKLINE API contracts.

  This task loads all JSON Schema contract files and validates their structure,
  checks invariant definitions, and verifies contract consistency.

  ## Usage

      mix sparkline.contracts.validate
      mix sparkline.contracts.validate --verbose
      mix sparkline.contracts.validate --contract billing

  ## Options

  - `--verbose` - Show detailed validation output
  - `--contract NAME` - Validate only the specified contract
  - `--invariants` - List all invariants across contracts
  - `--summary` - Show summary only

  ## Compliance

  Part of the Contract Lock Framework.
  NO MERCY/NO DOUBTS Doctrine enforcement.
  """
  use Mix.Task

  @shortdoc "Validate SPARKLINE API contracts"

  @schema_dir "priv/schemas/v1"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          verbose: :boolean,
          contract: :string,
          invariants: :boolean,
          summary: :boolean
        ]
      )

    verbose = Keyword.get(opts, :verbose, false)
    contract_filter = Keyword.get(opts, :contract)
    show_invariants = Keyword.get(opts, :invariants, false)
    summary_only = Keyword.get(opts, :summary, false)

    Mix.shell().info(
      "\n#{IO.ANSI.cyan()}SPARKLINE Contract Lock Framework - Validator#{IO.ANSI.reset()}"
    )

    Mix.shell().info("=" |> String.duplicate(60))

    # Find schema directory
    schema_path = find_schema_path()

    unless schema_path do
      Mix.shell().error("Schema directory not found!")
      exit({:shutdown, 1})
    end

    Mix.shell().info("Schema directory: #{schema_path}\n")

    # Load and validate schemas
    schemas = load_schemas(schema_path, contract_filter)

    if Enum.empty?(schemas) do
      Mix.shell().error("No schemas found to validate")
      exit({:shutdown, 1})
    end

    # Validate each schema
    results =
      Enum.map(schemas, fn {name, schema} ->
        validate_schema(name, schema, verbose)
      end)

    # Show invariants if requested
    if show_invariants do
      show_all_invariants(schemas)
    end

    # Summary
    valid_count = Enum.count(results, fn {_, status, _} -> status == :valid end)
    total_count = length(results)
    total_invariants = count_invariants(schemas)

    Mix.shell().info(("\n" <> "=") |> String.duplicate(60))
    Mix.shell().info("#{IO.ANSI.cyan()}Validation Summary#{IO.ANSI.reset()}")
    Mix.shell().info("=" |> String.duplicate(60))

    Mix.shell().info("Contracts validated: #{valid_count}/#{total_count}")
    Mix.shell().info("Total invariants: #{total_invariants}")

    # Show per-contract summary
    unless summary_only do
      Mix.shell().info("\nPer-Contract Status:")

      Enum.each(results, fn {name, status, details} ->
        status_icon =
          if status == :valid,
            do: "#{IO.ANSI.green()}[OK]#{IO.ANSI.reset()}",
            else: "#{IO.ANSI.red()}[FAIL]#{IO.ANSI.reset()}"

        Mix.shell().info("  #{status_icon} #{name}: #{details}")
      end)
    end

    # Exit with error if any validation failed
    if valid_count < total_count do
      Mix.shell().error("\nContract validation FAILED!")
      exit({:shutdown, 1})
    else
      Mix.shell().info("\n#{IO.ANSI.green()}All contracts valid!#{IO.ANSI.reset()}")
    end
  end

  defp find_schema_path do
    # Try multiple paths
    paths = [
      Path.join([File.cwd!(), "apps", "sparkline", @schema_dir]),
      Path.join([File.cwd!(), @schema_dir]),
      Path.expand(@schema_dir)
    ]

    Enum.find(paths, &File.dir?/1)
  end

  defp load_schemas(schema_path, contract_filter) do
    schema_path
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, ".schema.json"))
    |> Enum.map(fn file ->
      name = String.replace(file, ".schema.json", "")
      path = Path.join(schema_path, file)

      case File.read(path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, schema} -> {name, schema}
            {:error, _} -> nil
          end

        {:error, _} ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.filter(fn {name, _} ->
      if contract_filter, do: name == contract_filter, else: true
    end)
  end

  defp validate_schema(name, schema, verbose) do
    errors = []

    # Check required schema fields
    required_fields = ["$schema", "$id", "title", "version"]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(schema, field)
      end)

    errors =
      if Enum.empty?(missing_fields) do
        errors
      else
        errors ++ ["Missing required fields: #{Enum.join(missing_fields, ", ")}"]
      end

    # Check invariants structure
    invariants = Map.get(schema, "invariants", [])

    invariant_errors =
      Enum.flat_map(invariants, fn inv ->
        cond do
          not Map.has_key?(inv, "id") ->
            ["Invariant missing 'id'"]

          not Map.has_key?(inv, "level") ->
            ["Invariant #{inv["id"]} missing 'level'"]

          not Map.has_key?(inv, "description") ->
            ["Invariant #{inv["id"]} missing 'description'"]

          inv["level"] not in ["HARD", "SOFT", "METADATA"] ->
            ["Invariant #{inv["id"]} has invalid level"]

          true ->
            []
        end
      end)

    errors = errors ++ invariant_errors

    # Check $defs structure
    defs = Map.get(schema, "$defs", %{})

    def_errors =
      Enum.flat_map(defs, fn {def_name, def_schema} ->
        cond do
          not is_map(def_schema) ->
            ["Definition #{def_name} is not a valid object"]

          not Map.has_key?(def_schema, "type") and not Map.has_key?(def_schema, "$ref") ->
            ["Definition #{def_name} missing 'type'"]

          true ->
            []
        end
      end)

    errors = errors ++ def_errors

    # Check endpoints structure
    endpoints = Map.get(schema, "endpoints", %{})

    endpoint_errors =
      Enum.flat_map(endpoints, fn {endpoint_name, endpoint_def} ->
        cond do
          not is_map(endpoint_def) ->
            ["Endpoint #{endpoint_name} is not a valid object"]

          not Map.has_key?(endpoint_def, "response") ->
            ["Endpoint #{endpoint_name} missing 'response'"]

          true ->
            []
        end
      end)

    errors = errors ++ endpoint_errors

    # Determine status and details
    if Enum.empty?(errors) do
      version = Map.get(schema, "version", "unknown")
      invariant_count = length(invariants)
      endpoint_count = map_size(endpoints)

      details = "v#{version}, #{invariant_count} invariants, #{endpoint_count} endpoints"

      if verbose do
        Mix.shell().info("\n#{IO.ANSI.cyan()}Contract: #{name}#{IO.ANSI.reset()}")
        Mix.shell().info("  Title: #{schema["title"]}")
        Mix.shell().info("  Version: #{version}")
        Mix.shell().info("  Frozen: #{schema["frozen_date"] || "N/A"}")
        Mix.shell().info("  Invariants: #{invariant_count}")
        Mix.shell().info("  Endpoints: #{endpoint_count}")
        Mix.shell().info("  Definitions: #{map_size(defs)}")
      end

      {name, :valid, details}
    else
      if verbose do
        Mix.shell().error("\n#{IO.ANSI.red()}Contract: #{name} - INVALID#{IO.ANSI.reset()}")

        Enum.each(errors, fn error ->
          Mix.shell().error("  - #{error}")
        end)
      end

      {name, :invalid, "#{length(errors)} errors"}
    end
  end

  defp count_invariants(schemas) do
    Enum.reduce(schemas, 0, fn {_name, schema}, acc ->
      acc + length(Map.get(schema, "invariants", []))
    end)
  end

  defp show_all_invariants(schemas) do
    Mix.shell().info("\n#{IO.ANSI.cyan()}All Contract Invariants#{IO.ANSI.reset()}")
    Mix.shell().info("-" |> String.duplicate(60))

    Enum.each(schemas, fn {name, schema} ->
      invariants = Map.get(schema, "invariants", [])

      unless Enum.empty?(invariants) do
        Mix.shell().info("\n#{IO.ANSI.yellow()}#{String.upcase(name)}#{IO.ANSI.reset()}")

        Enum.each(invariants, fn inv ->
          level_color =
            case inv["level"] do
              "HARD" -> IO.ANSI.red()
              "SOFT" -> IO.ANSI.yellow()
              _ -> IO.ANSI.white()
            end

          Mix.shell().info(
            "  #{inv["id"]} [#{level_color}#{inv["level"]}#{IO.ANSI.reset()}]: #{inv["description"]}"
          )
        end)
      end
    end)
  end
end
