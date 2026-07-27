# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Investigations.IRResult do
  @moduledoc """
  IRResult schema for individual agent results in epistemic runs.

  An IRResult represents a single piece of output from an agent during an
  epistemic run. It captures OSINT data, analysis results, confidence scores,
  and evidence for the final report synthesis.

  ## Artifact Types

  - `:osint_data` - Raw OSINT collection (emails, profiles, records)
  - `:analysis` - Processed analysis (risk assessment, patterns)
  - `:score` - Quantitative scoring (confidence, risk, quality)
  - `:evidence` - Evidence items for epistemic reasoning
  - `:metadata` - Supporting metadata and context

  ## Confidence Scoring

  The `confidence` field (0.0-1.0) represents:
  - 0.0-0.3: Low confidence (unverified, sparse data)
  - 0.3-0.7: Medium confidence (partial verification)
  - 0.7-0.9: High confidence (multiple sources)
  - 0.9-1.0: Very high confidence (verified, authoritative)

  ## Data Structure

  The `data` field contains agent-specific JSON with:
  - Source information
  - Extracted facts
  - Links and references
  - Timestamps and metadata

  ## Examples

      # OSINT artifact
      %IRResult{}
      |> IRResult.changeset(%{
        run_id: run_id,
        agent_id: "email-intelligence-specialist",
        artifact_type: :osint_data,
        confidence: 0.85,
        data: %{
          email: "john@example.com",
          sources: ["haveibeenpwned", "hunter.io"],
          breaches: 3,
          verified: true
        }
      })
      |> Repo.insert()

      # Analysis result
      %IRResult{}
      |> IRResult.changeset(%{
        run_id: run_id,
        agent_id: "risk-intelligence-commander",
        artifact_type: :analysis,
        confidence: 0.75,
        data: %{
          risk_level: "medium",
          factors: ["data_breaches", "public_exposure"],
          recommendation: "Monitor for suspicious activity"
        }
      })
      |> Repo.insert()
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Investigations.EpistemicRun

  @type artifact_type :: :osint_data | :analysis | :score | :evidence | :metadata
  @type confidence :: float()

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          run_id: Ecto.UUID.t(),
          agent_id: String.t(),
          artifact_type: artifact_type(),
          confidence: confidence(),
          data: map(),
          source: String.t() | nil,
          timestamp: DateTime.t(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ir_results" do
    belongs_to :epistemic_run, EpistemicRun, foreign_key: :run_id

    field :agent_id, :string

    field :artifact_type, Ecto.Enum,
      values: [:osint_data, :analysis, :score, :evidence, :metadata]

    field :confidence, :float
    field :data, :map
    field :source, :string
    field :timestamp, :utc_datetime
    field :metadata, :map, default: %{}

    # ADR-028 W3: SHA-256 hashes of the raw provenance artifacts this
    # result was derived from (logical references into provenance_artifacts)
    field :artifact_hashes, {:array, :string}, default: []

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for an IRResult.

  ## Validations

  - `run_id` - required, must reference existing run
  - `agent_id` - required, 1-255 characters
  - `artifact_type` - required
  - `confidence` - required, 0.0-1.0
  - `data` - required, must be a map
  - `source` - optional, max 500 characters
  - `timestamp` - optional, defaults to now

  ## Examples

      iex> IRResult.changeset(%IRResult{}, %{
      ...>   run_id: run_id,
      ...>   agent_id: "osint-1",
      ...>   artifact_type: :osint_data,
      ...>   confidence: 0.9,
      ...>   data: %{result: "value"}
      ...> })
      %Ecto.Changeset{valid?: true}

      iex> IRResult.changeset(%IRResult{}, %{confidence: 1.5})
      %Ecto.Changeset{valid?: false}
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(result, attrs) do
    result
    |> cast(attrs, [
      :run_id,
      :agent_id,
      :artifact_type,
      :confidence,
      :data,
      :source,
      :timestamp,
      :metadata,
      :artifact_hashes
    ])
    |> validate_required([:run_id, :agent_id, :artifact_type, :confidence, :data])
    |> validate_length(:agent_id, min: 1, max: 255)
    |> validate_length(:source, max: 500)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_data_is_map()
    |> validate_artifact_hashes()
    |> put_timestamp()
    |> foreign_key_constraint(:run_id)
  end

  # ADR-028 W3: every custody hash must be a lowercase SHA-256 hex digest
  defp validate_artifact_hashes(changeset) do
    hashes = get_field(changeset, :artifact_hashes) || []

    if Enum.all?(hashes, &(is_binary(&1) and Regex.match?(~r/^[a-f0-9]{64}$/, &1))) do
      changeset
    else
      add_error(
        changeset,
        :artifact_hashes,
        "every entry must be a lowercase SHA-256 hex digest (ADR-028 W3)"
      )
    end
  end

  @doc """
  Create OSINT data artifact.

  ## Examples

      iex> IRResult.create_osint_data(run_id, "agent-1", 0.8, %{source: "web"})
      %Ecto.Changeset{valid?: true}
  """
  @spec create_osint_data(Ecto.UUID.t(), String.t(), float(), map(), keyword()) ::
          Ecto.Changeset.t()
  @spec create_osint_data(term(), term(), term(), term(), term()) ::
          {:ok, term()} | {:error, term()}
  def create_osint_data(run_id, agent_id, confidence, data, opts \\ []) do
    %__MODULE__{}
    |> changeset(%{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: :osint_data,
      confidence: confidence,
      data: data,
      source: Keyword.get(opts, :source),
      metadata: Keyword.get(opts, :metadata, %{})
    })
  end

  @doc """
  Create analysis artifact.

  ## Examples

      iex> IRResult.create_analysis(run_id, "analyzer-1", 0.75, %{risk: "medium"})
      %Ecto.Changeset{valid?: true}
  """
  @spec create_analysis(Ecto.UUID.t(), String.t(), float(), map(), keyword()) ::
          Ecto.Changeset.t()
  @spec create_analysis(term(), term(), term(), term(), term()) ::
          {:ok, term()} | {:error, term()}
  def create_analysis(run_id, agent_id, confidence, data, opts \\ []) do
    %__MODULE__{}
    |> changeset(%{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: :analysis,
      confidence: confidence,
      data: data,
      source: Keyword.get(opts, :source),
      metadata: Keyword.get(opts, :metadata, %{})
    })
  end

  @doc """
  Create evidence artifact for epistemic reasoning.

  ## Examples

      iex> IRResult.create_evidence(run_id, "agent-1", 0.9, %{fact: "verified"})
      %Ecto.Changeset{valid?: true}
  """
  @spec create_evidence(Ecto.UUID.t(), String.t(), float(), map(), keyword()) ::
          Ecto.Changeset.t()
  @spec create_evidence(term(), term(), term(), term(), term()) ::
          {:ok, term()} | {:error, term()}
  def create_evidence(run_id, agent_id, confidence, data, opts \\ []) do
    %__MODULE__{}
    |> changeset(%{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: :evidence,
      confidence: confidence,
      data: data,
      source: Keyword.get(opts, :source),
      metadata: Keyword.get(opts, :metadata, %{})
    })
  end

  # OSINT Validation Helpers

  @doc """
  Validates email format and extracts domain information.

  Returns enriched email data including domain, TLD, and validation status.

  ## Examples

      iex> IRResult.validate_email_artifact("john@example.com")
      {:ok, %{
        email: "john@example.com",
        local: "john",
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        tld: "com",
        valid: true
      }}

      iex> IRResult.validate_email_artifact("invalid-email")
      {:error, :invalid_email_format}

      iex> IRResult.validate_email_artifact("test@suspicious-domain.xyz")
      {:ok, %{
        email: "test@suspicious-domain.xyz",
        local: "test",
        domain: "suspicious-domain.xyz",
        tld: "xyz",
        valid: true,
        warnings: ["suspicious TLD: .xyz"]
      }}
  """
  @spec validate_email_artifact(String.t()) ::
          {:ok, map()} | {:error, :invalid_email_format | :empty_email}
  def validate_email_artifact(email) when is_binary(email) do
    case String.trim(email) do
      "" ->
        {:error, :empty_email}

      trimmed ->
        email_regex = ~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/

        if String.match?(trimmed, email_regex) do
          [local, domain] = String.split(trimmed, "@", parts: 2)
          domain_parts = String.split(domain, ".")
          tld = List.last(domain_parts)

          result = %{
            email: trimmed,
            local: local,
            domain: domain,
            tld: tld,
            valid: true
          }

          # Check for suspicious patterns
          warnings = []

          warnings =
            if tld in ~w(xyz top gq tk ml ga cf) do
              ["suspicious TLD: .#{tld}" | warnings]
            else
              warnings
            end

          warnings =
            if String.contains?(domain, ["temp", "disposable", "throwaway"]) do
              ["potentially disposable domain" | warnings]
            else
              warnings
            end

          result =
            if warnings != [] do
              Map.put(result, :warnings, Enum.reverse(warnings))
            else
              result
            end

          {:ok, result}
        else
          {:error, :invalid_email_format}
        end
    end
  end

  @doc """
  Validates domain and checks for suspicious patterns.

  Returns domain information including TLD, subdomain analysis, and security warnings.

  ## Examples

      iex> IRResult.validate_domain_artifact("example.com")
      {:ok, %{
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        tld: "com",
        subdomain: nil,
        valid: true
      }}

      iex> IRResult.validate_domain_artifact("www.example.co.uk")
      {:ok, %{
        domain: "example.co.uk",
        tld: "uk",
        subdomain: "www",
        valid: true
      }}

      iex> IRResult.validate_domain_artifact("phishing-site.tk")
      {:ok, %{
        domain: "phishing-site.tk",
        tld: "tk",
        subdomain: nil,
        valid: true,
        warnings: ["suspicious TLD: .tk", "domain contains keyword: phishing"]
      }}

      iex> IRResult.validate_domain_artifact("invalid..domain")
      {:error, :invalid_domain_format}
  """
  @spec validate_domain_artifact(String.t()) ::
          {:ok, map()} | {:error, :invalid_domain_format | :empty_domain}
  def validate_domain_artifact(domain) when is_binary(domain) do
    case String.trim(domain) do
      "" ->
        {:error, :empty_domain}

      trimmed ->
        domain_regex = ~r/^(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$/

        if String.match?(trimmed, domain_regex) do
          parts = String.split(trimmed, ".")
          tld = List.last(parts)

          # Extract domain and subdomain
          {domain_name, subdomain} =
            case length(parts) do
              2 ->
                {trimmed, nil}

              _ ->
                # Handle multi-level TLDs like .co.uk
                if tld in ~w(uk au nz) and length(parts) >= 3 do
                  second_level = Enum.at(parts, -2)

                  if second_level in ~w(co gov edu org ac) do
                    domain_parts = Enum.slice(parts, -3..-1)
                    subdomain_parts = Enum.slice(parts, 0..(length(parts) - 4))
                    {Enum.join(domain_parts, "."), Enum.join(subdomain_parts, ".")}
                  else
                    domain_parts = Enum.slice(parts, -2..-1)
                    subdomain_parts = Enum.slice(parts, 0..(length(parts) - 3))
                    {Enum.join(domain_parts, "."), Enum.join(subdomain_parts, ".")}
                  end
                else
                  domain_parts = Enum.slice(parts, -2..-1)
                  subdomain_parts = Enum.slice(parts, 0..(length(parts) - 3))
                  {Enum.join(domain_parts, "."), Enum.join(subdomain_parts, ".")}
                end
            end

          result = %{
            domain: domain_name,
            tld: tld,
            subdomain: if(subdomain == "", do: nil, else: subdomain),
            valid: true
          }

          # Check for suspicious patterns
          warnings = []

          warnings =
            if tld in ~w(xyz top gq tk ml ga cf) do
              ["suspicious TLD: .#{tld}" | warnings]
            else
              warnings
            end

          suspicious_keywords = ~w(phishing scam fake fraud malware virus trojan hack)

          warnings =
            Enum.reduce(suspicious_keywords, warnings, fn keyword, acc ->
              if String.contains?(String.downcase(trimmed), keyword) do
                ["domain contains keyword: #{keyword}" | acc]
              else
                acc
              end
            end)

          result =
            if warnings != [] do
              Map.put(result, :warnings, Enum.reverse(warnings))
            else
              result
            end

          {:ok, result}
        else
          {:error, :invalid_domain_format}
        end
    end
  end

  @doc """
  Extracts MX records pattern for email reputation analysis.

  Returns MX pattern analysis including provider detection and reputation indicators.

  ## Examples

      iex> IRResult.extract_mx_patterns("gmail.com")
      {:ok, %{
        domain: "gmail.com",
        provider_detected: "Google Gmail",
        reputation: :high,
        mx_pattern: "google"
      }}

      iex> IRResult.extract_mx_patterns("example.com")
      {:ok, %{
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        provider_detected: :unknown,
        reputation: :unknown,
        mx_pattern: nil
      }}
  """
  @spec extract_mx_patterns(String.t()) :: {:ok, map()} | {:error, :invalid_domain}
  def extract_mx_patterns(domain) when is_binary(domain) do
    case validate_domain_artifact(domain) do
      {:ok, domain_data} ->
        # Pattern-based provider detection (simplified - real implementation would query DNS)
        known_providers = %{
          "gmail" => %{name: "Google Gmail", reputation: :high},
          "google" => %{name: "Google Workspace", reputation: :high},
          "outlook" => %{name: "Microsoft Outlook", reputation: :high},
          "microsoft" => %{name: "Microsoft 365", reputation: :high},
          "yahoo" => %{name: "Yahoo Mail", reputation: :medium},
          "proton" => %{name: "ProtonMail", reputation: :high},
          "zoho" => %{name: "Zoho Mail", reputation: :medium}
        }

        detected =
          Enum.find(known_providers, fn {pattern, _info} ->
            String.contains?(String.downcase(domain), pattern)
          end)

        result =
          case detected do
            {pattern, info} ->
              %{
                domain: domain_data.domain,
                provider_detected: info.name,
                reputation: info.reputation,
                mx_pattern: pattern
              }

            nil ->
              %{
                domain: domain_data.domain,
                provider_detected: :unknown,
                reputation: :unknown,
                mx_pattern: nil
              }
          end

        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Validates Czech ICO format (8 digits with checksum).

  Returns ICO validation result with checksum verification.

  ## Examples

      iex> IRResult.validate_ico_artifact("12345678")
      {:ok, %{ico: "12345678", valid: true, checksum_valid: true}}

      iex> IRResult.validate_ico_artifact("1234567")
      {:error, :invalid_ico_length}

      iex> IRResult.validate_ico_artifact("abcd1234")
      {:error, :invalid_ico_format}

      iex> IRResult.validate_ico_artifact("12345670")
      {:ok, %{ico: "12345670", valid: false, checksum_valid: false}}
  """
  @spec validate_ico_artifact(String.t()) ::
          {:ok, map()}
          | {:error, :invalid_ico_format | :invalid_ico_length | :empty_ico}
  def validate_ico_artifact(ico) when is_binary(ico) do
    case String.trim(ico) do
      "" ->
        {:error, :empty_ico}

      trimmed ->
        if String.match?(trimmed, ~r/^\d{8}$/) do
          # Czech ICO checksum algorithm
          checksum_valid = validate_ico_checksum(trimmed)

          {:ok,
           %{
             ico: trimmed,
             valid: checksum_valid,
             checksum_valid: checksum_valid
           }}
        else
          if String.length(trimmed) != 8 do
            {:error, :invalid_ico_length}
          else
            {:error, :invalid_ico_format}
          end
        end
    end
  end

  @doc """
  Validates business registration patterns.

  Returns business data validation with required fields check.

  ## Examples

      iex> IRResult.validate_business_artifact(%{
      ...>   name: "Example s.r.o.",
      ...>   ico: "12345678",
      ...>   registered_address: "Prague"
      ...> })
      {:ok, %{
        valid: true,
        has_name: true,
        has_ico: true,
        has_address: true,
        legal_form: "s.r.o."
      }}

      iex> IRResult.validate_business_artifact(%{name: "Test"})
      {:ok, %{
        valid: false,
        has_name: true,
        has_ico: false,
        has_address: false,
        missing_fields: [:ico, :registered_address]
      }}

      iex> IRResult.validate_business_artifact("invalid")
      {:error, :not_a_map}
  """
  @spec validate_business_artifact(map()) ::
          {:ok, map()} | {:error, :not_a_map}
  def validate_business_artifact(business_data) when is_map(business_data) do
    required_fields = [:name, :ico, :registered_address]

    field_checks = %{
      has_name: Map.has_key?(business_data, :name) and business_data.name != nil,
      has_ico: Map.has_key?(business_data, :ico) and business_data.ico != nil,
      has_address:
        Map.has_key?(business_data, :registered_address) and
          business_data.registered_address != nil
    }

    missing =
      Enum.filter(required_fields, fn field ->
        field_check_key = safe_to_field_check_atom("has_#{field}")
        not Map.get(field_checks, field_check_key, false)
      end)

    valid = Enum.empty?(missing)

    result =
      Map.merge(field_checks, %{valid: valid})
      |> then(fn r ->
        if valid do
          r
        else
          Map.put(r, :missing_fields, missing)
        end
      end)

    # Detect legal form from name
    result =
      if field_checks.has_name do
        legal_forms = ~w(s.r.o. a.s. v.o.s. k.s. OSVČ)

        detected =
          Enum.find(legal_forms, fn form ->
            String.contains?(business_data.name, form)
          end)

        if detected do
          Map.put(result, :legal_form, detected)
        else
          result
        end
      else
        result
      end

    {:ok, result}
  end

  def validate_business_artifact(_), do: {:error, :not_a_map}

  # Memory Safety: Known field check atoms for business validation
  @known_field_checks MapSet.new([:has_name, :has_ico, :has_address, :has_registered_address])

  defp safe_to_field_check_atom(field_str) when is_binary(field_str) do
    # ZERO:SAFE - check existence before converting
    field_atom = String.to_existing_atom(field_str)

    if MapSet.member?(@known_field_checks, field_atom) do
      field_atom
    else
      require Logger

      Logger.error("IR Result: Unknown field check rejected",
        field_check: field_str,
        error_id: "IR_UNKNOWN_FIELD_CHECK",
        action: "Add field to @known_field_checks whitelist if legitimate"
      )

      # Will cause Map.get to return false
      :unknown_field
    end
  end

  @doc """
  Validates IP address and extracts geographical patterns.

  Returns IP validation with version detection and basic geo inference.

  ## Examples

      iex> IRResult.validate_ip_artifact("192.168.1.1")
      {:ok, %{
        ip: "192.168.1.1",
        version: :ipv4,
        valid: true,
        private: true,
        class: "C"
      }}

      iex> IRResult.validate_ip_artifact("8.8.8.8")
      {:ok, %{
        ip: "8.8.8.8",
        version: :ipv4,
        valid: true,
        private: false,
        class: "A"
      }}

      iex> IRResult.validate_ip_artifact("2001:db8::1")
      {:ok, %{ip: "2001:db8::1", version: :ipv6, valid: true}}

      iex> IRResult.validate_ip_artifact("invalid-ip")
      {:error, :invalid_ip_format}
  """
  @spec validate_ip_artifact(String.t()) ::
          {:ok, map()} | {:error, :invalid_ip_format | :empty_ip}
  def validate_ip_artifact(ip) when is_binary(ip) do
    case String.trim(ip) do
      "" ->
        {:error, :empty_ip}

      trimmed ->
        cond do
          # IPv4
          String.match?(trimmed, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/) ->
            parts = String.split(trimmed, ".") |> Enum.map(&String.to_integer/1)

            if Enum.all?(parts, &(&1 >= 0 and &1 <= 255)) do
              first_octet = List.first(parts)

              result = %{
                ip: trimmed,
                version: :ipv4,
                valid: true,
                private: private_ipv4?(parts),
                class: classify_ipv4(first_octet)
              }

              {:ok, result}
            else
              {:error, :invalid_ip_format}
            end

          # IPv6 (simplified check)
          String.contains?(trimmed, ":") ->
            # Basic IPv6 validation
            if String.match?(trimmed, ~r/^[0-9a-fA-F:]+$/) do
              {:ok, %{ip: trimmed, version: :ipv6, valid: true}}
            else
              {:error, :invalid_ip_format}
            end

          true ->
            {:error, :invalid_ip_format}
        end
    end
  end

  @doc """
  Validates country codes (ISO 3166).

  Returns country code validation with format detection.

  ## Examples

      iex> IRResult.validate_country_code("CZ")
      {:ok, %{code: "CZ", format: :alpha2, valid: true}}

      iex> IRResult.validate_country_code("CZE")
      {:ok, %{code: "CZE", format: :alpha3, valid: true}}

      iex> IRResult.validate_country_code("203")
      {:ok, %{code: "203", format: :numeric, valid: true}}

      iex> IRResult.validate_country_code("XX")
      {:ok, %{code: "XX", format: :alpha2, valid: false, warning: "unknown country code"}}

      iex> IRResult.validate_country_code("INVALID")
      {:error, :invalid_country_code_format}
  """
  @spec validate_country_code(String.t()) ::
          {:ok, map()} | {:error, :invalid_country_code_format | :empty_code}
  def validate_country_code(code) when is_binary(code) do
    case String.trim(code) |> String.upcase() do
      "" ->
        {:error, :empty_code}

      trimmed ->
        cond do
          # Alpha-2 (CZ, US, GB)
          String.match?(trimmed, ~r/^[A-Z]{2}$/) ->
            # Common country codes for validation
            known_codes = ~w(CZ SK US GB DE FR IT ES PL)

            if trimmed in known_codes do
              {:ok, %{code: trimmed, format: :alpha2, valid: true}}
            else
              {:ok,
               %{
                 code: trimmed,
                 format: :alpha2,
                 valid: false,
                 warning: "unknown country code"
               }}
            end

          # Alpha-3 (CZE, USA, GBR)
          String.match?(trimmed, ~r/^[A-Z]{3}$/) ->
            known_codes = ~w(CZE SVK USA GBR DEU FRA ITA ESP POL)

            if trimmed in known_codes do
              {:ok, %{code: trimmed, format: :alpha3, valid: true}}
            else
              {:ok,
               %{
                 code: trimmed,
                 format: :alpha3,
                 valid: false,
                 warning: "unknown country code"
               }}
            end

          # Numeric (203, 840, 826)
          String.match?(trimmed, ~r/^\d{3}$/) ->
            {:ok, %{code: trimmed, format: :numeric, valid: true}}

          true ->
            {:error, :invalid_country_code_format}
        end
    end
  end

  @doc """
  Detects social media platform from URL or handle.

  Returns platform detection with confidence score.

  ## Examples

      iex> IRResult.detect_social_platform("https://twitter.com/username")
      {:ok, %{platform: :twitter, confidence: :high, handle: "username"}}

      iex> IRResult.detect_social_platform("@linkedin_user")
      {:ok, %{platform: :linkedin, confidence: :medium, handle: "linkedin_user"}}

      iex> IRResult.detect_social_platform("facebook.com/profile/123")
      {:ok, %{platform: :facebook, confidence: :high, profile_id: "123"}}

      iex> IRResult.detect_social_platform("unknown-site.com")
      {:ok, %{platform: :unknown, confidence: :low}}
  """
  @spec detect_social_platform(String.t()) ::
          {:ok, map()} | {:error, :empty_input}
  def detect_social_platform(url_or_handle) when is_binary(url_or_handle) do
    case String.trim(url_or_handle) do
      "" ->
        {:error, :empty_input}

      trimmed ->
        lower = String.downcase(trimmed)

        cond do
          String.contains?(lower, ["twitter.com", "x.com"]) ->
            handle = extract_handle_from_url(trimmed, ~r{(?:twitter\.com|x\.com)/([^/?]+)})
            {:ok, %{platform: :twitter, confidence: :high, handle: handle}}

          String.contains?(lower, "linkedin.com") ->
            handle = extract_handle_from_url(trimmed, ~r{linkedin\.com/in/([^/?]+)})
            {:ok, %{platform: :linkedin, confidence: :high, handle: handle}}

          String.contains?(lower, "facebook.com") ->
            profile_id = extract_handle_from_url(trimmed, ~r{facebook\.com/(?:profile/)?([^/?]+)})
            {:ok, %{platform: :facebook, confidence: :high, profile_id: profile_id}}

          String.contains?(lower, "instagram.com") ->
            handle = extract_handle_from_url(trimmed, ~r{instagram\.com/([^/?]+)})
            {:ok, %{platform: :instagram, confidence: :high, handle: handle}}

          String.contains?(lower, "github.com") ->
            handle = extract_handle_from_url(trimmed, ~r{github\.com/([^/?]+)})
            {:ok, %{platform: :github, confidence: :high, handle: handle}}

          String.starts_with?(trimmed, "@") ->
            # Handle-only format (platform ambiguous)
            handle = String.trim_leading(trimmed, "@")
            {:ok, %{platform: :linkedin, confidence: :medium, handle: handle}}

          true ->
            {:ok, %{platform: :unknown, confidence: :low}}
        end
    end
  end

  @doc """
  Validates social media handle format for specific platform.

  Returns handle validation with platform-specific rules.

  ## Examples

      iex> IRResult.validate_social_handle(:twitter, "valid_handle123")
      {:ok, %{platform: :twitter, handle: "valid_handle123", valid: true}}

      iex> IRResult.validate_social_handle(:twitter, "invalid handle!")
      {:error, :invalid_handle_format}

      iex> IRResult.validate_social_handle(:github, "user-name_123")
      {:ok, %{platform: :github, handle: "user-name_123", valid: true}}

      iex> IRResult.validate_social_handle(:unknown_platform, "handle")
      {:error, :unsupported_platform}
  """
  @spec validate_social_handle(atom(), String.t()) ::
          {:ok, map()} | {:error, :invalid_handle_format | :unsupported_platform | :empty_handle}
  def validate_social_handle(platform, handle)
      when is_atom(platform) and is_binary(handle) do
    case String.trim(handle) do
      "" ->
        {:error, :empty_handle}

      trimmed ->
        # Remove @ prefix if present
        cleaned = String.trim_leading(trimmed, "@")

        case platform do
          :twitter ->
            if String.match?(cleaned, ~r/^[a-zA-Z0-9_]{1,15}$/) do
              {:ok, %{platform: :twitter, handle: cleaned, valid: true}}
            else
              {:error, :invalid_handle_format}
            end

          :linkedin ->
            if String.match?(cleaned, ~r/^[a-zA-Z0-9_-]{3,100}$/) do
              {:ok, %{platform: :linkedin, handle: cleaned, valid: true}}
            else
              {:error, :invalid_handle_format}
            end

          :instagram ->
            if String.match?(cleaned, ~r/^[a-zA-Z0-9._]{1,30}$/) do
              {:ok, %{platform: :instagram, handle: cleaned, valid: true}}
            else
              {:error, :invalid_handle_format}
            end

          :github ->
            if String.match?(cleaned, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,38}$/) do
              {:ok, %{platform: :github, handle: cleaned, valid: true}}
            else
              {:error, :invalid_handle_format}
            end

          _ ->
            {:error, :unsupported_platform}
        end
    end
  end

  # Private Helper Functions

  @spec validate_data_is_map(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_data_is_map(changeset) do
    case get_field(changeset, :data) do
      data when is_map(data) -> changeset
      _ -> add_error(changeset, :data, "must be a map")
    end
  end

  @spec put_timestamp(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp put_timestamp(changeset) do
    case get_field(changeset, :timestamp) do
      nil -> put_change(changeset, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
      _ -> changeset
    end
  end

  # Czech ICO checksum validation
  @spec validate_ico_checksum(String.t()) :: boolean()
  defp validate_ico_checksum(ico) do
    digits =
      String.graphemes(ico)
      |> Enum.map(&String.to_integer/1)

    # Weights for positions 0-6
    weights = [8, 7, 6, 5, 4, 3, 2]

    checksum_digit = List.last(digits)
    first_seven = Enum.slice(digits, 0..6)

    weighted_sum =
      Enum.zip(first_seven, weights)
      |> Enum.reduce(0, fn {digit, weight}, acc -> acc + digit * weight end)

    remainder = rem(weighted_sum, 11)

    calculated_checksum =
      case remainder do
        0 -> 1
        1 -> 0
        n -> 11 - n
      end

    calculated_checksum == checksum_digit
  end

  # Check if IPv4 is private
  @spec private_ipv4?(list(integer())) :: boolean()
  defp private_ipv4?([first, second | _rest]) do
    cond do
      # 10.0.0.0/8
      first == 10 -> true
      # 172.16.0.0/12
      first == 172 and second >= 16 and second <= 31 -> true
      # 192.168.0.0/16
      first == 192 and second == 168 -> true
      # 127.0.0.0/8 (loopback)
      first == 127 -> true
      true -> false
    end
  end

  # Classify IPv4 by class
  @spec classify_ipv4(integer()) :: String.t()
  defp classify_ipv4(first_octet) do
    cond do
      first_octet >= 1 and first_octet <= 126 -> "A"
      first_octet >= 128 and first_octet <= 191 -> "B"
      first_octet >= 192 and first_octet <= 223 -> "C"
      first_octet >= 224 and first_octet <= 239 -> "D (Multicast)"
      first_octet >= 240 and first_octet <= 255 -> "E (Reserved)"
      true -> "Unknown"
    end
  end

  # Extract handle from URL using regex
  @spec extract_handle_from_url(String.t(), Regex.t()) :: String.t() | nil
  defp extract_handle_from_url(url, regex) do
    case Regex.run(regex, url) do
      [_full, handle] -> handle
      _ -> nil
    end
  end
end
