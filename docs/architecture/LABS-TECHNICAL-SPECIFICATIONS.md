# Labs Framework Technical Specifications

**Document**: LABS-TECH-001  
**Status**: Technical Specifications Complete  
**Date**: 2025-10-07  
**Author**: Prismatic Platform Architect  
**Related**: LABS-FRAMEWORK-ARCHITECTURE.md, LABS-IMPLEMENTATION-ROADMAP.md  

## Executive Summary

This document provides detailed technical specifications for implementing the Labs Framework within the Prismatic Platform. It includes concrete implementation details, API specifications, security requirements, and integration patterns based on the existing system architecture.

## System Requirements

### Runtime Environment
- **Elixir**: 1.15+ with OTP 26+
- **Phoenix**: 1.7+ with LiveView 0.20+
- **PostgreSQL**: 14+ for primary data storage
- **Node.js**: 18+ for asset compilation and Monaco Editor
- **Memory**: Minimum 2GB RAM per node for sandbox operations
- **CPU**: Multi-core recommended for concurrent lab sessions

### External Dependencies
- **Monaco Editor**: 0.44+ for code editing
- **Lean4**: 4.3+ for formal verification (optional)
- **Squeak/Pharo**: Latest stable for Smalltalk integration (optional)

## Database Schema Specifications

### Core Tables

```sql
-- Labs sessions with comprehensive state management
CREATE TABLE labs_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    lab_type VARCHAR(50) NOT NULL CHECK (lab_type IN ('playbook', 'blackboard', 'lean4', 'smalltalk')),
    classification_level VARCHAR(20) NOT NULL DEFAULT 'public' 
        CHECK (classification_level IN ('public', 'internal', 'confidential', 'secret', 'top_secret')),
    status VARCHAR(20) NOT NULL DEFAULT 'active' 
        CHECK (status IN ('active', 'paused', 'completed', 'expired', 'terminated')),
    config JSONB NOT NULL DEFAULT '{}',
    state JSONB NOT NULL DEFAULT '{}',
    resource_usage JSONB NOT NULL DEFAULT '{}',
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_activity_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Individual execution records with detailed tracking
CREATE TABLE labs_executions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id UUID NOT NULL REFERENCES labs_sessions(id) ON DELETE CASCADE,
    execution_type VARCHAR(50) NOT NULL,
    input_data JSONB NOT NULL,
    output_data JSONB,
    status VARCHAR(20) NOT NULL DEFAULT 'pending' 
        CHECK (status IN ('pending', 'running', 'completed', 'failed', 'timeout')),
    error_message TEXT,
    execution_time_ms INTEGER,
    resource_usage JSONB DEFAULT '{}',
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Resource quotas with flexible assignment
CREATE TABLE labs_quotas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    role_name VARCHAR(50),
    lab_type VARCHAR(50),
    max_concurrent_sessions INTEGER NOT NULL DEFAULT 1,
    max_memory_mb INTEGER NOT NULL DEFAULT 512,
    max_cpu_percent INTEGER NOT NULL DEFAULT 50,
    max_execution_time_ms INTEGER NOT NULL DEFAULT 30000,
    max_daily_executions INTEGER NOT NULL DEFAULT 100,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    
    CONSTRAINT quota_target_check CHECK (
        (user_id IS NOT NULL AND role_name IS NULL) OR
        (user_id IS NULL AND role_name IS NOT NULL)
    )
);

-- Comprehensive audit trail
CREATE TABLE labs_audit (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id UUID REFERENCES labs_sessions(id) ON DELETE SET NULL,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    action VARCHAR(100) NOT NULL,
    resource_type VARCHAR(50),
    resource_id UUID,
    metadata JSONB NOT NULL DEFAULT '{}',
    ip_address INET,
    user_agent TEXT,
    classification_level VARCHAR(20),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Performance indexes
CREATE INDEX CONCURRENTLY idx_labs_sessions_user_status ON labs_sessions(user_id, status);
CREATE INDEX CONCURRENTLY idx_labs_sessions_type_status ON labs_sessions(lab_type, status);
CREATE INDEX CONCURRENTLY idx_labs_sessions_expires_at ON labs_sessions(expires_at) WHERE expires_at IS NOT NULL;
CREATE INDEX CONCURRENTLY idx_labs_sessions_last_activity ON labs_sessions(last_activity_at);

CREATE INDEX CONCURRENTLY idx_labs_executions_session_status ON labs_executions(session_id, status);
CREATE INDEX CONCURRENTLY idx_labs_executions_type_created ON labs_executions(execution_type, created_at);
CREATE INDEX CONCURRENTLY idx_labs_executions_status_created ON labs_executions(status, created_at);

CREATE INDEX CONCURRENTLY idx_labs_quotas_user_type ON labs_quotas(user_id, lab_type) WHERE user_id IS NOT NULL;
CREATE INDEX CONCURRENTLY idx_labs_quotas_role_type ON labs_quotas(role_name, lab_type) WHERE role_name IS NOT NULL;

CREATE INDEX CONCURRENTLY idx_labs_audit_user_created ON labs_audit(user_id, created_at);
CREATE INDEX CONCURRENTLY idx_labs_audit_session_action ON labs_audit(session_id, action);
CREATE INDEX CONCURRENTLY idx_labs_audit_classification ON labs_audit(classification_level);
CREATE INDEX CONCURRENTLY idx_labs_audit_action_created ON labs_audit(action, created_at);
```

