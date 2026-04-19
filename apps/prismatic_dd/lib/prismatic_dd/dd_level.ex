defmodule PrismaticDd.DDLevel do
  @moduledoc """
  Due Diligence depth taxonomy.

  Defines 10 levels (0..9) of investigation rigor, from raw single-source
  ingestion (L0) through cross-validated multi-source confirmation (L5)
  to adversarial forensic analysis (L9).

  Each level carries criteria used by `PrismaticDd.DDLevel.Gate` to
  filter findings, plus source tier requirements used by
  `PrismaticDd.DDLevel.Runner` to pick adapters.

  L5 ("cross-validated") is the practical floor for decision-grade DD:
  at least 2 independent sources, confidence ≥ 0.7, and contradictions
  between sources are flagged explicitly rather than silently averaged.

  ## Source tiers

  - `:czech_registry` — ARES, OR, ISIR, RZP, CEDR, DPH, CNB
  - `:czech_legal` — Justice.cz, CourtCases, Executors, InfoDeska
  - `:czech_state` — HlidacStatu, RegistrSmluv, VerejneZakazky
  - `:global_osint` — Shodan, Hunter, Crunchbase, LinkedIn, GitHub, etc.
  - `:sanctions` — EUSanctions, OFACSdn, UNSanctions, OpenSanctions
  - `:eu_crossborder` — EuropeanBusinessRegister, CompaniesHouse
  """

  @type level :: 0..9

  @type criteria :: %{
          min_sources: pos_integer(),
          min_confidence: float(),
          flag_contradictions: boolean(),
          source_tiers: [atom()]
        }

  @type definition :: %{
          level: level(),
          name: String.t(),
          description: String.t(),
          criteria: criteria()
        }

  @levels %{
    0 => %{
      name: "Raw ingestion",
      description: "Unfiltered findings as returned by any single adapter.",
      criteria: %{min_sources: 1, min_confidence: 0.0, flag_contradictions: false, source_tiers: [:czech_registry]}
    },
    1 => %{
      name: "Single-source",
      description: "One source, any confidence. Baseline presence check.",
      criteria: %{min_sources: 1, min_confidence: 0.0, flag_contradictions: false, source_tiers: [:czech_registry]}
    },
    2 => %{
      name: "Frame threshold",
      description: "One source, confidence ≥ 0.3 (Capital DD frame engine default).",
      criteria: %{min_sources: 1, min_confidence: 0.3, flag_contradictions: false, source_tiers: [:czech_registry]}
    },
    3 => %{
      name: "NABLA signal plurality",
      description: "At least 2 independent sources, confidence ≥ 0.3. NABLA compliance minimum.",
      criteria: %{
        min_sources: 2,
        min_confidence: 0.3,
        flag_contradictions: false,
        source_tiers: [:czech_registry, :czech_legal]
      }
    },
    4 => %{
      name: "Multi-source confirm",
      description: "At least 2 sources, confidence ≥ 0.5. Facts with reasonable agreement.",
      criteria: %{
        min_sources: 2,
        min_confidence: 0.5,
        flag_contradictions: false,
        source_tiers: [:czech_registry, :czech_legal]
      }
    },
    5 => %{
      name: "Cross-validated",
      description: "At least 2 independent sources, confidence ≥ 0.7, contradictions flagged. Decision-grade.",
      criteria: %{
        min_sources: 2,
        min_confidence: 0.7,
        flag_contradictions: true,
        source_tiers: [:czech_registry, :czech_legal, :czech_state]
      }
    },
    6 => %{
      name: "Expanded (global)",
      description: "L5 plus global OSINT (tech infra, media, professional networks).",
      criteria: %{
        min_sources: 2,
        min_confidence: 0.7,
        flag_contradictions: true,
        source_tiers: [:czech_registry, :czech_legal, :czech_state, :global_osint]
      }
    },
    7 => %{
      name: "Sanctions/PEP screening",
      description: "L6 plus sanctions and politically-exposed-person lists.",
      criteria: %{
        min_sources: 2,
        min_confidence: 0.7,
        flag_contradictions: true,
        source_tiers: [:czech_registry, :czech_legal, :czech_state, :global_osint, :sanctions]
      }
    },
    8 => %{
      name: "EU cross-border",
      description: "L7 plus EU-wide business and beneficial-ownership registries.",
      criteria: %{
        min_sources: 3,
        min_confidence: 0.7,
        flag_contradictions: true,
        source_tiers: [:czech_registry, :czech_legal, :czech_state, :global_osint, :sanctions, :eu_crossborder]
      }
    },
    9 => %{
      name: "Adversarial forensic",
      description: "L8 plus tightened thresholds (≥3 sources, ≥0.85 confidence). For deal-breaker verification.",
      criteria: %{
        min_sources: 3,
        min_confidence: 0.85,
        flag_contradictions: true,
        source_tiers: [:czech_registry, :czech_legal, :czech_state, :global_osint, :sanctions, :eu_crossborder]
      }
    }
  }

  @doc """
  Returns criteria for a given level.

  ## Examples

      iex> PrismaticDd.DDLevel.criteria(5).min_sources
      2

      iex> PrismaticDd.DDLevel.criteria(5).min_confidence
      0.7

      iex> PrismaticDd.DDLevel.criteria(5).flag_contradictions
      true

      iex> PrismaticDd.DDLevel.criteria(42)
      nil
  """
  @spec criteria(level()) :: criteria() | nil
  def criteria(level) when is_integer(level) and level in 0..9 do
    @levels[level].criteria
  end

  def criteria(_), do: nil

  @doc """
  Returns full definition for a given level, or `nil` if level is out of range.

  ## Examples

      iex> PrismaticDd.DDLevel.definition(5).name
      "Cross-validated"
  """
  @spec definition(level()) :: definition() | nil
  def definition(level) when is_integer(level) and level in 0..9 do
    Map.put(@levels[level], :level, level)
  end

  def definition(_), do: nil

  @doc """
  Returns all defined levels as an ordered list of definitions.

  ## Examples

      iex> PrismaticDd.DDLevel.all() |> length()
      10

      iex> PrismaticDd.DDLevel.all() |> hd() |> Map.get(:level)
      0
  """
  @spec all() :: [definition()]
  def all do
    0..9
    |> Enum.map(&definition/1)
  end

  @doc """
  Returns true if `level` is a valid DD level (0..9).

  ## Examples

      iex> PrismaticDd.DDLevel.valid?(5)
      true

      iex> PrismaticDd.DDLevel.valid?(-1)
      false

      iex> PrismaticDd.DDLevel.valid?(10)
      false
  """
  @spec valid?(term()) :: boolean()
  def valid?(level) when is_integer(level) and level in 0..9, do: true
  def valid?(_), do: false
end
