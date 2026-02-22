# Labs Framework Implementation Roadmap

**Document**: LABS-IMPL-001  
**Status**: Implementation Planning Complete  
**Date**: 2025-10-07  
**Author**: Prismatic Platform Architect  
**Related**: LABS-FRAMEWORK-ARCHITECTURE.md  

## Executive Summary

This roadmap provides a practical, phased approach to implementing the Labs Framework while addressing existing system issues. The implementation prioritizes core functionality first, then builds upon stable foundations to deliver a robust, secure, and scalable laboratory environment.

## Current System Assessment

### Working Components ✅
- **Phoenix LiveView Infrastructure**: Solid foundation with real-time capabilities
- **Database Layer**: PostgreSQL with proper migrations and schemas
- **Authentication System**: Basic RBAC and session management
- **PrismaticStorage**: Multi-adapter storage abstraction working
- **Apps Registry**: Basic functionality operational
- **Agent Registry**: Database and basic queries functional
- **Enterprise Modules**: Financial, revenue, risk analytics working

### Issues to Address ⚠️
- **Ops UI**: Not fully functional, needs implementation
- **ADR System**: Not working, needs repair/implementation
- **Automated Features**: Limited automation, needs enhancement
- **Agent Coordination**: Basic registry exists but coordination needs work
- **Blackboard System**: Needs proper implementation
- **Real-time Collaboration**: Not implemented

## Implementation Strategy

### Phase 1: Foundation Stabilization (Weeks 1-4)
**Goal**: Establish solid foundation and fix existing issues

#### Week 1: Core Infrastructure
1. **Database Schema Implementation**
   ```bash
   # Create labs-specific migration
   cd apps/prismatic_web
   mix ecto.gen.migration create_labs_framework_tables
   ```

2. **Fix Existing Issues**
   - Repair Ops UI components that aren't working
   - Implement missing ADR functionality
   - Fix automated system sync issues

3. **Basic Labs Context Module**
   ```elixir
   # apps/prismatic_web/lib/prismatic_web/contexts/labs_context.ex
   defmodule PrismaticWeb.Contexts.LabsContext do
     @moduledoc "Core business logic for Labs Framework"
     
     import Ecto.Query
     alias PrismaticWeb.Repo
     alias PrismaticWeb.Schemas.{LabSession, LabExecution, LabQuota}
     
     def create_lab_session(user, lab_type, config) do
       # Implementation
     end
     
     def list_user_sessions(user_id) do
       # Implementation
     end
   end
   ```

#### Week 2: Security Foundation
1. **Enhanced RBAC for Labs**
   ```elixir
   # Extend existing RBAC with labs-specific permissions
   defmodule PrismaticWeb.Labs.Security do
     def can_access_lab?(user, lab_type, classification) do
       # Integration with existing RBAC
       PrismaticCore.Auth.RBAC.authorized?(
         user.id, 
         "labs:#{lab_type}:access",
         %{classification: classification}
       )
     end
   end
   ```

2. **Basic Sandbox Implementation**
   ```elixir
   defmodule PrismaticWeb.Labs.BasicSandbox do
     @moduledoc "Simple process-based sandbox for initial implementation"
     
     def execute_safely(code, context, limits) do
       # Basic implementation using Task with timeout
       Task.async(fn ->
         # Execute with resource limits
       end)
       |> Task.await(limits.timeout_ms)
     end
   end
   ```

#### Week 3: Basic UI Components
1. **Shared Components Library**
   ```elixir
   # apps/prismatic_web/lib/prismatic_web/components/labs_components.ex
   defmodule PrismaticWeb.Components.LabsComponents do
     use Phoenix.Component
     
     def lab_session_card(assigns) do
       # Reusable lab session card component
     end
     
     def code_editor(assigns) do
       # Basic code editor wrapper
     end
   end
   ```

2. **Main Labs Dashboard**
   ```elixir
   # apps/prismatic_web/lib/prismatic_web/live/labs/dashboard_live.ex
   defmodule PrismaticWeb.Labs.DashboardLive do
     use PrismaticWeb, :live_view
     
     def mount(_params, _session, socket) do
       # Basic dashboard implementation
     end
   end
   ```

#### Week 4: Integration Testing
1. **Fix Existing System Issues**
   - Ensure Ops UI is fully functional
   - Repair ADR system integration
   - Test automated features

2. **Basic Labs Integration**
   - Test labs context with existing auth
   - Verify database operations
   - Test basic UI components

### Phase 2: Core Lab Environments (Weeks 5-8)
**Goal**: Implement basic versions of each lab type