## API Specifications

### REST API Endpoints

```elixir
# Session Management API
defmodule PrismaticWeb.Labs.SessionController do
  use PrismaticWeb, :controller
  
  @doc """
  POST /api/labs/sessions
  Create a new lab session
  
  Request Body:
  {
    "lab_type": "playbook|blackboard|lean4|smalltalk",
    "classification_level": "public|internal|confidential|secret|top_secret",
    "config": {
      "template": "...",
      "parameters": {...}
    }
  }
  
  Response:
  {
    "id": "uuid",
    "lab_type": "playbook",
    "status": "active",
    "config": {...},
    "created_at": "2025-10-07T15:30:00Z"
  }
  """
  def create(conn, params) do
    with {:ok, session} <- LabsContext.create_session(conn.assigns.current_user, params) do
      conn
      |> put_status(:created)
      |> json(%{data: session})
    end
  end
  
  @doc """
  GET /api/labs/sessions/:id
  Get session details
  """
  def show(conn, %{"id" => id}) do
    with {:ok, session} <- LabsContext.get_session(conn.assigns.current_user, id) do
      json(conn, %{data: session})
    end
  end
  
  @doc """
  DELETE /api/labs/sessions/:id
  Terminate a session
  """
  def delete(conn, %{"id" => id}) do
    with {:ok, _session} <- LabsContext.terminate_session(conn.assigns.current_user, id) do
      send_resp(conn, :no_content, "")
    end
  end
end

# Execution API
defmodule PrismaticWeb.Labs.ExecutionController do
  use PrismaticWeb, :controller
  
  @doc """
  POST /api/labs/sessions/:session_id/execute
  Execute code in a lab session
  
  Request Body:
  {
    "execution_type": "template_render|code_check|evaluate",
    "input_data": {
      "code": "...",
      "parameters": {...}
    }
  }
  
  Response:
  {
    "id": "uuid",
    "status": "completed",
    "output_data": {...},
    "execution_time_ms": 1250
  }
  """
  def execute(conn, %{"session_id" => session_id} = params) do
    with {:ok, execution} <- LabsContext.execute_in_session(
           conn.assigns.current_user, 
           session_id, 
           params
         ) do
      json(conn, %{data: execution})
    end
  end
end
```

### WebSocket API (Phoenix Channels)

```elixir
defmodule PrismaticWeb.Labs.SessionChannel do
  use PrismaticWeb, :channel
  
  @doc """
  Join a lab session channel for real-time updates
  Topic: "labs:session:#{session_id}"
  """
  def join("labs:session:" <> session_id, _payload, socket) do
    with {:ok, session} <- LabsContext.get_session(socket.assigns.current_user, session_id),
         :ok <- LabsContext.authorize_session_access(socket.assigns.current_user, session) do
      
      socket = assign(socket, :session_id, session_id)
      {:ok, socket}
    else
      {:error, :not_found} -> {:error, %{reason: "Session not found"}}
      {:error, :unauthorized} -> {:error, %{reason: "Unauthorized"}}
    end
  end
  
  @doc """
  Handle real-time code changes for collaboration
  """
  def handle_in("code_change", %{"operation" => operation}, socket) do
    session_id = socket.assigns.session_id
    
    # Apply operational transform
    case LabsCollaboration.apply_operation(session_id, operation) do
      {:ok, transformed_op} ->
        broadcast_from!(socket, "code_change", %{"operation" => transformed_op})
        {:reply, :ok, socket}
      
      {:error, reason} ->
        {:reply, {:error, %{reason: reason}}, socket}
    end
  end
  
  @doc """
  Handle execution requests
  """
  def handle_in("execute", payload, socket) do
    session_id = socket.assigns.session_id
    
    case LabsContext.execute_in_session(socket.assigns.current_user, session_id, payload) do
      {:ok, execution} ->
        broadcast!(socket, "execution_started", %{"execution" => execution})
        {:reply, {:ok, %{"execution_id" => execution.id}}, socket}
      
      {:error, reason} ->
        {:reply, {:error, %{reason: reason}}, socket}
    end
  end
end
```

## Core Implementation Modules

### Labs Context Module

