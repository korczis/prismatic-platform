defmodule Mix.Tasks.Storage.Import do
  @moduledoc """
  Mix task for importing data into Prismatic storage adapters.

  Provides command-line interface for data import operations across all
  registered storage adapters (ETS, Ecto, Meilisearch, KuzuDB).

  ## Usage

      # Import from a file
      mix storage.import --adapter cache --format json --input backup.json

      # Import with validation only (dry run)
      mix storage.import --adapter cache --format json --input data.json --validate-only

      # Import from stdin
      cat backup.json | mix storage.import --adapter cache --format json

      # Import with error handling
      mix storage.import --adapter database --format jsonl --input users.jsonl --on-error continue

  ## Options

    * `--adapter` or `-a` - Target adapter for import (required)
    * `--format` or `-f` - Import format (json, jsonl, csv, erlang_term, cypher)
    * `--input` or `-i` - Input file (reads from stdin if not specified)
    * `--validate-only` - Validate without importing
    * `--on-error` - Error handling: stop, continue, rollback (default: stop)
    * `--batch-size` - Records per batch (default: 1000)
    * `--upsert` - Update existing records (default: true)
    * `--quiet` or `-q` - Suppress output messages

  ## Supported Formats

  | Adapter | Formats |
  |---------|---------|
  | ETS | json, jsonl, csv, erlang_term |
  | Ecto | json, jsonl, csv, sql |
  | Meilisearch | json, jsonl |
  | KuzuDB | json, cypher, csv |

  ## Examples

      # Import JSON into ETS cache
      mix storage.import -a cache -f json -i cache_backup.json

      # Validate import data first
      mix storage.import -a database -f jsonl -i users.jsonl --validate-only

      # Import with continue on error
      mix storage.import -a cache -f json -i data.json --on-error continue

      # Import from stdin (useful for piping)
      cat users.jsonl | mix storage.import -a cache -f jsonl

  """

  use Mix.Task

  @shortdoc "Import data into storage adapters"

  @switches [
    adapter: :string,
    format: :string,
    input: :string,
    validate_only: :boolean,
    on_error: :string,
    batch_size: :integer,
    upsert: :boolean,
    quiet: :boolean
  ]

  @aliases [
    a: :adapter,
    f: :format,
    i: :input,
    q: :quiet
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    # Start required applications
    {:ok, _} = Application.ensure_all_started(:prismatic_storage)

    adapter_name = Keyword.get(opts, :adapter)
    format = parse_format(Keyword.get(opts, :format, "json"))
    input = Keyword.get(opts, :input)
    quiet = Keyword.get(opts, :quiet, false)
    validate_only = Keyword.get(opts, :validate_only, false)

    unless adapter_name do
      Mix.shell().error("Error: --adapter is required")
      print_usage()
      exit({:shutdown, 1})
    end

    adapter = safe_string_to_atom(adapter_name, [:ets, :ecto, :meilisearch, :kuzudb, :redis])

    import_opts = [
      batch_size: Keyword.get(opts, :batch_size, 1000),
      upsert: Keyword.get(opts, :upsert, true),
      on_error: parse_on_error(Keyword.get(opts, :on_error, "stop"))
    ]

    data = read_input(input, quiet)

    if validate_only do
      validate_import(adapter, data, format, quiet)
    else
      perform_import(adapter, data, format, import_opts, quiet)
    end
  end

  defp read_input(nil, quiet) do
    unless quiet, do: Mix.shell().info("Reading from stdin...")

    IO.read(:stdio, :eof)
  end

  defp read_input(path, quiet) do
    unless File.exists?(path) do
      Mix.shell().error("Error: File not found: #{path}")
      exit({:shutdown, 1})
    end

    unless quiet, do: Mix.shell().info("Reading from: #{path}")

    File.read!(path)
  end

  defp validate_import(adapter_name, data, format, quiet) do
    unless quiet, do: Mix.shell().info("Validating import data...")

    case PrismaticStorage.validate_import(adapter_name, data, format) do
      :ok ->
        unless quiet do
          Mix.shell().info("")
          Mix.shell().info("Validation successful!")
          Mix.shell().info("Data is ready for import.")
        end

      {:error, errors} when is_list(errors) ->
        Mix.shell().error("Validation failed with #{length(errors)} error(s):")

        Enum.each(errors, fn {line, reason} ->
          Mix.shell().error("  Line #{line}: #{inspect(reason)}")
        end)

        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Validation failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp perform_import(adapter_name, data, format, opts, quiet) do
    unless quiet do
      Mix.shell().info("Importing into #{adapter_name}...")
      Mix.shell().info("  Format: #{format}")
      Mix.shell().info("  Size: #{format_size(byte_size(data))}")
    end

    start_time = System.monotonic_time(:millisecond)

    case PrismaticStorage.import_data(adapter_name, data, format, opts) do
      {:ok, count} ->
        duration = System.monotonic_time(:millisecond) - start_time

        unless quiet do
          Mix.shell().info("")
          Mix.shell().info("Import completed successfully!")
          Mix.shell().info("  Records imported: #{count}")
          Mix.shell().info("  Duration: #{format_duration(duration)}")
          Mix.shell().info("  Rate: #{format_rate(count, duration)}")
        end

      {:error, :adapter_not_found} ->
        Mix.shell().error("Error: Adapter '#{adapter_name}' not found")
        Mix.shell().info("Available adapters: #{inspect(list_adapters())}")
        exit({:shutdown, 1})

      {:error, :export_not_supported} ->
        Mix.shell().error("Error: Adapter '#{adapter_name}' does not support import")
        exit({:shutdown, 1})

      {:error, {:unsupported_format, fmt, supported}} ->
        Mix.shell().error("Error: Format '#{fmt}' not supported by #{adapter_name}")
        Mix.shell().info("Supported formats: #{inspect(supported)}")
        exit({:shutdown, 1})

      {:error, {:parse_error, reason}} ->
        Mix.shell().error("Error parsing import data: #{inspect(reason)}")
        exit({:shutdown, 1})

      {:error, {:partial_import, imported, reason}} ->
        Mix.shell().error("Partial import: #{imported} records imported before error")
        Mix.shell().error("Error: #{inspect(reason)}")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Error importing into #{adapter_name}: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp parse_format("json"), do: :json
  defp parse_format("jsonl"), do: :jsonl
  defp parse_format("csv"), do: :csv
  defp parse_format("erlang_term"), do: :erlang_term
  defp parse_format("erlang"), do: :erlang_term
  defp parse_format("cypher"), do: :cypher
  defp parse_format("sql"), do: :sql

  defp parse_format(other) do
    safe_string_to_atom(other, [:csv, :xml, :yaml, :tsv, :ndjson])
  end

  defp parse_on_error("stop"), do: :stop
  defp parse_on_error("continue"), do: :continue
  defp parse_on_error("rollback"), do: :rollback
  defp parse_on_error(_), do: :stop

  defp list_adapters do
    PrismaticStorage.list_adapter_names()
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)} KB"

  defp format_size(bytes) when bytes < 1024 * 1024 * 1024,
    do: "#{Float.round(bytes / (1024 * 1024), 1)} MB"

  defp format_size(bytes), do: "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}m"

  defp format_rate(count, duration_ms) when duration_ms > 0 do
    rate = count / (duration_ms / 1000)
    "#{Float.round(rate, 0)} records/sec"
  end

  defp format_rate(_count, _duration), do: "N/A"

  defp print_usage do
    Mix.shell().info(@moduledoc)
  end

  # Safe string to atom conversion with allowlist to prevent atom table exhaustion
  defp safe_string_to_atom(string, allowed_atoms) when is_binary(string) do
    # First try existing atom to prevent atom table growth
    try do
      atom = String.to_existing_atom(string)

      if atom in allowed_atoms do
        atom
      else
        raise ArgumentError, "Invalid atom: #{string}. Allowed: #{inspect(allowed_atoms)}"
      end
    rescue
      ArgumentError ->
        # Atom doesn't exist, check if it's in our allowed list by string comparison
        allowed_strings = Enum.map(allowed_atoms, &Atom.to_string/1)

        if string in allowed_strings do
          String.to_atom(string)
        else
          raise ArgumentError, "Invalid atom: #{string}. Allowed: #{inspect(allowed_atoms)}"
        end
    end
  end

  defp safe_string_to_atom(atom, allowed_atoms) when is_atom(atom) do
    if atom in allowed_atoms do
      atom
    else
      raise ArgumentError, "Invalid atom: #{atom}. Allowed: #{inspect(allowed_atoms)}"
    end
  end
end