#### Week 5: Playbook Lab (Basic)
1. **Simple Template Editor**
   ```elixir
   defmodule PrismaticWeb.Labs.PlaybookLive do
     use PrismaticWeb, :live_view
     
     def mount(_params, _session, socket) do
       socket =
         socket
         |> assign(:template, "")
         |> assign(:variables, [])
         |> assign(:results, nil)
       
       {:ok, socket}
     end
     
     def handle_event("template_changed", %{"template" => template}, socket) do
       variables = extract_variables(template)
       {:noreply, assign(socket, template: template, variables: variables)}
     end
   end
   ```

2. **Variable Extraction**
   ```elixir
   defp extract_variables(template) do
     # Simple regex-based variable extraction
     Regex.scan(~r/<%= @(\w+) %>/, template)
     |> Enum.map(fn [_, var] -> var end)
     |> Enum.uniq()
   end
   ```

#### Week 6: Blackboard Inspector (Basic)
1. **Message Stream Viewer**
   ```elixir
   defmodule PrismaticWeb.Labs.BlackboardLive do
     use PrismaticWeb, :live_view
     
     def mount(_params, _session, socket) do
       if connected?(socket) do
         Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")
       end
       
       socket =
         socket
         |> assign(:messages, [])
         |> assign(:filters, %{})
       
       {:ok, socket}
     end
     
     def handle_info({:blackboard_message, message}, socket) do
       messages = [message | socket.assigns.messages] |> Enum.take(100)
       {:noreply, assign(socket, :messages, messages)}
     end
   end
   ```

#### Week 7: Basic Lean4 Integration
1. **Simple Lean4 Interface**
   ```elixir
   defmodule PrismaticWeb.Labs.Lean4Live do
     use PrismaticWeb, :live_view
     
     def handle_event("check_proof", %{"code" => code}, socket) do
       # For now, just echo back - real Lean4 integration comes later
       result = %{
         status: :success,
         message: "Proof checked (mock implementation)",
         diagnostics: []
       }
       
       {:noreply, assign(socket, :result, result)}
     end
   end
   ```

#### Week 8: Basic Smalltalk Interface
1. **Simple Workspace**
   ```elixir
   defmodule PrismaticWeb.Labs.SmalltalkLive do
     use PrismaticWeb, :live_view
     
     def handle_event("evaluate", %{"code" => code}, socket) do
       # Mock evaluation for now
       result = %{
         output: "Mock Smalltalk evaluation result",
         objects: []
       }
       
       {:noreply, assign(socket, :result, result)}
     end
   end
   ```

### Phase 3: Enhanced Features (Weeks 9-12)
**Goal**: Add advanced features and real integrations

#### Week 9: Real Sandbox Implementation
1. **Process Isolation**
   ```elixir
   defmodule PrismaticWeb.Labs.AdvancedSandbox do
     use GenServer
     
     def start_link(config) do
       GenServer.start_link(__MODULE__, config)
     end
     
     def execute(sandbox_pid, code, context) do
       GenServer.call(sandbox_pid, {:execute, code, context})
     end
     
     def init(config) do
       # Set up isolated process with resource limits
       {:ok, %{config: config, active_executions: %{}}}
     end
   end
   ```

2. **Resource Management**
   ```elixir
   defmodule PrismaticWeb.Labs.ResourceManager do
     def check_quota(user_id, lab_type) do
       # Check against database quotas
       case get_user_quota(user_id, lab_type) do
         nil -> get_default_quota(lab_type)
         quota -> quota
       end
     end
   end
   ```

#### Week 10: Real-time Collaboration
1. **Operational Transform**
   ```javascript
   // assets/js/labs/collaboration.js
   class LabsCollaboration {
     constructor(sessionId) {
       this.sessionId = sessionId;
       this.operations = [];
       this.setupWebSocket();
     }
     
     setupWebSocket() {
       this.socket = new Phoenix.Socket("/socket");
       this.channel = this.socket.channel(`labs:${this.sessionId}`);
     }
   }
   ```

#### Week 11: Monaco Editor Integration
1. **Advanced Code Editor**
   ```javascript
   // assets/js/labs/monaco_editor.js
   export const MonacoEditor = {
     mounted() {
       this.initializeEditor();
     },
     
     initializeEditor() {
       const editor = monaco.editor.create(this.el, {
         language: this.el.dataset.language,
         theme: this.el.dataset.theme,
         automaticLayout: true
       });
       
       this.editor = editor;
     }
   };
   ```

#### Week 12: Integration Polish
1. **Fix Remaining Issues**
   - Complete Ops UI implementation
   - Ensure ADR system works
   - Test all automated features

