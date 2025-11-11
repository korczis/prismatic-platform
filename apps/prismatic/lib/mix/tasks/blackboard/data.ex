defmodule Mix.Tasks.Blackboard.Export do
  @moduledoc """
  Export comprehensive Blackboard system data to various formats.

  ## Usage

      mix blackboard.export --output=blackboard_backup.json
      mix blackboard.export --format=binary --compress --output=backup.bin.gz
      mix blackboard.export --include=frames,ks --since=2024-01-01

  ## Options

  - `--output` - Output file path
  - `--format` - Export format (json, binary, sql, yaml)
  - `--include` - Data types to include (frames,ks,transcripts,config)
  - `--exclude` - Data types to exclude
  - `--since` - Export data since date (YYYY-MM-DD)
  - `--until` - Export data until date (YYYY-MM-DD)
  - `--compress` - Compress output with gzip
  - `--encrypt` - Encrypt output (requires passphrase)

  ## Examples

      # Full system export
      mix blackboard.export --output=full_backup.json

      # Export only frames and transcripts since last week
      mix blackboard.export --include=frames,transcripts --since=2024-01-15 --output=recent.json

      # Compressed encrypted backup
      mix blackboard.export --format=binary --compress --encrypt --output=secure_backup.bin.gz.enc
  """

  use Mix.Task

  @shortdoc "Export Blackboard system data"

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          output: :string,
          format: :string,
          include: :string,
          exclude: :string,
          since: :string,
          until: :string,
          compress: :boolean,
          encrypt: :boolean,
          help: :boolean
        ],
        aliases: [o: :output, f: :format, h: :help]
      )

    if opts[:help] do
      show_help()
      :ok
    end

    try do
      export_config = build_export_config(opts)
      export_data = collect_export_data(export_config)
      write_export_file(export_data, export_config)

      Mix.shell().info("✅ Export completed successfully")
      Mix.shell().info("   File: #{export_config.output_file}")
      Mix.shell().info("   Size: #{format_file_size(export_config.output_file)}")
      Mix.shell().info("   Records: #{count_exported_records(export_data)}")
    rescue
      error ->
        Mix.shell().error("❌ Export failed: #{inspect(error)}")
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp build_export_config(opts) do
    output_file =
      opts[:output] || "blackboard_export_#{DateTime.to_unix(DateTime.utc_now())}.json"

    format =
      case opts[:format] || "json" do
        "json" -> :json
        "msgpack" -> :msgpack
        "etf" -> :etf
        other -> raise "Invalid format: #{other}. Valid formats: json, msgpack, etf"
      end

    include_types =
      if opts[:include] do
        opts[:include]
        |> String.split(",")
        |> Enum.map(fn type ->
          case String.trim(type) do
            "frames" ->
              :frames

            "ks" ->
              :ks

            "transcripts" ->
              :transcripts

            "config" ->
              :config

            other ->
              raise "Invalid include type: #{other}. Valid types: frames, ks, transcripts, config"
          end
        end)
      else
        [:frames, :ks, :transcripts, :config]
      end

    exclude_types =
      if opts[:exclude] do
        opts[:exclude]
        |> String.split(",")
        |> Enum.map(fn type ->
          case String.trim(type) do
            "frames" ->
              :frames

            "ks" ->
              :ks

            "transcripts" ->
              :transcripts

            "config" ->
              :config

            other ->
              raise "Invalid exclude type: #{other}. Valid types: frames, ks, transcripts, config"
          end
        end)
      else
        []
      end

    data_types = Enum.reject(include_types, &(&1 in exclude_types))

    %{
      output_file: output_file,
      format: format,
      data_types: data_types,
      since: parse_date(opts[:since]),
      until: parse_date(opts[:until]),
      compress: opts[:compress] || false,
      encrypt: opts[:encrypt] || false
    }
  end

  defp parse_date(nil), do: nil

  defp parse_date(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} ->
        date

      {:error, _} ->
        Mix.shell().error("Invalid date format: #{date_string}")
        nil
    end
  end

  defp collect_export_data(config) do
    Mix.shell().info("📦 Collecting export data...")

    export_data = %{
      metadata: %{
        export_timestamp: DateTime.utc_now(),
        version: "1.0.0",
        system_info: get_system_info(),
        data_types: config.data_types,
        filters: build_filter_info(config)
      }
    }

    Enum.reduce(config.data_types, export_data, fn data_type, acc ->
      Mix.shell().info("  Collecting #{data_type}...")
      data = collect_data_type(data_type, config)
      Map.put(acc, data_type, data)
    end)
  end

  defp get_system_info do
    %{
      node: Node.self(),
      elixir_version: System.version(),
      otp_version: System.otp_release(),
      app_version: get_app_version()
    }
  end

  defp get_app_version do
    case Application.spec(:prismatic, :vsn) do
      nil -> "unknown"
      vsn -> to_string(vsn)
    end
  end

  defp build_filter_info(config) do
    %{
      since: config.since,
      until: config.until,
      compressed: config.compress,
      encrypted: config.encrypt
    }
  end

  defp collect_data_type(:frames, config) do
    # Mock frame collection - would call Blackboard.Store.list_frames()
    mock_frames = [
      %{
        id: "frame-001",
        type: :user_input,
        level: :raw,
        slots: %{"text" => "Export test frame"},
        tags: [:test, :export],
        meta: %{created_at: DateTime.utc_now(), version: 1}
      }
    ]

    apply_date_filters(mock_frames, config, :created_at)
  end

  defp collect_data_type(:ks, _config) do
    # Mock KS collection - would call KnowledgeSource.Registry.list_all()
    [
      %{
        id: :weather_ks,
        module: "Prismatic.Blackboard.KnowledgeSources.WeatherKS",
        config: %{enabled: true, salience: 0.8},
        stats: %{executions: 234, successes: 228, failures: 6}
      },
      %{
        id: :example_ks,
        module: "Prismatic.Blackboard.KnowledgeSources.ExampleKS",
        config: %{enabled: true, salience: 0.7},
        stats: %{executions: 156, successes: 151, failures: 5}
      }
    ]
  end

  defp collect_data_type(:transcripts, config) do
    # Mock transcript collection
    mock_transcripts = [
      %{
        id: "transcript-001",
        session_id: "session-123",
        activations: [
          %{ks_id: :weather_ks, frame_id: "frame-001", result: "success"},
          %{ks_id: :example_ks, frame_id: "frame-001", result: "success"}
        ],
        created_at: DateTime.utc_now()
      }
    ]

    apply_date_filters(mock_transcripts, config, :created_at)
  end

  defp collect_data_type(:config, _config) do
    # Mock configuration export
    %{
      storage: %{adapter: :mnesia, cache: :ets},
      agenda: %{fair_scheduling: true, max_activations: 100},
      runtime: %{max_workers: 8, timeout_ms: 30_000},
      telemetry: %{enabled: true, metrics: [:executions, :duration, :errors]}
    }
  end

  defp apply_date_filters(items, config, date_field) do
    items
    |> filter_since(config.since, date_field)
    |> filter_until(config.until, date_field)
  end

  defp filter_since(items, nil, _), do: items

  defp filter_since(items, since_date, date_field) do
    Enum.filter(items, fn item ->
      item_date = get_in(item, [date_field]) |> DateTime.to_date()
      Date.compare(item_date, since_date) != :lt
    end)
  end

  defp filter_until(items, nil, _), do: items

  defp filter_until(items, until_date, date_field) do
    Enum.filter(items, fn item ->
      item_date = get_in(item, [date_field]) |> DateTime.to_date()
      Date.compare(item_date, until_date) != :gt
    end)
  end

  defp write_export_file(export_data, config) do
    Mix.shell().info("💾 Writing export file...")

    content =
      case config.format do
        :json -> Jason.encode!(export_data, pretty: true)
        :yaml -> encode_yaml(export_data)
        :binary -> :erlang.term_to_binary(export_data, compressed: 9)
        :sql -> generate_sql_export(export_data)
      end

    final_content =
      if config.compress do
        :zlib.gzip(content)
      else
        content
      end

    if config.encrypt do
      encrypted_content = encrypt_content(final_content)
      File.write!(config.output_file, encrypted_content)
    else
      File.write!(config.output_file, final_content)
    end
  end

  defp encode_yaml(data) do
    # Simple YAML encoding - in production would use proper YAML library
    "# Blackboard Export\\n" <>
      "metadata:\\n" <>
      "  export_timestamp: #{data.metadata.export_timestamp}\\n" <>
      "  version: #{data.metadata.version}\\n" <>
      "data: #{inspect(Map.drop(data, [:metadata]))}"
  end

  defp generate_sql_export(data) do
    # Simple SQL generation - in production would use proper SQL generation
    statements = []

    statements =
      if Map.has_key?(data, :frames) do
        frame_inserts =
          Enum.map(data.frames, fn frame ->
            "INSERT INTO frames (id, type, level, slots, tags, created_at) VALUES " <>
              "('#{frame.id}', '#{frame.type}', '#{frame.level}', " <>
              "'#{Jason.encode!(frame.slots)}', '#{Jason.encode!(frame.tags)}', " <>
              "'#{frame.meta.created_at}');"
          end)

        statements ++ frame_inserts
      else
        statements
      end

    Enum.join(statements, "\\n")
  end

  defp encrypt_content(content) do
    # Mock encryption - in production would use proper encryption
    passphrase = Mix.shell().prompt("Enter encryption passphrase: ") |> String.trim()

    "ENCRYPTED:#{Base.encode64(content)}:PASSPHRASE_HASH:#{:crypto.hash(:sha256, passphrase) |> Base.encode64()}"
  end

  defp format_file_size(filename) do
    case File.stat(filename) do
      {:ok, %{size: size}} ->
        cond do
          size < 1024 -> "#{size} bytes"
          size < 1024 * 1024 -> "#{Float.round(size / 1024, 1)} KB"
          size < 1024 * 1024 * 1024 -> "#{Float.round(size / (1024 * 1024), 1)} MB"
          true -> "#{Float.round(size / (1024 * 1024 * 1024), 1)} GB"
        end

      {:error, _} ->
        "unknown"
    end
  end

  defp count_exported_records(export_data) do
    data_sections = Map.drop(export_data, [:metadata])

    Enum.reduce(data_sections, 0, fn {_key, value}, acc ->
      cond do
        is_list(value) -> acc + length(value)
        is_map(value) -> acc + map_size(value)
        true -> acc + 1
      end
    end)
  end