```elixir
defmodule PrismaticWeb.Contexts.LabsContext do
  @moduledoc """
  Core business logic for Labs Framework
  """
  
  import Ecto.Query
  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.{LabSession, LabExecution, LabQuota, LabAudit}
  alias PrismaticWeb.Labs.{SandboxEngine, ResourceManager, Security}
  
  @doc """
  Create a new lab session with proper authorization and resource checking
  """
  def create_session(user, params) do
    with :ok <- Security.authorize_lab_access(user, params["lab_type"], params["classification_level"]),
         :ok <- ResourceManager.check_quota(user.id, params["lab_type"]),
         {:ok, session} <- do_create_session(user, params) do
      
      # Start sandbox environment
      {:ok, sandbox_pid} = SandboxEngine.create_sandbox(session.id, get_sandbox_config(session))
      
      # Update session with sandbox info
      session = update_session_state(session, %{sandbox_pid: sandbox_pid})
      
      # Log audit trail
      log_audit_event(session, user, "session_created", %{lab_type: params["lab_type"]})
      
      # Broadcast session created event
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "labs:sessions", {:session_created, session})
      
      {:ok, session}
    end
  end
  
  @doc """
  Execute code in a lab session with proper sandboxing
  """
  def execute_in_session(user, session_id, params) do
    with {:ok, session} <- get_session(user, session_id),
         :ok <- Security.authorize_execution(user, session, params),
         {:ok, execution} <- create_execution_record(session, params) do
      
      # Execute in sandbox
      task = Task.async(fn ->
        SandboxEngine.execute_safely(
          session.state["sandbox_pid"],
          params["input_data"],
          get_execution_limits(session)
        )
      end)
      
      # Update execution status
      execution = update_execution_status(execution, "running")
      
      # Broadcast execution started
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub, 
        "labs:session:#{session_id}", 
        {:execution_started, execution}
      )
      
      # Wait for result with timeout
      case Task.yield(task, get_timeout(session)) do
        {:ok, result} ->
          execution = complete_execution(execution, result)
          broadcast_execution_completed(session_id, execution)
          {:ok, execution}
        
        nil ->
          Task.shutdown(task, :brutal_kill)
          execution = fail_execution(execution, "timeout")
          broadcast_execution_failed(session_id, execution)
          {:ok, execution}
      end
    end
  end
  
  @doc """
  Get user's lab sessions with proper filtering
  """
  def list_user_sessions(user, filters \\ %{}) do
    accessible_classifications = Security.get_accessible_classifications(user)
    
    LabSession
    |> where([s], s.user_id == ^user.id)
    |> where([s], s.classification_level in ^accessible_classifications)
    |> apply_session_filters(filters)
    |> order_by([s], desc: s.last_activity_at)
    |> Repo.all()
  end
  
  # Private helper functions
  
  defp do_create_session(user, params) do
    %LabSession{}
    |> LabSession.create_changeset(Map.put(params, "user_id", user.id))
    |> Repo.insert()
  end
  
  defp get_sandbox_config(session) do
    quota = ResourceManager.get_quota(session.user_id, session.lab_type)
    
    %{
      max_memory_mb: quota.max_memory_mb,
      max_cpu_percent: quota.max_cpu_percent,
      max_execution_time_ms: quota.max_execution_time_ms,
      temp_directory: "/tmp/labs/#{session.id}",
      allowed_network_hosts: get_allowed_hosts(session.classification_level)
    }
  end
  
  defp log_audit_event(session, user, action, metadata) do
    %LabAudit{}
    |> LabAudit.changeset(%{
      session_id: session.id,
      user_id: user.id,
      action: action,
      metadata: metadata,
      classification_level: session.classification_level
    })
    |> Repo.insert()
  end
end
```

### Sandbox Engine Implementation

```elixir
defmodule PrismaticWeb.Labs.SandboxEngine do
  @moduledoc """
  Secure execution environment for lab operations
  """
  
  use GenServer
  require Logger
  
  defstruct [:session_id, :config, :temp_dir, :active_executions]
  
  def create_sandbox(session_id, config) do
    GenServer.start_link(__MODULE__, {session_id, config})
  end
  
  def execute_safely(sandbox_pid, input_data, limits) do
    GenServer.call(sandbox_pid, {:execute, input_data, limits}, limits.timeout_ms + 1000)
  end
  
  def terminate_sandbox(sandbox_pid) do
    GenServer.stop(sandbox_pid, :normal)
  end
  
  # GenServer callbacks
  
  def init({session_id, config}) do
    # Create isolated temporary directory
    temp_dir = config.temp_directory
    File.mkdir_p!(temp_dir)
    
    # Set up resource monitoring
    :erlang.process_flag(:trap_exit, true)
    
    state = %__MODULE__{
      session_id: session_id,
      config: config,
      temp_dir: temp_dir,
      active_executions: %{}
    }
    
    Logger.info("Sandbox created for session #{session_id}")
    {:ok, state}
  end
  
  def handle_call({:execute, input_data, limits}, from, state) do
    execution_id = Ecto.UUID.generate()
    
    # Spawn isolated execution process
    {pid, ref} = spawn_monitor(fn ->
      result = execute_with_limits(input_data, limits, state.temp_dir)
      exit({:result, result})
    end)
    
    # Track execution
    executions = Map.put(state.active_executions, ref, {from, execution_id, pid})
    
    {:noreply, %{state | active_executions: executions}}
  end
  
  def handle_info({:DOWN, ref, :process, _pid, reason}, state) do
    case Map.pop(state.active_executions, ref) do
      {{from, execution_id, _pid}, remaining_executions} ->
        result = case reason do
          {:result, output} -> {:ok, output}
          :killed -> {:error, "execution_killed"}
          _ -> {:error, "execution_failed"}
        end
        
        GenServer.reply(from, result)
        {:noreply, %{state | active_executions: remaining_executions}}
      
      {nil, _} ->
        {:noreply, state}
    end
  end
  
  def terminate(_reason, state) do
    # Cleanup temporary directory
    File.rm_rf!(state.temp_dir)
    
    # Kill any remaining executions
    for {_ref, {_from, _id, pid}} <- state.active_executions do
      Process.exit(pid, :kill)
    end
    
    Logger.info("Sandbox terminated for session #{state.session_id}")
    :ok
  end
  
  # Private execution functions
  
  defp execute_with_limits(input_data, limits, temp_dir) do
    # Set process memory limit (if supported by OS)
    set_memory_limit(limits.max_memory_mb)
    
    # Set CPU limit (basic implementation)
    set_cpu_limit(limits.max_cpu_percent)
    
    # Change to temporary directory
    File.cd!(temp_dir)
    
    # Execute based on input type
    case input_data["execution_type"] do
      "template_render" -> execute_template_render(input_data)
      "code_check" -> execute_code_check(input_data)
      "evaluate" -> execute_code_evaluation(input_data)
      _ -> {:error, "unknown_execution_type"}
    end
  end
  
  defp execute_template_render(%{"code" => template, "parameters" => params}) do
    try do
      # Simple EEx template rendering with parameter substitution
      result = EEx.eval_string(template, assigns: params)
      {:ok, %{output: result, type: "template_result"}}
    rescue
      error -> {:error, Exception.message(error)}
    end
  end
  
  defp execute_code_check(%{"code" => code, "language" => language}) do
    case language do
      "lean4" -> check_lean4_code(code)
      "smalltalk" -> check_smalltalk_code(code)
      _ -> {:error, "unsupported_language"}
    end
  end
  
  defp execute_code_evaluation(%{"code" => code, "language" => language}) do
    case language do
      "elixir" -> evaluate_elixir_code(code)
      "smalltalk" -> evaluate_smalltalk_code(code)
      _ -> {:error, "unsupported_language"}
    end
  end
  
  # Placeholder implementations for external language support
  defp check_lean4_code(_code) do
    # TODO: Implement real Lean4 integration
    {:ok, %{status: "valid", diagnostics: []}}
  end
  
  defp check_smalltalk_code(_code) do
    # TODO: Implement real Smalltalk integration
    {:ok, %{status: "valid", syntax_errors: []}}
  end
  
  defp evaluate_elixir_code(code) do
    try do
      {result, _binding} = Code.eval_string(code)
      {:ok, %{result: result, type: "elixir_result"}}
    rescue
      error -> {:error, Exception.message(error)}
    end
  end
  
  defp evaluate_smalltalk_code(_code) do
    # TODO: Implement real Smalltalk evaluation
    {:ok, %{result: "Mock Smalltalk result", objects: []}}
  end
  
  # Resource limit helpers (OS-specific implementations needed)
  defp set_memory_limit(_mb), do: :ok  # TODO: Implement with cgroups/job objects
  defp set_cpu_limit(_percent), do: :ok  # TODO: Implement with nice/cgroups
end
```

