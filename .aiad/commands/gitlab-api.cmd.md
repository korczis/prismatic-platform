
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/gitlab-api`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# GitLab API Command

**Command**: `/gitlab-api` **Agent**: `gitlab-api-specialist` **Type**: Domain Command **Version**:
1.0.0

## Purpose

Interact with GitLab API for automation, integration, and programmatic repository management.

## Command Specification

`command-spec yaml command-spec: name: gitlab-api version: 1.0.0 agent: gitlab-api-specialist category: integration parameters: - name: action type: string required: true enum: - query - create-issue - trigger-pipeline - setup-webhook - manage-labels - configure-project - get-statistics - manage-variables description: API action to perform - name: resource type: string required: false description: Resource type (e.g., project, issue, pipeline) - name: fields type: string required: false description: Comma-separated list of fields to query - name: title type: string required: false description: Title for created resources - name: labels type: string required: false description: Comma-separated list of labels - name: ref type: string required: false description: Git ref (branch/tag) for pipeline triggers - name: url type: string required: false description: Webhook URL - name: events type: string required: false description: Comma-separated webhook events workflows: - gitlab-api-integration - webhook-setup - automation-workflow integration: - GitLab API v4 - Personal Access Tokens - Webhook endpoints`

## Usage

### Query Resources

```bash
# Query project information
/gitlab-api query --resource=project --fields=name,description,stats

# Query issues
/gitlab-api query --resource=issues --fields=title,state,labels

# Query pipelines
/gitlab-api query --resource=pipelines --fields=status,duration,created_at

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### Create Issue

```bash
/gitlab-api create-issue --title="Bug: Login not working" --labels=bug,priority::high
```

Creates a new issue with specified title and labels.

### Trigger Pipeline

```bash
/gitlab-api trigger-pipeline --ref=main --variables="ENV=production,DEPLOY=true"
```

Triggers a pipeline for specified ref with custom variables.

### Setup Webhook

```bash
/gitlab-api setup-webhook --url=https://api.example.com/gitlab --events=push,merge_request,pipeline
```

Configures a webhook for specified events.

### Manage Labels

```bash
# List all labels
/gitlab-api manage-labels --action=list

# Create new label
/gitlab-api manage-labels --action=create --name="priority::critical" --color="#FF0000"

# Update label
/gitlab-api manage-labels --action=update --name="bug" --color="#FF6600"
```

### Configure Project

```bash
/gitlab-api configure-project --settings="auto_devops_enabled=false,merge_requests_enabled=true"
```

### Get Statistics

```bash
/gitlab-api get-statistics --type=commit_activity,code_coverage,pipeline_success_rate
```

### Manage CI/CD Variables

```bash
# List variables
/gitlab-api manage-variables --action=list

# Create variable
/gitlab-api manage-variables --action=create --key=API_TOKEN --value=secret --protected=true

# Update variable
/gitlab-api manage-variables --action=update --key=API_TOKEN --value=new-secret
```

## Examples

### Example 1: Automated Issue Creation from Error

```bash
# When production error occurs
/gitlab-api create-issue \
  --title="Production Error: Database timeout" \
  --labels=bug,production,priority::critical \
  --description="Error occurred at 2025-11-13 10:30 UTC

Stack trace:
...

Affected users: 150
Impact: High"
```

### Example 2: Trigger Deployment Pipeline

```bash
# Trigger production deployment
/gitlab-api trigger-pipeline \
  --ref=main \
  --variables="ENVIRONMENT=production,DEPLOY_TYPE=full,NOTIFY_SLACK=true"
```

### Example 3: Setup Comprehensive Webhook

```bash
# Configure webhook for all important events
/gitlab-api setup-webhook \
  --url=https://prismatic.example.com/api/webhooks/gitlab \
  --events=push,tag_push,merge_request,pipeline,issue,note \
  --secret=your-webhook-secret
```

### Example 4: Query Pipeline Statistics

```bash
# Get pipeline statistics for last 30 days
/gitlab-api get-statistics \
  --type=pipeline_success_rate,average_duration,failure_reasons \
  --period=30d
```

## API Integration Patterns

### Pattern 1: Automated Quality Report

