defmodule Prismatic.Epistemic.SourceSpec do
  @moduledoc """
  Canonical registry of data sources for the epistemic pipeline.

  Used for:
  - Job planning
  - Rate limiting
  - Provenance tracking
  - Confidence scoring
  - Replay and audit
  - Epistemological conflict detection

  ## Wave-1 Sources

  1. `dns_resolver` - DNS lookups (A, MX, NS, TXT records)
  2. `http_fetch` - HTTP fetching (homepage, robots.txt, sitemap)
  3. `cz_ares` - Czech ARES business registry
  4. `cz_or` - Czech Commercial Register (OR.justice.cz)
  5. `github_public` - GitHub public profile lookup

  ## SourceSpec Contract

  Every source MUST define:
  - `id` - Unique identifier
  - `category` - Source category (infrastructure, registry, social_code, web)
  - `inputs` - Required input types
  - `artifacts` - Output artifact types
  - `extractions` - Data fields extracted
  - `assertions` - Claims that can be made
  - `rate_limit` - Rate limiting configuration
  - `auth` - Authentication requirements
  - `legal_mode` - Legal basis for data collection
  - `failure_modes` - Expected failure scenarios
  - `trust_profile` - Confidence and volatility settings

  ## GitLab Tracking

  - EPIC: #119 Epistemic Pipeline B+A
  - Issue: #120 EP-001 SourceSpec Registry Foundation
  """

  @type source_id :: atom()
  @type category :: :infrastructure | :registry | :web | :social_code
  @type rate_limit_strategy :: :per_domain | :global | :token_based

  @type trust_profile :: %{
          base_confidence: float(),
          volatility: :low | :medium | :high,
          notes: String.t()
        }

  @type source_spec :: %{
          id: source_id(),
          category: category(),
          inputs: [atom()],
          artifacts: [map()],
          extractions: [atom()],
          assertions: [atom()],
          rate_limit: map(),
          auth: atom() | map(),
          legal_mode: map(),
          failure_modes: [atom()],
          trust_profile: trust_profile()
        }

  @doc """
  Returns the complete registry of Wave-1 sources.
  """
  @spec wave1_sources() :: %{source_id() => source_spec()}
  def wave1_sources do
    %{
      dns_resolver: dns_resolver_spec(),
      http_fetch: http_fetch_spec(),
      cz_ares: cz_ares_spec(),
      cz_or: cz_or_spec(),
      github_public: github_public_spec()
    }
  end

  @doc """
  Get a specific source spec by ID.
  """
  @spec get(source_id()) :: source_spec() | nil
  def get(source_id) do
    Map.get(wave1_sources(), source_id)
  end

  @doc """
  List all source IDs.
  """
  @spec list_ids() :: [source_id()]
  def list_ids do
    Map.keys(wave1_sources())
  end

  @doc """
  Get sources that can handle a given input type.
  """
  @spec sources_for_input(atom()) :: [source_id()]
  def sources_for_input(input_type) do
    wave1_sources()
    |> Enum.filter(fn {_id, spec} -> input_type in spec.inputs end)
    |> Enum.map(fn {id, _spec} -> id end)
  end

  @doc """
  Get the base confidence for a source.
  """
  @spec base_confidence(source_id()) :: float()
  def base_confidence(source_id) do
    case get(source_id) do
      nil -> 0.0
      spec -> spec.trust_profile.base_confidence
    end
  end

  # === Wave-1 Source Specifications ===

  defp dns_resolver_spec do
    %{
      id: :dns_resolver,
      category: :infrastructure,
      inputs: [:domain],
      artifacts: [
        %{type: :dns_response, format: :structured, hashable: true}
      ],
      extractions: [:a_records, :aaaa_records, :mx_records, :ns_records, :txt_records],
      assertions: [:domain_resolves_to_ip, :domain_has_mx, :domain_has_nameserver],
      rate_limit: %{
        strategy: :per_domain,
        max_qps: 5
      },
      auth: :none,
      legal_mode: %{
        basis: :legitimate_interest,
        notes: "Passive technical lookup"
      },
      failure_modes: [:nx_domain, :timeout, :poisoned_response],
      trust_profile: %{
        base_confidence: 0.7,
        volatility: :medium,
        notes: "Depends on resolver + DNS TTL. Technical truth, not social."
      }
    }
  end

  defp http_fetch_spec do
    %{
      id: :http_fetch,
      category: :web,
      inputs: [:url, :domain],
      artifacts: [
        %{type: :html, format: :raw, hashable: true},
        %{type: :robots_txt, format: :raw, hashable: true},
        %{type: :sitemap, format: :xml, hashable: true}
      ],
      extractions: [:title, :meta_tags, :visible_text, :links],
      assertions: [:domain_has_web_presence, :page_mentions_entity],
      rate_limit: %{
        strategy: :per_domain,
        max_qps: 0.2
      },
      auth: :none,
      legal_mode: %{
        basis: :robots_respecting_crawl,
        notes: "No auth, no bypass"
      },
      failure_modes: [:http_403, :http_404, :bot_block, :content_variation],
      trust_profile: %{
        base_confidence: 0.4,
        volatility: :high,
        notes: "Content is mutable and performative. Web lies - that's why we want it."
      }
    }
  end

  defp cz_ares_spec do
    %{
      id: :cz_ares,
      category: :registry,
      inputs: [:ico],
      artifacts: [
        %{type: :registry_response, format: :json, hashable: true}
      ],
      extractions: [:company_name, :ico, :legal_form, :registered_address],
      assertions: [:company_exists_in_registry, :company_has_legal_form],
      rate_limit: %{
        strategy: :global,
        max_qps: 2
      },
      auth: :none,
      legal_mode: %{
        basis: :public_registry,
        notes: "Official state source"
      },
      failure_modes: [:invalid_ico, :service_unavailable],
      trust_profile: %{
        base_confidence: 0.9,
        volatility: :low,
        notes: "ARES is anchor of reality. Few data, but hard facts."
      }
    }
  end

  defp cz_or_spec do
    %{
      id: :cz_or,
      category: :registry,
      inputs: [:ico],
      artifacts: [
        %{type: :html, format: :raw, hashable: true}
      ],
      extractions: [:statutory_representatives, :registration_events],
      assertions: [:company_has_statutory_representative],
      rate_limit: %{
        strategy: :global,
        max_qps: 0.2
      },
      auth: :none,
      legal_mode: %{
        basis: :public_registry,
        notes: "Fragile HTML, no guarantees"
      },
      failure_modes: [:selector_drift, :partial_pages, :missing_sections, :maintenance],
      trust_profile: %{
        base_confidence: 0.6,
        volatility: :high,
        notes: "Good for conflicts, not for certainty. Expect this source to break illusions."
      }
    }
  end

  defp github_public_spec do
    %{
      id: :github_public,
      category: :social_code,
      inputs: [:email, :username],
      artifacts: [
        %{type: :api_response, format: :json, hashable: true}
      ],
      extractions: [:username, :public_repos, :profile_links],
      assertions: [:email_linked_to_account, :person_has_public_code_activity],
      rate_limit: %{
        strategy: :token_based,
        max_qps: 1
      },
      auth: %{
        type: :optional_token,
        env_var: "GITHUB_TOKEN"
      },
      legal_mode: %{
        basis: :public_profile,
        notes: "No scraping behind auth walls"
      },
      failure_modes: [:rate_limit, :false_positive_match],
      trust_profile: %{
        base_confidence: 0.5,
        volatility: :medium,
        notes: "Social signal, not identity. Attribution risk is non-trivial."
      }
    }
  end
end