### Security Module

```elixir
defmodule PrismaticWeb.Labs.Security do
  @moduledoc """
  Security enforcement for lab environments
  """
  
  alias PrismaticCore.Auth.RBAC
  alias PrismaticWeb.Contexts.LabsContext
  
  @classification_levels [:public, :internal, :confidential, :secret, :top_secret]
  @lab_types [:playbook, :blackboard, :lean4, :smalltalk]
  
  def authorize_lab_access(user, lab_type, classification_level) do
    with :ok <- validate_lab_type(lab_type),
         :ok <- validate_classification_level(classification_level),
         true <- can_access_classification?(user, classification_level),
         true <- can_access_lab_type?(user, lab_type) do
      :ok
    else
      false -> {:error, :unauthorized}
      error -> error
    end
  end
  
  def authorize_execution(user, session, params) do
    with :ok <- validate_session_ownership(user, session),
         :ok <- validate_execution_params(params),
         :ok <- check_execution_quota(user, session) do
      :ok
    end
  end
  
  def get_accessible_classifications(user) do
    cond do
      has_clearance?(user, :top_secret) -> [:public, :internal, :confidential, :secret, :top_secret]
      has_clearance?(user, :secret) -> [:public, :internal, :confidential, :secret]
      has_clearance?(user, :confidential) -> [:public, :internal, :confidential]
      has_clearance?(user, :internal) -> [:public, :internal]
      true -> [:public]
    end
  end
  
  def log_security_event(user, action, metadata) do
    :telemetry.execute(
      [:labs, :security, :event],
      %{timestamp: System.monotonic_time()},
      %{
        user_id: user.id,
        action: action,
        metadata: metadata
      }
    )
  end
  
  # Private helper functions
  
  defp validate_lab_type(lab_type) when lab_type in @lab_types, do: :ok
  defp validate_lab_type(_), do: {:error, :invalid_lab_type}
  
  defp validate_classification_level(level) when level in @classification_levels, do: :ok
  defp validate_classification_level(_), do: {:error, :invalid_classification_level}
  
  defp can_access_classification?(user, classification_level) do
    accessible = get_accessible_classifications(user)
    String.to_atom(classification_level) in accessible
  end
  
  defp can_access_lab_type?(user, lab_type) do
    RBAC.authorized?(user.id, "labs:#{lab_type}:access")
  end
  
  defp has_clearance?(user, level) do
    case level do
      :top_secret -> RBAC.authorized?(user.id, "classification:top_secret")
      :secret -> RBAC.authorized?(user.id, "classification:secret")
      :confidential -> RBAC.authorized?(user.id, "classification:confidential")
      :internal -> RBAC.authorized?(user.id, "classification:internal")
      :public -> true
    end
  end
  
  defp validate_session_ownership(user, session) do
    if session.user_id == user.id do
      :ok
    else
      {:error, :not_owner}
    end
  end
  
  defp validate_execution_params(params) do
    required_fields = ["execution_type", "input_data"]
    
    if Enum.all?(required_fields, &Map.has_key?(params, &1)) do
      :ok
    else
      {:error, :invalid_params}
    end
  end
  
  defp check_execution_quota(user, session) do
    # Check daily execution limit
    today = Date.utc_today()
    execution_count = LabsContext.count_user_executions_today(user.id, today)
    quota = LabsContext.get_user_quota(user.id, session.lab_type)
    
    if execution_count < quota.max_daily_executions do
      :ok
    else
      {:error, :quota_exceeded}
    end
  end
end
```

