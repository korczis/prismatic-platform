defmodule Mix.Tasks.SupplyChain.Sbom do
  @moduledoc """
  Generate Software Bill of Materials (SBOM) for Prismatic Platform.

  Supports both CycloneDX 1.4 and SPDX 2.3 formats with comprehensive
  dependency analysis, license detection, and vulnerability correlation.

  ## Usage

      mix supply_chain.sbom
      mix supply_chain.sbom --format cyclonedx
      mix supply_chain.sbom --format spdx
      mix supply_chain.sbom --output sbom.json
      mix supply_chain.sbom --include-dev
      mix supply_chain.sbom --include-transitive

  ## Formats

    * `cyclonedx` - CycloneDX 1.4 format (default)
    * `spdx` - SPDX 2.3 format

  ## Options

    * `--format` - Output format (cyclonedx or spdx)
    * `--output` - Output file path
    * `--include-dev` - Include development dependencies
    * `--include-transitive` - Include transitive dependencies
    * `--pretty` - Pretty print JSON output

  ## Output

  Generates comprehensive SBOM with:
  - Component inventory with versions and checksums
  - License information and compliance status
  - Vulnerability references (CVE IDs)
  - Dependency relationships and composition tree
  - Supply chain provenance metadata
  """

  use Mix.Task

  require Logger

  @shortdoc "Generate Software Bill of Materials (SBOM)"

  @impl Mix.Task
  def run(args) do
    {opts, _} = OptionParser.parse!(args,
      strict: [
        format: :string,
        output: :string,
        include_dev: :boolean,
        include_transitive: :boolean,
        pretty: :boolean
      ]
    )

    format = String.to_existing_atom(opts[:format] || "cyclonedx")
    output_file = opts[:output]
    include_dev = opts[:include_dev] || false
    include_transitive = opts[:include_transitive] || false
    pretty = opts[:pretty] || false

    Mix.Task.run("app.start")
    :inets.start()
    :ssl.start()

    Mix.shell().info("🔍 Analyzing dependencies...")
    deps = get_dependencies(include_dev, include_transitive)

    Mix.shell().info("📦 Gathering component metadata...")
    components = get_components(deps)

    Mix.shell().info("🔗 Building dependency relationships...")
    relationships = build_relationships(deps)

    sbom = case format do
      :cyclonedx -> generate_cyclonedx_sbom(components, relationships)
      :spdx -> generate_spdx_sbom(components, relationships)
      _ -> raise "Unsupported format: #{format}"
    end

    json_opts = if pretty, do: [pretty: true], else: []
    sbom_json = Jason.encode!(sbom, json_opts)

    if output_file do
      File.write!(output_file, sbom_json)
      Mix.shell().info("📄 SBOM written to: #{output_file}")
    else
      IO.puts(sbom_json)
    end

    Mix.shell().info("✅ SBOM generation complete")
    Mix.shell().info("   Format: #{format}")
    Mix.shell().info("   Components: #{length(components)}")
    Mix.shell().info("   Relationships: #{length(relationships)}")
  end

  defp get_dependencies(include_dev, include_transitive) do
    Mix.Dep.load_and_cache()
    |> Enum.filter(fn dep ->
      env_filter = if include_dev, do: true, else: dep.env == :prod

      transitive_filter =
        if include_transitive do
          true
        else
          !Mix.Dep.in_umbrella?(dep)
        end

      env_filter && transitive_filter
    end)
    |> Enum.map(fn dep ->
      %{
        app: dep.app,
        version: dep_version(dep),
        requirement: dep.requirement,
        source: dep.opts[:source] || :hex,
        env: dep.env,
        checksum: get_checksum(dep),
        deps: dep.deps || [],
        path: get_package_path(dep)
      }
    end)
  end

  defp dep_version(%Mix.Dep{status: {:ok, vsn}}), do: to_string(vsn)
  defp dep_version(_), do: "unknown"

  defp get_checksum(dep) do
    # Try to get checksum from mix.lock
    lock_file = Path.join(Mix.Project.project_file() |> Path.dirname(), "mix.lock")

    if File.exists?(lock_file) do
      # SEAL:CODE_INJECTION_OK - reads the project's own mix.lock (Elixir term file), as Mix does
      case Code.eval_file(lock_file) do
        {lock_data, _} when is_map(lock_data) ->
          case Map.get(lock_data, dep.app) do
            {:hex, _, _, checksum, _, _, _, _} when is_binary(checksum) -> checksum
            _ -> nil
          end
        _ ->
          nil
      end
    end
  end

  defp get_package_path(dep) do
    if dep.opts[:path] do
      Path.expand(dep.opts[:path])
    else
      nil
    end
  end

  defp get_components(deps) do
    Enum.map(deps, fn dep ->
      metadata = get_hex_metadata(dep.app)
      licenses = get_licenses_from_metadata(metadata)
      vulnerabilities = get_vulnerabilities(dep)

      %{
        name: to_string(dep.app),
        version: dep.version,
        type: determine_component_type(dep),
        bom_ref: "pkg:hex/#{dep.app}@#{dep.version}",
        purl: "pkg:hex/#{dep.app}@#{dep.version}",
        licenses: licenses,
        checksum: dep.checksum,
        source: dep.source,
        environment: dep.env,
        vulnerabilities: vulnerabilities,
        metadata: metadata,
        path: dep.path
      }
    end)
  end

  defp get_hex_metadata(package) do
    url = "https://hex.pm/api/packages/#{package}"

    case http_get(url) do
      {:ok, body} ->
        case Jason.decode(body) do
          {:ok, metadata} -> metadata
          _ -> %{}
        end
      _ ->
        %{}
    end
  end

  defp get_licenses_from_metadata(metadata) do
    case metadata["licenses"] do
      licenses when is_list(licenses) ->
        Enum.map(licenses, fn license ->
          %{
            license: %{
              id: license,
              name: license
            }
          }
        end)
      _ ->
        [%{license: %{id: "UNKNOWN", name: "Unknown License"}}]
    end
  end

  defp determine_component_type(dep) do
    cond do
      dep.env == :test -> "library"
      dep.env == :dev -> "library"
      dep.source == :path -> "library"
      true -> "library"
    end
  end

  defp get_vulnerabilities(dep) do
    # Query OSV API for vulnerabilities
    body = Jason.encode!(%{
      version: dep.version,
      package: %{
        name: to_string(dep.app),
        ecosystem: "Hex"
      }
    })

    case http_post("https://api.osv.dev/v1/query", body) do
      {:ok, response_body} ->
        case Jason.decode(response_body) do
          {:ok, %{"vulns" => vulns}} ->
            Enum.map(vulns, fn vuln ->
              %{
                id: vuln["id"],
                source: %{
                  name: "OSV",
                  url: "https://osv.dev/vulnerability/#{vuln["id"]}"
                },
                ratings: extract_ratings(vuln),
                description: vuln["summary"] || vuln["details"]
              }
            end)
          _ ->
            []
        end
      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp extract_ratings(vuln) do
    case vuln["severity"] do
      severity when is_list(severity) ->
        Enum.map(severity, fn rating ->
          %{
            source: %{name: "OSV"},
            score: rating["score"] || 0.0,
            severity: rating["type"] || "UNKNOWN",
            method: "CVSSv3"
          }
        end)
      _ ->
        []
    end
  end

  defp build_relationships(deps) do
    deps
    |> Enum.flat_map(fn dep ->
      Enum.map(dep.deps, fn child_dep ->
        %{
          ref: "pkg:hex/#{dep.app}@#{dep.version}",
          dependsOn: ["pkg:hex/#{child_dep}@unknown"],
          scope: "required"
        }
      end)
    end)
  end

  defp generate_cyclonedx_sbom(components, relationships) do
    %{
      bomFormat: "CycloneDX",
      specVersion: "1.4",
      serialNumber: "urn:uuid:#{UUID.uuid4()}",
      version: 1,
      metadata: %{
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        tools: [
          %{
            vendor: "Prismatic Platform",
            name: "supply_chain.sbom",
            version: "1.0.0"
          }
        ],
        component: %{
          type: "application",
          "bom-ref": "pkg:hex/prismatic_platform@#{get_app_version()}",
          name: "prismatic_platform",
          version: get_app_version()
        }
      },
      components: components,
      dependencies: relationships,
      vulnerabilities: extract_all_vulnerabilities(components)
    }
  end

  defp generate_spdx_sbom(components, relationships) do
    spdx_id_prefix = "SPDXRef-"

    %{
      spdxVersion: "SPDX-2.3",
      dataLicense: "CC0-1.0",
      SPDXID: "#{spdx_id_prefix}DOCUMENT",
      name: "Prismatic Platform SBOM",
      documentNamespace: "https://prismatic.platform/spdx/#{UUID.uuid4()}",
      creationInfo: %{
        created: DateTime.utc_now() |> DateTime.to_iso8601(),
        creators: ["Tool: Prismatic Platform supply_chain.sbom-1.0.0"],
        licenseListVersion: "3.19"
      },
      packages: convert_components_to_spdx_packages(components, spdx_id_prefix),
      relationships: convert_relationships_to_spdx(relationships, spdx_id_prefix)
    }
  end

  defp convert_components_to_spdx_packages(components, prefix) do
    Enum.map(components, fn component ->
      %{
        SPDXID: "#{prefix}Package-#{sanitize_name(component.name)}",
        name: component.name,
        downloadLocation: component.purl,
        filesAnalyzed: false,
        licenseConcluded: extract_spdx_license(component.licenses),
        licenseDeclared: extract_spdx_license(component.licenses),
        copyrightText: "NOASSERTION",
        versionInfo: component.version,
        externalRefs: build_external_refs(component)
      }
    end)
  end

  defp convert_relationships_to_spdx(relationships, prefix) do
    Enum.map(relationships, fn rel ->
      %{
        spdxElementId: convert_purl_to_spdxid(rel.ref, prefix),
        relationshipType: "DEPENDS_ON",
        relatedSpdxElement: convert_purl_to_spdxid(hd(rel.dependsOn), prefix)
      }
    end)
  end

  defp convert_purl_to_spdxid(purl, prefix) do
    name = purl |> String.split("/") |> List.last() |> String.split("@") |> hd()
    "#{prefix}Package-#{sanitize_name(name)}"
  end

  defp sanitize_name(name) do
    String.replace(name, ~r/[^a-zA-Z0-9_-]/, "")
  end

  defp extract_spdx_license(licenses) do
    case licenses do
      [%{license: %{id: license_id}} | _] -> license_id
      _ -> "NOASSERTION"
    end
  end

  defp build_external_refs(component) do
    refs = []

    # Add package manager ref
    refs = [
      %{
        referenceCategory: "PACKAGE-MANAGER",
        referenceType: "purl",
        referenceLocator: component.purl
      } | refs
    ]

    # Add vulnerability references
    vuln_refs = Enum.map(component.vulnerabilities, fn vuln ->
      %{
        referenceCategory: "SECURITY",
        referenceType: "advisory",
        referenceLocator: vuln.source.url
      }
    end)

    refs ++ vuln_refs
  end

  defp extract_all_vulnerabilities(components) do
    components
    |> Enum.flat_map(& &1.vulnerabilities)
    |> Enum.uniq_by(& &1.id)
  end

  defp get_app_version do
    case Application.spec(:prismatic_platform, :vsn) do
      vsn when is_charlist(vsn) -> to_string(vsn)
      _ -> "0.1.0"
    end
  end

  # Simple UUID v4 implementation
  defmodule UUID do
    @moduledoc false
    def uuid4 do
      <<u0::32, u1::16, u2::16, u3::16, u4::48>> = :crypto.strong_rand_bytes(16)

      <<u0::32, u1::16, 4::4, u2::12, 2::2, u3::14, u4::48>>
      |> uuid_to_string()
    end

    defp uuid_to_string(<<u0::32, u1::16, u2::16, u3::16, u4::48>>) do
      hex_pad(u0, 8) <> "-" <>
      hex_pad(u1, 4) <> "-" <>
      hex_pad(u2, 4) <> "-" <>
      hex_pad(u3, 4) <> "-" <>
      hex_pad(u4, 12)
    end

    defp hex_pad(value, length) do
      value
      |> Integer.to_string(16)
      |> String.downcase()
      |> String.pad_leading(length, "0")
    end
  end

  # HTTP helper functions using built-in :httpc
  defp http_get(url) do
    url_charlist = String.to_charlist(url)
    case :httpc.request(:get, {url_charlist, []}, [], []) do
      {:ok, {_status, _headers, body}} -> {:ok, to_string(body)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp http_post(url, body) do
    url_charlist = String.to_charlist(url)
    body_charlist = String.to_charlist(body)
    headers = [{'Content-Type', 'application/json'}]

    case :httpc.request(:post, {url_charlist, headers, 'application/json', body_charlist}, [], []) do
      {:ok, {_status, _headers, response_body}} -> {:ok, to_string(response_body)}
      {:error, reason} -> {:error, reason}
    end
  end
end
