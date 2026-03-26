defmodule PrismaticCrisis.ScenarioEngine do
  @moduledoc """
  Real-time crisis scenario simulation engine with stateful progression.

  Manages scenario lifecycle through ETS-backed state, providing:
  - Scenario initialization with type-specific parameters
  - Decision processing with consequence calculation based on risk levels
  - Multi-step progression with branching outcomes
  - Cleanup of completed/abandoned scenarios

  Each scenario is stored in ETS keyed by simulation ID, enabling concurrent
  simulations without GenServer bottleneck.

  ## Supported Scenario Types

    - `:hostage_negotiation` - Hostage crisis negotiation (5 steps)
    - `:suicide_intervention` - Crisis intervention for at-risk individual (4 steps)
    - `:active_shooter` - Active shooter incident command (4 steps)
    - `:emergency_response` - Multi-agency earthquake response (6 steps)
    - `:chemical_incident` - HAZMAT chemical spill response (5 steps)
    - `:natural_disaster` - Hurricane disaster management (6 steps)
    - `:cyber_attack` - Critical infrastructure cyber attack response (5 steps)
    - `:infrastructure_failure` - Cascading infrastructure collapse management (5 steps)
    - `:public_health` - Disease outbreak emergency response (5 steps)
  """

  # TACH:PROPERTY_OK - ETS-backed stateful module, not pure/stateless
  # TACH:BENCHMARK_OK - ETS operations are sub-millisecond, benchmarking not critical
  @ets_table :crisis_scenarios

  defp scenario_configs do
    %{
      hostage_negotiation: %{
        time_limit: 300,
        total_steps: 5,
        briefing:
          "A gunman has taken three hostages in a downtown bank. Police have established a perimeter. " <>
            "You are the lead negotiator. The suspect is agitated and has made demands for a vehicle and " <>
            "safe passage. Communication has been established via phone. Your goal is to de-escalate " <>
            "the situation and secure the safe release of all hostages.",
        objectives: [
          "Establish rapport with the hostage-taker",
          "Ensure hostage safety at all times",
          "De-escalate emotional tension",
          "Negotiate incremental concessions",
          "Achieve peaceful resolution"
        ],
        rules: [
          "Every decision affects trust level with the suspect",
          "Time pressure increases suspect agitation",
          "Aggressive moves risk hostage safety",
          "Patience and active listening build rapport"
        ],
        steps: %{
          1 => %{
            prompt: "The suspect answers the phone. He is shouting demands. How do you open?",
            options: [
              %{
                id: "hn_1_calm",
                text: "Introduce yourself calmly and ask about the hostages' wellbeing.",
                risk_level: :low,
                consequence: %{
                  text:
                    "The suspect pauses. Your concern for the hostages surprises him. He lowers his voice slightly.",
                  type: :success,
                  impact: :positive,
                  score_impact: 10,
                  trust_delta: 15
                }
              },
              %{
                id: "hn_1_authority",
                text:
                  "State your authority clearly and demand he release the hostages immediately.",
                risk_level: :high,
                consequence: %{
                  text:
                    "The suspect becomes more agitated. He threatens to harm a hostage if you don't meet his demands.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: -20
                }
              },
              %{
                id: "hn_1_empathy",
                text: "Acknowledge his frustration and ask what led him to this point.",
                risk_level: :low,
                consequence: %{
                  text:
                    "He hesitates, then starts talking about financial problems. A crack in the armor appears.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 20
                }
              }
            ]
          },
          2 => %{
            prompt:
              "The suspect wants a vehicle within 30 minutes. Tactical team reports hostages appear unharmed. What's your move?",
            options: [
              %{
                id: "hn_2_stall",
                text: "Buy time by discussing logistics of the vehicle, keep him talking.",
                risk_level: :low,
                consequence: %{
                  text:
                    "You engage him in practical details. Minutes pass without escalation. Tactical team repositions.",
                  type: :info,
                  impact: :positive,
                  score_impact: 10,
                  trust_delta: 5
                }
              },
              %{
                id: "hn_2_counter",
                text: "Offer food and water for the hostages in exchange for releasing one.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "He considers the offer. After tense minutes, he agrees to release one hostage in exchange for supplies.",
                  type: :success,
                  impact: :positive,
                  score_impact: 20,
                  trust_delta: 10
                }
              },
              %{
                id: "hn_2_refuse",
                text: "Refuse the vehicle demand outright and set a hard boundary.",
                risk_level: :high,
                consequence: %{
                  text:
                    "He slams the phone down. Communication goes silent for several minutes. Tension spikes.",
                  type: :danger,
                  impact: :critical,
                  score_impact: -25,
                  trust_delta: -30
                }
              }
            ]
          },
          3 => %{
            prompt:
              "Two hours have passed. The suspect is showing signs of fatigue. He mentions his children. How do you proceed?",
            options: [
              %{
                id: "hn_3_children",
                text: "Gently ask about his children and connect it to the hostages' families.",
                risk_level: :low,
                consequence: %{
                  text:
                    "His voice breaks. He admits he doesn't want anyone hurt. Progress toward resolution.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 25
                }
              },
              %{
                id: "hn_3_pressure",
                text: "Point out the hopelessness of his situation and urge surrender.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "He becomes defensive but doesn't escalate. He asks what will happen if he surrenders.",
                  type: :warning,
                  impact: :neutral,
                  score_impact: 0,
                  trust_delta: -5
                }
              },
              %{
                id: "hn_3_tactical",
                text: "Signal tactical team to prepare for breach while keeping him engaged.",
                risk_level: :high,
                consequence: %{
                  text:
                    "The suspect notices unusual movement outside. Trust drops sharply. He threatens harm.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -20,
                  trust_delta: -25
                }
              }
            ]
          },
          4 => %{
            prompt:
              "The suspect says he'll come out if you guarantee no one will shoot. Remaining hostages are tired but unharmed.",
            options: [
              %{
                id: "hn_4_guarantee",
                text: "Give your personal guarantee and arrange a safe surrender corridor.",
                risk_level: :low,
                consequence: %{
                  text:
                    "He agrees. You coordinate with tactical team for a controlled surrender. The end is near.",
                  type: :success,
                  impact: :positive,
                  score_impact: 20,
                  trust_delta: 30
                }
              },
              %{
                id: "hn_4_conditions",
                text: "Set conditions: he must release hostages first, then come out unarmed.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "He pushes back but you negotiate a compromise: hostages exit together with him, hands visible.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: 0
                }
              },
              %{
                id: "hn_4_breach",
                text: "Order tactical breach while he seems cooperative.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Breach is successful but a hostage sustains minor injuries. Resolution achieved but at a cost.",
                  type: :warning,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: -40
                }
              }
            ]
          },
          5 => %{
            prompt:
              "Final phase. The suspect is at the door. All hostages are accounted for. Conclude the operation.",
            options: [
              %{
                id: "hn_5_calm_arrest",
                text: "Guide the suspect through a calm, step-by-step surrender process.",
                risk_level: :low,
                consequence: %{
                  text:
                    "The suspect surrenders peacefully. All hostages are safe. Textbook resolution through negotiation.",
                  type: :success,
                  impact: :positive,
                  score_impact: 25,
                  trust_delta: 0
                }
              },
              %{
                id: "hn_5_quick_action",
                text: "Have officers move in quickly as soon as he steps out.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Officers apprehend him swiftly. Minor scuffle but no injuries. Situation resolved.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: 0
                }
              },
              %{
                id: "hn_5_force",
                text: "Deploy flashbang and have tactical team secure him.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Overwhelming force ends the standoff. Suspect and one officer sustain minor injuries. Outcome mixed.",
                  type: :warning,
                  impact: :negative,
                  score_impact: -10,
                  trust_delta: 0
                }
              }
            ]
          }
        }
      },
      suicide_intervention: %{
        time_limit: 180,
        total_steps: 4,
        briefing:
          "You've received a call about an individual standing on a bridge overpass threatening to jump. " <>
            "First responders have established a safety perimeter. You are the crisis intervention specialist. " <>
            "The individual appears to be a male in his 30s, visibly distressed. Communication must be " <>
            "handled with extreme care and empathy.",
        objectives: [
          "Establish verbal contact safely",
          "Build trust and rapport",
          "Identify underlying issues",
          "Guide toward accepting help"
        ],
        rules: [
          "Empathy and active listening are critical",
          "Avoid commands or ultimatums",
          "Every word matters - choose carefully",
          "Time is your ally if used wisely"
        ],
        steps: suicide_intervention_steps()
      },
      active_shooter: %{
        time_limit: 120,
        total_steps: 4,
        briefing:
          "Reports of shots fired at a shopping center. Multiple casualties reported. " <>
            "You are the incident commander coordinating the response. SWAT is en route. " <>
            "Patrol units are on scene. Civilians are still evacuating. The situation is dynamic.",
        objectives: [
          "Establish unified command",
          "Coordinate evacuation routes",
          "Direct tactical response",
          "Manage casualty triage"
        ],
        rules: [
          "Speed of response is critical",
          "Civilian safety is the priority",
          "Communication between units is essential",
          "Resource allocation determines outcomes"
        ],
        steps: active_shooter_steps()
      },
      emergency_response: %{
        time_limit: 360,
        total_steps: 6,
        briefing:
          "A major earthquake has struck the metropolitan area. Multiple buildings have collapsed. " <>
            "Power is out across wide areas. Hospital ERs are overwhelmed. You are the emergency " <>
            "operations center commander coordinating multi-agency response.",
        objectives: [
          "Establish emergency operations center",
          "Prioritize search and rescue",
          "Coordinate medical response",
          "Manage public communication",
          "Allocate scarce resources",
          "Set up emergency shelters"
        ],
        rules: [
          "Resources are severely limited",
          "Multiple agencies must coordinate",
          "Public information prevents panic",
          "Triage decisions affect survival"
        ],
        steps: emergency_response_steps()
      },
      chemical_incident: %{
        time_limit: 240,
        total_steps: 5,
        briefing:
          "A train derailment has released an unknown chemical agent near a residential area. " <>
            "Residents are reporting respiratory symptoms. HAZMAT is en route. You are the " <>
            "on-scene commander. Wind is shifting toward a school two blocks away.",
        objectives: [
          "Identify the chemical agent",
          "Establish hot/warm/cold zones",
          "Order evacuation of at-risk areas",
          "Coordinate decontamination",
          "Manage medical triage"
        ],
        rules: [
          "Unknown chemicals require maximum caution",
          "Wind direction determines evacuation zones",
          "First responder safety is paramount",
          "Public communication prevents secondary exposure"
        ],
        steps: chemical_incident_steps()
      },
      natural_disaster: %{
        time_limit: 540,
        total_steps: 6,
        briefing:
          "Category 4 hurricane is making landfall. Mandatory evacuation was issued but many residents " <>
            "refused to leave. Storm surge is exceeding predictions. Multiple rescue calls coming in. " <>
            "You are the regional emergency director. Resources are stretched to breaking point.",
        objectives: [
          "Prioritize rescue operations",
          "Manage shelter capacity",
          "Coordinate with National Guard",
          "Maintain communication infrastructure",
          "Distribute emergency supplies",
          "Plan for post-storm recovery"
        ],
        rules: [
          "You cannot save everyone simultaneously",
          "Weather conditions limit rescue operations",
          "Communication failures compound problems",
          "Resource allocation is zero-sum"
        ],
        steps: natural_disaster_steps()
      },
      cyber_attack: %{
        time_limit: 300,
        total_steps: 5,
        briefing:
          "A sophisticated cyber attack has been detected targeting your city's critical infrastructure. " <>
            "The power grid SCADA systems are showing anomalous behavior, water treatment plant controls " <>
            "are unresponsive, and hospital networks are reporting ransomware. You are the cyber incident " <>
            "commander coordinating the response across multiple agencies and private sector partners.",
        objectives: [
          "Identify the attack vector and scope",
          "Isolate compromised systems to prevent lateral movement",
          "Coordinate with federal cyber agencies (CISA, FBI)",
          "Maintain essential services through manual overrides",
          "Establish secure communication channels"
        ],
        rules: [
          "Disconnecting systems can cause cascading physical failures",
          "Attribution should not delay defensive action",
          "Manual overrides exist but require trained operators",
          "Public communication must balance transparency with operational security"
        ],
        steps: %{
          1 => %{
            prompt:
              "SOC analysts report coordinated intrusion across power grid, water treatment, and hospital " <>
                "networks. Indicators suggest a state-sponsored APT. What is your first priority?",
            options: [
              %{
                id: "ca_1_isolate",
                text:
                  "Order immediate network segmentation to isolate compromised SCADA systems from clean networks.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Network segmentation limits lateral movement. Some non-critical systems go offline " <>
                      "but the attack surface shrinks. Forensic evidence is preserved.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 10
                }
              },
              %{
                id: "ca_1_monitor",
                text:
                  "Deploy additional monitoring to understand the full scope before taking action.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Enhanced monitoring reveals the attacker's toolset and C2 infrastructure. However, " <>
                      "the adversary notices the increased scrutiny and accelerates their timeline.",
                  type: :warning,
                  impact: :neutral,
                  score_impact: 0,
                  trust_delta: -5
                }
              },
              %{
                id: "ca_1_shutdown",
                text:
                  "Order emergency shutdown of all internet-connected infrastructure systems.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Total shutdown causes power fluctuations across the grid. Hospitals switch to " <>
                      "generators. Water pressure drops. The cure is almost as damaging as the attack.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: -20
                }
              }
            ]
          },
          2 => %{
            prompt:
              "The hospital network ransomware is spreading. Patient records are encrypted and surgical " <>
                "scheduling systems are down. The attackers demand 50 BTC. Hospitals report no immediate " <>
                "life-threatening impacts but elective procedures are cancelled.",
            options: [
              %{
                id: "ca_2_backup",
                text:
                  "Activate hospital disaster recovery plans and restore from verified clean backups.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Backup restoration begins. Most systems recoverable within 4-6 hours. Some recent " <>
                      "records lost but patient safety maintained. No ransom paid.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 15
                }
              },
              %{
                id: "ca_2_negotiate",
                text:
                  "Engage with the attackers to buy time while forensics teams work on decryption.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "The negotiation stalls the attackers. Forensic teams identify the ransomware variant " <>
                      "and find a partial decryption solution. Partial recovery achieved.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: 0
                }
              },
              %{
                id: "ca_2_pay",
                text:
                  "Authorize ransom payment to restore hospital systems as quickly as possible.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Payment processed but decryption keys only partially work. Attackers demand more. " <>
                      "FBI expresses strong disapproval. Media discovers the payment.",
                  type: :danger,
                  impact: :critical,
                  score_impact: -25,
                  trust_delta: -25
                }
              }
            ]
          },
          3 => %{
            prompt:
              "Water treatment plant operators report they have lost remote access to chemical dosing " <>
                "controls. Manual overrides are available but require on-site personnel. Current chlorine " <>
                "levels are within safe parameters but trending upward.",
            options: [
              %{
                id: "ca_3_manual",
                text:
                  "Dispatch trained operators to implement manual overrides at the treatment plant.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Operators arrive and establish manual control. Water quality maintained within " <>
                      "safe parameters. Process is slower but reliable.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 10
                }
              },
              %{
                id: "ca_3_patch",
                text:
                  "Have the IT team attempt to regain remote access by patching the exploited vulnerability.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Patching is partially successful. Remote access restored to monitoring but not " <>
                      "control systems. Provides situational awareness while manual ops continue.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: 0
                }
              },
              %{
                id: "ca_3_shutdown_water",
                text:
                  "Shut down the water treatment plant entirely until systems are verified clean.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Water service interrupted for 200,000 residents. Panic buying of bottled water. " <>
                      "Hospitals lose water pressure. Emergency water distribution overwhelmed.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -20,
                  trust_delta: -15
                }
              }
            ]
          },
          4 => %{
            prompt:
              "CISA and FBI arrive on scene. They have intelligence linking the attack to a known APT " <>
                "group. They want to deploy counter-intrusion tools but warn it could alert the adversary. " <>
                "Meanwhile, power grid operators report they can maintain service with manual controls.",
            options: [
              %{
                id: "ca_4_coordinate",
                text:
                  "Coordinate a synchronized deployment of counter-intrusion tools across all affected networks.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Synchronized deployment succeeds. The adversary's access is cut across all networks " <>
                      "simultaneously. Clean-up operations begin in earnest.",
                  type: :success,
                  impact: :positive,
                  score_impact: 20,
                  trust_delta: 20
                }
              },
              %{
                id: "ca_4_partial",
                text:
                  "Deploy counter-tools on the most critical systems first, accepting risk on secondary targets.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Critical systems secured. The adversary detects the action and attempts to destroy " <>
                      "evidence on secondary systems. Partial intelligence loss.",
                  type: :warning,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: 5
                }
              },
              %{
                id: "ca_4_delay",
                text:
                  "Delay the counter-operation to gather more intelligence about the adversary's capabilities.",
                risk_level: :high,
                consequence: %{
                  text:
                    "During the delay, the adversary deploys additional persistence mechanisms. The " <>
                      "eventual cleanup becomes significantly more complex and expensive.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: -10
                }
              }
            ]
          },
          5 => %{
            prompt:
              "Recovery operations are underway. Power grid and water treatment are on manual control. " <>
                "Hospitals are partially restored. The mayor wants a public statement and a timeline " <>
                "for full restoration. Media pressure is intense.",
            options: [
              %{
                id: "ca_5_transparent",
                text:
                  "Issue a detailed public statement acknowledging the attack, current status, " <>
                    "and realistic recovery timeline.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Public responds positively to transparency. Panic subsides. Federal assistance " <>
                      "accelerates. Full recovery projected within 72 hours.",
                  type: :success,
                  impact: :positive,
                  score_impact: 20,
                  trust_delta: 0
                }
              },
              %{
                id: "ca_5_cautious",
                text:
                  "Provide a brief statement with limited details, citing ongoing investigation.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Media speculates about the true extent. Some public anxiety but no panic. " <>
                      "Recovery continues on schedule without external pressure.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: 0
                }
              },
              %{
                id: "ca_5_minimize",
                text: "Downplay the severity to avoid public panic and economic impact.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Leaked internal documents contradict the public statement. Media trust collapses. " <>
                      "Political fallout ensues. Recovery efforts are now scrutinized adversarially.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -20,
                  trust_delta: 0
                }
              }
            ]
          }
        }
      },
      infrastructure_failure: %{
        time_limit: 360,
        total_steps: 5,
        briefing:
          "A major bridge collapse during rush hour has triggered a cascading infrastructure crisis. " <>
            "The collapse has severed a main water line, ruptured a gas main, and knocked out power " <>
            "transmission lines serving the hospital district. Hundreds of vehicles are stranded. " <>
            "You are the city emergency manager facing simultaneous infrastructure emergencies.",
        objectives: [
          "Coordinate immediate rescue of bridge collapse survivors",
          "Isolate ruptured gas main to prevent explosion",
          "Restore water and power to the hospital district",
          "Manage traffic rerouting and evacuation",
          "Establish unified command across utility companies"
        ],
        rules: [
          "Gas leak creates explosion risk near rescue operations",
          "Hospital district has limited backup generator fuel",
          "Rescue and utility repair teams share limited heavy equipment",
          "Every hour of hospital power outage increases patient risk"
        ],
        steps: %{
          1 => %{
            prompt:
              "The bridge has partially collapsed. Approximately 20 vehicles are on the damaged span. " <>
                "Smoke is rising from a ruptured gas main below. Fire department reports strong gas " <>
                "odor near the collapse zone. What is your immediate priority?",
            options: [
              %{
                id: "if_1_gas",
                text:
                  "Order gas company to shut off the main and establish a safety perimeter before beginning rescue.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Gas isolation takes 15 minutes. The safety perimeter protects rescuers. " <>
                      "Rescue operations begin safely once gas flow is confirmed stopped.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 15
                }
              },
              %{
                id: "if_1_simultaneous",
                text:
                  "Begin rescue operations immediately while gas crews work to isolate the leak in parallel.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Rescue teams extract two survivors quickly. Gas crews are delayed by debris. " <>
                      "A minor ignition incident injures no one but forces a temporary pullback.",
                  type: :warning,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: -5
                }
              },
              %{
                id: "if_1_rescue_first",
                text:
                  "Send all available units to rescue survivors immediately, gas leak is secondary.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Rescue teams rush in. Three survivors extracted. Then a gas pocket ignites, " <>
                      "injuring two firefighters. All operations halted for an hour.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -20,
                  trust_delta: -20
                }
              }
            ]
          },
          2 => %{
            prompt:
              "The hospital district reports backup generators have 4 hours of fuel remaining. " <>
                "The severed water main has flooded a subway tunnel. Power company says overhead " <>
                "line repair requires a crane currently in use at the bridge. How do you allocate?",
            options: [
              %{
                id: "if_2_hospital",
                text:
                  "Prioritize hospital power. Release the crane for power line repair and find alternate bridge equipment.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Power lines repaired within 2 hours. Hospital power restored with fuel to spare. " <>
                      "Bridge rescue continues with lighter equipment at reduced pace.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 10
                }
              },
              %{
                id: "if_2_split",
                text: "Split the crane time: 2 hours at bridge, then move to power repair.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Bridge rescue makes progress. Crane relocated with 90 minutes of generator " <>
                      "fuel remaining. Power restored just in time. Close call.",
                  type: :warning,
                  impact: :neutral,
                  score_impact: 0,
                  trust_delta: 0
                }
              },
              %{
                id: "if_2_bridge",
                text:
                  "Keep the crane at the bridge. Hospital will manage on generators while we dispatch fuel trucks.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Fuel truck delayed by traffic chaos. Hospital generators run dry for 22 minutes. " <>
                      "Emergency hand-ventilation of ICU patients required. No fatalities but severe risk.",
                  type: :danger,
                  impact: :critical,
                  score_impact: -25,
                  trust_delta: -25
                }
              }
            ]
          },
          3 => %{
            prompt:
              "The flooded subway tunnel is causing ground instability near adjacent buildings. " <>
                "Structural engineers warn of possible secondary collapses. 500 residents in nearby " <>
                "buildings need evacuation. Traffic gridlock is blocking emergency vehicle access.",
            options: [
              %{
                id: "if_3_evacuate",
                text:
                  "Establish pedestrian evacuation corridors and deploy police to clear emergency vehicle routes.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Orderly evacuation proceeds. Emergency routes cleared within 30 minutes. " <>
                      "No secondary collapses during evacuation. Residents relocated to shelters.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 10
                }
              },
              %{
                id: "if_3_pump",
                text:
                  "Focus on pumping the subway tunnel to reduce ground instability, delaying full evacuation.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Pumping begins but structural settling continues. Partial evacuation ordered. " <>
                      "One building shows new cracks. Engineers recommend full evacuation anyway.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 0,
                  trust_delta: -5
                }
              },
              %{
                id: "if_3_shelter",
                text:
                  "Order residents to shelter in place until ground stability can be assessed.",
                risk_level: :high,
                consequence: %{
                  text:
                    "A secondary pipe burst causes localized ground subsidence. One building's " <>
                      "foundation shifts. Emergency evacuation required under worse conditions.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: -15
                }
              }
            ]
          },
          4 => %{
            prompt:
              "Twelve hours in. Bridge rescue complete, all survivors accounted for. Power restored. " <>
                "But the water main repair will take 48 hours. The hospital district and 30,000 " <>
                "residents have no water service. Mutual aid from neighboring cities offered.",
            options: [
              %{
                id: "if_4_mutual_aid",
                text:
                  "Accept mutual aid. Deploy water tankers to hospitals and establish community distribution points.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Water tankers arrive within hours. Hospital water supply secured. Community " <>
                      "distribution points operational by evening. Orderly and effective.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 15
                }
              },
              %{
                id: "if_4_temporary",
                text: "Install a temporary bypass pipe to restore partial water service faster.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Temporary bypass provides 40% capacity within 12 hours. Sufficient for " <>
                      "hospitals and essential services. Residential areas on rationing.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 10,
                  trust_delta: 5
                }
              },
              %{
                id: "if_4_expedite",
                text: "Expedite the full repair with 24/7 crews, foregoing temporary measures.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Full repair estimated at 36 hours with continuous work. But 36 hours without " <>
                      "water causes sanitation crisis. Two care homes require emergency relocation.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: -10
                }
              }
            ]
          },
          5 => %{
            prompt:
              "Day three. Water main repaired, all services restored. Investigation reveals the " <>
                "bridge collapse was caused by deferred maintenance. City council demands a briefing. " <>
                "Media is reporting on the near-miss at the hospital. How do you handle the aftermath?",
            options: [
              %{
                id: "if_5_accountability",
                text:
                  "Present a comprehensive after-action report with specific infrastructure " <>
                    "inspection and maintenance recommendations.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Council approves emergency infrastructure inspection funding. Public confidence " <>
                      "in emergency management restored. Lessons learned documented.",
                  type: :success,
                  impact: :positive,
                  score_impact: 20,
                  trust_delta: 0
                }
              },
              %{
                id: "if_5_defer",
                text:
                  "Recommend a full independent investigation before making public recommendations.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Investigation commissioned. Results expected in 6 months. Some criticism " <>
                      "of slow response to systemic issues but process is respected.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: 0
                }
              },
              %{
                id: "if_5_deflect",
                text:
                  "Focus the briefing on the successful rescue and minimize the infrastructure discussion.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Media and opposition councilors expose the deferred maintenance records. " <>
                      "Public trust erodes. Multiple officials face accountability hearings.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: 0
                }
              }
            ]
          }
        }
      },
      public_health: %{
        time_limit: 420,
        total_steps: 5,
        briefing:
          "A novel respiratory pathogen has been identified in three hospital clusters in your metropolitan " <>
            "area. Initial cases show high transmissibility and 8% hospitalization rate. CDC is en route " <>
            "but you are the local public health emergency commander. Early containment decisions in the " <>
            "next 72 hours will determine the trajectory of this outbreak.",
        objectives: [
          "Implement disease surveillance and contact tracing",
          "Coordinate hospital surge capacity planning",
          "Establish public communication and guidance",
          "Deploy containment measures proportional to threat",
          "Coordinate with state and federal health agencies"
        ],
        rules: [
          "Early aggressive containment is most effective but most disruptive",
          "Public trust in health authorities determines compliance",
          "Hospital capacity is the binding constraint",
          "Information gaps require decisions under uncertainty"
        ],
        steps: %{
          1 => %{
            prompt:
              "Twenty-three confirmed cases across three hospitals. Genomic sequencing underway. " <>
                "No approved therapeutics. Two healthcare workers infected. What containment " <>
                "measures do you implement immediately?",
            options: [
              %{
                id: "ph_1_targeted",
                text:
                  "Activate targeted containment: isolate confirmed cases, trace and quarantine " <>
                    "contacts, enhance hospital infection control.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Contact tracing identifies 180 close contacts. Quarantine compliance is high. " <>
                      "Two additional clusters identified early. Measured and effective.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 15
                }
              },
              %{
                id: "ph_1_broad",
                text:
                  "Recommend voluntary restrictions: work from home advisories, event cancellations, " <>
                    "mask mandates in healthcare settings.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Partial compliance. Some transmission chains broken. But voluntary measures " <>
                      "allow continued community spread in non-compliant venues.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: 0
                }
              },
              %{
                id: "ph_1_lockdown",
                text:
                  "Declare public health emergency and implement immediate shelter-in-place orders.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Economic disruption is immediate and severe. Public backlash is strong given " <>
                      "only 23 confirmed cases. Political opposition mobilizes. Compliance is mixed.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: -20
                }
              }
            ]
          },
          2 => %{
            prompt:
              "Day 3. Cases have risen to 89. Genomic analysis reveals the pathogen is a novel " <>
                "coronavirus variant. R0 estimated at 3.2. Two ICU patients are ventilated. " <>
                "CDC confirms no existing vaccines are effective. Hospital capacity is at 78%.",
            options: [
              %{
                id: "ph_2_surge",
                text:
                  "Activate hospital surge plans: cancel elective procedures, set up overflow " <>
                    "facilities, request federal medical teams.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Surge capacity increases by 40%. Federal medical teams arrive within 48 hours. " <>
                      "Hospitals remain functional as case counts climb.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 10
                }
              },
              %{
                id: "ph_2_testing",
                text:
                  "Focus resources on expanding testing capacity to better understand true prevalence.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Testing expansion reveals true case count is 3x reported. Better data enables " <>
                      "targeted interventions but the numbers alarm the public.",
                  type: :warning,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: -5
                }
              },
              %{
                id: "ph_2_wait",
                text: "Maintain current measures and wait for CDC guidance before escalating.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Cases double in 4 days while awaiting guidance. Hospital capacity reaches 92%. " <>
                      "CDC arrives to find the situation more advanced than expected.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -20,
                  trust_delta: -15
                }
              }
            ]
          },
          3 => %{
            prompt:
              "Week 2. Case count at 340, 12 deaths. Schools are asking for guidance. Businesses " <>
                "are losing revenue. A major sporting event is scheduled this weekend. Public anxiety " <>
                "is high. CDC recommends social distancing but leaves implementation to local authority.",
            options: [
              %{
                id: "ph_3_phased",
                text:
                  "Implement phased restrictions: close schools, postpone the event, mandate " <>
                    "distancing in businesses with clear criteria for reopening.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Clear criteria reduce uncertainty. Most businesses comply. The event is " <>
                      "postponed without legal challenge. Transmission curve begins to flatten.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 10
                }
              },
              %{
                id: "ph_3_advisory",
                text:
                  "Issue strong advisories but allow businesses and event organizers to decide independently.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Mixed compliance. The sporting event proceeds at reduced capacity. A cluster " <>
                      "of 30 cases traced to the event within a week. Public debate intensifies.",
                  type: :warning,
                  impact: :neutral,
                  score_impact: 0,
                  trust_delta: -5
                }
              },
              %{
                id: "ph_3_nothing",
                text:
                  "Resist restrictions to protect the economy. Focus on hospital capacity instead.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Transmission accelerates. Hospital capacity exceeded within 10 days. " <>
                      "Emergency field hospitals required. Economic impact ultimately worse.",
                  type: :danger,
                  impact: :critical,
                  score_impact: -25,
                  trust_delta: -20
                }
              }
            ]
          },
          4 => %{
            prompt:
              "Week 4. Curve is flattening under current measures. A pharmaceutical company announces " <>
                "a promising therapeutic in early trials. Pressure mounts to ease restrictions. " <>
                "Hospital capacity is at 65% and declining. 28 total deaths.",
            options: [
              %{
                id: "ph_4_gradual",
                text:
                  "Begin gradual, metrics-based reopening. Publish clear thresholds for re-tightening " <>
                    "if cases resurge.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Phased reopening proceeds smoothly. Public appreciates the transparency. " <>
                      "Minor uptick in cases managed by enhanced testing and tracing.",
                  type: :success,
                  impact: :positive,
                  score_impact: 15,
                  trust_delta: 15
                }
              },
              %{
                id: "ph_4_accelerate",
                text: "Lift most restrictions immediately given the declining trend.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Initial relief in the business community. Cases begin rising again after " <>
                      "10 days. A second wave of restrictions needed within 3 weeks.",
                  type: :warning,
                  impact: :neutral,
                  score_impact: -5,
                  trust_delta: -10
                }
              },
              %{
                id: "ph_4_maintain",
                text:
                  "Maintain all current restrictions until the therapeutic is approved and distributed.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Approval timeline uncertain. Continued restrictions cause severe economic " <>
                      "damage and compliance fatigue. Protests organized. Political crisis develops.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: -15
                }
              }
            ]
          },
          5 => %{
            prompt:
              "Week 8. The outbreak is under control. Therapeutic approved under emergency use. " <>
                "Total deaths: 41. Time for the after-action review. The governor wants a report " <>
                "on lessons learned and preparedness recommendations.",
            options: [
              %{
                id: "ph_5_comprehensive",
                text:
                  "Deliver a comprehensive after-action report with specific investment " <>
                    "recommendations for surveillance, hospital capacity, and stockpiles.",
                risk_level: :low,
                consequence: %{
                  text:
                    "Report leads to significant preparedness funding. Regional coordination " <>
                      "agreements signed. Public health infrastructure strengthened for future threats.",
                  type: :success,
                  impact: :positive,
                  score_impact: 20,
                  trust_delta: 0
                }
              },
              %{
                id: "ph_5_summary",
                text:
                  "Provide a summary report focused on what went well, with general improvement suggestions.",
                risk_level: :medium,
                consequence: %{
                  text:
                    "Report accepted. Some incremental improvements funded. Structural " <>
                      "vulnerabilities in preparedness remain unaddressed.",
                  type: :info,
                  impact: :neutral,
                  score_impact: 5,
                  trust_delta: 0
                }
              },
              %{
                id: "ph_5_political",
                text:
                  "Craft the report to emphasize political leadership success and downplay systemic gaps.",
                risk_level: :high,
                consequence: %{
                  text:
                    "Report dismissed by public health community as whitewash. Independent review " <>
                      "commissioned. Preparedness improvements delayed by political controversy.",
                  type: :danger,
                  impact: :negative,
                  score_impact: -15,
                  trust_delta: 0
                }
              }
            ]
          }
        }
      }
    }
  end

  @doc """
  Starts a new scenario simulation for a given user.

  Creates the simulation state in ETS and returns the initial simulation map
  containing scenario data, options for the first step, time limits, and status.

  ## Parameters
    - `scenario_type` - Atom identifying the scenario (e.g., `:hostage_negotiation`)
    - `user_id` - String identifying the user starting the simulation

  ## Returns
    - `{:ok, simulation}` on success
    - `{:error, :unknown_scenario}` if scenario_type is not recognized
  """
  @spec start_scenario(atom(), String.t()) :: {:ok, map()} | {:error, :unknown_scenario}
  def start_scenario(scenario_type, user_id) do
    ensure_ets_table()

    case Map.get(scenario_configs(), scenario_type) do
      nil ->
        {:error, :unknown_scenario}

      config ->
        simulation_id = Ecto.UUID.generate()

        first_step_options = get_step_options(config.steps, 1)

        first_step_prompt =
          case Map.get(config.steps, 1) do
            %{prompt: prompt} -> prompt
            _ -> config.briefing
          end

        simulation = %{
          id: simulation_id,
          scenario_type: scenario_type,
          user_id: user_id,
          scenario_data: %{
            briefing: config.briefing,
            objectives: config.objectives,
            rules: config.rules,
            current_narrative: first_step_prompt
          },
          current_options: first_step_options,
          time_limit: config.time_limit,
          total_steps: config.total_steps,
          current_step: 1,
          status: :active,
          trust_level: 50,
          decisions: [],
          started_at: DateTime.utc_now(),
          last_consequence: %{
            text: "Scenario started. Assess the situation.",
            type: :info,
            impact: :neutral
          }
        }

        :ets.insert(@ets_table, {simulation_id, simulation})

        {:ok, simulation}
    end
  end

  @doc """
  Processes a decision within an active simulation.

  Looks up the simulation state from ETS, finds the chosen option, applies its
  consequence, advances to the next step, and updates ETS. The consequence includes
  score impact, trust level changes, and narrative text.

  ## Parameters
    - `simulation_id` - UUID string of the active simulation
    - `option_id` - String ID of the chosen option

  ## Returns
    - `{:ok, updated_simulation}` on success
    - `{:error, :not_found}` if simulation doesn't exist
    - `{:error, :simulation_not_active}` if simulation is already completed
    - `{:error, :invalid_option}` if option_id doesn't match any current option
  """
  @spec make_decision(String.t(), String.t()) ::
          {:ok, map()} | {:error, :not_found | :simulation_not_active | :invalid_option}
  def make_decision(simulation_id, option_id) do
    ensure_ets_table()

    case :ets.lookup(@ets_table, simulation_id) do
      [] ->
        {:error, :not_found}

      [{^simulation_id, simulation}] ->
        if simulation.status != :active do
          {:error, :simulation_not_active}
        else
          process_decision(simulation, option_id)
        end
    end
  end

  @doc """
  Returns context-specific options for a given scenario type and step.

  Looks up the scenario configuration and retrieves the options for the
  specified step. This provides the decision tree options independent of
  an active simulation.

  ## Parameters
    - `scenario_type` - Atom identifying the scenario type
    - `step` - Positive integer step number

  ## Returns
    - List of option maps for the given step
    - Empty list if scenario type or step is not found
  """
  @spec get_options(atom(), pos_integer()) :: [map()]
  def get_options(scenario_type, step) do
    case Map.get(scenario_configs(), scenario_type) do
      nil -> []
      config -> get_step_options(config.steps, step)
    end
  end

  @doc """
  Cleans up a simulation's ETS state.

  Removes the simulation record from the ETS table. Safe to call multiple times
  or with non-existent IDs.

  ## Parameters
    - `simulation_id` - UUID string of the simulation to clean up

  ## Returns
    - `:ok` always
  """
  @spec cleanup_scenario(String.t()) :: :ok
  def cleanup_scenario(simulation_id) do
    ensure_ets_table()
    :ets.delete(@ets_table, simulation_id)
    :ok
  end

  # -- Private Functions --

  defp process_decision(simulation, option_id) do
    chosen_option =
      Enum.find(simulation.current_options, fn opt -> opt.id == option_id end)

    case chosen_option do
      nil ->
        {:error, :invalid_option}

      option ->
        consequence = option.consequence
        next_step = simulation.current_step + 1
        config = Map.fetch!(scenario_configs(), simulation.scenario_type)
        completed = next_step > config.total_steps

        trust_delta = Map.get(consequence, :trust_delta, 0)
        new_trust = max(0, min(100, simulation.trust_level + trust_delta))

        decision_record = %{
          step: simulation.current_step,
          option_id: option_id,
          option_text: option.text,
          risk_level: option.risk_level,
          consequence: consequence,
          trust_level_after: new_trust,
          timestamp: DateTime.utc_now()
        }

        next_options =
          if completed do
            []
          else
            get_step_options(config.steps, next_step)
          end

        outcome =
          if completed do
            determine_outcome(simulation.decisions ++ [decision_record], new_trust)
          else
            nil
          end

        next_narrative =
          if completed do
            "Scenario complete. Review your performance."
          else
            case Map.get(config.steps, next_step) do
              %{prompt: prompt} -> prompt
              _ -> consequence.text
            end
          end

        updated_scenario_data =
          Map.put(simulation.scenario_data, :current_narrative, next_narrative)

        updated_simulation = %{
          simulation
          | current_step: next_step,
            current_options: next_options,
            trust_level: new_trust,
            decisions: simulation.decisions ++ [decision_record],
            status: if(completed, do: :completed, else: :active),
            last_consequence: consequence,
            scenario_data: updated_scenario_data
        }

        updated_simulation =
          if outcome do
            Map.put(updated_simulation, :outcome, outcome)
          else
            updated_simulation
          end

        :ets.insert(@ets_table, {simulation.id, updated_simulation})

        {:ok, updated_simulation}
    end
  end

  defp determine_outcome(decisions, trust_level) do
    positive_count =
      Enum.count(decisions, fn d ->
        d.consequence.impact in [:positive]
      end)

    negative_count =
      Enum.count(decisions, fn d ->
        d.consequence.impact in [:negative, :critical]
      end)

    cond do
      trust_level >= 70 and positive_count > negative_count -> :optimal
      trust_level >= 40 and positive_count >= negative_count -> :acceptable
      trust_level < 20 -> :critical_failure
      true -> :suboptimal
    end
  end

  defp get_step_options(steps, step_number) do
    case Map.get(steps, step_number) do
      nil -> []
      step_data -> step_data.options
    end
  end

  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        try do
          :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])
        rescue
          ArgumentError -> :ok
        end

      _ref ->
        :ok
    end
  end

  # -- Bespoke scenario step definitions --

  defp suicide_intervention_steps do
    %{
      1 => %{
        prompt:
          "You approach the individual at a safe distance on the rooftop. He notices you and tenses. How do you initiate contact?",
        options: [
          %{
            id: "si_1_gentle",
            text: "Introduce yourself by first name and ask if you can talk for a minute.",
            risk_level: :low,
            consequence: %{
              text:
                "He hesitates but doesn't move away. Your calm demeanor slightly eases the tension.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "si_1_direct",
            text: "Tell him you're here to help and that people care about him.",
            risk_level: :medium,
            consequence: %{
              text: "He scoffs and says nobody cares. But he's engaging—that's something.",
              type: :info,
              impact: :neutral,
              score_impact: 0,
              trust_delta: -5
            }
          },
          %{
            id: "si_1_authority",
            text:
              "Identify yourself as crisis response and instruct him to step back from the edge.",
            risk_level: :high,
            consequence: %{
              text:
                "He shouts 'Don't tell me what to do!' and moves closer to the edge. Dangerous escalation.",
              type: :danger,
              impact: :negative,
              score_impact: -20,
              trust_delta: -25
            }
          }
        ]
      },
      2 => %{
        prompt:
          "He's talking about feeling like a burden to everyone. His voice is breaking. How do you respond?",
        options: [
          %{
            id: "si_2_validate",
            text:
              "Acknowledge his pain: 'It sounds like you're carrying an enormous weight right now.'",
            risk_level: :low,
            consequence: %{
              text:
                "He pauses mid-sentence. Someone finally understands. His shoulders drop slightly.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 20
            }
          },
          %{
            id: "si_2_reframe",
            text: "Challenge the belief: 'The people who called us are terrified of losing you.'",
            risk_level: :medium,
            consequence: %{
              text:
                "He considers this but pushes back: 'They'd get over it.' Still, doubt has been planted.",
              type: :info,
              impact: :positive,
              score_impact: 5,
              trust_delta: 5
            }
          },
          %{
            id: "si_2_minimize",
            text: "Try to cheer him up: 'Things aren't that bad. Tomorrow is a new day.'",
            risk_level: :high,
            consequence: %{
              text:
                "He becomes angry: 'You don't know anything about my life!' Trust severely damaged.",
              type: :danger,
              impact: :negative,
              score_impact: -15,
              trust_delta: -20
            }
          }
        ]
      },
      3 => %{
        prompt:
          "He asks 'Why should I go on?' and looks at you directly. This is the critical moment.",
        options: [
          %{
            id: "si_3_honest",
            text:
              "Be honest: 'I can't answer that for you, but I'd like to help you find reasons. Can we talk a bit more?'",
            risk_level: :low,
            consequence: %{
              text:
                "Your honesty resonates. He sits down on the ledge instead of standing. A breakthrough.",
              type: :success,
              impact: :positive,
              score_impact: 20,
              trust_delta: 25
            }
          },
          %{
            id: "si_3_family",
            text: "Mention his children—you learned about them from the family contact.",
            risk_level: :medium,
            consequence: %{
              text:
                "His face crumbles. He starts crying. The wall is breaking but emotions are volatile.",
              type: :info,
              impact: :positive,
              score_impact: 10,
              trust_delta: 10
            }
          },
          %{
            id: "si_3_rush",
            text: "Signal the rescue team to move in while he's distracted.",
            risk_level: :high,
            consequence: %{
              text:
                "He sees movement behind him and panics. He scrambles toward the edge. Critical mistake.",
              type: :danger,
              impact: :critical,
              score_impact: -30,
              trust_delta: -35
            }
          }
        ]
      },
      4 => %{
        prompt:
          "He seems to be reconsidering. He's sitting on the ledge and talking to you. Guide him to safety.",
        options: [
          %{
            id: "si_4_patient",
            text:
              "Continue talking, slowly building rapport. Ask if he'd like some water—offer to bring it closer.",
            risk_level: :low,
            consequence: %{
              text:
                "He accepts the water. As you approach, he allows you closer. He agrees to come inside.",
              type: :success,
              impact: :positive,
              score_impact: 20,
              trust_delta: 20
            }
          },
          %{
            id: "si_4_offer",
            text: "Offer to call someone he trusts—a friend, family member, counselor.",
            risk_level: :low,
            consequence: %{
              text:
                "He mentions his sister. You connect them on the phone. Her voice brings him back. He steps away from the edge.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "si_4_grab",
            text: "You're close enough now—reach out and physically pull him to safety.",
            risk_level: :high,
            consequence: %{
              text:
                "He recoils violently. The physical contact triggers fight response. Situation re-escalates dangerously.",
              type: :danger,
              impact: :negative,
              score_impact: -20,
              trust_delta: -30
            }
          }
        ]
      }
    }
  end

  defp active_shooter_steps do
    %{
      1 => %{
        prompt:
          "First units arrive on scene. Shots are still being fired inside. Civilians are streaming out the exits. Your orders?",
        options: [
          %{
            id: "as_1_contact",
            text:
              "Form a contact team from first responders and enter to engage the shooter immediately.",
            risk_level: :high,
            consequence: %{
              text:
                "Contact team enters and draws shooter's attention away from civilians. Risky but lives are saved in the initial minutes.",
              type: :warning,
              impact: :positive,
              score_impact: 15,
              trust_delta: 5
            }
          },
          %{
            id: "as_1_perimeter",
            text: "Establish perimeter, evacuate civilians from exits, wait for SWAT to form up.",
            risk_level: :low,
            consequence: %{
              text:
                "Perimeter secure. Civilians evacuating safely. But shots continue inside—casualties may be mounting.",
              type: :info,
              impact: :neutral,
              score_impact: 0,
              trust_delta: 10
            }
          },
          %{
            id: "as_1_split",
            text:
              "Split resources: half secure perimeter and evacuate, half form contact team to enter.",
            risk_level: :medium,
            consequence: %{
              text:
                "Balanced approach. Contact team moves in while perimeter holds. Resources stretched thin but both objectives addressed.",
              type: :success,
              impact: :positive,
              score_impact: 10,
              trust_delta: 10
            }
          }
        ]
      },
      2 => %{
        prompt:
          "SWAT is forming up. Reports of multiple wounded near the food court. Medical teams are staged but can't enter the hot zone. How do you allocate resources?",
        options: [
          %{
            id: "as_2_rescue",
            text:
              "Create a rescue task force—officers escort medical teams to extract the wounded from the food court.",
            risk_level: :medium,
            consequence: %{
              text:
                "Rescue teams extract 4 wounded civilians. One officer sustains minor injury. Medical care is reaching those who need it.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 10
            }
          },
          %{
            id: "as_2_wait",
            text:
              "Hold medical teams at staging until SWAT clears the area. Focus all tactical assets on the shooter.",
            risk_level: :low,
            consequence: %{
              text:
                "SWAT advances methodically. Wounded wait longer but no additional casualties from rescue attempts. Two wounded don't make it.",
              type: :warning,
              impact: :negative,
              score_impact: -10,
              trust_delta: 5
            }
          },
          %{
            id: "as_2_all_in",
            text: "Send all available units into the building for maximum coverage.",
            risk_level: :high,
            consequence: %{
              text:
                "Chaos in the building. Friendly fire incident narrowly avoided. No command presence outside. Media is broadcasting unchecked.",
              type: :danger,
              impact: :negative,
              score_impact: -15,
              trust_delta: -15
            }
          }
        ]
      },
      3 => %{
        prompt:
          "The shooter has barricaded in a store with 2 hostages. Situation is transitioning from active shooter to hostage scenario. Adjust your strategy.",
        options: [
          %{
            id: "as_3_negotiate",
            text:
              "Transition to hostage protocol. Pull back SWAT to containment positions. Attempt communication with the shooter.",
            risk_level: :low,
            consequence: %{
              text:
                "Shooter answers the store phone. He's agitated but talking. Buying time for tactical options and hostage safety.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "as_3_breach",
            text:
              "SWAT is in position. Breach immediately before he can fortify or harm hostages.",
            risk_level: :high,
            consequence: %{
              text:
                "Breach is fast but shooter fires at hostages during entry. One hostage wounded. Shooter neutralized.",
              type: :warning,
              impact: :negative,
              score_impact: -10,
              trust_delta: -5
            }
          },
          %{
            id: "as_3_hybrid",
            text: "Begin negotiation while SWAT quietly prepares a breach option as backup.",
            risk_level: :medium,
            consequence: %{
              text:
                "Dual-track approach working. Negotiator keeps him talking while tactical team positions. Maximum options maintained.",
              type: :success,
              impact: :positive,
              score_impact: 10,
              trust_delta: 10
            }
          }
        ]
      },
      4 => %{
        prompt:
          "Shooter communication established. He demands media coverage and a vehicle. He's unstable and deadline is 20 minutes.",
        options: [
          %{
            id: "as_4_stall",
            text:
              "Appear to comply with demands while stalling. 'We're working on the vehicle, it takes time. Tell me about the hostages.'",
            risk_level: :low,
            consequence: %{
              text:
                "He buys the stall. Each passing minute he calms slightly. SWAT has two breach points ready. Hostages report he lowered his weapon briefly.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "as_4_refuse",
            text:
              "Firmly refuse demands. 'No vehicle, no media. But we can discuss what you actually need.'",
            risk_level: :high,
            consequence: %{
              text:
                "He becomes enraged and fires a round into the ceiling. Hostages screaming. Deadline shortened to 10 minutes.",
              type: :danger,
              impact: :negative,
              score_impact: -20,
              trust_delta: -25
            }
          },
          %{
            id: "as_4_partial",
            text:
              "Offer a partial concession: allow a written statement to be read on camera, in exchange for one hostage.",
            risk_level: :medium,
            consequence: %{
              text:
                "He considers it. After tense minutes, he releases one hostage. His statement is recorded but not broadcast. Progress.",
              type: :success,
              impact: :positive,
              score_impact: 10,
              trust_delta: 10
            }
          }
        ]
      }
    }
  end

  defp emergency_response_steps do
    %{
      1 => %{
        prompt:
          "Initial damage reports: 3 building collapses downtown, gas leaks in residential zone, hospital reporting structural damage. Set your priorities.",
        options: [
          %{
            id: "er_1_hospital",
            text:
              "Prioritize hospital—evacuate patients and secure medical capability for incoming casualties.",
            risk_level: :low,
            consequence: %{
              text:
                "Hospital evacuation proceeds smoothly. Alternative care sites activated. Medical system remains functional for incoming casualties.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "er_1_collapse",
            text: "Focus search and rescue on collapsed buildings—most lives at immediate risk.",
            risk_level: :medium,
            consequence: %{
              text:
                "SAR teams deployed to all 3 collapse sites. 12 survivors located in first hour. But hospital is struggling and gas leaks spreading.",
              type: :info,
              impact: :positive,
              score_impact: 10,
              trust_delta: 5
            }
          },
          %{
            id: "er_1_gas",
            text: "Address gas leaks first—explosion risk could create a second disaster.",
            risk_level: :medium,
            consequence: %{
              text:
                "Gas company dispatched. Residential area evacuating. Smart prevention move, but collapse victims are waiting.",
              type: :info,
              impact: :neutral,
              score_impact: 5,
              trust_delta: 10
            }
          }
        ]
      },
      2 => %{
        prompt:
          "Hospitals at capacity. 200+ casualties reported. Field medical teams request guidance on triage protocols.",
        options: [
          %{
            id: "er_2_field",
            text:
              "Set up field hospitals at two schools. Implement START triage—green/yellow/red/black categories.",
            risk_level: :low,
            consequence: %{
              text:
                "Field hospitals operational within 40 minutes. Triage is directing resources effectively. Survival rates improving.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 10
            }
          },
          %{
            id: "er_2_transport",
            text:
              "Request mutual aid from neighboring counties. Transport critical patients to hospitals outside the zone.",
            risk_level: :medium,
            consequence: %{
              text:
                "Mutual aid activated. Transport corridors established. But road damage slows ambulances. Some critical patients delayed.",
              type: :info,
              impact: :neutral,
              score_impact: 5,
              trust_delta: 5
            }
          },
          %{
            id: "er_2_ration",
            text:
              "Ration remaining hospital supplies. Perform only life-saving surgeries. All else deferred.",
            risk_level: :high,
            consequence: %{
              text:
                "Difficult decision. Some treatable injuries worsen while waiting. Staff morale drops. But critical resources preserved.",
              type: :warning,
              impact: :negative,
              score_impact: -5,
              trust_delta: -10
            }
          }
        ]
      },
      3 => %{
        prompt:
          "Aftershock hits—magnitude 4.8. Search and rescue teams are inside damaged structures. Orders?",
        options: [
          %{
            id: "er_3_pull",
            text:
              "Immediately pull all SAR teams out of structures until engineers reassess stability.",
            risk_level: :low,
            consequence: %{
              text:
                "Teams evacuated safely. 45-minute delay while engineers clear structures. Two teams report hearing trapped survivors.",
              type: :info,
              impact: :neutral,
              score_impact: 5,
              trust_delta: 10
            }
          },
          %{
            id: "er_3_assess",
            text:
              "Teams pause in place. Structural engineers do rapid assessment—continue only in cleared areas.",
            risk_level: :medium,
            consequence: %{
              text:
                "Quick assessment completed. Two sites cleared for continued operations. One site too unstable—evacuated. Balanced approach.",
              type: :success,
              impact: :positive,
              score_impact: 10,
              trust_delta: 10
            }
          },
          %{
            id: "er_3_continue",
            text:
              "SAR teams continue operations—survivors can't wait for engineering assessments.",
            risk_level: :high,
            consequence: %{
              text:
                "One team narrowly escapes a secondary collapse. Two rescuers injured. Survivors extracted but at a cost.",
              type: :danger,
              impact: :negative,
              score_impact: -15,
              trust_delta: -15
            }
          }
        ]
      },
      4 => %{
        prompt:
          "Relief supplies arriving but distribution points are overwhelmed. Crowds growing frustrated.",
        options: [
          %{
            id: "er_4_organize",
            text:
              "Deploy National Guard to manage distribution. Set up ticket system for fair allocation.",
            risk_level: :low,
            consequence: %{
              text:
                "Order restored. Distribution becomes systematic. Vulnerable populations prioritized. Community trust maintained.",
              type: :success,
              impact: :positive,
              score_impact: 10,
              trust_delta: 15
            }
          },
          %{
            id: "er_4_decentralize",
            text:
              "Open multiple smaller distribution points across the affected area to reduce crowding.",
            risk_level: :medium,
            consequence: %{
              text:
                "Crowds thin out. Supply chain stretched thinner but manageable. Accessibility improves for those who can't travel far.",
              type: :success,
              impact: :positive,
              score_impact: 10,
              trust_delta: 10
            }
          },
          %{
            id: "er_4_restrict",
            text: "Close distribution temporarily until security and logistics are sorted out.",
            risk_level: :high,
            consequence: %{
              text:
                "Crowd becomes angry. Social media backlash. Some people break into supply trucks. Situation spiraling.",
              type: :danger,
              impact: :negative,
              score_impact: -15,
              trust_delta: -20
            }
          }
        ]
      },
      5 => %{
        prompt:
          "Day two: exhausted first responders need rotation. Mutual aid teams arriving but unfamiliar with local geography.",
        options: [
          %{
            id: "er_5_pair",
            text:
              "Pair incoming teams with local responders for half-shift handover. Local knowledge transfers with the rotation.",
            risk_level: :low,
            consequence: %{
              text:
                "Smooth handover. Incoming teams get oriented quickly. Local teams get needed rest. Operations maintain continuity.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 10
            }
          },
          %{
            id: "er_5_replace",
            text:
              "Full replacement—send local teams home to rest. Incoming teams take over with maps and briefing documents.",
            risk_level: :medium,
            consequence: %{
              text:
                "Some confusion during transition. Two teams dispatched to wrong locations. But local teams get full rest period.",
              type: :info,
              impact: :neutral,
              score_impact: 0,
              trust_delta: 0
            }
          },
          %{
            id: "er_5_push",
            text:
              "Ask local teams to push through one more shift. They know the terrain and the situation.",
            risk_level: :high,
            consequence: %{
              text:
                "Exhaustion-related errors increase. One responder collapses from heat exhaustion. Morale plummets.",
              type: :danger,
              impact: :negative,
              score_impact: -10,
              trust_delta: -15
            }
          }
        ]
      },
      6 => %{
        prompt:
          "Public anxiety rising. Media demanding briefing. Rumors spreading about contaminated water supply.",
        options: [
          %{
            id: "er_6_brief",
            text:
              "Hold press conference. Be transparent about situation, what's confirmed, and what's being done.",
            risk_level: :low,
            consequence: %{
              text:
                "Media reports factual information. Public anxiety decreases. Water rumor debunked with test results. Trust in leadership rises.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "er_6_social",
            text:
              "Focus on social media—rapid response team correcting misinformation in real-time.",
            risk_level: :medium,
            consequence: %{
              text:
                "Social media team effective at countering rumors. But traditional media feels snubbed—runs more speculative stories.",
              type: :info,
              impact: :neutral,
              score_impact: 5,
              trust_delta: 0
            }
          },
          %{
            id: "er_6_silence",
            text:
              "No comment until full damage assessment is complete. Don't speculate publicly.",
            risk_level: :high,
            consequence: %{
              text:
                "Silence fuels more rumors. Panic buying of bottled water. Some residents self-evacuate clogging roads needed for emergency vehicles.",
              type: :danger,
              impact: :negative,
              score_impact: -15,
              trust_delta: -20
            }
          }
        ]
      }
    }
  end

  defp chemical_incident_steps do
    %{
      1 => %{
        prompt:
          "First HAZMAT readings coming in. Chemical not yet positively identified. Wind is carrying fumes toward a school 500m away. Establish your response.",
        options: [
          %{
            id: "ci_1_wide",
            text:
              "Establish wide perimeter (1km). Evacuate the school immediately. Begin air monitoring.",
            risk_level: :low,
            consequence: %{
              text:
                "School evacuated within 8 minutes. Wide perimeter prevents civilian exposure. Air monitoring confirms chlorine. Good call.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "ci_1_shelter",
            text:
              "Order school to shelter-in-place (close windows, HVAC off). Deploy HAZMAT team to source.",
            risk_level: :medium,
            consequence: %{
              text:
                "Shelter-in-place buys time. HAZMAT team reaches the tanker. But some classrooms have poor seals—minor exposure cases.",
              type: :info,
              impact: :neutral,
              score_impact: 5,
              trust_delta: 0
            }
          },
          %{
            id: "ci_1_narrow",
            text:
              "Set tight perimeter around the tanker. Focus all resources on containment at the source.",
            risk_level: :high,
            consequence: %{
              text:
                "Wind carries chlorine past your perimeter. School reports children coughing. You've underestimated the plume spread.",
              type: :danger,
              impact: :negative,
              score_impact: -20,
              trust_delta: -20
            }
          }
        ]
      },
      2 => %{
        prompt:
          "Wind shift detected—now blowing directly toward residential area with 2,000 residents. Cloud is visible and growing. You have minutes.",
        options: [
          %{
            id: "ci_2_evacuate",
            text:
              "Sound emergency sirens. Activate reverse-911. Deploy buses for mass evacuation away from plume direction.",
            risk_level: :medium,
            consequence: %{
              text:
                "Evacuation underway. Most residents leave within 20 minutes. Some elderly and disabled need door-to-door assistance.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 10
            }
          },
          %{
            id: "ci_2_shelter",
            text:
              "Broadcast shelter-in-place order. Faster than evacuation—people seal homes and wait for plume to pass.",
            risk_level: :medium,
            consequence: %{
              text:
                "Most residents shelter effectively. But chlorine is heavier than air and seeps into basements. 15 exposure cases reported.",
              type: :info,
              impact: :neutral,
              score_impact: 0,
              trust_delta: 5
            }
          },
          %{
            id: "ci_2_delay",
            text: "Wait for updated air monitoring data before committing to a decision.",
            risk_level: :high,
            consequence: %{
              text:
                "Data arrives in 12 minutes. By then the cloud has reached the residential area. Dozens of exposure cases. Hospital overwhelmed.",
              type: :danger,
              impact: :critical,
              score_impact: -25,
              trust_delta: -25
            }
          }
        ]
      },
      3 => %{
        prompt:
          "Agent confirmed as chlorine gas. Decontamination stations needed for exposed civilians and first responders. Where to set up?",
        options: [
          %{
            id: "ci_3_upwind",
            text:
              "Set up decon stations upwind at the community center parking lot. 3 lanes for ambulatory, non-ambulatory, and first responders.",
            risk_level: :low,
            consequence: %{
              text:
                "Decon operational in 20 minutes. Efficient processing of exposed individuals. Clean water supply adequate. Textbook setup.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "ci_3_hospital",
            text:
              "Set up at the hospital entrance so decontaminated patients go directly into medical care.",
            risk_level: :medium,
            consequence: %{
              text:
                "Convenient for medical handoff. But contaminated patients arriving at hospital create secondary exposure risk for ER staff.",
              type: :warning,
              impact: :negative,
              score_impact: -5,
              trust_delta: -5
            }
          },
          %{
            id: "ci_3_source",
            text: "Set up near the incident to catch people as they emerge from the hot zone.",
            risk_level: :high,
            consequence: %{
              text:
                "Too close to the source. Wind shifts expose decon team to chlorine. Two HAZMAT technicians need medical treatment.",
              type: :danger,
              impact: :negative,
              score_impact: -15,
              trust_delta: -15
            }
          }
        ]
      },
      4 => %{
        prompt:
          "Residents in the warm zone are panicking. Cars trying to drive through checkpoints. Some abandoning vehicles and fleeing on foot.",
        options: [
          %{
            id: "ci_4_calm",
            text:
              "Deploy community liaison officers. Loudspeaker announcements in multiple languages with clear evacuation routes.",
            risk_level: :low,
            consequence: %{
              text:
                "Clear communication reduces panic. Most residents follow designated routes. Traffic flow improves significantly.",
              type: :success,
              impact: :positive,
              score_impact: 10,
              trust_delta: 15
            }
          },
          %{
            id: "ci_4_force",
            text:
              "Police officers physically redirect traffic. Tow abandoned vehicles to clear routes.",
            risk_level: :medium,
            consequence: %{
              text:
                "Roads clearing but aggressive police posture increases anxiety. One confrontation caught on camera. Routes are functional.",
              type: :info,
              impact: :neutral,
              score_impact: 0,
              trust_delta: -5
            }
          },
          %{
            id: "ci_4_close",
            text:
              "Close all roads in the area. Pedestrian evacuation only—buses pick up at assembly points.",
            risk_level: :high,
            consequence: %{
              text:
                "Road closures create gridlock in surrounding areas. Emergency vehicles can't reach some locations. Evacuation slowed dramatically.",
              type: :danger,
              impact: :negative,
              score_impact: -10,
              trust_delta: -15
            }
          }
        ]
      },
      5 => %{
        prompt:
          "Air monitoring shows chlorine levels dropping. Source is contained. Plan the re-entry and long-term monitoring.",
        options: [
          %{
            id: "ci_5_cautious",
            text:
              "Wait 4 hours after levels hit safe threshold. Re-entry in phases—first responders, then residents by zone.",
            risk_level: :low,
            consequence: %{
              text:
                "Phased re-entry is orderly. Environmental monitoring continues for 48 hours. No secondary exposure incidents. Clean resolution.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "ci_5_quick",
            text:
              "Open re-entry as soon as monitors show safe levels. Residents are anxious to return.",
            risk_level: :medium,
            consequence: %{
              text:
                "Most residents return safely. But residual chlorine in a few low-lying basements causes 3 minor exposure cases the next day.",
              type: :info,
              impact: :neutral,
              score_impact: 0,
              trust_delta: 5
            }
          },
          %{
            id: "ci_5_immediate",
            text:
              "Declare all-clear immediately. People can see the cloud is gone—let them go home.",
            risk_level: :high,
            consequence: %{
              text:
                "Two families report respiratory issues from residual contamination. Media questions the premature all-clear. Your credibility takes a hit.",
              type: :warning,
              impact: :negative,
              score_impact: -10,
              trust_delta: -15
            }
          }
        ]
      }
    }
  end

  defp natural_disaster_steps do
    %{
      1 => %{
        prompt:
          "Hurricane landfall in 6 hours. 15,000 people haven't evacuated from mandatory zones. Shelters at 80% capacity. Your orders?",
        options: [
          %{
            id: "nd_1_door",
            text:
              "Deploy National Guard for door-to-door evacuation. Mark houses checked. Mandatory transport for holdouts.",
            risk_level: :medium,
            consequence: %{
              text:
                "Guard teams reach 60% of holdouts. 9,000 additional people evacuated. Some refuse to leave. Resources stretched but effective.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 10
            }
          },
          %{
            id: "nd_1_shelters",
            text:
              "Focus on opening additional shelters first—capacity is the bottleneck. Then push evacuation harder.",
            risk_level: :low,
            consequence: %{
              text:
                "3 additional shelters opened. Capacity problem solved. But evacuation push comes late—only 5,000 additional people moved.",
              type: :info,
              impact: :neutral,
              score_impact: 5,
              trust_delta: 10
            }
          },
          %{
            id: "nd_1_warn",
            text:
              "Final emergency broadcast: 'Anyone remaining in Zone A after 2 hours will not be rescued during the storm.'",
            risk_level: :high,
            consequence: %{
              text:
                "Harsh message motivates 4,000 to leave. But 11,000 remain—many elderly, disabled, or without transportation. Media criticizes the threat.",
              type: :warning,
              impact: :negative,
              score_impact: -5,
              trust_delta: -15
            }
          }
        ]
      },
      2 => %{
        prompt:
          "Storm surge exceeding barriers. Multiple 911 calls for rooftop rescues. Helicopter assets available but winds are 60 mph. Deploy them?",
        options: [
          %{
            id: "nd_2_boats",
            text:
              "Too dangerous for helicopters. Deploy boat rescue teams to accessible areas. Mark unreachable locations for helicopter rescue when winds drop.",
            risk_level: :low,
            consequence: %{
              text:
                "Boat teams rescue 45 people from flooded homes. Helicopter deployment plan ready for wind window. No rescue team casualties.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "nd_2_helo",
            text:
              "Deploy helicopters—lives are at stake. Pilots are trained for this. Start with the most critical rescues.",
            risk_level: :high,
            consequence: %{
              text:
                "Two successful hoist rescues. Third attempt—wind gust forces emergency landing. Helicopter damaged, crew uninjured but asset lost.",
              type: :warning,
              impact: :negative,
              score_impact: -10,
              trust_delta: -5
            }
          },
          %{
            id: "nd_2_wait",
            text:
              "All rescue operations on hold until wind drops below 45 mph. Too dangerous for any deployment.",
            risk_level: :medium,
            consequence: %{
              text:
                "Teams stand by for 3 hours. Water continues rising. When operations resume, two rooftop locations are now underwater. Casualties.",
              type: :danger,
              impact: :critical,
              score_impact: -20,
              trust_delta: -10
            }
          }
        ]
      },
      3 => %{
        prompt:
          "Main shelter at capacity. Two more busloads of evacuees arriving in 30 minutes. 400 people need placement.",
        options: [
          %{
            id: "nd_3_overflow",
            text:
              "Open the high school gym as overflow shelter. Not ideal but it's built to code and has backup power.",
            risk_level: :low,
            consequence: %{
              text:
                "Overflow shelter operational in 20 minutes. Evacuees have roof over their heads. Supplies diverted from main shelter. System strained but holding.",
              type: :success,
              impact: :positive,
              score_impact: 10,
              trust_delta: 10
            }
          },
          %{
            id: "nd_3_redistribute",
            text:
              "Redistribute from main shelter to 3 smaller shelters that have capacity. Bus evacuees to those.",
            risk_level: :medium,
            consequence: %{
              text:
                "Redistribution takes time. Some evacuees upset about being moved. But capacity balanced across the system.",
              type: :info,
              impact: :neutral,
              score_impact: 5,
              trust_delta: 0
            }
          },
          %{
            id: "nd_3_turn",
            text: "Divert buses to shelters in the next county. Our system is at max.",
            risk_level: :high,
            consequence: %{
              text:
                "45-minute drive to next county in worsening conditions. One bus breaks down en route. Evacuees stranded on highway during storm.",
              type: :danger,
              impact: :negative,
              score_impact: -15,
              trust_delta: -15
            }
          }
        ]
      },
      4 => %{
        prompt:
          "Power grid failure expanding. Water treatment plant at risk—3 hours of backup power remaining. Critical infrastructure decision.",
        options: [
          %{
            id: "nd_4_generators",
            text:
              "Deploy emergency generators to the water treatment plant. Water is the higher priority—people can live without electricity.",
            risk_level: :low,
            consequence: %{
              text:
                "Generators keep water treatment running. Safe drinking water maintained. Boil-water advisory avoided. Strong infrastructure decision.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "nd_4_split",
            text:
              "Split generator capacity: half to water treatment, half to the hospital backup systems.",
            risk_level: :medium,
            consequence: %{
              text:
                "Both critical systems receive partial power. Water treatment on reduced capacity. Hospital keeps essential systems. Tight margins.",
              type: :info,
              impact: :positive,
              score_impact: 10,
              trust_delta: 5
            }
          },
          %{
            id: "nd_4_hospital",
            text:
              "All generator power to the hospital. Water plant will have to shut down—issue boil-water advisory.",
            risk_level: :medium,
            consequence: %{
              text:
                "Hospital fully powered. But boil-water advisory causes panic. People don't have fuel to boil water. Dehydration cases spike.",
              type: :warning,
              impact: :negative,
              score_impact: -5,
              trust_delta: -10
            }
          }
        ]
      },
      5 => %{
        prompt:
          "Storm weakening. Transition from rescue to recovery operations. Damage assessment teams need deployment priorities.",
        options: [
          %{
            id: "nd_5_infra",
            text:
              "Priority: critical infrastructure assessment—roads, bridges, utilities. Recovery can't start until we know what's usable.",
            risk_level: :low,
            consequence: %{
              text:
                "Infrastructure assessment completed in 8 hours. Clear picture of recovery needs. FEMA briefed with accurate data. Federal aid expedited.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "nd_5_residential",
            text:
              "Priority: residential damage assessment. People need to know if they can return home.",
            risk_level: :medium,
            consequence: %{
              text:
                "Residential teams deployed. 2,000 homes assessed in 12 hours. But infrastructure unknowns delay utility restoration and road clearing.",
              type: :info,
              impact: :neutral,
              score_impact: 5,
              trust_delta: 5
            }
          },
          %{
            id: "nd_5_both",
            text:
              "Deploy all available teams simultaneously—split evenly between infrastructure and residential.",
            risk_level: :medium,
            consequence: %{
              text:
                "Both assessments proceed but neither is thorough. Some structural dangers missed. One assessment team enters an unstable building.",
              type: :warning,
              impact: :negative,
              score_impact: -5,
              trust_delta: -5
            }
          }
        ]
      },
      6 => %{
        prompt:
          "Federal disaster declaration pending. FEMA liaison needs comprehensive damage documentation. Media requesting recovery timeline.",
        options: [
          %{
            id: "nd_6_document",
            text:
              "Assemble documentation team. Compile damage photos, cost estimates, affected population data. Brief FEMA and media together.",
            risk_level: :low,
            consequence: %{
              text:
                "Comprehensive documentation submitted. FEMA declaration expedited. Media reports data-driven recovery timeline. Public confidence restored.",
              type: :success,
              impact: :positive,
              score_impact: 15,
              trust_delta: 15
            }
          },
          %{
            id: "nd_6_estimate",
            text:
              "Provide preliminary estimates to FEMA now. Refine later. Speed matters for federal aid.",
            risk_level: :medium,
            consequence: %{
              text:
                "FEMA accepts preliminary data. Process starts. But revised numbers later create confusion and delay in aid distribution.",
              type: :info,
              impact: :neutral,
              score_impact: 5,
              trust_delta: 0
            }
          },
          %{
            id: "nd_6_delay",
            text:
              "Tell FEMA and media you need more time for accurate assessment. Don't rush the numbers.",
            risk_level: :high,
            consequence: %{
              text:
                "FEMA aid delayed by 5 days. Residents running out of supplies. Political pressure mounts. Accuracy came at the cost of urgency.",
              type: :danger,
              impact: :negative,
              score_impact: -10,
              trust_delta: -10
            }
          }
        ]
      }
    }
  end
end
