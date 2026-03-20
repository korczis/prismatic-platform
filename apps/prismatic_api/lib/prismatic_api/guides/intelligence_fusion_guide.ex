# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticApi.Guides.IntelligenceFusionGuide do
  @moduledoc """
  Comprehensive Integration Guide for Intelligence Fusion API.

  This guide provides developers with complete information on integrating
  with the Intelligence Fusion API endpoints, including authentication,
  workflow patterns, error handling, and best practices.
  """

  @doc """
  Returns the complete Intelligence Fusion API integration guide.
  """
  def guide do
    """
    # Intelligence Fusion API Integration Guide

    The Intelligence Fusion API provides unified intelligence workflow orchestration
    across OSINT, DD (Due Diligence), and Academy systems through session-based
    coordination.

    ## Table of Contents

    1. [Quick Start](#quick-start)
    2. [Authentication](#authentication)
    3. [Workflow Overview](#workflow-overview)
    4. [API Endpoints](#api-endpoints)
    5. [Session Management](#session-management)
    6. [Error Handling](#error-handling)
    7. [WebSocket Integration](#websocket-integration)
    8. [Rate Limiting](#rate-limiting)
    9. [Best Practices](#best-practices)
    10. [Code Examples](#code-examples)

    ## Quick Start

    ### Prerequisites

    - API token with intelligence fusion permissions
    - Base URL: `https://api.prismatic-platform.com` (or your deployment)
    - Content-Type: `application/json`

    ### Basic Workflow

    ```bash
    # 1. Start a session
    curl -X POST "https://api.prismatic-platform.com/api/v1/intelligence_fusion/start_session" \\
      -H "Authorization: Bearer prism_your_api_token" \\
      -H "Content-Type: application/json" \\
      -d '{
        "type": "company",
        "identifier": "Navigara s.r.o."
      }'

    # Response: {"ok": true, "data": {"session_id": "550e8400-..."}}

    # 2. Monitor session state
    curl "https://api.prismatic-platform.com/api/v1/intelligence_fusion/get_session_state?session_id=550e8400-..."

    # 3. Advance workflow phases
    curl -X POST "https://api.prismatic-platform.com/api/v1/intelligence_fusion/trigger_next_phase" \\
      -d '{"session_id": "550e8400-..."}'

    # 4. Get final results
    curl "https://api.prismatic-platform.com/api/v1/intelligence_fusion/get_session_state?session_id=550e8400-..."
    ```

    ## Authentication

    ### API Token Authentication (Recommended)

    ```http
    Authorization: Bearer prism_your_32_character_token
    ```

    ### Session Cookie Authentication

    For web applications, authentication via session cookies is supported:

    ```javascript
    // Automatically handled if logged in via web interface
    fetch('/api/v1/intelligence_fusion/list_sessions', {
      credentials: 'include'
    })
    ```

    ### Required Permissions

    - `intelligence:fusion:read` - View sessions and statistics
    - `intelligence:fusion:write` - Create and manage sessions
    - `intelligence:fusion:admin` - System administration

    ## Workflow Overview

    Intelligence Fusion follows a structured 5-phase workflow:

    ### Phase Progression

    ```
    initializing → osint_running → dd_processing → academy_generating → complete
    ```

    | Phase | Description | Typical Duration | Automatic Progression |
    |-------|-------------|------------------|----------------------|
    | `initializing` | Session setup and entity validation | ~5 seconds | Yes |
    | `osint_running` | Execute OSINT tools for entity type | 2-10 minutes | No* |
    | `dd_processing` | Create/update DD entity records | 30-60 seconds | No* |
    | `academy_generating` | Generate learning cases | 1-3 minutes | No* |
    | `complete` | Intelligence fusion finished | N/A | Terminal |

    *Manual advancement via `trigger_next_phase` or timeout-based

    ### Entity Types

    | Type | Description | Relevant OSINT Tools | Example Identifier |
    |------|-------------|---------------------|-------------------|
    | `company` | Business entity | Czech ARES, Commercial Register, Justice.cz | "Navigara s.r.o." |
    | `person` | Individual person | Social media OSINT, Email intelligence | "John Smith" |
    | `domain` | Internet domain | Domain analysis, WHOIS, Shodan | "example.com" | # REAL:DOCTEST_OK - documentation/test example

    ## API Endpoints

    ### Session Management

    #### `POST /api/v1/intelligence_fusion/start_session`

    Start a new intelligence session for investigation.

    **Request Body:**
    ```json
    {
      "type": "company|person|domain",
      "identifier": "string (1-500 chars)"
    }
    ```

    **Response:**
    ```json
    {
      "ok": true,
      "data": {
        "session_id": "uuid"
      }
    }
    ```

    **Error Codes:**
    - `INVALID_ENTITY` - Missing or invalid entity type/identifier

    #### `GET /api/v1/intelligence_fusion/get_session_state`

    Retrieve complete session state and progress.

    **Query Parameters:**
    - `session_id` (required) - UUID of the session

    **Response:**
    ```json
    {
      "ok": true,
      "data": {
        "session_id": "uuid",
        "entity": {"type": "company", "identifier": "Navigara s.r.o."},
        "status": "osint_running",
        "osint_results": {
          "czech-ares": {
            "status": "complete",
            "findings": ["Company registered", "Active status"]
          }
        },
        "dd_entity_id": null,
        "academy_cases": [],
        "evidence_chain": [...],
        "started_at": "2026-02-27T10:00:00Z",
        "updated_at": "2026-02-27T10:30:00Z"
      }
    }
    ```

    #### `POST /api/v1/intelligence_fusion/trigger_next_phase`

    Advance the session to the next workflow phase.

    **Request Body:**
    ```json
    {
      "session_id": "uuid"
    }
    ```

    **Response:** Updated session state (same as `get_session_state`)

    **Error Codes:**
    - `SESSION_NOT_FOUND` - Invalid session ID
    - `INVALID_SESSION_STATE` - Cannot advance from current phase

    #### `GET /api/v1/intelligence_fusion/list_sessions`

    List all active and recent intelligence sessions.

    **Query Parameters:**
    - `page` (optional) - Page number (default: 1)
    - `page_size` (optional) - Items per page (default: 20, max: 100)
    - `status` (optional) - Filter by status
    - `entity_type` (optional) - Filter by entity type

    **Response:**
    ```json
    {
      "ok": true,
      "data": [
        {
          "session_id": "uuid",
          "entity": {"type": "company", "identifier": "Navigara s.r.o."},
          "status": "complete",
          "started_at": "2026-02-27T09:00:00Z",
          "updated_at": "2026-02-27T10:45:00Z"
        }
      ],
      "pagination": {
        "page": 1,
        "page_size": 20,
        "total_count": 150,
        "total_pages": 8
      }
    }
    ```

    #### `DELETE /api/v1/intelligence_fusion/stop_session`

    Stop and cleanup session resources.

    **Query Parameters:**
    - `session_id` (required) - UUID of the session

    **Response:**
    ```json
    {
      "ok": true,
      "data": {
        "status": "ok"
      }
    }
    ```

    ### System Information

    #### `GET /api/v1/intelligence_fusion/get_statistics`

    System-wide statistics and health metrics.

    **Response:**
    ```json
    {
      "ok": true,
      "data": {
        "active_sessions": 5,
        "total_sessions": 250,
        "sessions_by_status": {
          "initializing": 1,
          "osint_running": 2,
          "dd_processing": 1,
          "academy_generating": 1,
          "complete": 200
        },
        "sessions_by_entity_type": {
          "company": 180,
          "person": 60,
          "domain": 10
        },
        "average_completion_time": 45000.5,
        "success_rate": 95.5
      }
    }
    ```

    ## Session Management Patterns

    ### Synchronous Workflow (Simple)

    ```python
    import requests
    import time

    def run_intelligence_fusion(entity_type, identifier):
        base_url = "https://api.prismatic-platform.com/api/v1/intelligence_fusion"
        headers = {"Authorization": "Bearer prism_your_token"}

        # Start session
        response = requests.post(f"{base_url}/start_session",
                               json={"type": entity_type, "identifier": identifier},
                               headers=headers)
        session_id = response.json()["data"]["session_id"]

        # Poll for completion
        while True:
            state = requests.get(f"{base_url}/get_session_state",
                               params={"session_id": session_id},
                               headers=headers).json()

            status = state["data"]["status"]
            print(f"Session status: {status}")

            if status == "complete":
                return state["data"]
            elif status in ["osint_running", "dd_processing", "academy_generating"]:
                # Trigger next phase
                requests.post(f"{base_url}/trigger_next_phase",
                            json={"session_id": session_id},
                            headers=headers)

            time.sleep(10)  # Poll every 10 seconds
    ```

    ### Asynchronous Workflow (WebSocket)

    ```javascript
    class IntelligenceFusionClient {
      constructor(apiToken) {
        this.apiToken = apiToken;
        this.baseUrl = 'https://api.prismatic-platform.com/api/v1/intelligence_fusion';
        this.ws = null;
      }

      async startSession(entityType, identifier) {
        const response = await fetch(`${this.baseUrl}/start_session`, {
          method: 'POST',
          headers: {
            'Authorization': `Bearer ${this.apiToken}`,
            'Content-Type': 'application/json'
          },
          body: JSON.stringify({ type: entityType, identifier })
        });

        const result = await response.json();
        const sessionId = result.data.session_id;

        // Subscribe to real-time updates
        this.subscribeToSession(sessionId);

        return sessionId;
      }

      subscribeToSession(sessionId) {
        this.ws = new WebSocket(`wss://api.prismatic-platform.com/ws`);

        this.ws.onopen = () => {
          this.ws.send(JSON.stringify({
            type: 'subscribe',
            topic: `intelligence:fusion:${sessionId}`
          }));
        };

        this.ws.onmessage = (event) => {
          const data = JSON.parse(event.data);
          this.handleSessionEvent(data);
        };
      }

      handleSessionEvent(event) {
        switch (event.event_type) {
          case 'phase_started':
            console.log(`Phase ${event.phase} started`);
            break;
          case 'phase_completed':
            console.log(`Phase ${event.phase} completed`);
            // Automatically trigger next phase
            this.triggerNextPhase(event.session_id);
            break;
          case 'session_completed':
            console.log('Intelligence fusion complete!', event.final_state);
            break;
        }
      }

      async triggerNextPhase(sessionId) {
        await fetch(`${this.baseUrl}/trigger_next_phase`, {
          method: 'POST',
          headers: {
            'Authorization': `Bearer ${this.apiToken}`,
            'Content-Type': 'application/json'
          },
          body: JSON.stringify({ session_id: sessionId })
        });
      }
    }
    ```

    ## Error Handling

    ### Standard Error Response Format

    ```json
    {
      "ok": false,
      "error": "Human-readable error message",
      "code": "MACHINE_READABLE_CODE",
      "details": {
        "additional": "context information"
      }
    }
    ```

    ### Intelligence Fusion Error Codes

    | Code | HTTP Status | Description | Recovery Action |
    |------|-------------|-------------|-----------------|
    | `INVALID_ENTITY` | 400 | Invalid entity type or identifier | Fix entity data |
    | `SESSION_NOT_FOUND` | 404 | Session ID does not exist | Verify session ID |
    | `INVALID_SESSION_STATE` | 422 | Cannot advance from current phase | Check session status |
    | `WORKFLOW_ERROR` | 500 | Workflow execution failure | Retry or contact support |
    | `OSINT_FAILURE` | 424 | OSINT tool execution failed | Check OSINT service status |
    | `DD_INTEGRATION_ERROR` | 424 | DD entity creation failed | Check DD service status |
    | `ACADEMY_GENERATION_ERROR` | 424 | Learning case generation failed | Check Academy service status |
    | `TIMEOUT_ERROR` | 408 | Operation timeout | Retry with longer timeout |
    | `RESOURCE_LIMIT_EXCEEDED` | 429 | Too many active sessions | Wait or upgrade limits |

    ### Error Handling Best Practices

    ```python
    def handle_api_error(response):
        if not response.ok:
            error_data = response.json()
            error_code = error_data.get('code', 'UNKNOWN_ERROR')

            if error_code == 'INVALID_ENTITY':
                # Fix entity data and retry
                return 'retry_with_fix'
            elif error_code == 'SESSION_NOT_FOUND':
                # Start new session
                return 'start_new_session'
            elif error_code == 'RESOURCE_LIMIT_EXCEEDED':
                # Wait and retry
                time.sleep(60)
                return 'retry_later'
            elif error_code in ['OSINT_FAILURE', 'DD_INTEGRATION_ERROR']:
                # Check system status
                return 'check_system_status'
            else:
                # Log error and fail gracefully
                logger.error(f"Intelligence Fusion error: {error_data}")
                return 'fail'
    ```

    ## WebSocket Integration

    ### Real-time Session Updates

    Connect to WebSocket endpoint for real-time session progress updates:

    ```
    WSS: wss://api.prismatic-platform.com/ws
    ```

    ### Subscription Topics

    | Topic | Description |
    |-------|-------------|
    | `intelligence:fusion:global` | All Intelligence Fusion events |
    | `intelligence:fusion:{session_id}` | Specific session events |

    ### Event Types

    ```json
    {
      "event_type": "phase_started",
      "session_id": "uuid",
      "phase": "osint_running",
      "timestamp": "2026-02-27T10:30:00Z",
      "metadata": {}
    }
    ```

    ## Rate Limiting

    ### Default Limits

    | Operation | Limit | Window |
    |-----------|-------|--------|
    | Session Creation | 10 requests | 1 minute |
    | State Queries | 100 requests | 1 minute |
    | Phase Triggers | 30 requests | 1 minute |
    | Statistics | 20 requests | 1 minute |

    ### Rate Limit Headers

    ```http
    X-RateLimit-Limit: 100
    X-RateLimit-Remaining: 95
    X-RateLimit-Reset: 1677504000
    ```

    ## Best Practices

    ### Session Lifecycle Management

    1. **Always check session status** before triggering phase advancement
    2. **Implement exponential backoff** for polling operations
    3. **Use WebSocket for real-time updates** when possible
    4. **Clean up completed sessions** to avoid resource limits
    5. **Monitor session timeout** (default: 1 hour inactivity)

    ### Performance Optimization

    1. **Batch multiple entity investigations** when possible
    2. **Cache session states** locally to reduce API calls
    3. **Use pagination** for session listing
    4. **Implement request deduplication**
    5. **Monitor rate limits** proactively

    ### Security Considerations

    1. **Rotate API tokens** regularly (every 90 days)
    2. **Use HTTPS** for all API communication
    3. **Validate webhook payloads** if using webhooks
    4. **Implement request signing** for high-security environments
    5. **Log all session activities** for audit trails

    ## Troubleshooting

    ### Common Issues

    **Session stuck in phase:**
    - Check for OSINT service availability
    - Manually trigger next phase
    - Review evidence chain for errors

    **High latency:**
    - Use WebSocket for real-time updates
    - Implement local caching
    - Check network connectivity

    **Authentication failures:**
    - Verify API token validity
    - Check token permissions
    - Ensure proper Authorization header format

    ### Debug Mode

    Enable verbose logging by adding header:

    ```http
    X-Debug-Mode: true
    ```

    This will include additional debugging information in responses.

    ## Support

    - **Documentation**: https://docs.prismatic-platform.com/intelligence-fusion
    - **API Reference**: https://api.prismatic-platform.com/swagger
    - **Support**: support@prismatic-platform.com
    - **Status Page**: https://status.prismatic-platform.com

    ---

    *Last updated: #{Date.utc_today()}*
    *API Version: 1.0.0*
    """
  end
end
