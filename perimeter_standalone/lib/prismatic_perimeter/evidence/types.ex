defmodule PrismaticPerimeterWeb.Evidence.Types do
  @moduledoc """
  Type definitions and protocols for the Evidence Management System.

  Provides structured types for evidence collection, chain-of-custody tracking,
  and legal compliance requirements. All types enforce data integrity through
  cryptographic hashing and immutability constraints.

  ## Evidence Categories

  - **Discovery Evidence**: DNS records, subdomains, certificates, network scans
  - **Assessment Evidence**: Risk calculations, compliance evaluations, vulnerability findings
  - **Snapshot Evidence**: Point-in-time attack surface captures
  - **Change Evidence**: Detected modifications to monitored assets
  - **Threat Intelligence Evidence**: IOC matches, threat actor correlations

  ## Compliance Standards

  Evidence types are designed for compliance with:
  - NIS2 Directive (EU 2022/2555)
  - Czech ZKB 264/2025 Sb.
  - GDPR audit trail requirements
  - Court-admissible evidence standards
  """

  @type evidence_id :: String.t()
  @type hash :: String.t()
  @type timestamp :: DateTime.t()
  @type domain :: String.t()

  @type evidence_category ::
          :dns_discovery
          | :certificate_discovery
          | :network_scan
          | :service_fingerprint
          | :vulnerability_finding
          | :risk_assessment
          | :compliance_evaluation
          | :attack_surface_snapshot
          | :change_detection
          | :threat_intelligence
          | :historical_record

  @type evidence_status :: :collected | :verified | :sealed | :archived | :invalidated

  @type severity_level :: :critical | :high | :medium | :low | :informational

  @type integrity_algorithm :: :sha256 | :sha3_256 | :sha512

  @typedoc """
  Core evidence item structure with full provenance tracking.
  """
  @type evidence_item :: %{
          required(:id) => evidence_id(),
          required(:category) => evidence_category(),
          required(:domain) => domain(),
          required(:collected_at) => timestamp(),
          required(:collector) => String.t(),
          required(:source) => atom(),
          required(:data) => term(),
          required(:hash) => hash(),
          required(:status) => evidence_status(),
          optional(:severity) => severity_level(),
          optional(:confidence) => float(),
          optional(:metadata) => map(),
          optional(:parent_evidence_ids) => [evidence_id()],
          optional(:correlation_ids) => [String.t()]
        }

  @typedoc """
  Chain of custody entry for audit trail.
  """
  @type custody_entry :: %{
          required(:id) => String.t(),
          required(:evidence_id) => evidence_id(),
          required(:action) => custody_action(),
          required(:actor) => String.t(),
          required(:timestamp) => timestamp(),
          required(:hash) => hash(),
          required(:previous_hash) => hash() | nil,
          optional(:signature) => binary() | nil,
          optional(:reason) => String.t(),
          optional(:metadata) => map()
        }

  @type custody_action ::
          :created
          | :collected
          | :verified
          | :sealed
          | :accessed
          | :transferred
          | :exported
          | :archived
          | :invalidated

  @typedoc """
  Evidence collection request parameters.
  """
  @type collection_request :: %{
          required(:domain) => domain(),
          required(:category) => evidence_category(),
          required(:source) => atom(),
          required(:collector) => String.t(),
          optional(:parent_evidence_ids) => [evidence_id()],
          optional(:metadata) => map(),
          optional(:options) => keyword()
        }

  @typedoc """
  Evidence query parameters for retrieval.
  """
  @type evidence_query :: %{
          optional(:domain) => domain(),
          optional(:category) => evidence_category() | [evidence_category()],
          optional(:status) => evidence_status() | [evidence_status()],
          optional(:from) => timestamp(),
          optional(:to) => timestamp(),
          optional(:source) => atom() | [atom()],
          optional(:min_confidence) => float(),
          optional(:severity) => severity_level() | [severity_level()],
          optional(:limit) => pos_integer(),
          optional(:offset) => non_neg_integer()
        }

  @typedoc """
  Evidence package for export and legal proceedings.
  """
  @type evidence_package :: %{
          required(:package_id) => String.t(),
          required(:created_at) => timestamp(),
          required(:domain) => domain(),
          required(:evidence_items) => [evidence_item()],
          required(:chain_of_custody) => [custody_entry()],
          required(:manifest) => package_manifest(),
          required(:integrity) => integrity_data(),
          optional(:metadata) => map()
        }

  @type package_manifest :: %{
          required(:version) => String.t(),
          required(:format) => String.t(),
          required(:evidence_count) => non_neg_integer(),
          required(:total_size_bytes) => non_neg_integer(),
          required(:categories) => [evidence_category()],
          required(:date_range) => %{from: timestamp(), to: timestamp()},
          optional(:compression) => String.t() | nil,
          optional(:encryption) => String.t() | nil
        }

  @type integrity_data :: %{
          required(:package_hash) => hash(),
          required(:merkle_root) => hash(),
          required(:algorithm) => integrity_algorithm(),
          optional(:signature) => binary() | nil,
          optional(:signed_by) => String.t() | nil,
          optional(:signed_at) => timestamp() | nil,
          optional(:certificate) => binary() | nil
        }

  @typedoc """
  Evidence retention policy configuration.
  """
  @type retention_policy :: %{
          required(:category) => evidence_category(),
          required(:retention_days) => pos_integer(),
          optional(:archive_after_days) => pos_integer(),
          optional(:delete_after_days) => pos_integer(),
          optional(:legal_hold) => boolean()
        }

  @typedoc """
  Evidence verification result.
  """
  @type verification_result :: %{
          required(:valid) => boolean(),
          required(:evidence_id) => evidence_id(),
          required(:verified_at) => timestamp(),
          required(:hash_valid) => boolean(),
          required(:chain_valid) => boolean(),
          optional(:signature_valid) => boolean() | nil,
          optional(:issues) => [String.t()]
        }

  # ============================================================================
  # Type Guards
  # ============================================================================

  @doc """
  Validates that a value is a valid evidence category.
  """
  @spec valid_category?(term()) :: boolean()
  def valid_category?(category)
      when category in [
             :dns_discovery,
             :certificate_discovery,
             :network_scan,
             :service_fingerprint,
             :vulnerability_finding,
             :risk_assessment,
             :compliance_evaluation,
             :attack_surface_snapshot,
             :change_detection,
             :threat_intelligence,
             :historical_record
           ],
      do: true

  def valid_category?(_), do: false

  @doc """
  Validates that a value is a valid evidence status.
  """
  @spec valid_status?(term()) :: boolean()
  def valid_status?(status)
      when status in [:collected, :verified, :sealed, :archived, :invalidated],
      do: true

  def valid_status?(_), do: false

  @doc """
  Validates that a value is a valid custody action.
  """
  @spec valid_custody_action?(term()) :: boolean()
  def valid_custody_action?(action)
      when action in [
             :created,
             :collected,
             :verified,
             :sealed,
             :accessed,
             :transferred,
             :exported,
             :archived,
             :invalidated
           ],
      do: true

  def valid_custody_action?(_), do: false

  @doc """
  Validates that a value is a valid severity level.
  """
  @spec valid_severity?(term()) :: boolean()
  def valid_severity?(severity)
      when severity in [:critical, :high, :medium, :low, :informational],
      do: true

  def valid_severity?(_), do: false

  @doc """
  Validates that a value is a valid integrity algorithm.
  """
  @spec valid_algorithm?(term()) :: boolean()
  def valid_algorithm?(algorithm) when algorithm in [:sha256, :sha3_256, :sha512], do: true
  def valid_algorithm?(_), do: false

  # ============================================================================
  # Default Values
  # ============================================================================

  @doc """
  Returns the default integrity algorithm.
  """
  @spec default_algorithm() :: integrity_algorithm()
  def default_algorithm, do: :sha256

  @doc """
  Returns the default retention policy for a category.
  """
  @spec default_retention_policy(evidence_category()) :: retention_policy()
  def default_retention_policy(category) do
    retention_days =
      case category do
        :risk_assessment -> 365 * 7
        :compliance_evaluation -> 365 * 7
        :vulnerability_finding -> 365 * 3
        :attack_surface_snapshot -> 365 * 2
        :threat_intelligence -> 365
        _ -> 365 * 5
      end

    %{
      category: category,
      retention_days: retention_days,
      archive_after_days: div(retention_days, 2),
      delete_after_days: retention_days + 90,
      legal_hold: category in [:risk_assessment, :compliance_evaluation]
    }
  end

  @doc """
  Returns all evidence categories.
  """
  @spec all_categories() :: [evidence_category()]
  def all_categories do
    [
      :dns_discovery,
      :certificate_discovery,
      :network_scan,
      :service_fingerprint,
      :vulnerability_finding,
      :risk_assessment,
      :compliance_evaluation,
      :attack_surface_snapshot,
      :change_detection,
      :threat_intelligence,
      :historical_record
    ]
  end

  @doc """
  Returns all custody actions.
  """
  @spec all_custody_actions() :: [custody_action()]
  def all_custody_actions do
    [
      :created,
      :collected,
      :verified,
      :sealed,
      :accessed,
      :transferred,
      :exported,
      :archived,
      :invalidated
    ]
  end
end