2. **Performance Optimization**
   - Database query optimization
   - Caching implementation
   - Resource usage monitoring

### Phase 4: Production Readiness (Weeks 13-16)
**Goal**: Production deployment and advanced features

#### Week 13: Real External Integrations
1. **Lean4 NIF Implementation**
   ```c
   // c_src/lean4_nif.c
   #include <erl_nif.h>
   #include <lean/lean.h>
   
   static ERL_NIF_TERM check_lean_code(ErlNifEnv* env, int argc, const ERL_NIF_TERM argv[]) {
       // Real Lean4 integration
   }
   ```

2. **Smalltalk Port Integration**
   ```elixir
   defmodule PrismaticWeb.Labs.SmalltalkPort do
     def start_link() do
       Port.open({:spawn, "squeak -headless"}, [:binary, :exit_status])
     end
     
     def evaluate(port, code) do
       Port.command(port, code)
     end
   end
   ```

#### Week 14: Advanced Security
1. **Network Isolation**
   ```elixir
   defmodule PrismaticWeb.Labs.NetworkSandbox do
     def setup_network_isolation(sandbox_config) do
       # Implement network whitelisting
       # Set up proxy for allowed connections
     end
   end
   ```

2. **File System Sandboxing**
   ```elixir
   defmodule PrismaticWeb.Labs.FileSystemSandbox do
     def create_temp_directory(session_id) do
       temp_dir = "/tmp/labs/#{session_id}"
       File.mkdir_p!(temp_dir)
       temp_dir
     end
   end
   ```

#### Week 15: Monitoring and Analytics
1. **Comprehensive Telemetry**
   ```elixir
   defmodule PrismaticWeb.Labs.Telemetry do
     def track_lab_usage(session_id, lab_type, duration) do
       :telemetry.execute(
         [:labs, :session, :completed],
         %{duration: duration},
         %{session_id: session_id, lab_type: lab_type}
       )
     end
   end
   ```

2. **Performance Monitoring**
   ```elixir
   defmodule PrismaticWeb.Labs.PerformanceMonitor do
     def monitor_resource_usage(sandbox_pid) do
       # Monitor CPU, memory, execution time
     end
   end
   ```

#### Week 16: Final Polish and Documentation
1. **Complete Documentation**
2. **User Training Materials**
3. **Performance Optimization**
4. **Security Audit**

## Technical Implementation Details

### Database Migrations

```elixir
# priv/repo/migrations/20251007150000_create_labs_framework_tables.exs
defmodule PrismaticWeb.Repo.Migrations.CreateLabsFrameworkTables do
  use Ecto.Migration

  def change do
    # Labs sessions table
    create table(:labs_sessions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :lab_type, :string, null: false
      add :classification_level, :string, null: false, default: "public"
      add :status, :string, null: false, default: "active"
      add :config, :map, null: false, default: %{}
      add :state, :map, null: false, default: %{}
      add :resource_usage, :map, null: false, default: %{}
      add :started_at, :utc_datetime_usec, null: false, default: fragment("NOW()")
      add :last_activity_at, :utc_datetime_usec, null: false, default: fragment("NOW()")
      add :expires_at, :utc_datetime_usec
      
      timestamps(type: :utc_datetime_usec)
    end

    # Labs executions table
    create table(:labs_executions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :session_id, references(:labs_sessions, type: :binary_id, on_delete: :delete_all), null: false
      add :execution_type, :string, null: false
      add :input_data, :map, null: false
      add :output_data, :map
      add :status, :string, null: false, default: "pending"
      add :error_message, :text
      add :execution_time_ms, :integer
      add :resource_usage, :map
      add :started_at, :utc_datetime_usec, null: false, default: fragment("NOW()")
      add :completed_at, :utc_datetime_usec
      
      timestamps(type: :utc_datetime_usec)
    end

    # Labs quotas table
    create table(:labs_quotas, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id)
      add :role_name, :string
      add :lab_type, :string
      add :max_concurrent_sessions, :integer, null: false, default: 1
      add :max_memory_mb, :integer, null: false, default: 512
      add :max_cpu_percent, :integer, null: false, default: 50
      add :max_execution_time_ms, :integer, null: false, default: 30000
      add :max_daily_executions, :integer, null: false, default: 100
      
      timestamps(type: :utc_datetime_usec)
    end

    # Labs audit table
    create table(:labs_audit, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :session_id, references(:labs_sessions, type: :binary_id)
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :action, :string, null: false
      add :resource_type, :string
      add :resource_id, :binary_id
      add :metadata, :map, null: false, default: %{}
      add :ip_address, :inet
      add :user_agent, :text
      add :classification_level, :string
      
      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # Indexes
    create index(:labs_sessions, [:user_id, :status])
    create index(:labs_sessions, [:lab_type, :status])
    create index(:labs_sessions, [:expires_at])
    
    create index(:labs_executions, [:session_id, :status])
    create index(:labs_executions, [:execution_type, :inserted_at])
    
    create index(:labs_quotas, [:user_id, :lab_type])
    create index(:labs_quotas, [:role_name, :lab_type])
    
    create index(:labs_audit, [:user_id, :inserted_at])
    create index(:labs_audit, [:session_id, :action])

    # Constraints
    create constraint(:labs_sessions, :valid_lab_type,
      check: "lab_type IN ('playbook', 'blackboard', 'lean4', 'smalltalk')"
    )
    
    create constraint(:labs_sessions, :valid_status,
      check: "status IN ('active', 'paused', 'completed', 'expired', 'terminated')"
    )
    
    create constraint(:labs_sessions, :valid_classification,
      check: "classification_level IN ('public', 'internal', 'confidential', 'secret', 'top_secret')"
    )
    
    create constraint(:labs_executions, :valid_status,
      check: "status IN ('pending', 'running', 'completed', 'failed', 'timeout')"
    )
    
    create constraint(:labs_quotas, :quota_target_check,
      check: "(user_id IS NOT NULL AND role_name IS NULL) OR (user_id IS NULL AND role_name IS NOT NULL)"
    )
  end
end
```