```elixir
defmodule PrismaticWeb.GitLabIntegration.QualityReporter do
  @moduledoc """
  Posts quality metrics to merge requests
  """

  def post_quality_report(mr_iid, metrics) do
    report = """
    ## Quality Report

    ### Compilation
    - Dev: #{status_icon(metrics.compile_dev)} #{metrics.compile_dev_warnings} warnings
    - Test: #{status_icon(metrics.compile_test)} #{metrics.compile_test_warnings} warnings
    - Prod: #{status_icon(metrics.compile_prod)} #{metrics.compile_prod_warnings} warnings

    ### Tests
    - Total: #{metrics.tests_total}
    - Passed: #{metrics.tests_passed}
    - Failed: #{metrics.tests_failed}
    - Coverage: #{metrics.coverage}%

    ### Static Analysis
    - Credo: #{status_icon(metrics.credo)} #{metrics.credo_issues} issues
    - Memory Safety: #{status_icon(metrics.memory_safety)} #{metrics.memory_violations} violations
    - Quality Score: #{metrics.quality_score}/100

    #{overall_status(metrics)}
    """

    GitLabAPI.create_mr_note(mr_iid, report)
  end

  defp status_icon(true), do: "✅"
  defp status_icon(false), do: "❌"

  defp overall_status(metrics) do
    if metrics.quality_score >= 95 do
      "✅ **All quality gates passed!** Ready for review."
    else
      "⚠️  **Quality gates not met.** Please address issues before requesting review."
    end
  end
end
```

### Pattern 2: Pipeline Monitoring

```elixir
defmodule PrismaticWeb.GitLabIntegration.PipelineMonitor do
  @moduledoc """
  Monitors pipeline execution and sends notifications
  """

  def monitor_pipeline(pipeline_id, notify_fn) do
    Stream.interval(30_000)  # Check every 30 seconds
    |> Stream.map(fn _ -> GitLabAPI.get_pipeline(pipeline_id) end)
    |> Stream.take_while(fn p -> p.status in ["pending", "running"] end)
    |> Stream.each(fn pipeline ->
      notify_fn.({:progress, pipeline})
    end)
    |> Stream.run()

    # Get final status
    final = GitLabAPI.get_pipeline(pipeline_id)
    notify_fn.({:complete, final})

    final
  end
end
```

### Pattern 3: Webhook Event Handler

```elixir
defmodule PrismaticWeb.GitLabWebhookController do
  use PrismaticWeb, :controller

  def handle_webhook(conn, params) do
    with :ok <- verify_webhook_token(conn),
         :ok <- validate_payload(params),
         :ok <- process_event(params) do
      json(conn, %{status: "success"})
    else
      {:error, reason} ->
        conn
        |> put_status(400)
        |> json(%{error: reason})
    end
  end

  defp process_event(%{"object_kind" => "push"} = params) do
    # Handle push event
    PrismaticWeb.GitLabIntegration.PushHandler.handle(params)
  end

  defp process_event(%{"object_kind" => "merge_request"} = params) do
    # Handle MR event
    PrismaticWeb.GitLabIntegration.MRHandler.handle(params)
  end

  defp process_event(%{"object_kind" => "pipeline"} = params) do
    # Handle pipeline event
    PrismaticWeb.GitLabIntegration.PipelineHandler.handle(params)
  end

  defp verify_webhook_token(conn) do
    expected = Application.get_env(:prismatic, :gitlab)[:webhook_secret]
    actual = get_req_header(conn, "x-gitlab-token") |> List.first()

    if actual == expected do
      :ok
    else
      {:error, "Invalid webhook token"}
    end
  end
end
```

## Environment Configuration

### Required Environment Variables

```bash
# .env.gitlab
GITLAB_URL=https://gitlab.com
GITLAB_API_TOKEN=glpat-xxxxxxxxxxxxx
GITLAB_PROJECT_ID=12345678
GITLAB_GROUP_ID=87654321
GITLAB_WEBHOOK_SECRET=your-secure-webhook-secret
```

### Elixir Configuration

```elixir
# config/runtime.exs
config :prismatic, :gitlab,
  api_url: System.get_env("GITLAB_URL") || "https://gitlab.com",
  api_token: System.get_env("GITLAB_API_TOKEN"),
  project_id: System.get_env("GITLAB_PROJECT_ID"),
  group_id: System.get_env("GITLAB_GROUP_ID"),
  webhook_secret: System.get_env("GITLAB_WEBHOOK_SECRET"),
  rate_limit: 300,  # requests per minute
  timeout: 30_000   # 30 seconds
```

