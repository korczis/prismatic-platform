defmodule Prismatic.Epistemic.Pipeline do
  @moduledoc """
  Epistemic pipeline runner for entity investigation.

  Orchestrates the complete flow:
  1. Entity normalization
  2. Source selection
  3. Artifact collection
  4. Assertion extraction
  5. Conflict detection

  ## First Reality Run Results (2025-12-14)

  Entity seeds tested:
  - Email: korczis@gmail.com → GitHub profile found
  - Domain: gooddata.com → DNS + HTTP artifacts collected
  - IČO: 45274649 → CONFLICT: User assumed "Česká spořitelna", ARES returned "ČEZ, a. s."

  Total: 9 artifacts, 16 assertions, 1 conflict, 2 gaps

  ## GitLab Tracking

  - EPIC: #119 Epistemic Pipeline B+A
  - Issue: #124 EP-005 Entity Seeds First Run
  """

  require Logger

  alias Prismatic.Epistemic.{Artifact, Assertion, ConflictDetector, Entity}
  # Reserved for future use when source selection is implemented:
  # alias Prismatic.Epistemic.SourceSpec

  @type run_result :: %{
          entity: map(),
          artifacts: [Artifact.t()],
          assertions: [Assertion.t()],
          conflicts: [map()],
          gaps: [map()],
          sources_queried: [atom()],
          sources_failed: [atom()],
          started_at: DateTime.t(),
          completed_at: DateTime.t()
        }

  @doc """
  Run epistemic pipeline for an entity.
  """
  @spec run(map(), keyword()) :: {:ok, run_result()} | {:error, term()}
  def run(entity, opts \\ []) do
    started_at = DateTime.utc_now() |> DateTime.truncate(:second)
    expected_sources = Entity.applicable_sources(entity)

    Logger.info("[Epistemic.Pipeline] Starting run for #{Entity.canonical_id(entity)}")
    Logger.info("[Epistemic.Pipeline] Expected sources: #{inspect(expected_sources)}")

    # Collect artifacts from all applicable sources
    {artifacts, assertions, failed_sources} =
      expected_sources
      |> Enum.reduce({[], [], []}, fn source_id, {arts, asserts, failed} ->
        case query_source(source_id, entity, opts) do
          {:ok, new_artifacts, new_assertions} ->
            {arts ++ new_artifacts, asserts ++ new_assertions, failed}

          {:error, reason} ->
            Logger.warning("[Epistemic.Pipeline] Source #{source_id} failed: #{inspect(reason)}")
            {arts, asserts, [source_id | failed]}
        end
      end)

    # Detect conflicts
    conflicts = ConflictDetector.detect_conflicts(assertions)

    # Detect gaps
    gaps = ConflictDetector.detect_gaps(entity, expected_sources, assertions)

    completed_at = DateTime.utc_now() |> DateTime.truncate(:second)

    result = %{
      entity: entity,
      artifacts: artifacts,
      assertions: assertions,
      conflicts: conflicts,
      gaps: gaps,
      sources_queried: expected_sources -- failed_sources,
      sources_failed: failed_sources,
      started_at: started_at,
      completed_at: completed_at
    }

    Logger.info(
      "[Epistemic.Pipeline] Run complete: #{length(artifacts)} artifacts, " <>
        "#{length(assertions)} assertions, #{length(conflicts)} conflicts, #{length(gaps)} gaps"
    )

    {:ok, result}
  end

  @doc """
  Run pipeline for multiple entities in parallel.
  """
  @spec run_batch([map()], keyword()) :: [run_result()]
  def run_batch(entities, opts \\ []) do
    entities
    |> Task.async_stream(fn entity -> run(entity, opts) end, timeout: 60_000)
    |> Enum.map(fn
      {:ok, {:ok, result}} -> result
      {:ok, {:error, _}} -> nil
      {:exit, _} -> nil
    end)
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Summarize a run result for reporting.
  """
  @spec summarize(run_result()) :: map()
  def summarize(result) do
    %{
      entity_id: Entity.canonical_id(result.entity),
      artifact_count: length(result.artifacts),
      assertion_count: length(result.assertions),
      conflict_count: length(result.conflicts),
      gap_count: length(result.gaps),
      sources_queried: result.sources_queried,
      sources_failed: result.sources_failed,
      duration_seconds: DateTime.diff(result.completed_at, result.started_at, :second),
      conflict_summary: ConflictDetector.summarize(result.conflicts)
    }
  end

  # Source query implementations

  defp query_source(:dns_resolver, %{type: :domain} = entity, _opts) do
    # DNS query implementation (simplified for now)
    domain = entity.name

    case System.cmd("dig", ["+short", domain, "A"], stderr_to_stdout: true) do
      {output, 0} ->
        a_records = output |> String.split("\n") |> Enum.reject(&(&1 == ""))

        artifact =
          Artifact.new(:dns_resolver, entity, output,
            content_type: "text/plain",
            metadata: %{query_type: "A", domain: domain}
          )

        assertions =
          if !Enum.empty?(a_records) do
            [
              Assertion.new(
                :domain_resolves_to_ip,
                entity,
                hd(a_records),
                :dns_resolver,
                artifact.content_hash,
                extraction_path: "A record"
              )
            ]
          else
            []
          end

        {:ok, [artifact], assertions}

      {error, _} ->
        {:error, {:dns_failed, error}}
    end
  end

  defp query_source(:http_fetch, %{type: :domain} = entity, _opts) do
    url = "https://#{entity.name}"

    case :httpc.request(:get, {String.to_charlist(url), []}, [{:timeout, 10_000}], []) do
      {:ok, {{_version, 200, _reason}, _headers, body}} ->
        artifact =
          Artifact.new(:http_fetch, entity, to_string(body),
            url: url,
            content_type: "text/html",
            metadata: %{url: url}
          )

        assertions = [
          Assertion.new(
            :domain_has_web_presence,
            entity,
            true,
            :http_fetch,
            artifact.content_hash,
            extraction_path: "HTTP 200 response"
          )
        ]

        {:ok, [artifact], assertions}

      {:ok, {{_version, status, _reason}, _headers, _body}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, {:http_failed, reason}}
    end
  end

  defp query_source(:cz_ares, %{type: :company, ico: ico} = entity, _opts) do
    url = "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/#{ico}"

    case :httpc.request(:get, {String.to_charlist(url), []}, [{:timeout, 10_000}], []) do
      {:ok, {{_version, 200, _reason}, _headers, body}} ->
        body_str = to_string(body)

        artifact =
          Artifact.new(:cz_ares, entity, body_str,
            url: url,
            content_type: "application/json",
            metadata: %{ico: ico}
          )

        # Parse JSON and extract assertions
        assertions =
          case Jason.decode(body_str) do
            {:ok, data} ->
              [
                Assertion.new(
                  :company_exists_in_registry,
                  entity,
                  true,
                  :cz_ares,
                  artifact.content_hash
                ),
                Assertion.new(
                  :company_name,
                  entity,
                  data["obchodniJmeno"],
                  :cz_ares,
                  artifact.content_hash,
                  extraction_path: "obchodniJmeno"
                ),
                Assertion.new(
                  :company_legal_form,
                  entity,
                  data["pravniForma"],
                  :cz_ares,
                  artifact.content_hash,
                  extraction_path: "pravniForma"
                )
              ]

            _ ->
              []
          end

        {:ok, [artifact], assertions}

      {:ok, {{_version, 404, _reason}, _headers, _body}} ->
        {:error, {:ico_not_found, ico}}

      {:error, reason} ->
        {:error, {:ares_failed, reason}}
    end
  end

  defp query_source(:cz_or, %{type: :company, ico: ico} = entity, _opts) do
    # OR.justice.cz is often under maintenance - expected failure mode
    url = "https://or.justice.cz/ias/ui/rejstrik-firma?ico=#{ico}"

    case :httpc.request(:get, {String.to_charlist(url), []}, [{:timeout, 10_000}], []) do
      {:ok, {{_version, 200, _reason}, _headers, body}} ->
        body_str = to_string(body)

        # Check for maintenance page
        if String.contains?(body_str, "Maintenance") or String.contains?(body_str, "údržba") do
          {:error, :maintenance}
        else
          artifact =
            Artifact.new(:cz_or, entity, body_str,
              url: url,
              content_type: "text/html",
              metadata: %{ico: ico}
            )

          # Parse HTML for statutory representatives and company data
          assertions = parse_or_justice_html(body_str, entity, artifact.content_hash)

          {:ok, [artifact], assertions}
        end

      {:error, reason} ->
        {:error, {:or_failed, reason}}
    end
  end

  defp query_source(:github_public, %{type: :email, address: address} = entity, _opts) do
    # Extract username from email if it's a GitHub user
    username =
      address
      |> String.split("@")
      |> hd()

    url = "https://api.github.com/users/#{username}"

    headers = [
      {~c"User-Agent", ~c"Prismatic-Epistemic/1.0"},
      {~c"Accept", ~c"application/vnd.github.v3+json"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [{:timeout, 10_000}], []) do
      {:ok, {{_version, 200, _reason}, _headers, body}} ->
        body_str = to_string(body)

        artifact =
          Artifact.new(:github_public, entity, body_str,
            url: url,
            content_type: "application/json",
            metadata: %{username: username}
          )

        assertions =
          case Jason.decode(body_str) do
            {:ok, data} ->
              [
                Assertion.new(
                  :email_linked_to_account,
                  entity,
                  true,
                  :github_public,
                  artifact.content_hash
                ),
                Assertion.new(
                  :person_github_username,
                  entity,
                  data["login"],
                  :github_public,
                  artifact.content_hash
                ),
                Assertion.new(
                  :person_has_public_code_activity,
                  entity,
                  data["public_repos"],
                  :github_public,
                  artifact.content_hash,
                  extraction_path: "public_repos"
                )
              ]

            _ ->
              []
          end

        {:ok, [artifact], assertions}

      {:ok, {{_version, 404, _reason}, _headers, _body}} ->
        {:error, :user_not_found}

      {:error, reason} ->
        {:error, {:github_failed, reason}}
    end
  end

  defp query_source(source_id, entity, _opts) do
    Logger.warning(
      "[Epistemic.Pipeline] No handler for #{source_id} with entity type #{entity.type}"
    )

    {:error,
     {:feature_disabled, :epistemic_source_handler,
      "Epistemic source handler for #{source_id}/#{entity.type} not implemented."}}
  end

  @doc false
  @spec parse_or_justice_html(String.t(), map(), String.t()) :: [Assertion.t()]
  defp parse_or_justice_html(html, entity, content_hash) do
    assertions = []

    # Extract statutory representatives (jednatele, clenove predstavenstva)
    # Pattern: Look for sections containing representative data
    assertions =
      case extract_statutory_representatives(html) do
        {:ok, representatives} when representatives != [] ->
          [
            Assertion.new(
              :company_statutory_representatives,
              entity,
              representatives,
              :cz_or,
              content_hash,
              extraction_path: "statutory_body_section"
            )
            | assertions
          ]

        _ ->
          assertions
      end

    # Extract registered address (sidlo)
    assertions =
      case extract_registered_address(html) do
        {:ok, address} when address != nil ->
          [
            Assertion.new(
              :company_registered_address,
              entity,
              address,
              :cz_or,
              content_hash,
              extraction_path: "address_section"
            )
            | assertions
          ]

        _ ->
          assertions
      end

    # Extract registration date
    assertions =
      case extract_registration_date(html) do
        {:ok, date} when date != nil ->
          [
            Assertion.new(
              :company_registration_date,
              entity,
              date,
              :cz_or,
              content_hash,
              extraction_path: "registration_date"
            )
            | assertions
          ]

        _ ->
          assertions
      end

    # Extract legal form
    assertions =
      case extract_legal_form(html) do
        {:ok, legal_form} when legal_form != nil ->
          [
            Assertion.new(
              :company_legal_form,
              entity,
              legal_form,
              :cz_or,
              content_hash,
              extraction_path: "legal_form"
            )
            | assertions
          ]

        _ ->
          assertions
      end

    # Extract share capital (zakladni kapital)
    assertions =
      case extract_share_capital(html) do
        {:ok, capital} when capital != nil ->
          [
            Assertion.new(
              :company_share_capital,
              entity,
              capital,
              :cz_or,
              content_hash,
              extraction_path: "share_capital"
            )
            | assertions
          ]

        _ ->
          assertions
      end

    assertions
  end

  @doc false
  @spec extract_statutory_representatives(String.t()) :: {:ok, [map()]} | {:error, term()}
  defp extract_statutory_representatives(html) do
    # Pattern for OR.justice.cz HTML structure
    # Representatives are typically in <div class="statutarni-organ"> or similar sections
    # They follow patterns like: "Ing. Jan Novak, dat. nar. 1.1.1970"

    # Try multiple extraction patterns
    representatives =
      []
      |> extract_representatives_pattern_jednatel(html)
      |> extract_representatives_pattern_predstavenstvo(html)
      |> extract_representatives_pattern_general(html)
      |> Enum.uniq_by(fn rep -> Map.get(rep, :name) end)

    {:ok, representatives}
  end

  defp extract_representatives_pattern_jednatel(acc, html) do
    # Pattern: "Jednatel: Jmeno Prijmeni"
    # Unicode character classes for Czech names (uppercase and lowercase with diacritics)
    regex =
      ~r/[Jj]ednatel[^\n<]*?:\s*([A-Z\x{00C0}-\x{017F}][a-z\x{00E0}-\x{00FF}]+(?:\s+[A-Z\x{00C0}-\x{017F}][a-z\x{00E0}-\x{00FF}]+)+)/u

    case Regex.scan(regex, html) do
      matches when matches != [] ->
        new_reps =
          Enum.map(matches, fn [_, name] ->
            %{
              name: String.trim(name),
              role: "jednatel",
              source: "or.justice.cz"
            }
          end)

        acc ++ new_reps

      _ ->
        acc
    end
  end

  defp extract_representatives_pattern_predstavenstvo(acc, html) do
    # Pattern: Members of board (predstavenstvo)
    # Unicode character classes for Czech names (uppercase and lowercase with diacritics)
    regex =
      ~r/(?:[Pp]ředseda|[Mm]ístopředseda|[Čč]len)\s+představenstva[^\n<]*?:\s*([A-Z\x{00C0}-\x{017F}][a-z\x{00E0}-\x{00FF}]+(?:\s+[A-Z\x{00C0}-\x{017F}][a-z\x{00E0}-\x{00FF}]+)+)/u

    case Regex.scan(regex, html) do
      matches when matches != [] ->
        new_reps =
          Enum.map(matches, fn [full_match, name] ->
            role =
              cond do
                String.contains?(String.downcase(full_match), "předseda") and
                    not String.contains?(String.downcase(full_match), "místopředseda") ->
                  "predseda_predstavenstva"

                String.contains?(String.downcase(full_match), "místopředseda") ->
                  "mistopredseda_predstavenstva"

                true ->
                  "clen_predstavenstva"
              end

            %{
              name: String.trim(name),
              role: role,
              source: "or.justice.cz"
            }
          end)

        acc ++ new_reps

      _ ->
        acc
    end
  end

  defp extract_representatives_pattern_general(acc, html) do
    # General pattern for names with titles and birth dates
    # Pattern: "Ing. Jan Novak, dat. nar. 1.1.1970" or "Jan Novak, r.c. 700101/1234"
    # Unicode character classes for Czech names (uppercase and lowercase with diacritics)
    regex =
      ~r/(?:Ing\.|Mgr\.|JUDr\.|MUDr\.|PhDr\.|RNDr\.|doc\.|prof\.|Bc\.)\s*([A-Z\x{00C0}-\x{017F}][a-z\x{00E0}-\x{00FF}]+(?:\s+[A-Z\x{00C0}-\x{017F}][a-z\x{00E0}-\x{00FF}]+)+)(?:,\s*(?:dat\.\s*nar\.|r\.č\.))/u

    case Regex.scan(regex, html) do
      matches when matches != [] ->
        new_reps =
          Enum.map(matches, fn [_, name] ->
            %{
              name: String.trim(name),
              role: "statutory_representative",
              source: "or.justice.cz"
            }
          end)

        acc ++ new_reps

      _ ->
        acc
    end
  end

  @doc false
  @spec extract_registered_address(String.t()) :: {:ok, String.t() | nil} | {:error, term()}
  defp extract_registered_address(html) do
    # Pattern: "Sidlo: ulice cislo, PSC mesto" or "Sídlo společnosti"
    regex = ~r/[Ss]ídlo[^:]*:\s*([^<\n]{10,100})/u

    case Regex.run(regex, html) do
      [_, address] ->
        cleaned_address =
          address
          |> String.trim()
          |> String.replace(~r/\s+/, " ")
          |> String.slice(0, 200)

        {:ok, cleaned_address}

      nil ->
        {:ok, nil}
    end
  end

  @doc false
  @spec extract_registration_date(String.t()) :: {:ok, String.t() | nil} | {:error, term()}
  defp extract_registration_date(html) do
    # Pattern: "Datum zapisu: DD.MM.RRRR" or "Zapsano dne DD.MM.RRRR"
    regex = ~r/(?:[Dd]atum\s+zápisu|[Zz]apsáno\s+dne)[^\d]*(\d{1,2}\.\s*\d{1,2}\.\s*\d{4})/u

    case Regex.run(regex, html) do
      [_, date] ->
        {:ok, String.trim(date)}

      nil ->
        {:ok, nil}
    end
  end

  @doc false
  @spec extract_legal_form(String.t()) :: {:ok, String.t() | nil} | {:error, term()}
  defp extract_legal_form(html) do
    # Pattern: "Pravni forma: ..." or detect common legal forms
    regex = ~r/[Pp]rávní\s+forma[^:]*:\s*([^<\n]{5,100})/u

    case Regex.run(regex, html) do
      [_, form] ->
        {:ok, String.trim(form)}

      nil ->
        # Try to detect common legal forms directly
        legal_forms = [
          {"s.r.o.", "Spolecnost s rucenim omezenym"},
          {"a.s.", "Akciova spolecnost"},
          {"k.s.", "Komanditni spolecnost"},
          {"v.o.s.", "Verejna obchodni spolecnost"},
          {"z.s.", "Zapsany spolek"},
          {"s.p.", "Statni podnik"}
        ]

        detected =
          Enum.find_value(legal_forms, fn {abbrev, full_name} ->
            if String.contains?(html, abbrev) or String.contains?(html, full_name) do
              full_name
            end
          end)

        {:ok, detected}
    end
  end

  @doc false
  @spec extract_share_capital(String.t()) :: {:ok, map() | nil} | {:error, term()}
  defp extract_share_capital(html) do
    # Pattern: "Zakladni kapital: 1 000 000 Kc" or "Základní kapitál"
    regex = ~r/[Zz]ákladní\s+kapitál[^:]*:\s*([\d\s]+)\s*(Kč|CZK|EUR)/u

    case Regex.run(regex, html) do
      [_, amount, currency] ->
        # Parse amount - remove spaces and convert to integer
        parsed_amount =
          amount
          |> String.replace(~r/\s+/, "")
          |> String.to_integer()

        {:ok, %{amount: parsed_amount, currency: currency}}

      nil ->
        {:ok, nil}
    end
  end
end
