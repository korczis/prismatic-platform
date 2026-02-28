defmodule PrismaticWeb.Schemas.AutohealSchemas do
  @moduledoc """
  OpenAPI schemas for the AutoHeal API.

  Provides complete schema definitions for autonomous self-healing capabilities
  with 5-level healing (Reactive, Proactive, Predictive, Adaptive, Autonomous).
  """

  alias OpenApiSpex.Schema

  require OpenApiSpex

  # ===========================================================================
  # Status Schemas
  # ===========================================================================

  defmodule HealthResponse do
    @moduledoc """
    AutoHeal system health response.
    """

    OpenApiSpex.schema(%{
      title: "AutohealHealthResponse",
      description: "Health status of the AutoHeal system",
      type: :object,
      properties: %{
        status: %Schema{
          type: :string,
          enum: ["healthy", "degraded", "healing", "critical"],
          description: "Current system health status"
        },
        active_level: %Schema{
          type: :integer,
          minimum: 1,
          maximum: 5,
          description: "Active healing level (1=Reactive to 5=Autonomous)"
        },
        last_heal: %Schema{
          type: :string,
          format: :"date-time",
          description: "Timestamp of last healing action"
        },
        issues_detected: %Schema{
          type: :integer,
          minimum: 0,
          description: "Number of current issues detected"
        },
        issues_fixed: %Schema{
          type: :integer,
          minimum: 0,
          description: "Total issues fixed in current session"
        },
        uptime_seconds: %Schema{
          type: :integer,
          description: "System uptime in seconds"
        }
      },
      required: [:status, :active_level, :issues_detected, :issues_fixed],
      example: %{
        "status" => "healthy",
        "active_level" => 5,
        "last_heal" => "2025-12-26T10:00:00Z",
        "issues_detected" => 0,
        "issues_fixed" => 42,
        "uptime_seconds" => 86_400
      }
    })
  end

  # ===========================================================================
  # Request Schemas
  # ===========================================================================

  defmodule ScanRequest do
    @moduledoc """
    Request to scan for issues.
    """

    OpenApiSpex.schema(%{
      title: "ScanRequest",
      description: "Request to scan codebase for issues",
      type: :object,
      properties: %{
        scope: %Schema{
          type: :string,
          enum: ["codebase", "tests", "compilation", "types", "all"],
          description: "Scope of the scan"
        },
        depth: %Schema{
          type: :string,
          enum: ["quick", "standard", "comprehensive"],
          description: "Scan depth"
        },
        include_warnings: %Schema{
          type: :boolean,
          description: "Include warnings in scan results"
        }
      },
      example: %{
        "scope" => "codebase",
        "depth" => "comprehensive",
        "include_warnings" => true
      }
    })
  end

  defmodule FixRequest do
    @moduledoc """
    Request to apply fixes.
    """

    OpenApiSpex.schema(%{
      title: "FixRequest",
      description: "Request to apply fixes to detected issues",
      type: :object,
      properties: %{
        issue_id: %Schema{
          type: :string,
          description: "Specific issue ID to fix (optional, if omitted fixes all)"
        },
        strategy: %Schema{
          type: :string,
          enum: ["automatic", "conservative", "aggressive"],
          description: "Fix strategy"
        },
        dry_run: %Schema{
          type: :boolean,
          description: "Simulate fixes without applying"
        }
      },
      example: %{
        "issue_id" => "ISS-123",
        "strategy" => "automatic",
        "dry_run" => false
      }
    })
  end

  defmodule ContinuousRequest do
    @moduledoc """
    Request to enable/disable continuous healing.
    """

    OpenApiSpex.schema(%{
      title: "ContinuousRequest",
      description: "Request to configure continuous healing mode",
      type: :object,
      properties: %{
        enabled: %Schema{type: :boolean, description: "Enable or disable continuous healing"},
        interval_seconds: %Schema{
          type: :integer,
          minimum: 60,
          maximum: 86_400,
          description: "Healing check interval in seconds"
        },
        level: %Schema{
          type: :integer,
          minimum: 1,
          maximum: 5,
          description: "Healing level (1-5)"
        }
      },
      example: %{
        "enabled" => true,
        "interval_seconds" => 300,
        "level" => 5
      }
    })
  end

  # ===========================================================================
  # Response Schemas
  # ===========================================================================

  defmodule ScanResponse do
    @moduledoc """
    Response from a scan operation.
    """

    OpenApiSpex.schema(%{
      title: "ScanResponse",
      description: "Result of a scan operation",
      type: :object,
      properties: %{
        scan_id: %Schema{type: :string, description: "Unique scan identifier"},
        status: %Schema{type: :string, enum: ["completed", "running", "failed"]},
        issues: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              id: %Schema{type: :string},
              type: %Schema{type: :string},
              severity: %Schema{type: :string, enum: ["info", "warning", "error", "critical"]},
              file: %Schema{type: :string},
              line: %Schema{type: :integer},
              message: %Schema{type: :string},
              fixable: %Schema{type: :boolean}
            }
          }
        },
        summary: %Schema{
          type: :object,
          properties: %{
            total: %Schema{type: :integer},
            critical: %Schema{type: :integer},
            errors: %Schema{type: :integer},
            warnings: %Schema{type: :integer},
            fixable: %Schema{type: :integer}
          }
        },
        duration_ms: %Schema{type: :integer}
      },
      required: [:scan_id, :status, :issues]
    })
  end

  defmodule FixResponse do
    @moduledoc """
    Response from a fix operation.
    """

    OpenApiSpex.schema(%{
      title: "FixResponse",
      description: "Result of a fix operation",
      type: :object,
      properties: %{
        fix_id: %Schema{type: :string, description: "Unique fix operation identifier"},
        status: %Schema{type: :string, enum: ["completed", "partial", "failed"]},
        fixes_applied: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              issue_id: %Schema{type: :string},
              file: %Schema{type: :string},
              change_type: %Schema{type: :string},
              description: %Schema{type: :string},
              success: %Schema{type: :boolean}
            }
          }
        },
        summary: %Schema{
          type: :object,
          properties: %{
            total_attempted: %Schema{type: :integer},
            successful: %Schema{type: :integer},
            failed: %Schema{type: :integer}
          }
        },
        dry_run: %Schema{type: :boolean}
      },
      required: [:fix_id, :status]
    })
  end

  defmodule ReportResponse do
    @moduledoc """
    Healing report response.
    """

    OpenApiSpex.schema(%{
      title: "HealingReportResponse",
      description: "Comprehensive healing report",
      type: :object,
      properties: %{
        report_id: %Schema{type: :string},
        period: %Schema{
          type: :object,
          properties: %{
            start: %Schema{type: :string, format: :"date-time"},
            end: %Schema{type: :string, format: :"date-time"}
          }
        },
        statistics: %Schema{
          type: :object,
          properties: %{
            total_scans: %Schema{type: :integer},
            total_issues_found: %Schema{type: :integer},
            total_issues_fixed: %Schema{type: :integer},
            fix_success_rate: %Schema{type: :number, format: :float},
            average_fix_time_ms: %Schema{type: :integer}
          }
        },
        top_issue_types: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              type: %Schema{type: :string},
              count: %Schema{type: :integer}
            }
          }
        }
      }
    })
  end

  defmodule LevelsResponse do
    @moduledoc """
    Healing levels configuration.
    """

    OpenApiSpex.schema(%{
      title: "HealingLevelsResponse",
      description: "Configuration and status of healing levels",
      type: :object,
      properties: %{
        levels: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              level: %Schema{type: :integer, minimum: 1, maximum: 5},
              name: %Schema{type: :string},
              description: %Schema{type: :string},
              active: %Schema{type: :boolean},
              capabilities: %Schema{type: :array, items: %Schema{type: :string}}
            }
          }
        },
        current_level: %Schema{type: :integer}
      },
      example: %{
        "levels" => [
          %{
            "level" => 1,
            "name" => "Reactive",
            "description" => "Fix issues when detected",
            "active" => true,
            "capabilities" => ["compilation_errors", "syntax_errors"]
          },
          %{
            "level" => 2,
            "name" => "Proactive",
            "description" => "Actively scan and fix",
            "active" => true,
            "capabilities" => ["warnings", "credo_issues"]
          },
          %{
            "level" => 3,
            "name" => "Predictive",
            "description" => "Predict and prevent issues",
            "active" => true,
            "capabilities" => ["pattern_detection", "regression_prevention"]
          },
          %{
            "level" => 4,
            "name" => "Adaptive",
            "description" => "Learn from past fixes",
            "active" => true,
            "capabilities" => ["ml_patterns", "historical_analysis"]
          },
          %{
            "level" => 5,
            "name" => "Autonomous",
            "description" => "Fully autonomous healing",
            "active" => true,
            "capabilities" => ["self_evolution", "zero_intervention"]
          }
        ],
        "current_level" => 5
      }
    })
  end

  defmodule SeadfResponse do
    @moduledoc """
    SEADF framework status.
    """

    OpenApiSpex.schema(%{
      title: "SeadfResponse",
      description: "Self-Evolving Autonomous Development Framework status",
      type: :object,
      properties: %{
        subsystems: %Schema{
          type: :object,
          properties: %{
            scanner: %Schema{type: :string, enum: ["active", "inactive", "error"]},
            pipeline: %Schema{type: :string, enum: ["active", "inactive", "error"]},
            quality_guardian: %Schema{type: :string, enum: ["active", "inactive", "error"]},
            knowledge_sync: %Schema{type: :string, enum: ["active", "inactive", "error"]},
            cross_domain_innovator: %Schema{type: :string, enum: ["active", "inactive", "error"]},
            autonomous_reporter: %Schema{type: :string, enum: ["active", "inactive", "error"]},
            enhanced_healing: %Schema{type: :string, enum: ["active", "inactive", "error"]}
          }
        },
        overall_status: %Schema{type: :string, enum: ["operational", "degraded", "offline"]},
        last_cycle: %Schema{type: :string, format: :"date-time"}
      }
    })
  end

  defmodule HistoryResponse do
    @moduledoc """
    Healing history response.
    """

    OpenApiSpex.schema(%{
      title: "HealingHistoryResponse",
      description: "Historical healing operations",
      type: :object,
      properties: %{
        history: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              id: %Schema{type: :string},
              timestamp: %Schema{type: :string, format: :"date-time"},
              type: %Schema{type: :string, enum: ["scan", "fix", "continuous"]},
              status: %Schema{type: :string},
              issues_found: %Schema{type: :integer},
              issues_fixed: %Schema{type: :integer},
              duration_ms: %Schema{type: :integer}
            }
          }
        },
        total: %Schema{type: :integer},
        page: %Schema{type: :integer}
      }
    })
  end
end