## Frontend Integration

### Monaco Editor Integration

```javascript
// assets/js/labs/monaco_editor.js
export const MonacoEditor = {
  mounted() {
    this.initializeEditor();
    this.setupCollaboration();
  },
  
  destroyed() {
    if (this.editor) {
      this.editor.dispose();
    }
    if (this.collaborationChannel) {
      this.collaborationChannel.leave();
    }
  },
  
  initializeEditor() {
    const language = this.el.dataset.language || 'plaintext';
    const theme = this.el.dataset.theme || 'vs-dark';
    const readonly = this.el.dataset.readonly === 'true';
    
    this.editor = monaco.editor.create(this.el.querySelector('.editor-container'), {
      language: language,
      theme: theme,
      readOnly: readonly,
      automaticLayout: true,
      minimap: { enabled: false },
      scrollBeyondLastLine: false,
      fontSize: 14,
      lineNumbers: 'on',
      renderWhitespace: 'selection',
      tabSize: 2,
      insertSpaces: true
    });
    
    // Setup change listener
    this.editor.onDidChangeModelContent((e) => {
      if (!this.suppressChangeEvent) {
        this.handleContentChange(e);
      }
    });
    
    // Setup cursor position listener
    this.editor.onDidChangeCursorPosition((e) => {
      this.handleCursorChange(e);
    });
  },
  
  setupCollaboration() {
    const sessionId = this.el.dataset.sessionId;
    if (!sessionId) return;
    
    // Join collaboration channel
    this.collaborationChannel = window.socket.channel(`labs:session:${sessionId}`);
    
    this.collaborationChannel.on("code_change", (payload) => {
      this.applyRemoteChange(payload.operation);
    });
    
    this.collaborationChannel.on("cursor_change", (payload) => {
      this.showRemoteCursor(payload);
    });
    
    this.collaborationChannel.join()
      .receive("ok", () => console.log("Joined collaboration channel"))
      .receive("error", (resp) => console.log("Unable to join", resp));
  },
  
  handleContentChange(changeEvent) {
    const operation = this.createOperation(changeEvent);
    
    // Send to collaboration channel
    if (this.collaborationChannel) {
      this.collaborationChannel.push("code_change", { operation: operation });
    }
    
    // Send to LiveView
    this.pushEvent("content_changed", {
      content: this.editor.getValue(),
      operation: operation
    });
  },
  
  handleCursorChange(event) {
    if (this.collaborationChannel) {
      this.collaborationChannel.push("cursor_change", {
        position: event.position,
        user_id: window.currentUserId
      });
    }
  },
  
  createOperation(changeEvent) {
    return changeEvent.changes.map(change => ({
      range: {
        startLineNumber: change.range.startLineNumber,
        startColumn: change.range.startColumn,
        endLineNumber: change.range.endLineNumber,
        endColumn: change.range.endColumn
      },
      text: change.text,
      rangeLength: change.rangeLength
    }));
  },
  
  applyRemoteChange(operation) {
    this.suppressChangeEvent = true;
    
    const edits = operation.map(op => ({
      range: new monaco.Range(
        op.range.startLineNumber,
        op.range.startColumn,
        op.range.endLineNumber,
        op.range.endColumn
      ),
      text: op.text
    }));
    
    this.editor.executeEdits('remote-user', edits);
    this.suppressChangeEvent = false;
  },
  
  showRemoteCursor(payload) {
    // Implementation for showing remote user cursors
    // This would create decorations in the editor to show where other users are editing
  }
};

// Register the hook
window.MonacoEditor = MonacoEditor;
```

### LiveView Components

