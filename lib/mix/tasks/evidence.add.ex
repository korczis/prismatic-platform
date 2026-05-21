defmodule Mix.Tasks.Evidence.Add do
  @shortdoc "Add evidence to investigation case with chain of custody tracking"

  @moduledoc """
  Adds evidence to an investigation case with complete chain of custody documentation.

  ## Usage

      mix evidence.add <case_slug> <evidence_file> [options]

  ## Examples

      mix evidence.add asikm-com evidence.json                    # Add evidence file
      mix evidence.add asikm-com report.pdf --type technical      # Add with type
      mix evidence.add asikm-com screenshot.png --category osint  # Add with category
      mix evidence.add asikm-com data.csv --description "WHOIS data" --source "domain registry"
      mix evidence.add asikm-com evidence.json --verify          # Add and verify immediately
      mix evidence.add asikm-com - --stdin                       # Add from stdin
      mix evidence.add asikm-com external-url --url "https://example.com/evidence"

  ## Options

      --type TYPE            Evidence type (technical, osint, financial, legal, communications)
      --category CATEGORY    Evidence category (primary, secondary, supporting, metadata)
      --description TEXT     Evidence description
      --source SOURCE        Evidence source or origin
      --collector NAME       Evidence collector name (default: current user)
      --confidence LEVEL     Confidence level (high, medium, low)
      --classification LEVEL Classification level (public, internal, confidential, restricted)
      --tags TAG1,TAG2       Comma-separated tags
      --verify              Verify evidence immediately after adding
      --hash-algorithm ALGO  Hashing algorithm (sha256, sha512)
      --stdin               Read evidence from stdin
      --url URL             Add evidence from URL
      --metadata-only        Add only metadata without file content
      --chain-note TEXT      Chain of custody note

  ## Evidence Types

  - **technical**: Technical artifacts, logs, configurations
  - **osint**: Open source intelligence
  - **financial**: Financial records and transactions
  - **legal**: Legal documents and filings
  - **communications**: Emails, chats, social media

  ## Evidence Categories

  - **primary**: Direct evidence from investigation target
  - **secondary**: Supporting evidence from related sources
  - **supporting**: Background information and context
  - **metadata**: Technical metadata and system information

  ## Chain of Custody

  All evidence is automatically:
  - Cryptographically hashed for integrity verification
  - Timestamped with collection time
  - Linked to collector identity
  - Documented in evidence registry
  - Tracked in chain of custody log
  """

  use Mix.Task

  require Logger

  @switches [
    type: :string,
    category: :string,
    description: :string,
    source: :string,
    collector: :string,
    confidence: :string,
    classification: :string,
    tags: :string,
    verify: :boolean,
    hash_algorithm: :string,
    stdin: :boolean,
    url: :string,
    metadata_only: :boolean,
    chain_note: :string
  ]

  @valid_types ["technical", "osint", "financial", "legal", "communications"]
  @valid_categories ["primary", "secondary", "supporting", "metadata"]
  @valid_confidence_levels ["high", "medium", "low"]
  @valid_classifications ["public", "internal", "confidential", "restricted"]
  @valid_hash_algorithms ["sha256", "sha512"]

  @impl Mix.Task
  def run(args) do
    {opts, argv, _errors} = OptionParser.parse(args, switches: @switches)

    case argv do
      [case_slug, evidence_path | _] when not is_nil(case_slug) and not is_nil(evidence_path) ->
        case validate_options(opts) do
          :ok ->
            add_evidence(case_slug, evidence_path, opts)

          {:error, message} ->
            Mix.shell().error("❌ #{message}")
            show_usage()
            System.halt(1)
        end

      [case_slug] when not is_nil(case_slug) and opts[:stdin] ->
        case validate_options(opts) do
          :ok ->
            add_evidence_from_stdin(case_slug, opts)

          {:error, message} ->
            Mix.shell().error("❌ #{message}")
            show_usage()
            System.halt(1)
        end

      _ ->
        Mix.shell().error("❌ Missing required arguments")
        show_usage()
        System.halt(1)
    end
  end

  defp validate_options(opts) do
    with :ok <- validate_type(opts[:type]),
         :ok <- validate_category(opts[:category]),
         :ok <- validate_confidence(opts[:confidence]),
         :ok <- validate_classification(opts[:classification]) do
      validate_hash_algorithm(opts[:hash_algorithm])
    end
  end

  defp validate_type(nil), do: :ok

  defp validate_type(type) do
    if type in @valid_types do
      :ok
    else
      {:error, "Invalid type '#{type}'. Valid types: #{Enum.join(@valid_types, ", ")}"}
    end
  end

  defp validate_category(nil), do: :ok

  defp validate_category(category) do
    if category in @valid_categories do
      :ok
    else
      {:error, "Invalid category '#{category}'. Valid categories: #{Enum.join(@valid_categories, ", ")}"}
    end
  end

  defp validate_confidence(nil), do: :ok

  defp validate_confidence(confidence) do
    if confidence in @valid_confidence_levels do
      :ok
    else
      {:error, "Invalid confidence '#{confidence}'. Valid levels: #{Enum.join(@valid_confidence_levels, ", ")}"}
    end
  end

  defp validate_classification(nil), do: :ok

  defp validate_classification(classification) do
    if classification in @valid_classifications do
      :ok
    else
      {:error, "Invalid classification '#{classification}'. Valid levels: #{Enum.join(@valid_classifications, ", ")}"}
    end
  end

  defp validate_hash_algorithm(nil), do: :ok

  defp validate_hash_algorithm(algorithm) do
    if algorithm in @valid_hash_algorithms do
      :ok
    else
      {:error, "Invalid hash algorithm '#{algorithm}'. Valid algorithms: #{Enum.join(@valid_hash_algorithms, ", ")}"}
    end
  end

  defp add_evidence(case_slug, evidence_path, opts) do
    case find_case(case_slug) do
      nil ->
        Mix.shell().error("❌ Investigation case '#{case_slug}' not found")
        suggest_create_case(case_slug)

      case_info ->
        if opts[:url] do
          add_evidence_from_url(case_info, evidence_path, opts)
        else
          add_evidence_from_file(case_info, evidence_path, opts)
        end
    end
  end

  defp add_evidence_from_stdin(case_slug, opts) do
    case find_case(case_slug) do
      nil ->
        Mix.shell().error("❌ Investigation case '#{case_slug}' not found")
        suggest_create_case(case_slug)

      case_info ->
        Mix.shell().info("📥 Reading evidence from stdin...")

        # Read all input from stdin
        content = IO.read(:eof)

        if String.trim(content) == "" do
          Mix.shell().error("❌ No data received from stdin")
          System.halt(1)
        else
          # Create temporary file
          temp_file = Path.join(System.tmp_dir!(), "evidence_#{:rand.uniform(10_000)}.data")
          File.write!(temp_file, content)

          try do
            add_evidence_from_file(case_info, temp_file, Map.put(opts, :original_name, "stdin"))
          after
            File.rm(temp_file)
          end
        end
    end
  end

  defp add_evidence_from_url(case_info, url, opts) do
    Mix.shell().info("🌐 Downloading evidence from URL...")
    Mix.shell().info("    URL: #{url}")

    case download_evidence_from_url(url) do
      {:ok, content, filename} ->
        # Create temporary file
        temp_file = Path.join(case_info.evidence_dir, "temp_#{filename}")

        File.write!(temp_file, content)

        try do
          add_evidence_from_file(case_info, temp_file, Map.put(opts, :original_name, filename))
        after
          File.rm(temp_file)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to download evidence: #{reason}")
        System.halt(1)
    end
  end

  defp download_evidence_from_url(url) do
    case HTTPoison.get(url, [], follow_redirect: true, timeout: 30_000) do
      {:ok, %{status_code: 200, body: body, headers: headers}} ->
        filename = extract_filename_from_url_or_headers(url, headers)
        {:ok, body, filename}

      {:ok, %{status_code: status_code}} ->
        {:error, "HTTP #{status_code}"}

      {:error, %{reason: reason}} ->
        {:error, reason}
    end
  rescue
    error ->
      {:error, inspect(error)}
  end

  defp extract_filename_from_url_or_headers(url, headers) do
    # Try to extract filename from Content-Disposition header
    content_disposition =
      Enum.find_value(headers, fn
        {"Content-Disposition", value} -> value
        {"content-disposition", value} -> value
        _ -> nil
      end)

    if content_disposition && String.contains?(content_disposition, "filename=") do
      Regex.run(~r/filename[*]?=['"]*([^'";\r\n]*)['"]*/, content_disposition)
      |> case do
        [_, filename] -> String.trim(filename, "\"'")
        _ -> extract_filename_from_url(url)
      end
    else
      extract_filename_from_url(url)
    end
  end

  defp extract_filename_from_url(url) do
    uri = URI.parse(url)
    filename = uri.path |> Path.basename()

    if filename == "" or filename == "/" do
      "downloaded_evidence_#{:rand.uniform(1000)}"
    else
      filename
    end
  end

  defp add_evidence_from_file(case_info, evidence_path, opts) do
    original_name = opts[:original_name] || Path.basename(evidence_path)

    if not opts[:metadata_only] and not File.exists?(evidence_path) do
      Mix.shell().error("❌ Evidence file not found: #{evidence_path}")
      System.halt(1)
    end

    Mix.shell().info("📋 Adding evidence to case: #{case_info.case_id}")
    Mix.shell().info("    Evidence: #{original_name}")

    # Generate evidence ID
    evidence_id = generate_evidence_id(case_info, original_name)

    # Build evidence metadata
    evidence_metadata = build_evidence_metadata(evidence_path, evidence_id, original_name, opts)

    # Calculate file hash if not metadata-only
    if not opts[:metadata_only] do
      evidence_metadata =
        Map.put(evidence_metadata, :file_hash, calculate_file_hash(evidence_path, opts[:hash_algorithm] || "sha256"))

      evidence_metadata = Map.put(evidence_metadata, :file_size, File.stat!(evidence_path).size)
    end

    # Copy evidence to case directory
    if !opts[:metadata_only] do
      copy_evidence_to_case(evidence_path, case_info, evidence_id, original_name)
    end

    # Update evidence registry
    update_evidence_registry(case_info, evidence_metadata)

    # Update evidence chain
    update_evidence_chain(case_info, evidence_metadata, opts[:chain_note])

    # Verify evidence if requested
    if opts[:verify] do
      verify_evidence(case_info, evidence_id)
    end

    display_success(evidence_metadata)
  end

  defp find_case(case_slug) do
    case_dir = ".claude/investigation-cases/#{case_slug}"

    if File.exists?(case_dir) do
      readme_file = Path.join(case_dir, "README.md")

      if File.exists?(readme_file) do
        frontmatter = extract_frontmatter_from_file(readme_file)

        %{
          slug: case_slug,
          case_id: frontmatter["case_id"] || "FILE-#{case_slug}",
          title: frontmatter["title"] || "Investigation: #{case_slug}",
          case_dir: case_dir,
          evidence_dir: Path.join(case_dir, "artifacts"),
          raw_data_dir: Path.join(case_dir, "artifacts/raw-data"),
          processed_dir: Path.join(case_dir, "artifacts/processed"),
          classification: String.downcase(frontmatter["classification"] || "internal"),
          analyst: frontmatter["lead_analyst"] || "Unknown"
        }
      end
    end
  end

  defp extract_frontmatter_from_file(file_path) do
    content = File.read!(file_path)

    case Regex.run(~r/^---\s*\n(.*?)\n---/s, content) do
      [_, yaml_content] ->
        parse_simple_yaml(yaml_content)

      _ ->
        %{}
    end
  end

  defp parse_simple_yaml(yaml_content) do
    yaml_content
    |> String.split("\n")
    |> Enum.reduce(%{}, fn line, acc ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          clean_key = String.trim(key)
          clean_value = String.trim(value) |> String.trim("\"")
          Map.put(acc, clean_key, clean_value)

        _ ->
          acc
      end
    end)
  end

  defp generate_evidence_id(case_info, original_name) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    name_hash = :crypto.hash(:sha256, original_name) |> Base.encode16(case: :lower) |> String.slice(0, 16)
    "#{case_info.slug}-#{timestamp}-#{name_hash}"
  end

  defp build_evidence_metadata(evidence_path, evidence_id, original_name, opts) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      id: evidence_id,
      original_name: original_name,
      type: opts[:type] || "technical",
      category: opts[:category] || "primary",
      description: opts[:description] || "Evidence: #{original_name}",
      source: opts[:source] || "direct collection",
      collector: opts[:collector] || System.get_env("USER", "Unknown"),
      confidence: opts[:confidence] || "medium",
      classification: opts[:classification] || "internal",
      tags: parse_tags(opts[:tags]),
      collected_at: now,
      file_path: if(!opts[:metadata_only], do: evidence_path),
      hash_algorithm: opts[:hash_algorithm] || "sha256",
      status: "pending_verification",
      chain_note: opts[:chain_note],
      metadata_only: opts[:metadata_only] || false
    }
  end

  defp parse_tags(nil), do: []

  defp parse_tags(tags_string) do
    tags_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp calculate_file_hash(file_path, algorithm) do
    hash_algo =
      case algorithm do
        "sha256" -> :sha256
        "sha512" -> :sha512
        _ -> :sha256
      end

    file_path
    |> File.stream!(4096, [])
    |> Enum.reduce(:crypto.hash_init(hash_algo), &:crypto.hash_update(&2, &1))
    |> :crypto.hash_final()
    |> Base.encode16(case: :lower)
  end

  defp copy_evidence_to_case(evidence_path, case_info, evidence_id, original_name) do
    File.mkdir_p!(case_info.raw_data_dir)

    # Determine target filename
    extension = Path.extname(original_name)
    target_name = "#{evidence_id}#{extension}"
    target_path = Path.join(case_info.raw_data_dir, target_name)

    # Copy file
    case File.cp(evidence_path, target_path) do
      :ok ->
        Mix.shell().info("    ✓ Evidence copied to: #{target_path}")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to copy evidence: #{reason}")
        System.halt(1)
    end

    # Also create a symlink with the original name for convenience
    symlink_path = Path.join(case_info.raw_data_dir, "#{evidence_id}_#{original_name}")

    case File.ln_s(target_path, symlink_path) do
      :ok -> Mix.shell().info("    ✓ Symlink created: #{symlink_path}")
      # Ignore symlink errors
      {:error, _} -> nil
    end
  end

  defp update_evidence_registry(case_info, evidence_metadata) do
    registry_file = Path.join(case_info.case_dir, "evidence-registry.json")

    # Load existing registry or create new
    registry =
      if File.exists?(registry_file) do
        registry_file |> File.read!() |> Jason.decode!()
      else
        %{"evidence" => [], "last_updated" => nil}
      end

    # Add new evidence
    updated_registry =
      registry
      |> Map.put("evidence", [evidence_metadata | registry["evidence"]])
      |> Map.put("last_updated", DateTime.utc_now() |> DateTime.to_iso8601())
      |> Map.put("total_count", length(registry["evidence"]) + 1)

    # Write updated registry
    File.write!(registry_file, Jason.encode!(updated_registry, pretty: true))

    Mix.shell().info("    ✓ Evidence registry updated")
  end

  defp update_evidence_chain(case_info, evidence_metadata, chain_note) do
    chain_file = Path.join(case_info.case_dir, "evidence-chain.md")

    if File.exists?(chain_file) do
      content = File.read!(chain_file)

      # Find the evidence registry table and add new row
      evidence_row = format_evidence_table_row(evidence_metadata)

      # Replace the "No evidence collected yet" line or add to existing table
      updated_content =
        if String.contains?(content, "*No evidence collected yet*") do
          String.replace(content, "| - | - | *No evidence collected yet* | - | - | - | - |", evidence_row)
        else
          # Add after the last table row (before any following content)
          case Regex.run(~r/(.*\| [^\n]* \|)(\n\n|\n(?:[^|]|\Z))/s, content) do
            [_, table_part, rest] ->
              table_part <> "\n" <> evidence_row <> rest

            _ ->
              # Fallback: append to the table section
              content <> "\n" <> evidence_row
          end
        end

      # Update chain of custody log
      updated_content = add_chain_of_custody_entry(updated_content, evidence_metadata, chain_note)

      File.write!(chain_file, updated_content)
      Mix.shell().info("    ✓ Evidence chain updated")
    end
  end

  defp format_evidence_table_row(evidence_metadata) do
    "| #{evidence_metadata.id} | #{evidence_metadata.type} | #{evidence_metadata.description} | #{format_datetime(evidence_metadata.collected_at)} | #{evidence_metadata.collector} | #{String.slice(evidence_metadata.file_hash || "metadata-only", 0, 12)}... | #{evidence_metadata.status} | #{evidence_metadata.confidence} |"
  end

  defp add_chain_of_custody_entry(content, evidence_metadata, chain_note) do
    # Add entry to the Access Log table
    access_entry =
      "| #{format_datetime(evidence_metadata.collected_at)} | #{evidence_metadata.collector} | EVIDENCE_ADD | #{evidence_metadata.id} | Evidence collection#{if chain_note, do: ": #{chain_note}", else: ""} |"

    case Regex.run(~r/(.*Access Log.*\n.*\n.*\n)(\| [^\n]* \|.*)?(\n\n|$)/s, content) do
      [_, table_header, _existing_rows, rest] ->
        table_header <> access_entry <> "\n" <> rest

      _ ->
        content <> "\n" <> access_entry
    end
  end

  defp verify_evidence(case_info, evidence_id) do
    Mix.shell().info("🔍 Verifying evidence...")

    # Load evidence registry
    registry_file = Path.join(case_info.case_dir, "evidence-registry.json")

    if File.exists?(registry_file) do
      registry = registry_file |> File.read!() |> Jason.decode!()

      case Enum.find(registry["evidence"], &(&1["id"] == evidence_id)) do
        nil ->
          Mix.shell().error("❌ Evidence not found in registry")

        evidence ->
          verification_result = perform_evidence_verification(evidence, case_info)
          display_verification_result(verification_result)
      end
    end
  end

  defp perform_evidence_verification(evidence, case_info) do
    checks = []

    # File existence check (if not metadata-only)
    checks =
      if evidence["metadata_only"] do
        checks ++ [{"File existence", :skipped, "Metadata-only evidence"}]
      else
        file_path = Path.join(case_info.raw_data_dir, "#{evidence["id"]}#{Path.extname(evidence["original_name"])}")
        file_exists = File.exists?(file_path)

        checks ++
          [
            {"File existence", if(file_exists, do: :pass, else: :fail),
             if(file_exists, do: "File exists", else: "File not found")}
          ]
      end

    # Hash verification (if not metadata-only)
    checks =
      if evidence["metadata_only"] or not evidence["file_hash"] do
        checks ++ [{"Hash verification", :skipped, "No hash to verify"}]
      else
        file_path = Path.join(case_info.raw_data_dir, "#{evidence["id"]}#{Path.extname(evidence["original_name"])}")

        if File.exists?(file_path) do
          calculated_hash = calculate_file_hash(file_path, evidence["hash_algorithm"])
          hash_match = calculated_hash == evidence["file_hash"]

          checks ++
            [
              {"Hash verification", if(hash_match, do: :pass, else: :fail),
               if(hash_match, do: "Hash matches", else: "Hash mismatch")}
            ]
        else
          checks ++ [{"Hash verification", :fail, "Cannot verify - file not found"}]
        end
      end

    # Metadata completeness check
    required_fields = ["id", "original_name", "type", "collector", "collected_at"]
    missing_fields = Enum.filter(required_fields, &(is_nil(evidence[&1]) or evidence[&1] == ""))
    metadata_complete = Enum.empty?(missing_fields)

    checks =
      checks ++
        [
          {"Metadata completeness", if(metadata_complete, do: :pass, else: :fail),
           if(metadata_complete, do: "All required fields present", else: "Missing: #{Enum.join(missing_fields, ", ")}")}
        ]

    # Chain of custody check
    chain_documented = evidence["collector"] && evidence["collected_at"]

    checks =
      checks ++
        [
          {"Chain of custody", if(chain_documented, do: :pass, else: :fail),
           if(chain_documented, do: "Properly documented", else: "Incomplete documentation")}
        ]

    %{
      evidence_id: evidence["id"],
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      checks: checks,
      overall_status:
        if(Enum.all?(checks, fn {_, status, _} -> status in [:pass, :skipped] end), do: :verified, else: :failed)
    }
  end

  defp display_verification_result(result) do
    Mix.shell().info("\n🔍 EVIDENCE VERIFICATION REPORT")
    Mix.shell().info("════════════════════════════════════════════")
    Mix.shell().info("Evidence ID: #{result.evidence_id}")
    Mix.shell().info("Timestamp: #{result.timestamp}")
    Mix.shell().info("Overall Status: #{format_verification_status(result.overall_status)}")

    Mix.shell().info("\nVerification Checks:")

    Enum.each(result.checks, fn {check_name, status, details} ->
      status_icon =
        case status do
          :pass -> "✅"
          :fail -> "❌"
          :skipped -> "⏭️"
        end

      Mix.shell().info("  #{status_icon} #{check_name}: #{details}")
    end)
  end

  defp format_verification_status(:verified), do: "✅ VERIFIED"
  defp format_verification_status(:failed), do: "❌ FAILED"

  defp display_success(evidence_metadata) do
    Mix.shell().info("\n✅ EVIDENCE ADDED SUCCESSFULLY")
    Mix.shell().info("════════════════════════════════════════════")
    Mix.shell().info("Evidence ID: #{evidence_metadata.id}")
    Mix.shell().info("Original Name: #{evidence_metadata.original_name}")
    Mix.shell().info("Type: #{evidence_metadata.type}")
    Mix.shell().info("Category: #{evidence_metadata.category}")
    Mix.shell().info("Collector: #{evidence_metadata.collector}")
    Mix.shell().info("Collected At: #{format_datetime(evidence_metadata.collected_at)}")

    if evidence_metadata.file_hash do
      Mix.shell().info("File Hash (#{evidence_metadata.hash_algorithm}): #{evidence_metadata.file_hash}")
    end

    if evidence_metadata.file_size do
      Mix.shell().info("File Size: #{format_file_size(evidence_metadata.file_size)}")
    end

    if evidence_metadata.metadata_only do
      Mix.shell().info("Type: Metadata-only evidence (no file content)")
    end

    Mix.shell().info("Status: #{evidence_metadata.status}")

    Mix.shell().info("\n🎯 NEXT STEPS:")
    Mix.shell().info("  • Verify evidence: mix evidence.verify #{evidence_metadata.id}")
    Mix.shell().info("  • Correlate evidence: mix evidence.correlate --all")
    Mix.shell().info("  • View evidence chain: mix investigation.status --evidence")
  end

  defp format_file_size(bytes) do
    cond do
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 2)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  defp suggest_create_case(case_slug) do
    Mix.shell().info("\n💡 Create the investigation case first:")
    Mix.shell().info("    mix investigation.create #{case_slug} \"Investigation Title\"")
  end

  defp show_usage do
    Mix.shell().info("""
    Usage: mix evidence.add <case_slug> <evidence_file> [options]

    Examples:
      mix evidence.add asikm-com evidence.json                    # Add evidence file
      mix evidence.add asikm-com report.pdf --type technical      # Add with specific type
      mix evidence.add asikm-com data.csv --description "WHOIS data" --source "registry"
      mix evidence.add asikm-com - --stdin                       # Add from stdin
      mix evidence.add asikm-com external --url "https://example.com/data"

    Evidence Types:
      technical        Technical artifacts, logs, configurations
      osint            Open source intelligence
      financial        Financial records and transactions
      legal            Legal documents and filings
      communications   Emails, chats, social media

    Evidence Categories:
      primary          Direct evidence from investigation target
      secondary        Supporting evidence from related sources
      supporting       Background information and context
      metadata         Technical metadata and system information

    Options:
      --type TYPE            Evidence type (technical, osint, financial, legal, communications)
      --category CATEGORY    Evidence category (primary, secondary, supporting, metadata)
      --description TEXT     Evidence description
      --source SOURCE        Evidence source or origin
      --collector NAME       Evidence collector name
      --confidence LEVEL     Confidence level (high, medium, low)
      --classification LEVEL Classification (public, internal, confidential, restricted)
      --tags TAG1,TAG2       Comma-separated tags
      --verify              Verify evidence immediately after adding
      --hash-algorithm ALGO  Hashing algorithm (sha256, sha512)
      --stdin               Read evidence from stdin
      --url URL             Add evidence from URL
      --metadata-only        Add only metadata without file content
      --chain-note TEXT      Chain of custody note

    Chain of Custody:
      All evidence is automatically:
      • Cryptographically hashed for integrity verification
      • Timestamped with collection time
      • Linked to collector identity
      • Documented in evidence registry
      • Tracked in chain of custody log
    """)
  end
end
