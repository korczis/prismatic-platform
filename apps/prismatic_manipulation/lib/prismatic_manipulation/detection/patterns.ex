defmodule PrismaticManipulation.Detection.Patterns do
  @moduledoc """
  Comprehensive pattern library for manipulation detection.

  Contains detection patterns for 35+ manipulation techniques across
  5 categories: cognitive, emotional, social, informational, technical.

  ## Pattern Structure

  Each pattern includes:
  - Regex patterns for text matching
  - Weight (contribution to confidence)
  - Context indicators
  - False positive filters

  ## Usage

      patterns = Patterns.for_technique(:cognitive, :anchoring)
      matches = Patterns.match_all(patterns, content)

  """

  @type pattern :: %{
          regex: Regex.t(),
          weight: float(),
          description: String.t(),
          false_positive_filter: Regex.t() | nil
        }

  @type pattern_match :: %{
          pattern: pattern(),
          matched: boolean(),
          positions: [{non_neg_integer(), non_neg_integer()}],
          confidence_contribution: float()
        }

  # ============================================================================
  # COGNITIVE MANIPULATION PATTERNS
  # ============================================================================

  @cognitive_anchoring [
    %{
      regex: ~r/originally\s+(?:priced\s+at\s+)?\$?[\d,]+(?:\.\d{2})?/i,
      weight: 0.7,
      description: "Original price anchor",
      false_positive_filter: nil
    },
    %{
      regex: ~r/was\s+\$?[\d,]+(?:\.\d{2})?\s*(?:now|today)/i,
      weight: 0.6,
      description: "Was/now price comparison",
      false_positive_filter: nil
    },
    %{
      regex: ~r/compare\s+at\s+\$?[\d,]+/i,
      weight: 0.7,
      description: "Compare at price",
      false_positive_filter: nil
    },
    %{
      regex: ~r/retail\s+value\s+(?:of\s+)?\$?[\d,]+/i,
      weight: 0.6,
      description: "Retail value anchor",
      false_positive_filter: nil
    },
    %{
      regex: ~r/save\s+(?:up\s+to\s+)?\$?[\d,]+(?:\.\d{2})?|save\s+\d+%/i,
      weight: 0.5,
      description: "Savings anchor",
      false_positive_filter: nil
    },
    %{
      regex: ~r/valued?\s+at\s+(?:over\s+)?\$?[\d,]+/i,
      weight: 0.6,
      description: "Value anchor",
      false_positive_filter: nil
    },
    %{
      regex: ~r/\d+%\s+off(?:\s+the\s+original)?/i,
      weight: 0.5,
      description: "Percentage discount anchor",
      false_positive_filter: nil
    }
  ]

  @cognitive_framing [
    %{
      regex: ~r/(?:only|just)\s+\$?[\d.]+\s+(?:per|a)\s+(?:day|week|month)/i,
      weight: 0.7,
      description: "Per-unit framing",
      false_positive_filter: nil
    },
    %{
      regex: ~r/less\s+than\s+(?:the\s+(?:cost|price)\s+of\s+)?(?:a\s+)?(?:cup\s+of\s+coffee|latte|lunch)/i,
      weight: 0.8,
      description: "Coffee comparison framing",
      false_positive_filter: nil
    },
    %{
      regex: ~r/think\s+(?:of|about)\s+it\s+(?:this\s+way|like\s+this)/i,
      weight: 0.5,
      description: "Reframing indicator",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:90|95|99)%\s+(?:fat[-\s]?free|success(?:\s+rate)?)/i,
      weight: 0.6,
      description: "Positive frame of negatives",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:only|just)\s+(?:a\s+)?(?:small|tiny|minor)\s+(?:investment|cost|fee)/i,
      weight: 0.6,
      description: "Minimization framing",
      false_positive_filter: nil
    }
  ]

  @cognitive_scarcity [
    %{
      regex: ~r/(?:only|just)\s+\d+\s+(?:left|remaining|available)/i,
      weight: 0.8,
      description: "Limited quantity",
      false_positive_filter: ~r/inventory\s+management|stock\s+report/i
    },
    %{
      regex: ~r/limited\s+(?:time|edition|offer|supply|availability)/i,
      weight: 0.7,
      description: "Limited offer",
      false_positive_filter: nil
    },
    %{
      regex: ~r/while\s+(?:supplies|stocks?|quantities?)\s+last/i,
      weight: 0.7,
      description: "Supply constraint",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:selling|going)\s+fast|almost\s+(?:sold\s+out|gone)/i,
      weight: 0.7,
      description: "Urgency through scarcity",
      false_positive_filter: nil
    },
    %{
      regex: ~r/\d+\s+(?:people|customers?|users?)\s+(?:are\s+)?(?:viewing|looking\s+at)/i,
      weight: 0.8,
      description: "Competition scarcity",
      false_positive_filter: nil
    },
    %{
      regex: ~r/exclusive\s+(?:offer|access|deal|opportunity)/i,
      weight: 0.6,
      description: "Exclusivity scarcity",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:first|next)\s+\d+\s+(?:customers?|orders?|buyers?)/i,
      weight: 0.7,
      description: "First-come scarcity",
      false_positive_filter: nil
    }
  ]

  @cognitive_overload [
    %{
      regex: ~r/(?:[^.!?]*[.!?]\s*){15,}/,
      weight: 0.5,
      description: "Excessive information density",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:additionally|furthermore|moreover|also|plus)(?:[^.!?]*(?:additionally|furthermore|moreover|also|plus)){3,}/i,
      weight: 0.6,
      description: "Stacking connectors",
      false_positive_filter: nil
    },
    %{
      regex: ~r/terms\s+and\s+conditions.*?(?:\d{4,}\s+words|\d+\s+pages)/i,
      weight: 0.8,
      description: "Excessive terms",
      false_positive_filter: nil
    }
  ]

  @cognitive_confirmation [
    %{
      regex: ~r/(?:as\s+you\s+(?:already\s+)?know|you\s+(?:already\s+)?understand)/i,
      weight: 0.5,
      description: "Presumed agreement",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:smart|intelligent|savvy)\s+(?:people|customers?|investors?)\s+(?:like\s+you|know)/i,
      weight: 0.7,
      description: "Flattery confirmation",
      false_positive_filter: nil
    },
    %{
      regex: ~r/you\s+(?:probably|likely)\s+(?:already\s+)?(?:agree|know|think)/i,
      weight: 0.5,
      description: "Assumed belief",
      false_positive_filter: nil
    }
  ]

  @cognitive_availability [
    %{
      regex: ~r/(?:remember|recall|think\s+(?:about|back\s+to))\s+(?:when|the\s+time)/i,
      weight: 0.5,
      description: "Memory priming",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:just\s+)?(?:last\s+)?(?:week|month|year)(?:,\s+)?(?:we\s+saw|there\s+was)/i,
      weight: 0.4,
      description: "Recent event anchoring",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:imagine|picture|visualize)\s+(?:yourself|this|what)/i,
      weight: 0.5,
      description: "Visualization priming",
      false_positive_filter: nil
    }
  ]

  @cognitive_priming [
    %{
      regex: ~r/(?:before\s+(?:we|I)\s+(?:begin|start|continue)|first,?\s+(?:let\s+me|I\s+want\s+to))/i,
      weight: 0.4,
      description: "Setup priming",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:success|wealth|freedom|happiness|security)\s+(?:is|means|equals)/i,
      weight: 0.5,
      description: "Value priming",
      false_positive_filter: nil
    }
  ]

  # ============================================================================
  # EMOTIONAL MANIPULATION PATTERNS
  # ============================================================================

  @emotional_fear [
    %{
      regex: ~r/(?:you|your\s+(?:family|children|loved\s+ones?))\s+(?:could|might|may)\s+(?:be\s+(?:at\s+)?risk|lose|suffer)/i,
      weight: 0.8,
      description: "Personal risk threat",
      false_positive_filter: ~r/health\s+(?:advisory|warning)|safety\s+notice/i
    },
    %{
      regex: ~r/(?:don't\s+)?(?:let|allow)\s+(?:this|it)\s+(?:to\s+)?happen\s+to\s+you/i,
      weight: 0.7,
      description: "Threat avoidance",
      false_positive_filter: nil
    },
    %{
      regex: ~r/before\s+it(?:'s|\s+is)\s+too\s+late/i,
      weight: 0.8,
      description: "Deadline fear",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:protect|secure|safeguard)\s+(?:yourself|your\s+(?:family|future|assets))/i,
      weight: 0.5,
      description: "Protection appeal",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:warning|danger|alert|threat|risk)(?:!|:)/i,
      weight: 0.6,
      description: "Fear words",
      false_positive_filter: ~r/technical\s+warning|system\s+alert/i
    },
    %{
      regex: ~r/(?:what\s+if|imagine\s+if)\s+(?:you|something)\s+(?:lost|happened|failed)/i,
      weight: 0.7,
      description: "Fear scenario",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:nightmare|disaster|catastrophe|crisis)\s+(?:scenario|waiting\s+to\s+happen)/i,
      weight: 0.7,
      description: "Catastrophizing",
      false_positive_filter: nil
    }
  ]

  @emotional_urgency [
    %{
      regex: ~r/(?:act|buy|order|call|click|sign\s+up)\s+(?:now|today|immediately)/i,
      weight: 0.8,
      description: "Action urgency",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:offer|deal|price|discount)\s+(?:expires?|ends?)\s+(?:today|tonight|tomorrow|soon|in\s+\d+)/i,
      weight: 0.8,
      description: "Expiration urgency",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:don't|do\s+not)\s+(?:wait|delay|hesitate|miss\s+(?:out|this))/i,
      weight: 0.7,
      description: "Anti-delay pressure",
      false_positive_filter: nil
    },
    %{
      regex: ~r/time\s+is\s+(?:running\s+out|limited|of\s+the\s+essence)/i,
      weight: 0.8,
      description: "Time pressure",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:only|just)\s+\d+\s+(?:hours?|minutes?|days?)\s+(?:left|remaining)/i,
      weight: 0.9,
      description: "Countdown urgency",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:last|final)\s+chance|one[-\s]time\s+(?:offer|opportunity)/i,
      weight: 0.8,
      description: "Finality urgency",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:hurry|rush|quick(?:ly)?|fast)(?:!|\s+(?:before|while))/i,
      weight: 0.7,
      description: "Hurry words",
      false_positive_filter: nil
    }
  ]

  @emotional_trust [
    %{
      regex: ~r/(?:trust|believe)\s+me(?:\s+(?:on\s+this|when\s+I\s+say))?/i,
      weight: 0.6,
      description: "Direct trust appeal",
      false_positive_filter: nil
    },
    %{
      regex: ~r/I\s+(?:wouldn't|would\s+never)\s+(?:lie|mislead|steer\s+you\s+wrong)/i,
      weight: 0.7,
      description: "Honesty claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:just\s+)?between\s+(?:you\s+and\s+me|us)|off\s+the\s+record/i,
      weight: 0.6,
      description: "False intimacy",
      false_positive_filter: nil
    },
    %{
      regex: ~r/I'm\s+(?:telling|sharing)\s+(?:this|you)\s+(?:as\s+a\s+friend|because\s+I\s+(?:care|trust))/i,
      weight: 0.7,
      description: "Friend framing",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:confidential|insider|private)\s+(?:information|tip|access)/i,
      weight: 0.6,
      description: "Exclusive access trust",
      false_positive_filter: nil
    }
  ]

  @emotional_reciprocity [
    %{
      regex: ~r/(?:free|complimentary)\s+(?:gift|bonus|sample|trial)/i,
      weight: 0.6,
      description: "Free gift offer",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:as\s+a\s+)?(?:thank\s+you|token\s+of\s+(?:our\s+)?appreciation)/i,
      weight: 0.6,
      description: "Gratitude framing",
      false_positive_filter: nil
    },
    %{
      regex: ~r/no\s+(?:strings|obligation|commitment)\s+attached/i,
      weight: 0.5,
      description: "No obligation claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:we(?:'ve|\s+have)\s+)?(?:done|given|provided)\s+(?:so\s+much|all\s+this)\s+for\s+you/i,
      weight: 0.7,
      description: "Past favor leverage",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:after\s+)?(?:all|everything)\s+(?:we(?:'ve|\s+have)|I(?:'ve|\s+have))\s+done/i,
      weight: 0.7,
      description: "Obligation creation",
      false_positive_filter: nil
    }
  ]

  @emotional_authority [
    %{
      regex: ~r/(?:experts?|scientists?|doctors?|researchers?|professionals?)\s+(?:say|agree|recommend|confirm)/i,
      weight: 0.6,
      description: "Expert endorsement",
      false_positive_filter: ~r/peer[-\s]?reviewed|(?:published|cited)\s+in/i
    },
    %{
      regex: ~r/(?:studies?|research)\s+(?:shows?|proves?|confirms?|demonstrates?)/i,
      weight: 0.5,
      description: "Study claim",
      false_positive_filter: ~r/(?:university|journal)\s+of/i
    },
    %{
      regex: ~r/(?:according\s+to|as\s+(?:seen|featured)\s+(?:on|in))\s+(?:experts?|the\s+news|[A-Z][A-Za-z]+)/i,
      weight: 0.5,
      description: "Attribution appeal",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:#1|number\s+one|leading|top[-\s]?rated|best[-\s]?selling)/i,
      weight: 0.5,
      description: "Ranking claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:certified|approved|endorsed|recommended)\s+by/i,
      weight: 0.5,
      description: "Certification claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:used|trusted|chosen)\s+by\s+(?:millions?|thousands?|professionals?|experts?)/i,
      weight: 0.6,
      description: "Usage authority",
      false_positive_filter: nil
    }
  ]

  @emotional_guilt [
    %{
      regex: ~r/(?:if\s+you\s+(?:really|truly)|don't\s+you)\s+(?:care|love|want)/i,
      weight: 0.8,
      description: "Care questioning",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:how\s+could|can)\s+you\s+(?:do\s+this|say\s+that|even\s+(?:think|consider))/i,
      weight: 0.7,
      description: "Judgment framing",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:think\s+(?:of|about)|consider)\s+(?:the\s+)?(?:children|animals|victims|less\s+fortunate)/i,
      weight: 0.6,
      description: "Victim guilt",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:you\s+)?(?:owe|should\s+feel|have\s+a\s+(?:duty|responsibility))/i,
      weight: 0.6,
      description: "Obligation guilt",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:what\s+would|how\s+will)\s+(?:people|others?|your\s+(?:family|friends?))\s+think/i,
      weight: 0.7,
      description: "Social judgment guilt",
      false_positive_filter: nil
    }
  ]

  @emotional_hope [
    %{
      regex: ~r/(?:get\s+rich|make\s+money|financial\s+freedom)\s+(?:quick(?:ly)?|fast|easy|overnight)/i,
      weight: 0.9,
      description: "Get rich quick",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:change|transform)\s+your\s+(?:life|future|destiny)\s+(?:forever|today|now)/i,
      weight: 0.7,
      description: "Life transformation promise",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:secret|hidden|little[-\s]?known)\s+(?:method|technique|strategy|formula)/i,
      weight: 0.8,
      description: "Secret method",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:guaranteed|proven|100%)\s+(?:results|success|effective)/i,
      weight: 0.8,
      description: "Guarantee claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:miracle|breakthrough|revolutionary|game[-\s]?changing)/i,
      weight: 0.7,
      description: "Miracle words",
      false_positive_filter: nil
    }
  ]

  # ============================================================================
  # SOCIAL MANIPULATION PATTERNS
  # ============================================================================

  @social_proof [
    %{
      regex: ~r/(?:everyone|everybody)\s+(?:is\s+(?:doing|buying|using)|loves?|wants?)/i,
      weight: 0.7,
      description: "Universal adoption claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:millions?|thousands?|hundreds?)\s+of\s+(?:people|customers?|users?|satisfied)/i,
      weight: 0.6,
      description: "Large number claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/join\s+(?:over\s+)?[\d,]+(?:\+)?\s+(?:others?|people|customers?|members?|users?)/i,
      weight: 0.7,
      description: "Join crowd appeal",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:best[-\s]?seller|most\s+popular|top[-\s]?rated|highest[-\s]?rated)/i,
      weight: 0.5,
      description: "Popularity claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/\d+(?:\.\d)?(?:\s+out\s+of\s+\d)?(?:\s+stars?|\s*\/\s*\d)?\s+(?:rating|reviews?)/i,
      weight: 0.4,
      description: "Rating display",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:trending|viral|sensation|phenomenon)/i,
      weight: 0.6,
      description: "Trend claim",
      false_positive_filter: nil
    }
  ]

  @social_consensus [
    %{
      regex: ~r/(?:everyone|everybody)\s+(?:agrees?|knows?|thinks?|believes?)/i,
      weight: 0.8,
      description: "Universal agreement claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:nobody|no\s+one)\s+(?:disagrees?|denies?|disputes?|questions?)/i,
      weight: 0.7,
      description: "No dissent claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:it(?:'s|\s+is)\s+)?(?:common|general|conventional)\s+(?:knowledge|wisdom|understanding)/i,
      weight: 0.6,
      description: "Common knowledge claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:overwhelming|vast)\s+(?:majority|consensus)/i,
      weight: 0.6,
      description: "Majority claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:\d{2}%|\d+\s+out\s+of\s+\d+)\s+(?:people|experts?|scientists?)\s+agree/i,
      weight: 0.5,
      description: "Percentage agreement",
      false_positive_filter: nil
    }
  ]

  @social_polarization [
    %{
      regex: ~r/(?:us|we)\s+(?:vs\.?|versus|against)\s+(?:them|they)/i,
      weight: 0.9,
      description: "Us vs them",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:the|those)\s+(?:enemy|opposition|other\s+side)/i,
      weight: 0.7,
      description: "Enemy framing",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:you(?:'re|\s+are)\s+either|if\s+you(?:'re|\s+are)\s+not)\s+(?:with|for)\s+us/i,
      weight: 0.9,
      description: "Binary choice",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:wake\s+up|open\s+your\s+eyes?|see\s+the\s+truth)/i,
      weight: 0.6,
      description: "Awakening call",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:real|true)\s+(?:americans?|patriots?|believers?)/i,
      weight: 0.8,
      description: "True believer framing",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:those\s+)?people\s+(?:like\s+them|are\s+(?:all|always))/i,
      weight: 0.7,
      description: "Outgroup generalization",
      false_positive_filter: nil
    }
  ]

  @social_isolation [
    %{
      regex: ~r/(?:they|mainstream\s+media)\s+(?:don't\s+want\s+you\s+to|won't\s+tell\s+you)/i,
      weight: 0.8,
      description: "Information gatekeeping",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:only|just)\s+(?:we|I|here)\s+(?:can|will)\s+(?:tell|show|give)\s+you/i,
      weight: 0.8,
      description: "Exclusive source claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:you\s+)?can(?:'t|\s+not)\s+trust\s+(?:anyone|them|the\s+(?:media|government|experts?))/i,
      weight: 0.8,
      description: "Distrust seeding",
      false_positive_filter: nil
    }
  ]

  @social_groupthink [
    %{
      regex: ~r/(?:we\s+all|as\s+a\s+(?:group|community|family))\s+(?:agree|believe|know)/i,
      weight: 0.6,
      description: "Group agreement",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:don't\s+)?(?:rock|upset)\s+the\s+boat/i,
      weight: 0.7,
      description: "Conformity pressure",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:team\s+player|one\s+of\s+us|part\s+of\s+the\s+(?:family|team))/i,
      weight: 0.5,
      description: "Group identity",
      false_positive_filter: nil
    }
  ]

  @social_peer_pressure [
    %{
      regex: ~r/(?:everyone\s+(?:else\s+)?(?:is|has)|all\s+your\s+(?:friends|peers))/i,
      weight: 0.7,
      description: "Peer comparison",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:don't\s+)?(?:be\s+)?(?:left\s+(?:behind|out)|miss\s+(?:out|the\s+(?:boat|bus)))/i,
      weight: 0.7,
      description: "FOMO appeal",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:what\s+will|how\s+will)\s+(?:people|others?|your\s+(?:friends?|peers?))\s+(?:think|say)/i,
      weight: 0.7,
      description: "Social judgment",
      false_positive_filter: nil
    }
  ]

  @social_tribalism [
    %{
      regex: ~r/(?:our|my)\s+(?:people|kind|type|group)/i,
      weight: 0.6,
      description: "Tribal identity",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:loyalty|allegiance)\s+to\s+(?:our|the\s+(?:group|cause|movement))/i,
      weight: 0.7,
      description: "Loyalty appeal",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:traitor|betrayer|turncoat|sellout)/i,
      weight: 0.8,
      description: "Betrayal accusation",
      false_positive_filter: nil
    }
  ]

  # ============================================================================
  # INFORMATIONAL MANIPULATION PATTERNS
  # ============================================================================

  @informational_disinformation [
    %{
      regex: ~r/(?:they|the\s+(?:government|media|elite))\s+don't\s+want\s+you\s+to\s+know/i,
      weight: 0.9,
      description: "Suppressed truth claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:secret(?:ly)?|hidden)\s+(?:revealed|exposed|uncovered)/i,
      weight: 0.7,
      description: "Revelation claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:mainstream\s+media|msm|big\s+(?:tech|pharma))\s+(?:won't|refuses?\s+to|is\s+hiding)/i,
      weight: 0.8,
      description: "Media suppression",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:cover[-\s]?up|conspiracy|hoax|fake\s+news)/i,
      weight: 0.6,
      description: "Conspiracy language",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:truth|what\s+(?:they|the\s+media))\s+(?:doesn't|don't|won't)\s+(?:want\s+you\s+to|tell)/i,
      weight: 0.8,
      description: "Hidden truth",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:do\s+your\s+own\s+research|DYOR|look\s+it\s+up\s+yourself)/i,
      weight: 0.5,
      description: "Research deflection",
      false_positive_filter: nil
    }
  ]

  @informational_gaslighting [
    %{
      regex: ~r/(?:you(?:'re|\s+are)\s+(?:just\s+)?(?:imagining|crazy|paranoid|overreacting|being\s+(?:dramatic|sensitive)))/i,
      weight: 0.9,
      description: "Reality denial",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:that\s+(?:never|didn't)\s+happen|I\s+never\s+said\s+that)/i,
      weight: 0.8,
      description: "Event denial",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:you(?:'re|\s+are)\s+)?(?:remembering|recalling)\s+(?:it\s+)?wrong(?:ly)?/i,
      weight: 0.9,
      description: "Memory questioning",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:no\s+one\s+else\s+(?:thinks|feels|sees)|everyone\s+(?:else\s+)?disagrees)/i,
      weight: 0.8,
      description: "Isolation through denial",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:you(?:'re|\s+are)\s+)?(?:making|blowing)\s+(?:this|it)\s+(?:up|into\s+a\s+big\s+deal)/i,
      weight: 0.7,
      description: "Minimization",
      false_positive_filter: nil
    }
  ]

  @informational_propaganda [
    %{
      regex: ~r/(?:enemy\s+of\s+the\s+people|threat\s+to\s+(?:our\s+)?(?:way\s+of\s+life|democracy|freedom))/i,
      weight: 0.9,
      description: "Enemy framing",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:glorious|heroic|patriotic)\s+(?:struggle|fight|cause)/i,
      weight: 0.7,
      description: "Glorification language",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:never\s+forget|always\s+remember|history\s+will\s+(?:judge|remember))/i,
      weight: 0.5,
      description: "Historical appeal",
      false_positive_filter: nil
    }
  ]

  @informational_narrative [
    %{
      regex: ~r/(?:the\s+real\s+story|what\s+(?:really|actually)\s+happened|the\s+truth\s+is)/i,
      weight: 0.5,
      description: "Alternative narrative",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:they\s+)?(?:want\s+you\s+to\s+believe|are\s+trying\s+to\s+(?:make|convince)\s+you)/i,
      weight: 0.7,
      description: "Counter-narrative",
      false_positive_filter: nil
    }
  ]

  @informational_cherry_picking [
    %{
      regex: ~r/(?:for\s+example|take\s+(?:this|the)\s+case\s+of|consider\s+(?:this|the\s+fact))/i,
      weight: 0.3,
      description: "Example selection",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:proof|evidence)\s+(?:that|shows?)/i,
      weight: 0.3,
      description: "Selective proof",
      false_positive_filter: nil
    }
  ]

  @informational_whataboutism [
    %{
      regex: ~r/(?:what\s+about|but\s+what\s+about|how\s+about)\s+(?:when|the\s+time)/i,
      weight: 0.7,
      description: "Deflection",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:but\s+)?(?:they|you)\s+(?:did|said|also)\s+(?:the\s+same|worse)/i,
      weight: 0.6,
      description: "Tu quoque",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:double\s+standard|hypocrisy|hypocrite)/i,
      weight: 0.5,
      description: "Hypocrisy accusation",
      false_positive_filter: nil
    }
  ]

  # ============================================================================
  # TECHNICAL MANIPULATION PATTERNS
  # ============================================================================

  @technical_dark_patterns [
    %{
      regex: ~r/(?:to\s+unsubscribe|cancel\s+(?:subscription|membership)),?\s+(?:call|mail|fax|write\s+to)/i,
      weight: 0.8,
      description: "Difficult unsubscribe",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:pre[-\s]?checked|pre[-\s]?selected|default(?:ed)?(?:\s+to)?(?:\s+on)?)/i,
      weight: 0.6,
      description: "Pre-checked option",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:by\s+(?:clicking|continuing|proceeding),?\s+you\s+agree)/i,
      weight: 0.5,
      description: "Hidden consent",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:confirm(?:shaming)?)\s*:\s*(?:no,?\s+I\s+don't|I\s+hate|I\s+prefer\s+to\s+miss)/i,
      weight: 0.8,
      description: "Confirmshaming",
      false_positive_filter: nil
    }
  ]

  @technical_synthetic [
    %{
      regex: ~r/(?:\[AI\s+generated\]|\[generated\s+(?:by|with)\s+AI\])/i,
      weight: 0.3,
      description: "AI disclosure (good)",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:this\s+is\s+not\s+(?:a\s+)?(?:real|actual)|(?:fake|synthetic|generated)\s+(?:image|video|audio))/i,
      weight: 0.4,
      description: "Synthetic disclosure",
      false_positive_filter: nil
    }
  ]

  @technical_astroturfing [
    %{
      regex: ~r/(?:organic|grassroots)\s+(?:movement|campaign|support)/i,
      weight: 0.4,
      description: "Grassroots claim",
      false_positive_filter: nil
    },
    %{
      regex: ~r/(?:real\s+people|actual\s+(?:customers?|users?|supporters?))/i,
      weight: 0.4,
      description: "Authenticity claim",
      false_positive_filter: nil
    }
  ]

  # ============================================================================
  # Pattern Retrieval API
  # ============================================================================

  @doc """
  Get patterns for a specific technique.
  """
  @spec for_technique(category :: atom(), subcategory :: atom()) :: [pattern()]
  def for_technique(category, subcategory) do
    get_patterns(category, subcategory)
  end

  @doc """
  Get all patterns for a category.
  """
  @spec for_category(category :: atom()) :: %{atom() => [pattern()]}
  def for_category(:cognitive) do
    %{
      anchoring: @cognitive_anchoring,
      framing: @cognitive_framing,
      scarcity: @cognitive_scarcity,
      overload: @cognitive_overload,
      confirmation: @cognitive_confirmation,
      availability: @cognitive_availability,
      priming: @cognitive_priming
    }
  end

  def for_category(:emotional) do
    %{
      fear: @emotional_fear,
      urgency: @emotional_urgency,
      trust: @emotional_trust,
      reciprocity: @emotional_reciprocity,
      authority: @emotional_authority,
      guilt: @emotional_guilt,
      hope: @emotional_hope
    }
  end

  def for_category(:social) do
    %{
      social_proof: @social_proof,
      consensus: @social_consensus,
      polarization: @social_polarization,
      isolation: @social_isolation,
      groupthink: @social_groupthink,
      peer_pressure: @social_peer_pressure,
      tribalism: @social_tribalism
    }
  end

  def for_category(:informational) do
    %{
      disinformation: @informational_disinformation,
      gaslighting: @informational_gaslighting,
      propaganda: @informational_propaganda,
      narrative: @informational_narrative,
      cherry_picking: @informational_cherry_picking,
      whataboutism: @informational_whataboutism
    }
  end

  def for_category(:technical) do
    %{
      dark_patterns: @technical_dark_patterns,
      synthetic: @technical_synthetic,
      astroturfing: @technical_astroturfing
    }
  end

  def for_category(_), do: %{}

  @doc """
  Match all patterns against content.

  Returns a list of matches with confidence contributions.
  """
  @spec match_all(patterns :: [pattern()], content :: String.t()) :: [pattern_match()]
  def match_all(patterns, content) when is_binary(content) do
    normalized = String.downcase(content)

    patterns
    |> Enum.map(fn pattern ->
      {matched, positions} = check_pattern(pattern, normalized)

      # Check false positive filter
      filtered =
        if matched and pattern.false_positive_filter do
          not Regex.match?(pattern.false_positive_filter, normalized)
        else
          matched
        end

      %{
        pattern: pattern,
        matched: filtered,
        positions: if(filtered, do: positions, else: []),
        confidence_contribution: if(filtered, do: pattern.weight, else: 0.0)
      }
    end)
  end

  @doc """
  Calculate aggregate confidence from pattern matches.
  """
  @spec calculate_confidence(matches :: [pattern_match()], max_patterns :: pos_integer()) :: float()
  def calculate_confidence(matches, max_patterns \\ 5) do
    positive_matches =
      matches
      |> Enum.filter(& &1.matched)
      |> Enum.sort_by(& &1.confidence_contribution, :desc)
      |> Enum.take(max_patterns)

    if Enum.empty?(positive_matches) do
      0.0
    else
      # Sum weights with diminishing returns
      positive_matches
      |> Enum.with_index()
      |> Enum.map(fn {match, idx} ->
        # Each subsequent match contributes less
        discount = :math.pow(0.8, idx)
        match.confidence_contribution * discount
      end)
      |> Enum.sum()
      |> min(1.0)
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_patterns(:cognitive, :anchoring), do: @cognitive_anchoring
  defp get_patterns(:cognitive, :framing), do: @cognitive_framing
  defp get_patterns(:cognitive, :scarcity), do: @cognitive_scarcity
  defp get_patterns(:cognitive, :overload), do: @cognitive_overload
  defp get_patterns(:cognitive, :confirmation), do: @cognitive_confirmation
  defp get_patterns(:cognitive, :availability), do: @cognitive_availability
  defp get_patterns(:cognitive, :priming), do: @cognitive_priming

  defp get_patterns(:emotional, :fear), do: @emotional_fear
  defp get_patterns(:emotional, :urgency), do: @emotional_urgency
  defp get_patterns(:emotional, :trust), do: @emotional_trust
  defp get_patterns(:emotional, :reciprocity), do: @emotional_reciprocity
  defp get_patterns(:emotional, :authority), do: @emotional_authority
  defp get_patterns(:emotional, :guilt), do: @emotional_guilt
  defp get_patterns(:emotional, :hope), do: @emotional_hope

  defp get_patterns(:social, :social_proof), do: @social_proof
  defp get_patterns(:social, :consensus), do: @social_consensus
  defp get_patterns(:social, :polarization), do: @social_polarization
  defp get_patterns(:social, :isolation), do: @social_isolation
  defp get_patterns(:social, :groupthink), do: @social_groupthink
  defp get_patterns(:social, :peer_pressure), do: @social_peer_pressure
  defp get_patterns(:social, :tribalism), do: @social_tribalism

  defp get_patterns(:informational, :disinformation), do: @informational_disinformation
  defp get_patterns(:informational, :gaslighting), do: @informational_gaslighting
  defp get_patterns(:informational, :propaganda), do: @informational_propaganda
  defp get_patterns(:informational, :narrative), do: @informational_narrative
  defp get_patterns(:informational, :cherry_picking), do: @informational_cherry_picking
  defp get_patterns(:informational, :whataboutism), do: @informational_whataboutism

  defp get_patterns(:technical, :dark_patterns), do: @technical_dark_patterns
  defp get_patterns(:technical, :synthetic), do: @technical_synthetic
  defp get_patterns(:technical, :astroturfing), do: @technical_astroturfing

  defp get_patterns(_, _), do: []

  defp check_pattern(%{regex: regex}, content) do
    case Regex.scan(regex, content, return: :index) do
      [] -> {false, []}
      matches -> {true, List.flatten(matches)}
    end
  end
end