### Router Integration

```elixir
# Add to apps/prismatic_web/lib/prismatic_web/router.ex

scope "/", PrismaticWeb do
  pipe_through :authenticated_browser

  # Labs Framework routes
  live "/labs", Labs.DashboardLive, :index
  live "/labs/playbooks", Labs.PlaybookLive, :index
  live "/labs/playbooks/:id", Labs.PlaybookLive, :show
  live "/labs/blackboard", Labs.BlackboardLive, :index
  live "/labs/lean4", Labs.Lean4Live, :index
  live "/labs/smalltalk", Labs.SmalltalkLive, :index
  
  # Labs session management
  live "/labs/sessions", Labs.SessionsLive, :index
  live "/labs/sessions/:id", Labs.SessionLive, :show
end

# API routes for labs
scope "/api/labs", PrismaticWeb.Labs do
  pipe_through :protected_api
  
  post "/sessions", SessionController, :create
  get "/sessions/:id", SessionController, :show
  delete "/sessions/:id", SessionController, :terminate
  
  post "/sessions/:id/execute", ExecutionController, :execute
  get "/sessions/:id/executions", ExecutionController, :list
end
```

## Risk Mitigation

### Technical Risks
1. **Sandbox Escape**: Implement multiple layers of isolation
2. **Resource Exhaustion**: Strict quota enforcement
3. **Performance Issues**: Comprehensive monitoring and optimization
4. **Integration Complexity**: Incremental approach with fallbacks

### Operational Risks
1. **User Adoption**: Extensive documentation and training
2. **Maintenance Overhead**: Automated testing and monitoring
3. **Security Vulnerabilities**: Regular security audits

## Success Criteria

### Phase 1 Success
- [ ] All existing system issues resolved
- [ ] Basic labs infrastructure working
- [ ] Database schema implemented and tested
- [ ] Security foundation established

### Phase 2 Success
- [ ] All four lab types have basic functionality
- [ ] Users can create and manage lab sessions
- [ ] Basic execution and results display working
- [ ] Integration with existing auth system complete

### Phase 3 Success
- [ ] Advanced sandbox implementation working
- [ ] Real-time collaboration functional
- [ ] Monaco editor integration complete
- [ ] Performance meets targets

### Phase 4 Success
- [ ] Production deployment successful
- [ ] Real external integrations working
- [ ] Security audit passed
- [ ] User training completed

## Conclusion

This roadmap provides a practical, incremental approach to implementing the Labs Framework while addressing existing system issues. The phased approach ensures that each stage builds upon stable foundations, reducing risk and ensuring successful delivery.

The key to success will be:
1. **Fix existing issues first** - Don't build on broken foundations
2. **Start simple** - Basic implementations that work are better than complex ones that don't
3. **Iterate quickly** - Get feedback early and often
4. **Test thoroughly** - Each phase must be stable before moving to the next
5. **Document everything** - Ensure knowledge transfer and maintainability

**Next Steps**: Begin Phase 1 implementation with database schema creation and fixing existing system issues.

---

*This implementation roadmap provides a practical path to delivering a robust, secure, and scalable Labs Framework within the Prismatic Platform ecosystem.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