```elixir
defmodule PrismaticWeb.Labs.Components do
  use Phoenix.Component
  
  @doc """
  Renders a code editor with Monaco integration
  """
  def code_editor(assigns) do
    ~H"""
    <div class="labs-code-editor" 
         phx-hook="MonacoEditor" 
         id={"editor-#{@id}"}
         data-language={@language}
         data-theme={@theme || "vs-dark"}
         data-readonly={@readonly || false}
         data-session-id={@session_id}>
      
      <div class="editor-toolbar bg-gray-800 text-white p-2 flex justify-between items-center">
        <div class="flex items-center space-x-4">
          <span class="text-sm font-medium">{@language |> String.capitalize()}</span>
          <%= if @collaborative do %>
            <div class="flex items-center space-x-2">
              <div class="w-2 h-2 bg-green-400 rounded-full"></div>
              <span class="text-xs">Collaborative</span>
            </div>
          <% end %>
        </div>
        
        <div class="flex items-center space-x-2">
          <%= if @show_execute_button do %>
            <button 
              phx-click="execute_code"
              phx-target={@myself}
              class="px-3 py-1 bg-blue-600 hover:bg-blue-700 rounded text-sm font-medium">
              Execute
            </button>
          <% end %>
          
          <%= if @show_save_button do %>
            <button 
              phx-click="save_code"
              phx-target={@myself}
              class="px-3 py-1 bg-green-600 hover:bg-green-700 rounded text-sm font-medium">
              Save
            </button>
          <% end %>
        </div>
      </div>
      
      <div class="editor-container" style="height: 400px;"></div>
      
      <div class="editor-status bg-gray-100 dark:bg-gray-700 p-2 text-sm">
        <div class="flex justify-between items-center">
          <div class="flex items-center space-x-4">
            <span>Lines: <span id={"lines-#{@id}"}>1</span></span>
            <span>Cursor: <span id={"cursor-#{@id}"}>1:1</span></span>
          </div>
          
          <%= if @execution_status do %>
            <div class="flex items-center space-x-2">
              <div class={[
                "w-2 h-2 rounded-full",
                execution_status_color(@execution_status)
              ]}></div>
              <span>{@execution_status |> String.capitalize()}</span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end
  
  @doc """
  Renders an output panel for execution results
  """
  def output_panel(assigns) do
    ~H"""
    <div class="labs-output-panel bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg">
      <div class="output-header bg-gray-50 dark:bg-gray-700 px-4 py-2 border-b border-gray-200 dark:border-gray-600">
        <div class="flex justify-between items-center">
          <h3 class="text-sm font-medium text-gray-900 dark:text-white">Output</h3>
          
          <div class="flex items-center space-x-2">
            <%= if @can_clear do %>
              <button 
                phx-click="clear_output"
                phx-target={@myself}
                class="text-xs text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200">
                Clear
              </button>
            <% end %>
            
            <%= if @can_export do %>
              <button 
                phx-click="export_output"
                phx-target={@myself}
                class="text-xs text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200">
                Export
              </button>
            <% end %>
          </div>
        </div>
      </div>
      
      <div class="output-content p-4 max-h-96 overflow-y-auto">
        <%= if Enum.empty?(@outputs) do %>
          <div class="text-center text-gray-500 dark:text-gray-400 py-8">
            <div class="text-4xl mb-2">📝</div>
            <p>No output yet. Execute some code to see results here.</p>
          </div>
        <% else %>
          <%= for {output, index} <- Enum.with_index(@outputs) do %>
            <div class="output-item mb-4 last:mb-0">
              <.output_item output={output} index={index} />
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end
  
  defp output_item(assigns) do
    ~H"""
    <div class="border border-gray-200 dark:border-gray-600 rounded">
      <div class="bg-gray-50 dark:bg-gray-700 px-3 py-2 border-b border-gray-200 dark:border-gray-600">
        <div class="flex justify-between items-center">
          <div class="flex items-center space-x-2">
            <span class="text-xs font-mono text-gray-500 dark:text-gray-400">
              #{@index + 1}
            </span>
            <span class="text-xs text-gray-600 dark:text-gray-300">
              {@output.execution_type}
            </span>
            <span class={[
              "text-xs px-2 py-1 rounded",
              output_status_classes(@output.status)
            ]}>
              {@output.status}
            </span>
          </div>
          
          <span class="text-xs text-gray-500 dark:text-gray-400">
            {format_timestamp(@output.completed_at)}
          </span>
        </div>
      </div>
      
      <div class="p-3">
        <%= case @output.status do %>
          <% "completed" -> %>
            <.render_output_data data={@output.output_data} />
          
          <% "failed" -> %>
            <div class="text-red-600 dark:text-red-400">
              <div class="font-medium">Error:</div>
              <pre class="mt-1 text-sm whitespace-pre-wrap">{@output.error_message}</pre>
            </div>
          
          <% "running" -> %>
            <div class="flex items-center space-x-2 text-blue-600 dark:text-blue-400">
              <div class="animate-spin w-4 h-4 border-2 border-blue-600 border-t-transparent rounded-full"></div>
              <span>Executing...</span>
            </div>
          
          <% _ -> %>
            <div class="text-gray-500 dark:text-gray-400">
              Status: {@output.status}
            </div>
        <% end %>
      </div>
    </div>
    """
  end
  
  defp render_output_data(assigns) do
    ~H"""
    <%= case @data["type"] do %>
      <% "template_result" -> %>
        <div class="bg-green-50 dark:bg-green-900/20 border border-green-200 dark:border-green-800 rounded p-3">
          <div class="text-sm font-medium text-green-800 dark:text-green-200 mb-2">Template Result:</div>
          <pre class="text-sm text-green-700 dark:text-green-300 whitespace-pre-wrap">{@data["output"]}</pre>
        </div>
      
      <% "elixir_result" -> %>
        <div class="bg-purple-50 dark:bg-purple-900/20 border border-purple-200 dark:border-purple-800 rounded p-3">
          <div class="text-sm font-medium text-purple-800 dark:text-purple-200 mb-2">Elixir Result:</div>
          <pre class="text-sm text-purple-700 dark:text-purple-300 whitespace-pre-wrap">{inspect(@data["result"])}</pre>
        </div>
      
      <% "lean4_result" -> %>
        <div class="bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded p-3">
          <div class="text-sm font-medium text-blue-800 dark:text-blue-200 mb-2">Lean4 Check:</div>
          <div class="text-sm text-blue-700 dark:text-blue-300">
            Status: {@data["status"]}
            <%= if @data["diagnostics"] && length(@data["diagnostics"]) > 0 do %>
              <div class="mt-2">
                <div class="font-medium">Diagnostics:</div>
                <%= for diagnostic <- @data["diagnostics"] do %>
                  <div class="ml-2 text-xs">{diagnostic}</div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      
      <% _ -> %>
        <pre class="text-sm text-gray-700 dark:text-gray-300 whitespace-pre-wrap">{inspect(@data)}</pre>
    <% end %>
    """
  end
  
  # Helper functions
  
  defp execution_status_color("running"), do: "bg-blue-400"
  defp execution_status_color("completed"), do: "bg-green-400"
  defp execution_status_color("failed"), do: "bg-red-400"
  defp execution_status_color(_), do: "bg-gray-400"
  
  defp output_status_classes("completed"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp output_status_classes("failed"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp output_status_classes("running"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
  defp output_status_classes(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
  
  defp format_timestamp(nil), do: "—"
  defp format_timestamp(timestamp) do
    timestamp
    |> DateTime.from_naive!("Etc/UTC")
    |> DateTime.to_time()
    |> Time.to_string()
  end
end
```

