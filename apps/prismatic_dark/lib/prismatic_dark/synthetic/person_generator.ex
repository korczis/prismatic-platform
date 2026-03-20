# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticDark.Synthetic.PersonGenerator do
  @moduledoc """
  Generates synthetic person profiles for educational surveillance simulations.

  **EDUCATIONAL PURPOSE ONLY - ALL DATA IS ARTIFICIAL**

  Creates realistic but obviously synthetic person profiles with:
  - Clearly marked fake identities
  - Educational watermarks
  - Relationship networks
  - Digital footprint simulation
  - Privacy-conscious design

  All generated data includes educational context about:
  - How personal data can be correlated
  - Privacy implications of data aggregation
  - Surveillance technique vulnerabilities
  - Protection method effectiveness

  ## Features

  - **Synthetic Identity Generation**: Names, addresses, contact information
  - **Educational Relationship Networks**: Family, friends, colleagues
  - **Simulated Digital Footprints**: Social media, financial, communication
  - **Privacy Teaching**: Each profile demonstrates surveillance risks
  - **Countermeasure Examples**: Shows protection techniques in action

  Every generated person includes clear educational markers and learning objectives.
  """

  alias PrismaticDark.Ethics

  @synthetic_marker "[SYNTHETIC-EDUCATIONAL-DATA]"
  @educational_context true

  # Educational synthetic name pools (obviously fictional)
  @synthetic_first_names [
    "Alex Educational", "Blake Learning", "Casey Privacy", "Dana Synthetic",
    "Eden Fictional", "Flynn Digital", "Gale Virtual", "Haris Simulated",
    "Iris Educational", "Jordan Privacy", "Kelly Synthetic", "Lee Digital",
    "Morgan Virtual", "Nova Simulated", "Ocean Educational", "Parker Privacy"
  ]

  @synthetic_last_names [
    "Surveillance", "Privacy", "Educational", "Synthetic", "Digital",
    "Virtual", "Simulated", "Learning", "Academic", "Fictional",
    "Demo", "Example", "Test", "Study", "Research", "Tutorial"
  ]

  @synthetic_cities [
    "Privacy City", "Educational Town", "Synthetic Valley", "Digital Heights",
    "Virtual Plains", "Learning Hills", "Academic Springs", "Demo Falls",
    "Example Ridge", "Tutorial Bay", "Research Park", "Study Center"
  ]

  @educational_domains [
    "example.com", "synthetic.edu", "educational.org", "privacy-demo.net", # REAL:DOCTEST_OK - documentation/test example
    "learning-sim.edu", "digital-literacy.org", "surveillance-education.com"
  ]

  @doc """
  Generates a synthetic person profile for educational use.

  Creates a realistic but clearly synthetic person with comprehensive
  educational context and privacy awareness information.

  ## Options

  - `:complexity` - Profile complexity (`:basic`, `:detailed`, `:comprehensive`)
  - `:relationships` - Include relationship network (boolean)
  - `:digital_footprint` - Include digital presence (boolean)
  - `:educational_focus` - Learning objective emphasis
  - `:privacy_level` - Privacy protection demonstration level

  ## Returns

  Synthetic person profile with:
  - Basic identity information (clearly synthetic)
  - Educational relationship network
  - Simulated digital footprint
  - Privacy implications documentation
  - Learning objectives and countermeasures

  ## Examples

      iex> PrismaticDark.Synthetic.PersonGenerator.generate_person()
      {:ok, %{
        synthetic_marker: "[SYNTHETIC-EDUCATIONAL-DATA]",
        identity: %{
          full_name: "Alex Educational Surveillance",
          email: "alex.educational@synthetic.edu",
          phone: "+1-555-EDU-CATE"
        },
        educational_context: %{
          learning_objective: "Understanding identity correlation risks",
          privacy_implications: ["Cross-platform tracking", "Data aggregation"]
        }
      }}
  """
  @spec generate_person(keyword()) :: {:ok, map()} | {:error, String.t()}
  def generate_person(opts \\ []) do
    # Validate ethical constraints before generation
    case Ethics.validate_all_constraints() do
      :ok ->
        complexity = Keyword.get(opts, :complexity, :detailed)
        include_relationships = Keyword.get(opts, :relationships, true)
        include_digital = Keyword.get(opts, :digital_footprint, true)
        educational_focus = Keyword.get(opts, :educational_focus, :general_surveillance)

        person = %{
          synthetic_marker: @synthetic_marker,
          educational_context: @educational_context,
          system_purpose: "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]",
          generated_at: DateTime.utc_now(),

          # Basic identity (clearly synthetic)
          identity: generate_basic_identity(),

          # Contact information (educational)
          contact: generate_contact_information(),

          # Address (fictional)
          address: generate_address(),

          # Educational context and learning objectives
          learning_context: generate_learning_context(educational_focus),

          # Privacy implications demonstration
          privacy_implications: generate_privacy_implications(),

          # Surveillance vulnerability points (for education)
          vulnerability_points: generate_vulnerability_points()
        }

        # Add optional components based on complexity
        person = case complexity do
          :basic -> person
          :detailed -> Map.merge(person, generate_detailed_profile())
          :comprehensive -> Map.merge(person, generate_comprehensive_profile())
        end

        # Add relationships if requested
        person = if include_relationships do
          Map.put(person, :relationships, generate_relationship_network())
        else
          person
        end

        # Add digital footprint if requested
        person = if include_digital do
          Map.put(person, :digital_footprint, generate_digital_footprint())
        else
          person
        end

        # Log generation for educational audit
        Ethics.log_educational_activity(:synthetic_person_generated, %{
          complexity: complexity,
          educational_focus: educational_focus,
          learning_context: person.learning_context.objective
        })

        {:ok, person}

      {:error, :ethical_violation, reason} ->
        {:error, "Cannot generate synthetic person: #{reason}"}
    end
  end

  @doc """
  Generates a synthetic family network for educational relationship analysis.

  Creates a realistic family structure with educational markers and
  privacy implications documentation.
  """
  @spec generate_family_network(non_neg_integer()) :: {:ok, [map()]} | {:error, String.t()}
  def generate_family_network(size \\ 4) when size > 0 and size <= 10 do
    case Ethics.validate_all_constraints() do
      :ok ->
        # Generate family members with relationships
        family_surname = Enum.random(@synthetic_last_names)

        family_members = Enum.map(1..size, fn index ->
          {:ok, person} = generate_person(
            complexity: :detailed,
            relationships: false,
            educational_focus: :family_surveillance
          )

          # Modify to use family surname
          person
          |> put_in([:identity, :last_name], family_surname)
          |> put_in([:identity, :full_name], "#{person.identity.first_name} #{family_surname}")
          |> put_in([:family_role], determine_family_role(index, size))
          |> put_in([:relationship_id], "family_#{family_surname}_#{index}")
        end)

        # Add family relationships
        family_with_relationships = add_family_relationships(family_members)

        # Log family generation for educational audit
        Ethics.log_educational_activity(:synthetic_family_generated, %{
          family_size: size,
          family_name: family_surname,
          educational_context: "Family surveillance and privacy implications"
        })

        {:ok, family_with_relationships}

      {:error, :ethical_violation, reason} ->
        {:error, "Cannot generate family network: #{reason}"}
    end
  end

  @doc """
  Generates synthetic organization with employee network.

  Creates educational workplace surveillance simulation data.
  """
  @spec generate_organization_network(String.t(), non_neg_integer()) :: {:ok, map()} | {:error, String.t()}
  def generate_organization_network(org_name, employee_count \\ 8) do
    case Ethics.validate_all_constraints() do
      :ok ->
        # Generate employees
        employees = Enum.map(1..employee_count, fn index ->
          {:ok, person} = generate_person(
            complexity: :comprehensive,
            educational_focus: :workplace_surveillance
          )

          # Add employment information using Map.put since :employment may not exist
          employment_info = %{
            organization: "#{org_name} (Synthetic Educational Corp)",
            position: determine_position(index, employee_count),
            employee_id: "EMP-EDU-#{String.pad_leading(to_string(index), 4, "0")}"
          }

          person
          |> Map.put(:employment, employment_info)
          |> Map.put(:employee_index, index)
          |> Map.put(:educational_purpose, true)
        end)

        organization = %{
          synthetic_marker: @synthetic_marker,
          educational_context: @educational_context,
          educational_purpose: true,
          name: "#{org_name} (Synthetic Educational Corp)",
          type: "Educational Simulation Company",
          employees: employees,
          organizational_structure: generate_org_structure(employees),
          surveillance_points: generate_org_surveillance_points(),
          privacy_policies: generate_educational_privacy_policies(),
          learning_objectives: [
            "Understanding workplace surveillance",
            "Employee privacy rights",
            "Organizational data collection",
            "Digital workplace monitoring"
          ]
        }

        # Log organization generation
        Ethics.log_educational_activity(:synthetic_organization_generated, %{
          organization: org_name,
          employee_count: employee_count,
          educational_focus: "Workplace surveillance and privacy"
        })

        {:ok, organization}

      {:error, reason} ->
        {:error, "Cannot generate organization: #{reason}"}
    end
  end

  # Private helper functions

  defp generate_basic_identity do
    first_name = Enum.random(@synthetic_first_names)
    last_name = Enum.random(@synthetic_last_names)

    %{
      first_name: first_name,
      last_name: last_name,
      full_name: "#{first_name} #{last_name}",
      date_of_birth: generate_synthetic_date(),
      synthetic_id: "SYN-EDU-#{:rand.uniform(999999)}",
      educational_note: "This is synthetic educational data - not a real person"
    }
  end

  defp generate_contact_information do
    domain = Enum.random(@educational_domains)

    %{
      email: "synthetic.user.#{:rand.uniform(9999)}@#{domain}",
      phone: "+1-555-EDU-#{String.pad_leading(to_string(:rand.uniform(9999)), 4, "0")}",
      educational_note: "Synthetic contact information for educational purposes",
      privacy_implications: [
        "Email domains can reveal organizational affiliations",
        "Phone numbers can be used for location tracking",
        "Contact patterns reveal relationship networks"
      ]
    }
  end

  defp generate_address do
    %{
      street: "#{:rand.uniform(999)} Educational #{Enum.random(["Street", "Avenue", "Boulevard", "Lane"])}",
      city: Enum.random(@synthetic_cities),
      state: "Educational State",
      postal_code: "EDU-#{:rand.uniform(99999)}",
      country: "Educational Republic",
      educational_note: "Synthetic address for educational simulation",
      privacy_implications: [
        "Addresses can be used for demographic profiling",
        "Location data reveals lifestyle patterns",
        "Geographic correlation enables surveillance"
      ]
    }
  end

  defp generate_learning_context(educational_focus) do
    case educational_focus do
      :general_surveillance ->
        %{
          objective: "Understanding general surveillance techniques and privacy implications",
          techniques_demonstrated: ["Identity correlation", "Data aggregation", "Profile building"],
          countermeasures: ["Data minimization", "Identity compartmentalization", "Privacy tools"]
        }

      :family_surveillance ->
        %{
          objective: "Learning about family network surveillance and relationship mapping",
          techniques_demonstrated: ["Relationship inference", "Family network analysis", "Social connections"],
          countermeasures: ["Social graph obfuscation", "Relationship privacy", "Communication security"]
        }

      :workplace_surveillance ->
        %{
          objective: "Understanding workplace monitoring and employee surveillance",
          techniques_demonstrated: ["Employee monitoring", "Productivity tracking", "Digital workplace surveillance"],
          countermeasures: ["Employee privacy rights", "Workplace VPNs", "Digital rights awareness"]
        }

      _ ->
        %{
          objective: "General privacy and surveillance education",
          techniques_demonstrated: ["Basic surveillance methods"],
          countermeasures: ["Basic privacy protection"]
        }
    end
  end

  defp generate_privacy_implications do
    [
      %{
        category: "Identity Correlation",
        risk: "High",
        description: "Personal identifiers can be linked across platforms",
        educational_note: "Learn how identities are correlated in surveillance systems"
      },
      %{
        category: "Behavioral Profiling",
        risk: "Medium",
        description: "Activity patterns reveal personal habits and preferences",
        educational_note: "Understand how behavior analysis works in surveillance"
      },
      %{
        category: "Network Analysis",
        risk: "High",
        description: "Social connections can be mapped and analyzed",
        educational_note: "See how relationship networks are discovered and used"
      }
    ]
  end

  defp generate_vulnerability_points do
    [
      %{
        vulnerability: "Consistent username patterns",
        exploitation: "Cross-platform identification",
        countermeasure: "Use different usernames across platforms",
        educational_value: "Understanding identity compartmentalization"
      },
      %{
        vulnerability: "Location services enabled",
        exploitation: "Movement pattern tracking",
        countermeasure: "Disable location services when not needed",
        educational_value: "Learning about location privacy"
      },
      %{
        vulnerability: "Public social media profiles",
        exploitation: "Personal information harvesting",
        countermeasure: "Private profiles and limited sharing",
        educational_value: "Understanding social media privacy"
      }
    ]
  end

  defp generate_detailed_profile do
    %{
      demographics: %{
        age: :rand.uniform(60) + 18,
        occupation: "Educational #{Enum.random(["Researcher", "Teacher", "Student", "Administrator"])}",
        education_level: Enum.random(["High School", "Bachelor's", "Master's", "PhD"]),
        synthetic_note: "Demographic data for educational profiling demonstration"
      },
      interests: [
        "Privacy Education", "Digital Rights", "Surveillance Awareness",
        "Data Protection", "Educational Technology", "Synthetic Data Research"
      ],
      social_media: generate_synthetic_social_media()
    }
  end

  defp generate_comprehensive_profile do
    %{
      financial: generate_synthetic_financial_profile(),
      communication_patterns: generate_synthetic_communication_patterns(),
      digital_behavior: generate_synthetic_digital_behavior(),
      educational_assessment: %{
        privacy_knowledge_level: Enum.random(["Beginner", "Intermediate", "Advanced"]),
        surveillance_awareness: Enum.random(["Low", "Medium", "High"]),
        countermeasure_usage: Enum.random(["None", "Basic", "Advanced"])
      }
    }
  end

  defp generate_relationship_network do
    %{
      family: [
        %{name: "Educational Parent", relationship: "parent", privacy_risk: "high"},
        %{name: "Synthetic Sibling", relationship: "sibling", privacy_risk: "medium"}
      ],
      friends: [
        %{name: "Digital Friend", relationship: "friend", platform: "Educational Social Network"},
        %{name: "Privacy Buddy", relationship: "friend", platform: "Synthetic Chat App"}
      ],
      colleagues: [
        %{name: "Workplace Contact", relationship: "colleague", organization: "Educational Corp"}
      ],
      educational_note: "Synthetic relationship network for privacy education"
    }
  end

  defp generate_digital_footprint do
    %{
      online_accounts: [
        %{platform: "Educational Social Network", username: "privacylearner123", activity_level: "medium"},
        %{platform: "Synthetic Professional Network", username: "digital.educator", activity_level: "high"},
        %{platform: "Privacy Learning Platform", username: "surveillance.student", activity_level: "low"}
      ],
      digital_traces: [
        %{type: "Search history", pattern: "Privacy tools and surveillance countermeasures"},
        %{type: "App usage", pattern: "Educational and privacy-focused applications"},
        %{type: "Communication", pattern: "Privacy-conscious messaging habits"}
      ],
      surveillance_exposure: %{
        cross_platform_correlation: "Medium risk due to consistent privacy focus",
        behavioral_profiling: "Privacy-conscious behavior patterns detectable",
        countermeasures_evident: "Strong use of privacy protection tools"
      },
      educational_note: "Digital footprint demonstrates surveillance exposure and protection methods"
    }
  end

  defp generate_synthetic_social_media do
    [
      %{
        platform: "Educational Social Network",
        username: "privacyeducator#{:rand.uniform(999)}",
        followers: :rand.uniform(500) + 50,
        posts_about: ["Privacy education", "Surveillance awareness", "Digital rights"],
        privacy_settings: "Educational demonstration of privacy controls"
      }
    ]
  end

  defp generate_synthetic_financial_profile do
    %{
      account_type: "Educational Checking Account",
      bank: "Synthetic Educational Credit Union",
      spending_patterns: [
        "Privacy tools and VPN subscriptions",
        "Educational materials and courses",
        "Security and surveillance awareness books"
      ],
      financial_privacy_note: "Synthetic financial data for financial surveillance education",
      educational_focus: "Understanding financial surveillance and privacy protection"
    }
  end

  defp generate_synthetic_communication_patterns do
    %{
      messaging_apps: [
        %{app: "Secure Educational Messenger", usage: "high", encryption: "end-to-end"},
        %{app: "Privacy Learning Chat", usage: "medium", encryption: "transport"}
      ],
      communication_frequency: "Regular contact with educational network",
      privacy_practices: [
        "Uses encrypted messaging for sensitive conversations",
        "Regularly changes communication patterns",
        "Employs multiple messaging platforms for compartmentalization"
      ],
      surveillance_countermeasures: [
        "Communication timing randomization",
        "Message content obfuscation",
        "Platform switching strategies"
      ]
    }
  end

  defp generate_synthetic_digital_behavior do
    %{
      browsing_patterns: [
        "Privacy-focused search engines",
        "Surveillance education websites",
        "Digital rights advocacy platforms"
      ],
      device_usage: %{
        primary_device: "Privacy-hardened smartphone",
        security_practices: ["Regular OS updates", "Minimal app installation", "VPN usage"],
        tracking_protection: "Maximum privacy settings enabled"
      },
      online_privacy_behavior: %{
        cookie_management: "Aggressive blocking with educational exceptions",
        tracking_protection: "Comprehensive anti-surveillance measures",
        data_sharing: "Minimal sharing with educational consent only"
      }
    }
  end

  defp generate_synthetic_date do
    # Generate educational birthdate (obviously synthetic)
    year = :rand.uniform(50) + 1950
    month = :rand.uniform(12)
    day = :rand.uniform(28)

    "#{year}-#{String.pad_leading(to_string(month), 2, "0")}-#{String.pad_leading(to_string(day), 2, "0")} (Synthetic Educational Date)"
  end

  defp determine_family_role(index, size) do
    case {index, size} do
      {1, _} -> "Educational Parent 1"
      {2, _} when size > 1 -> "Educational Parent 2"
      {_, _} -> "Educational Child #{index - 2}"
    end
  end

  defp add_family_relationships(family_members) do
    Enum.map(family_members, fn member ->
      relationships = Enum.map(family_members, fn other ->
        if member.relationship_id != other.relationship_id do
          %{
            name: other.identity.full_name,
            relationship: determine_relationship(member.family_role, other.family_role),
            shared_address: true,
            privacy_implications: ["Family network correlation", "Household surveillance", "Relationship mapping"]
          }
        end
      end)
      |> Enum.filter(& &1)

      Map.put(member, :family_relationships, relationships)
    end)
  end

  defp determine_relationship(role1, role2) do
    cond do
      String.contains?(role1, "Parent") and String.contains?(role2, "Parent") -> "spouse"
      String.contains?(role1, "Parent") and String.contains?(role2, "Child") -> "parent-child"
      String.contains?(role1, "Child") and String.contains?(role2, "Parent") -> "child-parent"
      String.contains?(role1, "Child") and String.contains?(role2, "Child") -> "sibling"
      true -> "family member"
    end
  end

  defp determine_position(index, total) do
    case index do
      1 -> "Educational CEO"
      2 when total > 5 -> "Educational CTO"
      3 when total > 5 -> "Educational Manager"
      _ -> "Educational #{Enum.random(["Developer", "Researcher", "Analyst", "Coordinator"])}"
    end
  end

  defp generate_org_structure(_employees) do
    %{
      hierarchy: "Educational organizational structure for surveillance education",
      reporting_structure: "Demonstrates workplace surveillance hierarchies",
      communication_patterns: "Educational communication flow analysis",
      surveillance_implications: [
        "Hierarchical monitoring capabilities",
        "Communication pattern analysis",
        "Employee behavior tracking"
      ]
    }
  end

  defp generate_org_surveillance_points do
    [
      %{
        point: "Email monitoring",
        capability: "Full email content and metadata analysis",
        privacy_impact: "Complete communication surveillance",
        countermeasure: "External encrypted communication for personal matters"
      },
      %{
        point: "Computer activity tracking",
        capability: "Keystroke logging, screen monitoring, application usage",
        privacy_impact: "Comprehensive digital behavior surveillance",
        countermeasure: "Personal device separation and privacy awareness"
      },
      %{
        point: "Physical access monitoring",
        capability: "Badge tracking, location monitoring, attendance patterns",
        privacy_impact: "Movement and behavior pattern analysis",
        countermeasure: "Understanding monitoring scope and employee rights"
      }
    ]
  end

  defp generate_educational_privacy_policies do
    %{
      policy_type: "Educational Synthetic Privacy Policy",
      purpose: "Demonstrating workplace privacy policies and their implications",
      data_collection: "Comprehensive employee data collection (educational simulation)",
      employee_rights: [
        "Right to understand monitoring scope",
        "Right to personal privacy boundaries",
        "Right to digital privacy education"
      ],
      surveillance_disclosure: "Complete surveillance capabilities disclosed for education",
      educational_note: "Example policy showing real workplace surveillance implications"
    }
  end
end
