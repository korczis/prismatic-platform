#!/usr/bin/env bash
# Launch multiple Claude Code instances in tmux for self-development workflow
#
# Usage:
#   ./scripts/dev/launch-multi-claude.sh [num_instances]
#
# Examples:
#   ./scripts/dev/launch-multi-claude.sh           # Launch 4 instances (default)
#   ./scripts/dev/launch-multi-claude.sh 3         # Launch 3 instances
#   ./scripts/dev/launch-multi-claude.sh 7         # Launch 7 instances

set -euo pipefail

# ============================================================================
# Configuration
# ============================================================================

# Default number of Claude instances
DEFAULT_INSTANCES=4

# Session name
SESSION_NAME="claude-dev"

# Project directory
PROJECT_DIR="/Users/korczis/dev/prismatic-platform"

# MCP server URL
MCP_SERVER="http://localhost:4000"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ============================================================================
# Functions
# ============================================================================

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check tmux
    if ! command -v tmux &> /dev/null; then
        log_error "tmux is not installed. Install with: brew install tmux"
        exit 1
    fi

    # Check Claude Code
    if ! command -v claude &> /dev/null; then
        log_error "Claude Code CLI is not installed"
        exit 1
    fi

    # Check if Phoenix server is running
    if ! curl -s -o /dev/null -w "%{http_code}" "${MCP_SERVER}/api/mcp/health" | grep -q "200"; then
        log_warning "Phoenix server not running at ${MCP_SERVER}"
        log_warning "MCP coordination will not be available"
        log_warning "Start server with: mix phx.server"
    else
        log_success "Phoenix server is running with MCP support"
    fi

    log_success "Prerequisites check passed"
}

kill_existing_session() {
    if tmux has-session -t "$SESSION_NAME" 2>/dev/null; then
        log_warning "Existing session '$SESSION_NAME' found. Killing it..."
        tmux kill-session -t "$SESSION_NAME"
        log_success "Existing session killed"
    fi
}

create_tmux_layout() {
    local num_instances=$1

    log_info "Creating tmux session with $num_instances Claude instances..."

    # Create new tmux session (detached)
    tmux new-session -d -s "$SESSION_NAME" -c "$PROJECT_DIR"

    # Configure tmux
    tmux set-option -t "$SESSION_NAME" mouse on
    tmux set-option -t "$SESSION_NAME" status-position top
    tmux set-option -t "$SESSION_NAME" status-style "bg=colour235,fg=colour250"
    tmux set-option -t "$SESSION_NAME" status-left "[Claude Dev #S] "
    tmux set-option -t "$SESSION_NAME" status-right "%H:%M %d-%b-%y"

    # Rename first window
    tmux rename-window -t "$SESSION_NAME:0" "Claude-1 (Coordinator)"

    # Create panes based on number of instances
    case $num_instances in
        2)
            # Vertical split
            tmux split-window -h -t "$SESSION_NAME:0"
            ;;
        3)
            # One pane on left, two stacked on right
            tmux split-window -h -t "$SESSION_NAME:0"
            tmux split-window -v -t "$SESSION_NAME:0.1"
            ;;
        4)
            # 2x2 grid
            tmux split-window -h -t "$SESSION_NAME:0"
            tmux split-window -v -t "$SESSION_NAME:0.0"
            tmux split-window -v -t "$SESSION_NAME:0.2"
            ;;
        5)
            # Top row: 2, Bottom row: 3
            tmux split-window -h -t "$SESSION_NAME:0"
            tmux split-window -v -t "$SESSION_NAME:0.0"
            tmux split-window -v -t "$SESSION_NAME:0.2"
            tmux split-window -h -t "$SESSION_NAME:0.2"
            ;;
        6)
            # 3x2 grid
            tmux split-window -h -t "$SESSION_NAME:0"
            tmux split-window -h -t "$SESSION_NAME:0.0"
            tmux split-window -v -t "$SESSION_NAME:0.0"
            tmux split-window -v -t "$SESSION_NAME:0.2"
            tmux split-window -v -t "$SESSION_NAME:0.4"
            ;;
        7)
            # Top row: 3, Bottom row: 4
            tmux split-window -h -t "$SESSION_NAME:0"
            tmux split-window -h -t "$SESSION_NAME:0.0"
            tmux split-window -v -t "$SESSION_NAME:0.0"
            tmux split-window -v -t "$SESSION_NAME:0.2"
            tmux split-window -v -t "$SESSION_NAME:0.4"
            tmux split-window -h -t "$SESSION_NAME:0.4"
            ;;
        *)
            log_error "Unsupported number of instances: $num_instances"
            log_error "Supported: 2-7 instances"
            exit 1
            ;;
    esac

    log_success "tmux layout created"
}