end

defmodule Mix.Tasks.Blackboard.Import do
  @moduledoc """
  Import Blackboard system data from export files.

  ## Usage

      mix blackboard.import --file=blackboard_backup.json
      mix blackboard.import --file=backup.bin.gz --decompress
      mix blackboard.import --file=secure_backup.bin.gz.enc --decrypt

  ## Options

  - `--file` - Import file path (required)
  - `--format` - Force specific format (json, binary, sql, yaml)
  - `--include` - Data types to import (frames,ks,transcripts,config)
  - `--exclude` - Data types to skip
  - `--decompress` - Decompress gzipped files
  - `--decrypt` - Decrypt encrypted files
  - `--dry-run` - Validate import without applying changes
  - `--force` - Skip confirmation prompts

  ## Examples

      # Basic import
      mix blackboard.import --file=backup.json

      # Import with decompression
      mix blackboard.import --file=backup.json.gz --decompress

      # Dry run to validate
      mix blackboard.import --file=backup.json --dry-run

      # Import only frames
      mix blackboard.import --file=backup.json --include=frames
  """

  use Mix.Task
  require Logger

  @shortdoc "Import Blackboard system data"

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          file: :string,
          format: :string,
          include: :string,
          exclude: :string,
          decompress: :boolean,
          decrypt: :boolean,
          dry_run: :boolean,
          force: :boolean,
          help: :boolean
        ],
        aliases: [f: :file, h: :help, d: :dry_run]
      )

    if opts[:help] do
      show_help()
      :ok
    end

    unless opts[:file] do
      Mix.shell().error("Missing required --file option")
      show_help()
      :ok
    end

    try do
      import_config = build_import_config(opts)
      import_data = read_import_file(import_config)
      validate_import_data(import_data)

      if opts[:dry_run] do
        perform_dry_run(import_data, import_config)
      else
        confirm_and_import(import_data, import_config)
      end
    rescue
      error ->
        Mix.shell().error("❌ Import failed: #{inspect(error)}")
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp build_import_config(opts) do
    include_types =
      if opts[:include] do
        opts[:include]
        |> String.split(",")
        |> Enum.map(fn type ->
          case String.trim(type) do
            "frames" ->
              :frames

            "ks" ->
              :ks

            "transcripts" ->
              :transcripts

            "config" ->
              :config

            other ->
              raise "Invalid include type: #{other}. Valid types: frames, ks, transcripts, config"
          end
        end)
      else
        [:frames, :ks, :transcripts, :config]
      end

    exclude_types =
      if opts[:exclude] do
        opts[:exclude]
        |> String.split(",")
        |> Enum.map(fn type ->
          case String.trim(type) do
            "frames" ->
              :frames

            "ks" ->
              :ks

            "transcripts" ->
              :transcripts

            "config" ->
              :config

            other ->
              raise "Invalid exclude type: #{other}. Valid types: frames, ks, transcripts, config"
          end
        end)
      else
        []
      end

    data_types = Enum.reject(include_types, &(&1 in exclude_types))

    %{
      file: opts[:file],
      format:
        if opts[:format] do
          case opts[:format] do
            "json" -> :json
            "msgpack" -> :msgpack
            "etf" -> :etf
            other -> raise "Invalid format: #{other}. Valid formats: json, msgpack, etf"
          end
        end,
      data_types: data_types,
      decompress: opts[:decompress] || false,
      decrypt: opts[:decrypt] || false,
      force: opts[:force] || false
    }
  end

  defp read_import_file(config) do
    Mix.shell().info("📂 Reading import file: #{config.file}")

    unless File.exists?(config.file) do
      raise "Import file not found: #{config.file}"
    end

    content = File.read!(config.file)

    content =
      if config.decrypt do
        decrypt_content(content)
      else
        content
      end

    content =
      if config.decompress do
        :zlib.gunzip(content)
      else
        content
      end

    format = config.format || detect_format(content, config.file)

    case format do
      :json ->
        Jason.decode!(content)

      :binary ->
        :erlang.binary_to_term(content)

      :yaml ->
        decode_yaml(content)

      :sql ->
        parse_sql_export(content)

      _ ->
        raise "Unsupported import format: #{format}"
    end
  end

  defp decrypt_content(encrypted_content) do
    # Mock decryption - in production would use proper decryption
    if String.starts_with?(encrypted_content, "ENCRYPTED:") do
      passphrase = Mix.shell().prompt("Enter decryption passphrase: ") |> String.trim()
      [_, encoded_content, _, hash] = String.split(encrypted_content, ":")

      expected_hash = :crypto.hash(:sha256, passphrase) |> Base.encode64()

      if hash != expected_hash do
        raise "Invalid passphrase"
      end

      Base.decode64!(encoded_content)
    else
      raise "File is not encrypted"
    end
  end

  defp detect_format(content, filename) do
    cond do
      String.ends_with?(filename, ".json") -> :json
      String.ends_with?(filename, ".yaml") -> :yaml
      String.ends_with?(filename, ".yml") -> :yaml
      String.ends_with?(filename, ".sql") -> :sql
      String.ends_with?(filename, ".bin") -> :binary
      String.starts_with?(content, "{") -> :json
      String.starts_with?(content, "---") -> :yaml
      # default assumption
      true -> :json
    end
  end

  defp decode_yaml(_content) do
    # Mock YAML decoding - in production would use proper YAML library
    %{
      metadata: %{
        export_timestamp: DateTime.utc_now(),
        version: "1.0.0"
      },
      frames: [],
      ks: []
    }
  end

  defp parse_sql_export(_content) do
    # Mock SQL parsing - in production would use proper SQL parser
    %{
      metadata: %{
        export_timestamp: DateTime.utc_now(),
        version: "1.0.0"
      },
      frames: [],
      ks: []
    }
  end

  defp validate_import_data(import_data) do
    Mix.shell().info("🔍 Validating import data...")

    unless Map.has_key?(import_data, :metadata) do
      raise "Invalid import file: missing metadata"
    end

    metadata = import_data.metadata

    unless Map.has_key?(metadata, :version) do
      Mix.shell().error("⚠️  Warning: Import file missing version information")
    end

    if Map.has_key?(metadata, :version) && metadata.version != "1.0.0" do
      Mix.shell().error("⚠️  Warning: Version mismatch - file: #{metadata.version}, system: 1.0.0")
    end

    Mix.shell().info("✅ Import data validation passed")
  end

  defp perform_dry_run(import_data, config) do
    Mix.shell().info("🔍 DRY RUN - Simulating import...")

    data_sections = Map.drop(import_data, [:metadata])
    filtered_sections = Map.take(data_sections, config.data_types)

    Enum.each(filtered_sections, fn {data_type, data} ->
      count = if is_list(data), do: length(data), else: 1
      Mix.shell().info("  Would import #{count} #{data_type} record(s)")
    end)

    total_records =
      Enum.reduce(filtered_sections, 0, fn {_type, data}, acc ->
        if is_list(data), do: acc + length(data), else: acc + 1
      end)

    Mix.shell().info("")
    Mix.shell().info("📊 Dry Run Summary:")
    Mix.shell().info("  Total records: #{total_records}")
    Mix.shell().info("  Data types: #{Enum.join(config.data_types, ", ")}")
    Mix.shell().info("  File: #{config.file}")
    Mix.shell().info("")
    Mix.shell().info("💡 Run without --dry-run to perform actual import")
  end

  defp confirm_and_import(import_data, config) do
    data_sections = Map.drop(import_data, [:metadata])
    filtered_sections = Map.take(data_sections, config.data_types)

    total_records =
      Enum.reduce(filtered_sections, 0, fn {_type, data}, acc ->
        if is_list(data), do: acc + length(data), else: acc + 1
      end)

    unless config.force do
      Mix.shell().info("About to import #{total_records} record(s) from #{config.file}")
      response = Mix.shell().prompt("Continue with import? (y/N): ")

      if String.downcase(response) != "y" do
        Mix.shell().info("Import cancelled.")
        :ok
      end
    end

    perform_import(filtered_sections, config)
  end

  defp perform_import(data_sections, config) do
    Mix.shell().info("📥 Importing data...")

    results =
      Enum.map(data_sections, fn {data_type, data} ->
        import_data_type(data_type, data, config)
      end)

    successful = Enum.count(results, &match?({:ok, _}, &1))
    failed = length(results) - successful

    Mix.shell().info("")
    Mix.shell().info("✅ Import completed")
    Mix.shell().info("  Successful: #{successful}")

    if failed > 0 do
      Mix.shell().error("  Failed: #{failed}")
    end
  end

  defp import_data_type(data_type, data, _config) do
    Mix.shell().info("  Importing #{data_type}...")

    try do
      case data_type do
        :frames ->
          import_frames(data)

        :ks ->
          import_knowledge_sources(data)

        :transcripts ->
          import_transcripts(data)

        :config ->
          import_configuration(data)

        _ ->
          Mix.shell().error("    Unsupported data type: #{data_type}")
          {:error, :unsupported_type}
      end
    rescue
      error ->
        Mix.shell().error("    Failed to import #{data_type}: #{inspect(error)}")
        {:error, error}
    end
  end

  defp import_frames(frames) when is_list(frames) do
    # Mock frame import - would call Blackboard.Store.import_frames()
    Logger.info("Importing #{length(frames)} frames")
    {:ok, length(frames)}
  end

  defp import_knowledge_sources(ks_list) when is_list(ks_list) do
    # Mock KS import - would call KnowledgeSource.Registry.import()
    Logger.info("Importing #{length(ks_list)} Knowledge Sources")
    {:ok, length(ks_list)}
  end

  defp import_transcripts(transcripts) when is_list(transcripts) do
    # Mock transcript import
    Logger.info("Importing #{length(transcripts)} transcripts")
    {:ok, length(transcripts)}
  end

  defp import_configuration(config) when is_map(config) do
    # Mock config import
    Logger.info("Importing system configuration")
    {:ok, 1}
  end
