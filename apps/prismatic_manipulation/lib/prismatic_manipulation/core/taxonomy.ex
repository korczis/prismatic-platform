defmodule PrismaticManipulation.Core.Taxonomy do
  @moduledoc """
  Manipulation technique taxonomy.

  Hierarchical classification system for manipulation techniques based on:
  - Academic research on persuasion and influence
  - MITRE ATT&CK for influence operations
  - Dark pattern catalogs
  - Psychological manipulation literature

  ## Structure

  The taxonomy is organized into five main categories:

  1. **Cognitive** - Exploits cognitive biases and heuristics
  2. **Emotional** - Exploits emotional responses
  3. **Social** - Exploits social dynamics
  4. **Informational** - Manipulates information and narratives
  5. **Technical** - Uses technology for manipulation

  Each category contains subcategories representing specific techniques.

  ## Usage

      # Get full taxonomy
      taxonomy = Taxonomy.all()

      # Get techniques for a category
      cognitive = Taxonomy.techniques(:cognitive)

      # Classify a technique
      {:ok, path} = Taxonomy.classify(technique)

  """

  alias PrismaticManipulation.Core.Technique

  @type category :: :cognitive | :emotional | :social | :informational | :technical

  @type subcategory :: atom()

  @taxonomy %{
    cognitive: %{
      name: "Cognitive Manipulation",
      description: "Exploits cognitive biases and heuristics",
      subcategories: %{
        anchoring: %{
          name: "Anchoring Bias",
          description: "Exploits tendency to rely heavily on first piece of information",
          severity: :medium,
          examples: ["First price shown inflates perceived value", "Initial offer sets negotiation range"]
        },
        framing: %{
          name: "Framing Effects",
          description: "Manipulates decisions through presentation of information",
          severity: :medium,
          examples: ["Positive vs negative framing of same facts", "Risk framing in financial decisions"]
        },
        priming: %{
          name: "Priming",
          description: "Unconsciously influences subsequent thoughts or behaviors",
          severity: :high,
          examples: ["Exposure to words affecting behavior", "Images influencing decisions"]
        },
        overload: %{
          name: "Information Overload",
          description: "Overwhelms cognitive capacity to impair decision-making",
          severity: :high,
          examples: ["Excessive options causing paralysis", "Flooding with irrelevant information"]
        },
        scarcity: %{
          name: "Scarcity Manipulation",
          description: "Creates artificial scarcity to drive urgency",
          severity: :medium,
          examples: ["Limited time offers", "Only X left in stock"]
        },
        confirmation: %{
          name: "Confirmation Bias Amplification",
          description: "Exploits tendency to favor confirming information",
          severity: :high,
          examples: ["Echo chamber creation", "Selective evidence presentation"]
        },
        availability: %{
          name: "Availability Heuristic Manipulation",
          description: "Exploits tendency to overweight easily recalled information",
          severity: :medium,
          examples: ["Vivid examples overriding statistics", "Recent events distorting probability"]
        }
      }
    },
    emotional: %{
      name: "Emotional Manipulation",
      description: "Exploits emotional responses to influence behavior",
      subcategories: %{
        fear: %{
          name: "Fear-Based Manipulation",
          description: "Uses fear to bypass rational decision-making",
          severity: :high,
          examples: ["Fear of missing out (FOMO)", "Threat-based compliance"]
        },
        urgency: %{
          name: "Artificial Urgency",
          description: "Creates false time pressure for decisions",
          severity: :medium,
          examples: ["Limited time offers", "Countdown timers"]
        },
        trust: %{
          name: "Trust Exploitation",
          description: "Abuses established trust for manipulation",
          severity: :critical,
          examples: ["Impersonation", "Relationship exploitation"]
        },
        reciprocity: %{
          name: "Reciprocity Obligation",
          description: "Creates artificial sense of obligation",
          severity: :medium,
          examples: ["Free samples expecting return", "Unsolicited favors"]
        },
        authority: %{
          name: "False Authority",
          description: "Claims unearned authority to gain compliance",
          severity: :high,
          examples: ["Fake credentials", "Institutional mimicry"]
        },
        guilt: %{
          name: "Guilt Manipulation",
          description: "Induces guilt to control behavior",
          severity: :high,
          examples: ["Emotional blackmail", "Obligation creation"]
        },
        hope: %{
          name: "False Hope",
          description: "Creates unrealistic expectations",
          severity: :medium,
          examples: ["Get rich quick schemes", "Miracle cures"]
        }
      }
    },
    social: %{
      name: "Social Manipulation",
      description: "Exploits social dynamics and group behavior",
      subcategories: %{
        social_proof: %{
          name: "Social Proof Manipulation",
          description: "Fabricates or exaggerates social validation",
          severity: :medium,
          examples: ["Fake reviews", "Inflated follower counts"]
        },
        consensus: %{
          name: "False Consensus",
          description: "Creates illusion of widespread agreement",
          severity: :high,
          examples: ["Astroturfing", "Manufactured polls"]
        },
        isolation: %{
          name: "Information Isolation",
          description: "Controls information access to limit perspective",
          severity: :critical,
          examples: ["Filter bubbles", "Information gatekeeping"]
        },
        groupthink: %{
          name: "Groupthink Induction",
          description: "Suppresses dissent for false harmony",
          severity: :high,
          examples: ["Conformity pressure", "Dissent punishment"]
        },
        polarization: %{
          name: "Polarization Tactics",
          description: "Amplifies divisions and extremism",
          severity: :critical,
          examples: ["Us vs them framing", "Outrage amplification"]
        },
        tribalism: %{
          name: "Tribalism Exploitation",
          description: "Exploits in-group/out-group dynamics",
          severity: :high,
          examples: ["Group identity manipulation", "Enemy creation"]
        },
        peer_pressure: %{
          name: "Peer Pressure Amplification",
          description: "Uses social pressure for compliance",
          severity: :medium,
          examples: ["Public shaming threats", "Visibility manipulation"]
        }
      }
    },
    informational: %{
      name: "Information Manipulation",
      description: "Manipulates information content and flow",
      subcategories: %{
        disinformation: %{
          name: "Disinformation",
          description: "Deliberate creation and spread of false information",
          severity: :critical,
          examples: ["Fabricated news", "Coordinated campaigns"]
        },
        misinformation: %{
          name: "Misinformation Amplification",
          description: "Amplifies unintentionally false information",
          severity: :high,
          examples: ["Viral rumors", "Miscontextualized content"]
        },
        propaganda: %{
          name: "Propaganda Techniques",
          description: "Systematic messaging to influence opinion",
          severity: :critical,
          examples: ["Loaded language", "Card stacking"]
        },
        narrative: %{
          name: "Narrative Manipulation",
          description: "Shapes understanding through controlled storytelling",
          severity: :high,
          examples: ["Selective history", "Hero/villain framing"]
        },
        gaslighting: %{
          name: "Gaslighting",
          description: "Denies or distorts reality to cause doubt",
          severity: :critical,
          examples: ["Memory manipulation", "Reality denial"]
        },
        cherry_picking: %{
          name: "Cherry Picking",
          description: "Selectively presents supporting evidence only",
          severity: :medium,
          examples: ["Incomplete data presentation", "Quote mining"]
        },
        whataboutism: %{
          name: "Whataboutism",
          description: "Deflects criticism through comparison",
          severity: :medium,
          examples: ["Topic shifting", "False equivalence"]
        }
      }
    },
    technical: %{
      name: "Technical Manipulation",
      description: "Uses technology as manipulation vector",
      subcategories: %{
        dark_patterns: %{
          name: "Dark Patterns",
          description: "UI/UX designed to mislead or manipulate",
          severity: :high,
          examples: ["Trick questions", "Hidden costs", "Roach motels"]
        },
        algorithmic: %{
          name: "Algorithmic Manipulation",
          description: "Exploits or abuses algorithmic systems",
          severity: :high,
          examples: ["Gaming recommendations", "SEO manipulation"]
        },
        synthetic: %{
          name: "Synthetic Content",
          description: "AI-generated misleading content",
          severity: :critical,
          examples: ["Fake articles", "Generated reviews"]
        },
        deepfake: %{
          name: "Deepfake Media",
          description: "AI-manipulated audio/video content",
          severity: :critical,
          examples: ["Face swapping", "Voice cloning"]
        },
        bot_network: %{
          name: "Bot Network Operations",
          description: "Automated accounts for artificial amplification",
          severity: :critical,
          examples: ["Coordinated inauthentic behavior", "Trend manipulation"]
        },
        astroturfing: %{
          name: "Astroturfing",
          description: "Disguises organized campaign as grassroots",
          severity: :high,
          examples: ["Fake grassroots movements", "Corporate sockpuppets"]
        },
        data_exploitation: %{
          name: "Personal Data Exploitation",
          description: "Misuses personal data for targeted manipulation",
          severity: :critical,
          examples: ["Micro-targeting", "Psychological profiling"]
        }
      }
    }
  }

  @doc """
  Get the complete taxonomy.

  ## Examples

      taxonomy = Taxonomy.all()
      IO.inspect(taxonomy.cognitive)

  """
  @spec all() :: map()
  def all, do: @taxonomy

  @doc """
  Get a specific category.

  ## Examples

      {:ok, category} = Taxonomy.category(:cognitive)
      IO.puts(category.name)

  """
  @spec category(category()) :: {:ok, map()} | {:error, :not_found}
  def category(cat) when is_atom(cat) do
    case Map.get(@taxonomy, cat) do
      nil -> {:error, :not_found}
      cat_data -> {:ok, cat_data}
    end
  end

  @doc """
  Get subcategories for a category.

  ## Examples

      subcats = Taxonomy.subcategories(:cognitive)

  """
  @spec subcategories(category()) :: [atom()]
  def subcategories(cat) when is_atom(cat) do
    case Map.get(@taxonomy, cat) do
      nil -> []
      cat_data -> Map.keys(cat_data.subcategories)
    end
  end

  @doc """
  Get a specific subcategory.

  ## Examples

      {:ok, subcat} = Taxonomy.subcategory(:cognitive, :anchoring)

  """
  @spec subcategory(category(), subcategory()) :: {:ok, map()} | {:error, :not_found}
  def subcategory(cat, subcat) when is_atom(cat) and is_atom(subcat) do
    with {:ok, cat_data} <- category(cat),
         subcat_data when not is_nil(subcat_data) <- Map.get(cat_data.subcategories, subcat) do
      {:ok, subcat_data}
    else
      _ -> {:error, :not_found}
    end
  end

  @doc """
  List all techniques.

  ## Options

  - `:variant` - Filter by variant authorization
  - `:category` - Filter by category
  - `:severity` - Filter by minimum severity

  ## Examples

      # All techniques
      techniques = Taxonomy.list_techniques()

      # Only high severity cognitive techniques
      techniques = Taxonomy.list_techniques(
        category: :cognitive,
        severity: :high
      )

  """
  @spec list_techniques(keyword()) :: [Technique.t()]
  def list_techniques(opts \\ []) do
    category_filter = Keyword.get(opts, :category)
    severity_filter = Keyword.get(opts, :severity)
    variant_filter = Keyword.get(opts, :variant)

    @taxonomy
    |> Enum.flat_map(fn {cat, cat_data} ->
      if is_nil(category_filter) or cat == category_filter do
        cat_data.subcategories
        |> Enum.map(fn {subcat, subcat_data} ->
          build_technique(cat, subcat, subcat_data)
        end)
      else
        []
      end
    end)
    |> maybe_filter_severity(severity_filter)
    |> maybe_filter_variant(variant_filter)
  end

  @doc """
  Get a technique by ID.

  ## Examples

      {:ok, technique} = Taxonomy.get_technique("cognitive.anchoring")

  """
  @spec get_technique(String.t()) :: {:ok, Technique.t()} | {:error, :not_found}
  def get_technique(id) when is_binary(id) do
    case String.split(id, ".", parts: 2) do
      [cat_str, subcat_str] ->
        cat = String.to_existing_atom(cat_str)
        subcat = String.to_existing_atom(subcat_str)

        case subcategory(cat, subcat) do
          {:ok, subcat_data} ->
            {:ok, build_technique(cat, subcat, subcat_data)}

          {:error, _} ->
            {:error, :not_found}
        end

      _ ->
        {:error, :not_found}
    end
  rescue
    ArgumentError -> {:error, :not_found}
  end

  @doc """
  Classify a technique into the taxonomy.

  ## Examples

      {:ok, path} = Taxonomy.classify(technique)
      # => {:ok, [:cognitive, :anchoring]}

  """
  @spec classify(Technique.t()) :: {:ok, [atom()]} | {:error, :unclassifiable}
  def classify(%Technique{category: cat, subcategory: subcat}) do
    case subcategory(cat, subcat) do
      {:ok, _} -> {:ok, [cat, subcat]}
      {:error, _} -> {:error, :unclassifiable}
    end
  end

  @doc """
  Get categories.
  """
  @spec categories() :: [category()]
  def categories, do: Map.keys(@taxonomy)

  # Private functions

  defp build_technique(cat, subcat, subcat_data) do
    Technique.new(
      id: "#{cat}.#{subcat}",
      name: subcat_data.name,
      category: cat,
      subcategory: subcat,
      description: subcat_data.description,
      severity: subcat_data.severity,
      metadata: %{examples: subcat_data.examples}
    )
  end

  defp maybe_filter_severity(techniques, nil), do: techniques

  defp maybe_filter_severity(techniques, min_severity) do
    severity_order = [:low, :medium, :high, :critical]
    min_index = Enum.find_index(severity_order, &(&1 == min_severity))

    Enum.filter(techniques, fn t ->
      t_index = Enum.find_index(severity_order, &(&1 == t.severity))
      t_index >= min_index
    end)
  end

  defp maybe_filter_variant(techniques, nil), do: techniques

  defp maybe_filter_variant(techniques, variant) do
    Enum.filter(techniques, &Technique.authorized_for?(&1, variant))
  end
end
