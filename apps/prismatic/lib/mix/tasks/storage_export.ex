defmodule Mix.Tasks.Storage.Export do
  @moduledoc """
  Mix task for exporting data from Prismatic storage adapters.

  Provides command-line interface for data export operations across all
  registered storage adapters (ETS, Ecto, Meilisearch, KuzuDB).

  ## Usage

      # Export from a specific adapter
      mix storage.export --adapter cache --format json --output backup.json

      # Export from all adapters
      mix storage.export --all --format json --output backups/

      # Export with filtering
      mix storage.export --adapter cache --format jsonl --prefix "user:"

      # Create compressed archive
      mix storage.export --all --archive --output backup.json.gz

  ## Options

    * `--adapter` or `-a` - Specific adapter to export from
    * `--all` - Export from all registered adapters
    * `--format` or `-f` - Export format (json, jsonl, csv, erlang_term, cypher)
    * `--output` or `-o` - Output file or directory
    * `--prefix` - Filter keys by prefix
    * `--pretty` - Pretty-print JSON output
    * `--archive` - Create combined archive
    * `--compress` - Apply gzip compression
    * `--batch-size` - Records per batch (default: 1000)
    * `--quiet` or `-q` - Suppress output messages

  ## Supported Formats

  | Adapter | Formats |
  |---------|---------|
  | ETS | json, jsonl, csv, erlang_term |
  | Ecto | json, jsonl, csv, sql |
  | Meilisearch | json, jsonl |
  | KuzuDB | json, cypher, csv |

  ## Examples

      # Export ETS cache to JSON
      mix storage.export -a cache -f json -o cache_backup.json

      # Export all adapters with pretty printing
      mix storage.export --all -f json --pretty -o exports/

      # Create compressed archive of all data
      mix storage.export --all --archive --compress -o full_backup.json.gz

      # Export users only from database
      mix storage.export -a database -f jsonl --prefix "user:" -o users.jsonl

  """

  use Mix.Task

  @shortdoc "Export data from storage adapters"

  @switches [
    adapter: :string,
    all: :boolean,
    format: :string,
    output: :string,
    prefix: :string,
    pretty: :boolean,
    archive: :boolean,
    compress: :boolean,
    batch_size: :integer,
    quiet: :boolean
  ]

  @aliases [
    a: :adapter,
    f: :format,
    o: :output,
    q: :quiet
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    # Start required applications safely
    case Application.ensure_all_started(:logger) do
      {:ok, _} -> :ok
      # Already started
      {:error, _} -> :ok
    end

    format = parse_format(Keyword.get(opts, :format, "json"))
    output = Keyword.get(opts, :output)
    quiet = Keyword.get(opts, :quiet, false)

    export_opts = [
      pretty: Keyword.get(opts, :pretty, false),
      batch_size: Keyword.get(opts, :batch_size, 1000),
      filter: build_filter(Keyword.get(opts, :prefix))
    ]

    cond do
      Keyword.get(opts, :archive, false) ->
        export_archive(format, output, export_opts, opts, quiet)

      Keyword.get(opts, :all, false) ->
        export_all_adapters(format, output, export_opts, quiet)

      adapter = Keyword.get(opts, :adapter) ->
        export_single_adapter(
          safe_string_to_atom(adapter, [:ets, :ecto, :meilisearch, :kuzudb, :redis]),
          format,
          output,
          export_opts,
          quiet
        )

      true ->
        print_usage()
    end
  end

  defp export_single_adapter(adapter_name, format, output, opts, quiet) do
    unless quiet, do: Mix.shell().info("Exporting from #{adapter_name} as #{format}...")

    case PrismaticStorage.export(adapter_name, format, opts) do
      {:ok, data} ->
        write_output(data, output, quiet)
        metadata = get_metadata(adapter_name, data, format)
        unless quiet, do: print_success(adapter_name, metadata)

      {:error, :adapter_not_found} ->
        Mix.shell().error("Error: Adapter '#{adapter_name}' not found")
        Mix.shell().info("Available adapters: #{inspect(list_adapters())}")
        exit({:shutdown, 1})

      {:error, :export_not_supported} ->
        Mix.shell().error("Error: Adapter '#{adapter_name}' does not support export")
        exit({:shutdown, 1})

      {:error, {:unsupported_format, fmt, supported}} ->
        Mix.shell().error("Error: Format '#{fmt}' not supported by #{adapter_name}")
        Mix.shell().info("Supported formats: #{inspect(supported)}")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Error exporting from #{adapter_name}: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp export_all_adapters(format, output_dir, opts, quiet) do
    adapters = list_adapters()

    if Enum.empty?(adapters) do
      Mix.shell().error("No storage adapters registered")
      exit({:shutdown, 1})
    end

    unless quiet, do: Mix.shell().info("Exporting from #{length(adapters)} adapters...")

    # Create output directory if specified
    if output_dir do
      File.mkdir_p!(output_dir)
    end

    results =
      Enum.map(adapters, fn adapter_name ->
        case PrismaticStorage.export(adapter_name, format, opts) do
          {:ok, data} ->
            output_file =
              if output_dir do
                Path.join(output_dir, "#{adapter_name}.#{format_extension(format)}")
              else
                nil
              end

            write_output(data, output_file, quiet)
            {:ok, adapter_name, byte_size(data)}

          {:error, reason} ->
            {:error, adapter_name, reason}
        end
      end)

    {successes, failures} = Enum.split_with(results, fn {status, _, _} -> status == :ok end)

    unless quiet do
      Mix.shell().info("")
      Mix.shell().info("Export completed:")
      Mix.shell().info("  Success: #{length(successes)}")
      Mix.shell().info("  Failed: #{length(failures)}")

      if not Enum.empty?(failures) do
        Mix.shell().info("\nFailed exports:")

        Enum.each(failures, fn {:error, name, reason} ->
          Mix.shell().info("  - #{name}: #{inspect(reason)}")
        end)
      end
    end
  end

  defp export_archive(format, output, opts, cli_opts, quiet) do
    compress = Keyword.get(cli_opts, :compress, true)
    archive_opts = Keyword.merge(opts, compress: compress)

    unless quiet, do: Mix.shell().info("Creating export archive...")

    case PrismaticStorage.create_export_archive(format, archive_opts) do
      {:ok, data} ->
        write_output(data, output, quiet)

        unless quiet do
          size = format_size(byte_size(data))
          Mix.shell().info("Archive created: #{size}")

          if output do
            Mix.shell().info("Written to: #{output}")
          end
        end

      {:error, reason} ->
        Mix.shell().error("Error creating archive: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp write_output(data, nil, _quiet) do
    # Write to stdout
    IO.write(data)
  end

  defp write_output(data, path, quiet) do
    File.write!(path, data)
    unless quiet, do: Mix.shell().info("Written to: #{path}")
  end

  defp get_metadata(adapter_name, data, format) do
    case PrismaticStorage.export_metadata(adapter_name, data, format) do
      {:ok, metadata} -> metadata
      {:error, _} -> %{byte_size: byte_size(data)}
    end
  end

  defp print_success(adapter_name, metadata) do
    Mix.shell().info("")
    Mix.shell().info("Export completed successfully:")
    Mix.shell().info("  Adapter: #{adapter_name}")
    Mix.shell().info("  Records: #{Map.get(metadata, :record_count, "unknown")}")
    Mix.shell().info("  Size: #{format_size(Map.get(metadata, :byte_size, 0))}")

    if checksum = Map.get(metadata, :checksum) do
      Mix.shell().info("  Checksum: #{checksum}")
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

  defp format_extension(:json), do: "json"
  defp format_extension(:jsonl), do: "jsonl"
  defp format_extension(:csv), do: "csv"
  defp format_extension(:erlang_term), do: "etf"
  defp format_extension(:cypher), do: "cypher"
  defp format_extension(:sql), do: "sql"
  defp format_extension(other), do: to_string(other)

  defp build_filter(nil), do: fn _, _ -> true end

  defp build_filter(prefix) do
    fn key, _value ->
      is_binary(key) and String.starts_with?(key, prefix)
    end
  end

  defp list_adapters do
    PrismaticStorage.list_adapter_names()
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1024 * 1024, do: "#{Float.round(bytes / 1024, 1)} KB"

  defp format_size(bytes) when bytes < 1024 * 1024 * 1024,
    do: "#{Float.round(bytes / (1024 * 1024), 1)} MB"

  defp format_size(bytes), do: "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"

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
