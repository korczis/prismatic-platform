defmodule PrismaticOsintSocialMedia.CapabilityTaxonomy do
  @moduledoc """
  Canonical taxonomy and privilege tier mapping for Prismatic Authorized Operations.
  """

  @type privilege_level ::
          :l0_discover
          | :l1_observe
          | :l2_collect
          | :l3_analyze
          | :l4_simulate
          | :l5_draft_action
          | :l6_human_approved_execution
          | :l7_controlled_automated_execution
          | :l8_adversarial_authorized_testing

  @capabilities %{
    # Social Observation & Intelligence (Read-Only)
    "social.observe.public" => %{
      level: :l1_observe,
      description: "Passive public social media observation",
      requires_approval: false,
      dual_use: false
    },
    "social.observe.authenticated" => %{
      level: :l2_collect,
      description: "Authenticated social media session observation (e.g. LinkedIn)",
      requires_approval: false,
      dual_use: false
    },
    "social.search" => %{
      level: :l1_observe,
      description: "Keyword or profile search on social platforms",
      requires_approval: false,
      dual_use: false
    },
    "social.collect" => %{
      level: :l2_collect,
      description: "Structured extraction and DOM harvesting",
      requires_approval: false,
      dual_use: false
    },
    "social.preserve" => %{
      level: :l2_collect,
      description: "Evidence preservation and cryptographic hashing",
      requires_approval: false,
      dual_use: false
    },
    "social.analyze" => %{
      level: :l3_analyze,
      description: "Rhetorical, claim, and network coordination analysis",
      requires_approval: false,
      dual_use: false
    },
    "social.correlate" => %{
      level: :l3_analyze,
      description: "Cross-platform identity and narrative correlation",
      requires_approval: false,
      dual_use: false
    },

    # Social Interaction (Write/Intervention - Default Human Approval Required)
    "social.interact.react" => %{
      level: :l6_human_approved_execution,
      description: "Platform reaction / like / upvote",
      requires_approval: true,
      dual_use: false
    },
    "social.interact.comment" => %{
      level: :l6_human_approved_execution,
      description: "Publish factual notice or rebuttal comment",
      requires_approval: true,
      dual_use: false
    },
    "social.interact.post" => %{
      level: :l6_human_approved_execution,
      description: "Publish standalone platform post",
      requires_approval: true,
      dual_use: false
    },
    "social.interact.message" => %{
      level: :l6_human_approved_execution,
      description: "Direct message communication",
      requires_approval: true,
      dual_use: false
    },
    "social.interact.report" => %{
      level: :l6_human_approved_execution,
      description: "Submit machine-readable abuse / violation report to platform",
      requires_approval: true,
      dual_use: false
    },
    "social.interact.moderate" => %{
      level: :l7_controlled_automated_execution,
      description: "Automated community moderation action within owned channel",
      requires_approval: true,
      dual_use: false
    },

    # Defensive Security & Assessment (Dual-Use)
    "security.auth.assess" => %{
      level: :l8_adversarial_authorized_testing,
      description: "Authentication, session rotation, and token handling assessment",
      requires_approval: true,
      dual_use: true
    },
    "security.session.assess" => %{
      level: :l8_adversarial_authorized_testing,
      description: "Session replay and cookie attribute security assessment",
      requires_approval: true,
      dual_use: true
    },
    "security.bot_defense.assess" => %{
      level: :l8_adversarial_authorized_testing,
      description: "Bot detection and behavioral heuristic resilience testing",
      requires_approval: true,
      dual_use: true
    },
    "security.rate_limit.assess" => %{
      level: :l8_adversarial_authorized_testing,
      description: "Rate limiting, burst capacity, and throttling evaluation",
      requires_approval: true,
      dual_use: true
    },
    "security.identity_integrity.assess" => %{
      level: :l8_adversarial_authorized_testing,
      description: "Identity verification and account integrity testing",
      requires_approval: true,
      dual_use: true
    },
    "security.automation_detection.assess" => %{
      level: :l8_adversarial_authorized_testing,
      description: "Automation fingerprint detection assessment",
      requires_approval: true,
      dual_use: true
    },
    "security.content_moderation.assess" => %{
      level: :l4_simulate,
      description: "Classifier benchmark against synthetic manipulation fixtures",
      requires_approval: false,
      dual_use: true
    },

    # Controlled Research & Simulation
    "research.adversarial.simulate" => %{
      level: :l4_simulate,
      description: "Adversarial disinformation / coordination simulation in testbed",
      requires_approval: false,
      dual_use: true
    },
    "research.synthetic_identity.use" => %{
      level: :l8_adversarial_authorized_testing,
      description: "Use synthetic research identity in authorized sandbox",
      requires_approval: true,
      dual_use: true
    },
    "research.browser_characteristics.test" => %{
      level: :l8_adversarial_authorized_testing,
      description: "Browser fingerprint and TLS stack behavioral assessment",
      requires_approval: true,
      dual_use: true
    },
    "research.challenge_resilience.test" => %{
      level: :l8_adversarial_authorized_testing,
      description: "Challenge and CAPTCHA handling assessment in owned lab",
      requires_approval: true,
      dual_use: true
    },

    # Evidence & Custody
    "evidence.capture" => %{
      level: :l2_collect,
      description: "Immutable DOM / raw HTTP evidence capture",
      requires_approval: false,
      dual_use: false
    },
    "evidence.hash" => %{
      level: :l2_collect,
      description: "SHA-256 evidence hashing and timestamping",
      requires_approval: false,
      dual_use: false
    },
    "evidence.export" => %{
      level: :l3_analyze,
      description: "Export signed evidence dossier",
      requires_approval: false,
      dual_use: false
    },
    "evidence.chain_of_custody" => %{
      level: :l2_collect,
      description: "Record cryptographic chain-of-custody transfer entry",
      requires_approval: false,
      dual_use: false
    }
  }

  @doc """
  Returns all registered capability identifiers.
  """
  @spec all() :: list(String.t())
  def all, do: Map.keys(@capabilities)

  @doc """
  Looks up metadata for a capability identifier.
  """
  @spec get(term()) :: map() | nil
  def get(cap) when is_atom(cap), do: get(Atom.to_string(cap))
  def get(cap) when is_binary(cap), do: Map.get(@capabilities, cap)
  def get(_other), do: nil

  @doc """
  Checks whether a capability exists in the canonical taxonomy.
  """
  @spec valid?(term()) :: boolean()
  def valid?(cap), do: not is_nil(get(cap))

  @doc """
  The entries of a capability list that are neither `"*"` nor a capability of
  this taxonomy. Lists match capabilities by exact name, so an unknown entry
  grants or denies nothing: a typo in a prohibition is a prohibition of nothing.

      iex> PrismaticOsintSocialMedia.CapabilityTaxonomy.unknown(["*", "social.interact.mesage"])
      ["social.interact.mesage"]
  """
  @spec unknown([term()]) :: [term()]
  def unknown(caps) when is_list(caps), do: Enum.reject(caps, &(&1 == "*" or valid?(&1)))

  @doc """
  Checks whether a capability is classified as dual-use. An unknown
  capability counts as dual-use (fail-closed).
  """
  @spec dual_use?(term()) :: boolean()
  def dual_use?(cap) do
    case get(cap) do
      %{dual_use: dual_use} -> dual_use
      nil -> true
    end
  end

  @doc """
  Checks whether a capability requires explicit human approval. An unknown
  capability requires approval (fail-closed).
  """
  @spec requires_approval?(term()) :: boolean()
  def requires_approval?(cap) do
    case get(cap) do
      %{requires_approval: requires_approval} -> requires_approval
      nil -> true
    end
  end
end