launch_claude_instances() {
    local num_instances=$1

    log_info "Launching $num_instances Claude Code instances..."

    for i in $(seq 0 $((num_instances - 1))); do
        local pane_id="$SESSION_NAME:0.$i"
        local instance_num=$((i + 1))
        local role="Worker"

        if [ $i -eq 0 ]; then
            role="Coordinator"
        fi

        # Set pane title
        tmux select-pane -t "$pane_id" -T "Claude-$instance_num ($role)"

        # Launch Claude in pane with pre-configured prompt
        tmux send-keys -t "$pane_id" "cd $PROJECT_DIR" C-m

        if [ $i -eq 0 ]; then
            # Coordinator instance
            tmux send-keys -t "$pane_id" "# Claude-$instance_num (Coordinator)" C-m
            tmux send-keys -t "$pane_id" "# Role: Coordinate parallel work via MCP" C-m
            tmux send-keys -t "$pane_id" "# MCP Server: $MCP_SERVER/api/mcp" C-m
            tmux send-keys -t "$pane_id" "claude"
        else
            # Worker instance
            tmux send-keys -t "$pane_id" "# Claude-$instance_num (Worker)" C-m
            tmux send-keys -t "$pane_id" "# Role: Execute assigned tasks" C-m
            tmux send-keys -t "$pane_id" "# Listen for: task_assigned events" C-m
            tmux send-keys -t "$pane_id" "claude"
        fi

        log_success "Launched Claude-$instance_num ($role) in pane $i"
    done

    log_success "All Claude instances launched"
}