## Security Best Practices

### Token Management 1. **Never commit tokens** to version control 2. **Use environment variables**
for all secrets 3. **Rotate tokens regularly** (quarterly minimum) 4. **Use minimal scopes**
(read_api, write_repository, api) 5. **Use project tokens** when possible (limited scope)

### Webhook Security 1. **Always validate webhook tokens** using X-GitLab-Token header 2. **Use
HTTPS endpoints** only 3. **Implement rate limiting** for webhook endpoints 4. **Log all webhook
events** for audit trail 5. **Handle replay attacks** with request IDs

### Rate Limiting 1. **Respect API rate limits** (300 req/min authenticated) 2. **Implement
exponential backoff** for retries 3. **Cache API responses** when appropriate 4. **Monitor rate
limit headers**: - `RateLimit-Limit`: Total limit - `RateLimit-Remaining`: Remaining requests -
`RateLimit-Reset`: Reset timestamp

## API Client Implementation

### Basic GitLab API Client

```elixir
defmodule PrismaticWeb.GitLabClient do
  @moduledoc """
  GitLab API v4 client
  """

  @api_url Application.compile_env(:prismatic, [:gitlab, :api_url])
  @api_token Application.compile_env(:prismatic, [:gitlab, :api_token])
  @project_id Application.compile_env(:prismatic, [:gitlab, :project_id])

  def get_project do
    request(:get, "/projects/#{@project_id}")
  end

  def list_issues(opts \\ []) do
    query = URI.encode_query(opts)
    request(:get, "/projects/#{@project_id}/issues?#{query}")
  end

  def create_issue(params) do
    request(:post, "/projects/#{@project_id}/issues", params)
  end

  def create_mr_note(mr_iid, body) do
    params = %{body: body}
    request(:post, "/projects/#{@project_id}/merge_requests/#{mr_iid}/notes", params)
  end

  def trigger_pipeline(ref, variables \\ []) do
    params = %{
      ref: ref,
      variables: Enum.map(variables, fn {k, v} -> %{key: k, value: v} end)
    }
    request(:post, "/projects/#{@project_id}/pipeline", params)
  end

  defp request(method, path, body \\ nil) do
    url = "#{@api_url}/api/v4#{path}"

    headers = [
      {"Private-Token", @api_token},
      {"Content-Type", "application/json"}
    ]

    options = [recv_timeout: 30_000]

    result = case method do
      :get -> HTTPoison.get(url, headers, options)
      :post -> HTTPoison.post(url, Jason.encode!(body), headers, options)
      :put -> HTTPoison.put(url, Jason.encode!(body), headers, options)
      :delete -> HTTPoison.delete(url, headers, options)
    end

    case result do
      {:ok, %{status_code: code, body: body}} when code in 200..299 ->
        {:ok, Jason.decode!(body)}
      {:ok, %{status_code: code, body: body}} ->
        {:error, "HTTP #{code}: #{body}"}
      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

## Best Practices

1. **Use API v4** - Latest stable version 2. **Implement proper error handling** - Handle rate
limits, timeouts 3. **Cache aggressively** - Reduce API calls 4. **Use batch operations** when
available 5. **Monitor API usage** - Track rate limits 6. **Implement retries** with exponential
backoff 7. **Log all API calls** for debugging 8. **Validate inputs** before API calls 9. **Handle
pagination** for large result sets 10. **Use webhooks** instead of polling when possible

## Related Commands

- `/gitlab-ci` - CI/CD pipeline management - `/gitlab-mr` - Merge request operations -
`/gitlab-security` - Security operations

## Related Agents

- `gitlab-api-specialist` - Primary agent - `gitlab-ci-specialist` - CI/CD integration -
`gitlab-mr-specialist` - MR automation

## Related Workflows

- `gitlab-api-integration.workflow.md` - API integration setup - `webhook-setup.workflow.md` -
Webhook configuration - `automation-workflow.workflow.md` - Automation workflows

---

**Maintained by**: AIAD Standard v1.0.0 **Last Updated**: 2025-11-13 **Command Path**: `.aiad/commands/gitlab-api.cmd.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