## Performance and Monitoring

### Telemetry Events

```elixir
defmodule PrismaticWeb.Labs.Telemetry do
  @moduledoc """
  Telemetry instrumentation for Labs Framework
  """
  
  def setup_telemetry do
    events = [
      [:labs, :session, :created],
      [:labs, :session, :terminated],
      [:labs, :execution, :started],
      [:labs, :execution, :completed],
      [:labs, :execution, :failed],
      [:labs, :sandbox, :created],
      [:labs, :sandbox, :terminated],
      [:labs, :security, :event]
    ]
    
    :telemetry.attach_many(
      "labs-telemetry-handler",
      events,
      &handle_telemetry_event/4,
      nil
    )
  end
  
  def handle_telemetry_event([:labs, :session, :created], measurements, metadata, _config) do
    Logger.info("Lab session created", 
      session_id: metadata.session_id,
      lab_type: metadata.lab_type,
      user_id: metadata.user_id
    )
    
    # Update metrics
    :telemetry.execute([:labs, :metrics, :session_count], %{count: 1}, metadata)
  end
  
  def handle_telemetry_event([:labs, :execution, :completed], measurements, metadata, _config) do
    Logger.info("Lab execution completed",
      execution_id: metadata.execution_id,
      duration_ms: measurements.duration,
      session_id: metadata.session_id
    )
    
    # Track performance metrics
    :telemetry.execute(
      [:labs, :metrics, :execution_duration], 
      %{duration: measurements.duration}, 
      metadata
    )
  end
  
  def handle_telemetry_event([:labs, :security, :event], measurements, metadata, _config) do
    Logger.warn("Lab security event",
      user_id: metadata.user_id,
      action: metadata.action,
      metadata: metadata.metadata
    )
    
    # Alert on security events
    if metadata.action in ["unauthorized_access", "quota_exceeded", "sandbox_escape"] do
      send_security_alert(metadata)
    end
  end
  
  defp send_security_alert(metadata) do
    # Implementation for security alerting
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "security:alerts",
      {:security_alert, metadata}
    )
  end
end
```

## Testing Strategy

### Unit Tests

```elixir
defmodule PrismaticWeb.Contexts.LabsContextTest do
  use PrismaticWeb.DataCase
  
  alias PrismaticWeb.Contexts.LabsContext
  alias PrismaticWeb.Schemas.{LabSession, LabExecution}
  
  describe "create_session/2" do
    test "creates a lab session with valid parameters" do
      user = insert(:user)
      params = %{
        "lab_type" => "playbook",
        "classification_level" => "public",
        "config" => %{"template" => "Hello <%= @name %>"}
      }
      
      assert {:ok, session} = LabsContext.create_session(user, params)
      assert session.lab_type == "playbook"
      assert session.user_id == user.id
      assert session.status == "active"
    end
    
    test "fails with invalid lab type" do
      user = insert(:user)
      params = %{
        "lab_type" => "invalid",
        "classification_level" => "public"
      }
      
      assert {:error, :invalid_lab_type} = LabsContext.create_session(user, params)
    end
    
    test "fails when user exceeds quota" do
      user = insert(:user)
      # Create quota that allows 0 concurrent sessions
      insert(:lab_quota, user_id: user.id, lab_type: "playbook", max_concurrent_sessions: 0)
      
      params = %{
        "lab_type" => "playbook",
        "classification_level" => "public"
      }
      
      assert {:error, :quota_exceeded} = LabsContext.create_session(user, params)
    end
  end
  
  describe "execute_in_session/3" do
    test "executes template rendering successfully" do
      user = insert(:user)
      session = insert(:lab_session, user_id: user.id, lab_type: "playbook")
      
      params = %{
        "execution_type" => "template_render",
        "input_data" => %{
          "code" => "Hello <%= @name %>",
          "parameters" => %{"name" => "World"}
        }
      }
      
      assert {:ok, execution} = LabsContext.execute_in_session(user, session.id, params)
      assert execution.status == "completed"
      assert execution.output_data["output"] == "Hello World"
    end
    
    test "fails with unauthorized user" do
      user1 = insert(:user)
      user2 = insert(:user)
      session = insert(:lab_session, user_id: user1.id)
      
      params = %{
        "execution_type" => "template_render",
        "input_data" => %{"code" => "test"}
      }
      
      assert {:error, :not_owner} = LabsContext.execute_in_session(user2, session.id, params)
    end
  end
end
```

### Integration Tests