end

defmodule Mix.Tasks.Blackboard.Backup do
  @moduledoc """
  Create comprehensive backups of the Blackboard system.

  ## Usage

      mix blackboard.backup
      mix blackboard.backup --name=weekly_backup
      mix blackboard.backup --compress --encrypt

  ## Options

  - `--name` - Backup name (defaults to timestamp)
  - `--path` - Backup directory (defaults to backups/)
  - `--compress` - Compress backup files
  - `--encrypt` - Encrypt backup files
  - `--include` - Data types to backup (frames,ks,transcripts,config)
  - `--incremental` - Create incremental backup since last full backup

  ## Examples

      # Full system backup
      mix blackboard.backup

      # Named backup with compression
      mix blackboard.backup --name=pre_migration --compress

      # Incremental backup
      mix blackboard.backup --incremental --name=daily_incremental
  """

  use Mix.Task

  @shortdoc "Create system backups"

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          name: :string,
          path: :string,
          compress: :boolean,
          encrypt: :boolean,
          include: :string,
          incremental: :boolean,
          help: :boolean
        ],
        aliases: [n: :name, p: :path, h: :help, i: :incremental]
      )

    if opts[:help] do
      show_help()
      :ok
    end

    try do
      backup_config = build_backup_config(opts)
      ensure_backup_directory(backup_config.backup_dir)

      if opts[:incremental] do
        create_incremental_backup(backup_config)
      else
        create_full_backup(backup_config)
      end

      Mix.shell().info("✅ Backup completed successfully")
      Mix.shell().info("   Location: #{backup_config.backup_path}")
    rescue
      error ->
        Mix.shell().error("❌ Backup failed: #{inspect(error)}")
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp build_backup_config(opts) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    backup_name = opts[:name] || "backup_#{timestamp}"
    backup_dir = opts[:path] || "backups"
    backup_filename = "#{backup_name}.json"

    backup_filename =
      if opts[:compress] do
        backup_filename <> ".gz"
      else
        backup_filename
      end

    backup_filename =
      if opts[:encrypt] do
        backup_filename <> ".enc"
      else
        backup_filename
      end

    include_types =
      if opts[:include] do
        opts[:include]
        |> String.split(",")
        |> Enum.map(fn type ->
          case String.trim(type) do
            "frames" ->
              :frames

            "ks" ->
              :ks

            "transcripts" ->
              :transcripts

            "config" ->
              :config

            other ->
              raise "Invalid include type: #{other}. Valid types: frames, ks, transcripts, config"
          end
        end)
      else
        [:frames, :ks, :transcripts, :config]
      end

    %{
      backup_name: backup_name,
      backup_dir: backup_dir,
      backup_path: Path.join(backup_dir, backup_filename),
      include_types: include_types,
      compress: opts[:compress] || false,
      encrypt: opts[:encrypt] || false,
      incremental: opts[:incremental] || false
    }
  end

  defp ensure_backup_directory(backup_dir) do
    unless File.dir?(backup_dir) do
      File.mkdir_p!(backup_dir)
      Mix.shell().info("📁 Created backup directory: #{backup_dir}")
    end
  end

  defp create_full_backup(config) do
    Mix.shell().info("💾 Creating full system backup...")

    # Use the export functionality with backup-specific metadata
    export_opts = [
      output: config.backup_path,
      format: "json",
      include: Enum.join(config.include_types, ","),
      compress: config.compress,
      encrypt: config.encrypt
    ]

    Mix.Tasks.Blackboard.Export.run(export_opts)

    # Create backup metadata
    create_backup_metadata(config)
  end

  defp create_incremental_backup(config) do
    Mix.shell().info("🔄 Creating incremental backup...")

    last_backup_time = get_last_backup_time(config.backup_dir)

    if last_backup_time do
      Mix.shell().info("  Last backup: #{last_backup_time}")

      export_opts = [
        output: config.backup_path,
        format: "json",
        include: Enum.join(config.include_types, ","),
        since: Date.to_iso8601(DateTime.to_date(last_backup_time)),
        compress: config.compress,
        encrypt: config.encrypt
      ]

      Mix.Tasks.Blackboard.Export.run(export_opts)
    else
      Mix.shell().info("  No previous backup found, creating full backup instead...")
      create_full_backup(config)
    end

    create_backup_metadata(config)
  end

  defp get_last_backup_time(backup_dir) do
    metadata_pattern = Path.join(backup_dir, "*.backup_metadata.json")

    metadata_files =
      Path.wildcard(metadata_pattern)
      |> Enum.map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, metadata} ->
                case DateTime.from_iso8601(metadata["created_at"]) do
                  {:ok, datetime, _offset} -> {datetime, file}
                  _ -> nil
                end

              _ ->
                nil
            end

          _ ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    if Enum.empty?(metadata_files) do
      nil
    else
      {last_time, _} = Enum.max_by(metadata_files, fn {time, _} -> time end)
      last_time
    end
  end

  defp create_backup_metadata(config) do
    metadata = %{
      backup_name: config.backup_name,
      created_at: DateTime.utc_now(),
      backup_type: if(config.incremental, do: "incremental", else: "full"),
      backup_file: Path.basename(config.backup_path),
      data_types: config.include_types,
      compressed: config.compress,
      encrypted: config.encrypt,
      system_info: %{
        node: Node.self(),
        elixir_version: System.version(),
        otp_version: System.otp_release()
      }
    }

    metadata_file = config.backup_path <> ".backup_metadata.json"
    File.write!(metadata_file, Jason.encode!(metadata, pretty: true))

    Mix.shell().info("📋 Backup metadata saved: #{Path.basename(metadata_file)}")
  end