create_coordination_instructions() {
    local num_instances=$1

    local instructions_file="$PROJECT_DIR/.claude/tmp/multi-instance-instructions.md"
    mkdir -p "$(dirname "$instructions_file")"

    cat > "$instructions_file" <<EOF
# Multi-Instance Coordination Instructions

**Session**: $SESSION_NAME
**Instances**: $num_instances
**MCP Server**: $MCP_SERVER/api/mcp

## Instance Roles

- **Claude-1 (Coordinator)**: Orchestrates work, assigns tasks, monitors progress
EOF

    for i in $(seq 2 $num_instances); do
        echo "- **Claude-$i (Worker)**: Executes assigned tasks, reports progress" >> "$instructions_file"
    done

    cat >> "$instructions_file" <<EOF

## Quick Start (Coordinator)

1. Verify MCP connection:
   \`\`\`bash
   curl http://localhost:4000/api/mcp/health
   \`\`\`

2. Discover instances:
   \`\`\`bash
   curl http://localhost:4000/api/mcp/describe | jq '.data.instances'
   \`\`\`

3. Create coordination session:
   \`\`\`bash
   curl -X POST http://localhost:4000/api/mcp/jsonrpc \\
     -H "Content-Type: application/json" \\
     -d '{
       "jsonrpc": "2.0",
       "method": "coordination.create_session",
       "params": {
         "pattern": "leader_workers",
         "leader": "claude-1",
         "workers": [$(for i in $(seq 2 $num_instances); do echo -n "\"claude-$i\""; [ $i -lt $num_instances ] && echo -n ", "; done)]
       },
       "id": 1
     }'
   \`\`\`

4. Assign tasks to workers via MCP

## Quick Start (Workers)

1. Listen for task assignments:
   \`\`\`bash
   curl -N -H "Accept: text/event-stream" \\
     http://localhost:4000/api/mcp/events?filter=coordination
   \`\`\`

2. When task received, execute and report completion

## Example Workflows

### Parallel Feature Development

**User → Claude-1**: "Implement OAuth2 authentication with tests"

**Claude-1**: Assigns:
- Claude-1: Core OAuth2 implementation
- Claude-2: Database migrations
- Claude-3: Unit tests
- Claude-4: Integration tests

### Distributed Testing

**User → Claude-1**: "Run full test suite"

**Claude-1**: Partitions:
- Claude-2: apps/prismatic/test
- Claude-3: apps/prismatic_web/test
- Claude-4: apps/prismatic_agents/test

Time: 75% faster than solo execution

## Documentation

- **[Workflow Guide](.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md)**
- **[MCP Usage](.claude/mcp/MCP-USAGE-GUIDE.md)**
- **[MCP Config](config/mcp_coordination.exs)**

## Monitoring

- **MCP Health**: http://localhost:4000/api/mcp/health
- **Instance Discovery**: http://localhost:4000/api/mcp/describe
- **Event Stream**: http://localhost:4000/api/mcp/events

## Tips

1. **Always identify your role**: "I'm Claude-X (Coordinator/Worker)"
2. **Report progress**: Use MCP coordination events
3. **Respect barriers**: Wait for all participants before proceeding
4. **Share artifacts**: Broadcast via mcp:artifacts topic
EOF

    log_success "Created coordination instructions: $instructions_file"
}

show_usage() {
    cat <<EOF
${GREEN}Multi-Claude tmux Session Created Successfully!${NC}

${BLUE}Session Details:${NC}
  Name:      $SESSION_NAME
  Instances: $1
  MCP:       $MCP_SERVER/api/mcp

${BLUE}Attach to Session:${NC}
  tmux attach -t $SESSION_NAME

${BLUE}Detach from Session:${NC}
  Press: Ctrl+b, then d

${BLUE}Navigate Panes:${NC}
  Ctrl+b + arrow keys

${BLUE}Kill Session:${NC}
  tmux kill-session -t $SESSION_NAME

${BLUE}Coordination Quick Start:${NC}
  1. Attach to session: tmux attach -t $SESSION_NAME
  2. In Claude-1: "Check MCP health: curl http://localhost:4000/api/mcp/health"
  3. In Claude-1: "List instances: curl http://localhost:4000/api/mcp/describe"
  4. Start coordinated work via MCP protocol

${BLUE}Documentation:${NC}
  - Workflow:  .claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md
  - MCP Guide: .claude/mcp/MCP-USAGE-GUIDE.md
  - Config:    config/mcp_coordination.exs
  - Session:   .claude/tmp/multi-instance-instructions.md

${GREEN}Ready for parallel development! 🚀${NC}
EOF
}

# ============================================================================
# Main
# ============================================================================

main() {
    local num_instances=${1:-$DEFAULT_INSTANCES}

    # Validate number of instances
    if ! [[ "$num_instances" =~ ^[0-9]+$ ]] || [ "$num_instances" -lt 2 ] || [ "$num_instances" -gt 7 ]; then
        log_error "Invalid number of instances: $num_instances"
        log_error "Supported range: 2-7 instances"
        exit 1
    fi

    echo
    log_info "Launching $num_instances Claude Code instances in tmux"
    echo

    # Execute setup
    check_prerequisites
    kill_existing_session
    create_tmux_layout "$num_instances"
    launch_claude_instances "$num_instances"
    create_coordination_instructions "$num_instances"

    echo
    show_usage "$num_instances"
    echo

    # Auto-attach to session
    read -p "Attach to session now? [Y/n] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]] || [[ -z $REPLY ]]; then
        tmux attach -t "$SESSION_NAME"
    fi
}

# Run main function
main "$@"