```elixir
defmodule PrismaticWeb.Labs.SessionChannelTest do
  use PrismaticWeb.ChannelCase
  
  alias PrismaticWeb.Labs.SessionChannel
  
  setup do
    user = insert(:user)
    session = insert(:lab_session, user_id: user.id, lab_type: "playbook")
    
    {:ok, _, socket} =
      PrismaticWeb.UserSocket
      |> socket("user_id", %{current_user: user})
      |> subscribe_and_join(SessionChannel, "labs:session:#{session.id}")
    
    %{socket: socket, session: session, user: user}
  end
  
  test "joins channel successfully with valid session", %{socket: socket} do
    assert socket.assigns.session_id
  end
  
  test "handles code changes and broadcasts to other users", %{socket: socket} do
    operation = %{
      "range" => %{
        "startLineNumber" => 1,
        "startColumn" => 1,
        "endLineNumber" => 1,
        "endColumn" => 1
      },
      "text" => "Hello",
      "rangeLength" => 0
    }
    
    ref = push(socket, "code_change", %{"operation" => operation})
    assert_reply ref, :ok
    assert_broadcast "code_change", %{"operation" => ^operation}
  end
  
  test "handles execution requests", %{socket: socket} do
    payload = %{
      "execution_type" => "template_render",
      "input_data" => %{
        "code" => "Hello <%= @name %>",
        "parameters" => %{"name" => "World"}
      }
    }
    
    ref = push(socket, "execute", payload)
    assert_reply ref, :ok, %{"execution_id" => _execution_id}
    assert_broadcast "execution_started", %{"execution" => _execution}
  end
end
```

## Deployment Configuration

### Docker Configuration

```dockerfile
# Dockerfile for Labs Framework
FROM elixir:1.15-alpine AS builder

# Install build dependencies
RUN apk add --no-cache build-base npm git python3

# Prepare build dir
WORKDIR /app

# Install hex + rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Set build ENV
ENV MIX_ENV=prod

# Install mix dependencies
COPY mix.exs mix.lock ./
COPY config config
RUN mix do deps.get, deps.compile

# Build assets
COPY assets/package.json assets/package-lock.json ./assets/
RUN npm --prefix ./assets ci --progress=false --no-audit --loglevel=error

COPY priv priv
COPY assets assets
RUN npm run --prefix ./assets deploy
RUN mix phx.digest

# Compile and build release
COPY lib lib
RUN mix do compile, release

# Prepare release image
FROM alpine:3.18 AS app
RUN apk add --no-cache openssl ncurses-libs libstdc++

WORKDIR /app

RUN chown nobody:nobody /app

USER nobody:nobody

COPY --from=builder --chown=nobody:nobody /app/_build/prod/rel/prismatic_web ./

ENV HOME=/app

CMD ["bin/prismatic_web", "start"]
```

### Environment Configuration

```elixir
# config/runtime.exs - Labs-specific configuration
if config_env() == :prod do
  # Labs Framework configuration
  config :prismatic_web, PrismaticWeb.Labs,
    sandbox_timeout_ms: System.get_env("LABS_SANDBOX_TIMEOUT_MS", "30000") |> String.to_integer(),
    max_concurrent_sessions: System.get_env("LABS_MAX_CONCURRENT_SESSIONS", "10") |> String.to_integer(),
    enable_collaboration: System.get_env("LABS_ENABLE_COLLABORATION", "true") == "true",
    temp_directory: System.get_env("LABS_TEMP_DIRECTORY", "/tmp/labs"),
    
    # External integrations
    lean4_enabled: System.get_env("LABS_LEAN4_ENABLED", "false") == "true",
    lean4_binary_path: System.get_env("LABS_LEAN4_BINARY_PATH", "/usr/local/bin/lean"),
    smalltalk_enabled: System.get_env("LABS_SMALLTALK_ENABLED", "false") == "true",
    smalltalk_image_path: System.get_env("LABS_SMALLTALK_IMAGE_PATH", "/opt/squeak/squeak.image")
  
  # Resource limits
  config :prismatic_web, PrismaticWeb.Labs.ResourceManager,
    default_memory_limit_mb: System.get_env("LABS_DEFAULT_MEMORY_LIMIT_MB", "512") |> String.to_integer(),
    default_cpu_limit_percent: System.get_env("LABS_DEFAULT_CPU_LIMIT_PERCENT", "50") |> String.to_integer(),
    default_execution_timeout_ms: System.get_env("LABS_DEFAULT_EXECUTION_TIMEOUT_MS", "30000") |> String.to_integer()
end
```

## Conclusion

This technical specification provides comprehensive implementation details for the Labs Framework, including:

1. **Complete database schema** with proper indexes and constraints
2. **Detailed API specifications** for both REST and WebSocket interfaces
3. **Core implementation modules** with security and sandboxing
4. **Frontend integration** with Monaco Editor and real-time collaboration
5. **Performance monitoring** and telemetry instrumentation
6. **Testing strategies** for unit and integration tests
7. **Deployment configuration** for production environments

The specification addresses the practical concerns raised about existing system issues by providing:
- Clear implementation paths that build on working components
- Fallback strategies for complex integrations
- Comprehensive error handling and security measures
- Performance monitoring and resource management

**Next Steps**: Use this specification alongside the implementation roadmap to begin Phase 1 development, starting with database schema creation and basic infrastructure setup.

---

*This technical specification provides the detailed implementation guidance needed to successfully deliver the Labs Framework within the Prismatic Platform ecosystem.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
