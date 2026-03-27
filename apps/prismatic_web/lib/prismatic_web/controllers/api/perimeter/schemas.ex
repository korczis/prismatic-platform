# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.API.Perimeter.Schemas do
  @moduledoc """
  OpenAPI 3.0 schemas for Prismatic Perimeter API.

  Enterprise-quality documentation for external attack surface management.
  """

  alias OpenApiSpex.Schema

  defmodule DiscoverRequest do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DiscoverRequest",
      description: "Attack surface discovery request",
      type: :object,
      properties: %{
        # REAL:DOCTEST_OK - documentation/test example
        domain: %Schema{type: :string, description: "Target domain", example: "example.com"},
        depth: %Schema{
          type: :string,
          description: "Discovery depth",
          enum: ["shallow", "standard", "deep"],
          default: "standard"
        },
        include: %Schema{
          type: :array,
          description: "Asset types to include",
          items: %Schema{type: :string, enum: ["domains", "ips", "certs", "cloud"]},
          default: ["domains", "ips", "certs", "cloud"]
        },
        timeout: %Schema{type: :integer, description: "Timeout in seconds", default: 60}
      },
      required: [:domain],
      example: %{
        # REAL:DOCTEST_OK - documentation/test example
        "domain" => "example.com",
        "depth" => "deep",
        "include" => ["domains", "ips", "certs"],
        "timeout" => 120
      }
    })
  end

  defmodule Asset do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Asset",
      description: "Discovered asset",
      type: :object,
      properties: %{
        type: %Schema{type: :string, enum: ["domain", "ip", "certificate", "cloud"]},
        value: %Schema{type: :string, example: "subdomain.example.com"},
        first_seen: %Schema{type: :string, format: :"date-time"},
        last_seen: %Schema{type: :string, format: :"date-time"},
        metadata: %Schema{type: :object, additionalProperties: true}
      }
    })
  end

  defmodule Finding do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Finding",
      description: "Security finding",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        type: %Schema{type: :string, example: "missing_security_header"},
        severity: %Schema{type: :string, enum: ["critical", "high", "medium", "low", "info"]},
        title: %Schema{type: :string, example: "Missing HSTS Header"},
        description: %Schema{type: :string},
        remediation: %Schema{type: :string},
        evidence: %Schema{type: :object, additionalProperties: true}
      }
    })
  end

  defmodule DiscoverResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DiscoverResponse",
      description: "Attack surface discovery result",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            domain: %Schema{type: :string},
            discovered_at: %Schema{type: :string, format: :"date-time"},
            assets: %Schema{
              type: :array,
              items: Asset
            },
            findings: %Schema{
              type: :array,
              items: Finding
            },
            summary: %Schema{
              type: :object,
              properties: %{
                total_assets: %Schema{type: :integer},
                total_findings: %Schema{type: :integer},
                critical_findings: %Schema{type: :integer}
              }
            }
          }
        },
        timestamp: %Schema{type: :string, format: :"date-time"}
      }
    })
  end

  defmodule RatingBreakdown do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "RatingBreakdown",
      description: "Category-level rating breakdown",
      type: :object,
      properties: %{
        network_security: %Schema{type: :integer, minimum: 300, maximum: 900},
        application_security: %Schema{type: :integer, minimum: 300, maximum: 900},
        patching_cadence: %Schema{type: :integer, minimum: 300, maximum: 900},
        dns_email_security: %Schema{type: :integer, minimum: 300, maximum: 900},
        ip_reputation: %Schema{type: :integer, minimum: 300, maximum: 900},
        ssl_tls: %Schema{type: :integer, minimum: 300, maximum: 900},
        endpoint_security: %Schema{type: :integer, minimum: 300, maximum: 900}
      }
    })
  end

  defmodule RatingResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "RatingResponse",
      description: "Security rating (A-F scale)",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            grade: %Schema{type: :string, enum: ["A", "B", "C", "D", "F"]},
            score: %Schema{type: :integer, minimum: 300, maximum: 900},
            breakdown: RatingBreakdown,
            industry_percentile: %Schema{type: :integer, minimum: 0, maximum: 100},
            trend: %Schema{type: :string, enum: ["improving", "stable", "declining"]},
            last_updated: %Schema{type: :string, format: :"date-time"}
          }
        }
      },
      example: %{
        "success" => true,
        "data" => %{
          "grade" => "B",
          "score" => 780,
          "breakdown" => %{
            "network_security" => 820,
            "application_security" => 750,
            "patching_cadence" => 790
          },
          "industry_percentile" => 72,
          "trend" => "improving"
        }
      }
    })
  end

  defmodule RiskFactor do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "RiskFactor",
      description: "Individual risk factor",
      type: :object,
      properties: %{
        category: %Schema{type: :string},
        weight: %Schema{type: :number, format: :float},
        score: %Schema{type: :number, format: :float},
        evidence: %Schema{type: :array, items: %Schema{type: :string}}
      }
    })
  end

  defmodule RiskAssessmentResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "RiskAssessmentResponse",
      description: "Unified risk assessment",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            score: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
            level: %Schema{
              type: :string,
              enum: ["minimal", "low", "medium", "high", "critical"]
            },
            factors: %Schema{type: :array, items: RiskFactor},
            confidence: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
            trend: %Schema{type: :string, enum: ["improving", "stable", "declining"]},
            assessed_at: %Schema{type: :string, format: :"date-time"}
          }
        }
      }
    })
  end

  defmodule ComplianceRequest do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ComplianceRequest",
      description: "Compliance assessment request",
      type: :object,
      properties: %{
        frameworks: %Schema{
          type: :array,
          description: "Compliance frameworks to assess",
          items: %Schema{type: :string, enum: ["nis2", "zkb"]},
          default: ["nis2", "zkb"]
        },
        include_recommendations: %Schema{type: :boolean, default: true}
      },
      example: %{
        "frameworks" => ["nis2", "zkb"],
        "include_recommendations" => true
      }
    })
  end

  defmodule ComplianceControl do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ComplianceControl",
      description: "Individual compliance control",
      type: :object,
      properties: %{
        id: %Schema{type: :string},
        name: %Schema{type: :string},
        status: %Schema{type: :string, enum: ["compliant", "partial", "non_compliant"]},
        evidence: %Schema{type: :array, items: %Schema{type: :string}},
        gaps: %Schema{type: :array, items: %Schema{type: :string}},
        recommendations: %Schema{type: :array, items: %Schema{type: :string}}
      }
    })
  end

  defmodule ComplianceResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ComplianceResponse",
      description: "Compliance assessment result",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            domain: %Schema{type: :string},
            frameworks: %Schema{
              type: :object,
              additionalProperties: %Schema{
                type: :object,
                properties: %{
                  compliant: %Schema{type: :boolean},
                  score: %Schema{type: :number, format: :float},
                  controls: %Schema{type: :array, items: ComplianceControl}
                }
              }
            },
            assessed_at: %Schema{type: :string, format: :"date-time"}
          }
        }
      }
    })
  end

  defmodule MonitoringRequest do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "MonitoringRequest",
      description: "Continuous monitoring configuration",
      type: :object,
      properties: %{
        check_interval: %Schema{
          type: :integer,
          description: "Check interval in minutes",
          default: 60
        },
        alert_threshold: %Schema{
          type: :string,
          description: "Minimum severity for alerts",
          enum: ["minimal", "low", "medium", "high", "critical"],
          default: "medium"
        },
        webhook_url: %Schema{type: :string, format: :uri},
        email_alerts: %Schema{type: :array, items: %Schema{type: :string, format: :email}}
      },
      example: %{
        "check_interval" => 30,
        "alert_threshold" => "high",
        "webhook_url" => "https://example.com/webhooks/perimeter"
      }
    })
  end

  defmodule MonitoringResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "MonitoringResponse",
      description: "Monitoring status",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            monitor_id: %Schema{type: :string, format: :uuid},
            domain: %Schema{type: :string},
            status: %Schema{type: :string, enum: ["active", "paused", "stopped"]},
            last_check: %Schema{type: :string, format: :"date-time"},
            next_check: %Schema{type: :string, format: :"date-time"},
            alerts_sent: %Schema{type: :integer}
          }
        }
      }
    })
  end

  defmodule ExposureResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ExposureResponse",
      description: "Exposure analysis result",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            domain: %Schema{type: :string},
            ssl_tls: %Schema{
              type: :object,
              properties: %{
                grade: %Schema{type: :string, enum: ["A", "B", "C", "D", "F"]},
                protocol_version: %Schema{type: :string},
                vulnerabilities: %Schema{type: :array, items: %Schema{type: :string}}
              }
            },
            headers: %Schema{
              type: :object,
              properties: %{
                present: %Schema{type: :array, items: %Schema{type: :string}},
                missing_critical: %Schema{type: :array, items: %Schema{type: :string}},
                score: %Schema{type: :number, format: :float}
              }
            },
            dns_email: %Schema{
              type: :object,
              properties: %{
                spf: %Schema{type: :boolean},
                dkim: %Schema{type: :boolean},
                dmarc: %Schema{type: :boolean},
                dnssec: %Schema{type: :boolean}
              }
            },
            overall_score: %Schema{type: :number, format: :float}
          }
        }
      }
    })
  end

  defmodule CVEMatch do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "CVEMatch",
      description: "Matched CVE vulnerability",
      type: :object,
      properties: %{
        cve_id: %Schema{type: :string, example: "CVE-2023-44487"},
        severity: %Schema{type: :string, enum: ["critical", "high", "medium", "low"]},
        cvss: %Schema{type: :number, format: :float},
        epss: %Schema{type: :number, format: :float, description: "Exploit Prediction Scoring System"},
        in_kev: %Schema{type: :boolean, description: "In CISA Known Exploited Vulnerabilities catalog"},
        technology: %Schema{type: :string},
        confidence: %Schema{type: :number, format: :float}
      }
    })
  end

  defmodule CVEInferenceResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "CVEInferenceResponse",
      description: "CVE inference result (passive analysis)",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            domain: %Schema{type: :string},
            detected_technologies: %Schema{
              type: :array,
              items: %Schema{
                type: :object,
                properties: %{
                  name: %Schema{type: :string},
                  version: %Schema{type: :string},
                  confidence: %Schema{type: :number, format: :float}
                }
              }
            },
            potential_cves: %Schema{type: :array, items: CVEMatch},
            risk_summary: %Schema{
              type: :object,
              properties: %{
                total_cves: %Schema{type: :integer},
                critical: %Schema{type: :integer},
                high: %Schema{type: :integer},
                medium: %Schema{type: :integer},
                low: %Schema{type: :integer}
              }
            }
          }
        }
      }
    })
  end

  defmodule BreachRecord do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "BreachRecord",
      description: "Data breach record",
      type: :object,
      properties: %{
        name: %Schema{type: :string, example: "LinkedIn Breach 2021"},
        date: %Schema{type: :string, format: :date},
        exposed_count: %Schema{type: :integer},
        data_types: %Schema{type: :array, items: %Schema{type: :string}},
        description: %Schema{type: :string}
      }
    })
  end

  defmodule BreachDetectionResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "BreachDetectionResponse",
      description: "Breach detection result (GDPR-compliant)",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            domain: %Schema{type: :string},
            breach_summary: %Schema{
              type: :object,
              properties: %{
                total_breaches: %Schema{type: :integer},
                total_exposed_accounts: %Schema{type: :integer},
                most_recent: %Schema{type: :string, format: :date}
              }
            },
            breaches: %Schema{type: :array, items: BreachRecord},
            risk_assessment: %Schema{
              type: :object,
              properties: %{
                level: %Schema{
                  type: :string,
                  enum: ["minimal", "low", "medium", "high", "critical"]
                },
                score: %Schema{type: :number, format: :float},
                recommended_actions: %Schema{type: :array, items: %Schema{type: :string}}
              }
            }
          }
        }
      }
    })
  end

  defmodule ErrorResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ErrorResponse",
      description: "API error response",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean, default: false},
        error: %Schema{type: :string},
        code: %Schema{type: :string},
        details: %Schema{type: :object, additionalProperties: true}
      },
      example: %{
        "success" => false,
        "error" => "Invalid domain format",
        "code" => "INVALID_DOMAIN"
      }
    })
  end

  defmodule RemediationItem do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "RemediationItem",
      description: "Individual remediation recommendation",
      type: :object,
      properties: %{
        id: %Schema{type: :string, example: "REM-SSL-001"},
        priority: %Schema{type: :string, enum: ["critical", "high", "medium", "low"]},
        category: %Schema{type: :string, example: "ssl_tls"},
        title: %Schema{type: :string, example: "Upgrade TLS to 1.3"},
        description: %Schema{type: :string},
        effort: %Schema{
          type: :object,
          properties: %{
            hours: %Schema{type: :integer, example: 4},
            complexity: %Schema{type: :string, enum: ["trivial", "simple", "moderate", "complex"]},
            team: %Schema{type: :string, example: "infrastructure"}
          }
        },
        implementation: %Schema{
          type: :object,
          properties: %{
            steps: %Schema{type: :array, items: %Schema{type: :string}},
            references: %Schema{type: :array, items: %Schema{type: :string}},
            tools: %Schema{type: :array, items: %Schema{type: :string}}
          }
        },
        compliance_impact: %Schema{type: :array, items: %Schema{type: :string}},
        quick_win: %Schema{type: :boolean}
      }
    })
  end

  defmodule RemediationResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "RemediationResponse",
      description: "Remediation recommendations result",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            domain: %Schema{type: :string},
            recommendations: %Schema{type: :array, items: RemediationItem},
            summary: %Schema{
              type: :object,
              properties: %{
                total: %Schema{type: :integer},
                critical: %Schema{type: :integer},
                high: %Schema{type: :integer},
                medium: %Schema{type: :integer},
                low: %Schema{type: :integer},
                quick_wins: %Schema{type: :integer},
                total_effort_hours: %Schema{type: :integer}
              }
            },
            generated_at: %Schema{type: :string, format: :"date-time"}
          }
        }
      },
      example: %{
        "success" => true,
        "data" => %{
          # REAL:DOCTEST_OK - documentation/test example
          "domain" => "example.com",
          "recommendations" => [
            %{
              "id" => "REM-SSL-001",
              "priority" => "high",
              "category" => "ssl_tls",
              "title" => "Upgrade TLS to 1.3",
              "quick_win" => true
            }
          ],
          "summary" => %{
            "total" => 12,
            "critical" => 2,
            "high" => 4,
            "medium" => 5,
            "low" => 1,
            "quick_wins" => 3,
            "total_effort_hours" => 48
          }
        }
      }
    })
  end

  defmodule AuditExportResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "AuditExportResponse",
      description: "Audit export result with cryptographic integrity",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            domain: %Schema{type: :string},
            format: %Schema{type: :string, enum: ["json", "xml", "csv", "html"]},
            export: %Schema{type: :object, additionalProperties: true},
            integrity_hash: %Schema{type: :string, description: "SHA3-256 hash for verification"},
            generated_at: %Schema{type: :string, format: :"date-time"},
            replay_id: %Schema{type: :string, description: "ID for deterministic replay"}
          }
        }
      },
      example: %{
        "success" => true,
        "data" => %{
          # REAL:DOCTEST_OK - documentation/test example
          "domain" => "example.com",
          "format" => "json",
          "integrity_hash" => "a3f2b8c9d4e5f6...",
          "replay_id" => "snap-20251231-abc123"
        }
      }
    })
  end

  defmodule SnapshotResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "SnapshotResponse",
      description: "Point-in-time snapshot for deterministic replay",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            snapshot_id: %Schema{type: :string, example: "snap-20251231-abc123"},
            domain: %Schema{type: :string},
            created_at: %Schema{type: :string, format: :"date-time"},
            expires_at: %Schema{type: :string, format: :"date-time"},
            integrity_hash: %Schema{type: :string}
          }
        }
      }
    })
  end

  defmodule ReplayResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ReplayResponse",
      description: "Deterministic replay result from snapshot",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean},
        data: %Schema{
          type: :object,
          properties: %{
            snapshot_id: %Schema{type: :string},
            original_timestamp: %Schema{type: :string, format: :"date-time"},
            replay_timestamp: %Schema{type: :string, format: :"date-time"},
            verification_status: %Schema{type: :string, enum: ["verified", "mismatch", "expired"]},
            assessment: %Schema{type: :object, additionalProperties: true}
          }
        }
      }
    })
  end
end