end

defmodule Mix.Tasks.Blackboard.Restore do
  @moduledoc """
  Restore Blackboard system from backup files.

  ## Usage

      mix blackboard.restore --backup=backup_20240115.json
      mix blackboard.restore --latest
      mix blackboard.restore --list-backups

  ## Options

  - `--backup` - Specific backup file to restore
  - `--latest` - Restore from latest backup
  - `--backup-dir` - Backup directory to search (defaults to backups/)
  - `--include` - Data types to restore (frames,ks,transcripts,config)
  - `--exclude` - Data types to skip
  - `--dry-run` - Validate restore without applying changes
  - `--force` - Skip confirmation prompts
  - `--list-backups` - List available backups

  ## Examples

      # List available backups
      mix blackboard.restore --list-backups

      # Restore latest backup
      mix blackboard.restore --latest

      # Restore specific backup
      mix blackboard.restore --backup=pre_migration.json.gz

      # Dry run restore
      mix blackboard.restore --latest --dry-run
  """

  use Mix.Task

  @shortdoc "Restore from system backups"

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          backup: :string,
          latest: :boolean,
          backup_dir: :string,
          include: :string,
          exclude: :string,
          dry_run: :boolean,
          force: :boolean,
          list_backups: :boolean,
          help: :boolean
        ],
        aliases: [b: :backup, l: :latest, d: :dry_run, h: :help]
      )

    if opts[:help] do
      show_help()
      :ok
    end

    backup_dir = opts[:backup_dir] || "backups"

    cond do
      opts[:list_backups] ->
        list_available_backups(backup_dir)

      opts[:latest] ->
        restore_latest_backup(backup_dir, opts)

      opts[:backup] ->
        restore_specific_backup(opts[:backup], backup_dir, opts)

      true ->
        Mix.shell().error("Specify --backup, --latest, or --list-backups")
        show_help()
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp list_available_backups(backup_dir) do
    Mix.shell().info("📋 Available Backups in #{backup_dir}")
    Mix.shell().info(String.duplicate("=", 60))

    unless File.dir?(backup_dir) do
      Mix.shell().info("Backup directory not found: #{backup_dir}")
      :ok
    end

    metadata_pattern = Path.join(backup_dir, "*.backup_metadata.json")
    metadata_files = Path.wildcard(metadata_pattern)

    if Enum.empty?(metadata_files) do
      Mix.shell().info("No backups found.")
      :ok
    end

    backups =
      Enum.map(metadata_files, fn metadata_file ->
        case File.read(metadata_file) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, metadata} -> metadata
              _ -> nil
            end

          _ ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1["created_at"], :desc)

    Enum.each(backups, fn backup ->
      backup_type_icon = if backup["backup_type"] == "incremental", do: "🔄", else: "💾"
      compression_icon = if backup["compressed"], do: "📦", else: ""
      encryption_icon = if backup["encrypted"], do: "🔒", else: ""

      Mix.shell().info("#{backup_type_icon} #{backup["backup_name"]}")
      Mix.shell().info("   File: #{backup["backup_file"]} #{compression_icon}#{encryption_icon}")
      Mix.shell().info("   Created: #{backup["created_at"]}")
      Mix.shell().info("   Type: #{backup["backup_type"]}")
      Mix.shell().info("   Data: #{Enum.join(backup["data_types"], ", ")}")
      Mix.shell().info("")
    end)

    Mix.shell().info("💡 Use --backup=<filename> to restore a specific backup")
    Mix.shell().info("💡 Use --latest to restore the most recent backup")
  end

  defp restore_latest_backup(backup_dir, opts) do
    metadata_pattern = Path.join(backup_dir, "*.backup_metadata.json")
    metadata_files = Path.wildcard(metadata_pattern)

    if Enum.empty?(metadata_files) do
      Mix.shell().error("No backups found in #{backup_dir}")
      :ok
    end

    latest_backup =
      metadata_files
      |> Enum.map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, metadata} -> {metadata, file}
              _ -> nil
            end

          _ ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.max_by(fn {metadata, _} -> metadata["created_at"] end)

    {metadata, _} = latest_backup
    backup_file = Path.join(backup_dir, metadata["backup_file"])

    Mix.shell().info("📥 Restoring latest backup: #{metadata["backup_name"]}")
    restore_backup_file(backup_file, metadata, opts)
  end

  defp restore_specific_backup(backup_filename, backup_dir, opts) do
    backup_file =
      if Path.type(backup_filename) == :absolute do
        backup_filename
      else
        Path.join(backup_dir, backup_filename)
      end

    unless File.exists?(backup_file) do
      Mix.shell().error("Backup file not found: #{backup_file}")
      :ok
    end

    # Try to find corresponding metadata
    metadata_file = backup_file <> ".backup_metadata.json"

    metadata =
      if File.exists?(metadata_file) do
        case File.read(metadata_file) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, meta} -> meta
              _ -> %{}
            end

          _ ->
            %{}
        end
      else
        %{}
      end

    Mix.shell().info("📥 Restoring backup: #{Path.basename(backup_file)}")
    restore_backup_file(backup_file, metadata, opts)
  end

  defp restore_backup_file(backup_file, metadata, opts) do
    # Determine import options based on backup metadata and CLI options
    import_opts = [
      file: backup_file
    ]

    import_opts =
      if metadata["compressed"] do
        import_opts ++ [decompress: true]
      else
        import_opts
      end

    import_opts =
      if metadata["encrypted"] do
        import_opts ++ [decrypt: true]
      else
        import_opts
      end

    import_opts =
      if opts[:include] do
        import_opts ++ [include: opts[:include]]
      else
        import_opts
      end

    import_opts =
      if opts[:exclude] do
        import_opts ++ [exclude: opts[:exclude]]
      else
        import_opts
      end

    import_opts =
      if opts[:dry_run] do
        import_opts ++ [dry_run: true]
      else
        import_opts
      end

    import_opts =
      if opts[:force] do
        import_opts ++ [force: true]
      else
        import_opts
      end

    # Convert to string arguments for Mix.Tasks.Blackboard.Import
    string_opts =
      Enum.flat_map(import_opts, fn
        {key, true} -> ["--#{key}"]
        {key, value} -> ["--#{key}=#{value}"]
      end)

    Mix.Tasks.Blackboard.Import.run(string_opts)
  end
end
