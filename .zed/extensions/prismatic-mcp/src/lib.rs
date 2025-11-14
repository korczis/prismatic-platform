//! Prismatic Platform MCP Extension for Zed Editor
//!
//! This extension provides direct integration with the Prismatic Platform's comprehensive
//! Model Context Protocol (MCP) server. Instead of using a proxy layer, it directly
//! communicates with the OpenAPI/Swagger-powered MCP endpoints.
//!
//! ## Architecture
//!
//! ```
//! Zed Agent <-> Rust Extension <-> HTTP Client <-> Prismatic MCP Server
//!     |             |                   |              |
//!   Agent Panel   WebAssembly        Direct HTTP    Phoenix/Elixir
//! ```
//!
//! ## Features
//!
//! - **18 Production Endpoints**: Full access to Prismatic MCP API
//! - **192 Specialized Agents**: Direct agent invocation and coordination
//! - **Real-time Diagnostics**: Compilation, testing, quality gates
//! - **Blackboard Operations**: Multi-instance coordination
//! - **OpenAPI Integration**: Native Swagger/OpenAPI support
//! - **Zero Proxy Overhead**: Direct HTTP communication

use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::HashMap;
use zed_extension_api::{self as zed, ContextServerId, Project, Result};

/// Prismatic MCP Extension implementation
pub struct PrismaticMcpExtension {
    /// Cached configuration
    config: Option<PrismaticConfig>,
    /// Request counter for debugging
    request_count: u64,
}

/// Configuration for Prismatic Platform MCP integration
#[derive(Debug, Clone, Serialize, Deserialize)]
struct PrismaticConfig {
    /// Base URL for MCP API (default: http://localhost:4000/api/mcp)
    api_url: String,
    /// Authentication token (optional)
    auth_token: Option<String>,
    /// Request timeout in seconds (default: 30)
    timeout: u32,
    /// Maximum concurrent requests (default: 4)
    max_concurrent: u32,
    /// Enable debug logging
    debug: bool,
}

impl Default for PrismaticConfig {
    fn default() -> Self {
        Self {
            api_url: "http://localhost:4000/api/mcp".to_string(),
            auth_token: None,
            timeout: 30,
            max_concurrent: 4,
            debug: false,
        }
    }
}

/// MCP Tool execution request
#[derive(Debug, Serialize)]
struct McpToolRequest {
    /// Tool name to execute
    tool: String,
    /// Tool parameters
    params: Value,
    /// Execution options
    #[serde(skip_serializing_if = "Option::is_none")]
    options: Option<McpExecutionOptions>,
}

/// Execution options for MCP tools
#[derive(Debug, Serialize)]
struct McpExecutionOptions {
    /// Dry run mode (don't actually execute)
    #[serde(skip_serializing_if = "Option::is_none")]
    dry_run: Option<bool>,
    /// Execution priority (low, normal, high, urgent)
    #[serde(skip_serializing_if = "Option::is_none")]
    priority: Option<String>,
    /// Maximum execution time in seconds
    #[serde(skip_serializing_if = "Option::is_none")]
    timeout: Option<u32>,
}

/// JSON-RPC 2.0 request for full MCP protocol support
#[derive(Debug, Serialize)]
struct JsonRpcRequest {
    jsonrpc: String,
    id: u64,
    method: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    params: Option<Value>,
}

impl zed::Extension for PrismaticMcpExtension {
    fn new() -> Self {
        Self {
            config: None,
            request_count: 0,
        }
    }

    fn context_server_command(
        &mut self,
        context_server_id: &ContextServerId,
        project: &Project,
    ) -> Result<zed::Command> {
        // Load configuration lazily
        if self.config.is_none() {
            self.config = Some(self.load_configuration(project)?);
        }

        let config = self.config.as_ref().unwrap();
        self.request_count += 1;

        match context_server_id.as_ref() {
            "prismatic-mcp" => {
                // Main MCP server with JSON-RPC support
                self.create_jsonrpc_command(config)
            }
            "prismatic-tools" => {
                // Tools registry endpoint
                self.create_http_command(config, "/tools", "GET", None)
            }
            "prismatic-agents" => {
                // Agents registry endpoint
                self.create_http_command(config, "/agent/list", "GET", None)
            }
            "prismatic-diagnostics" => {
                // System state and diagnostics
                self.create_http_command(config, "/state", "GET", None)
            }
            _ => Err(format!("Unknown context server: {}", context_server_id).into()),
        }
    }

    fn language_server_command(
        &mut self,
        _language_server_id: &zed::LanguageServerId,
        _project: &Project,
    ) -> Result<zed::Command> {
        // Not used for MCP extensions
        Err("Language server not supported by MCP extension".into())
    }
}

impl PrismaticMcpExtension {
    /// Load configuration from Zed settings and environment
    fn load_configuration(&self, project: &Project) -> Result<PrismaticConfig> {
        let mut config = PrismaticConfig::default();

        // Try to load from environment variables first
        if let Ok(api_url) = std::env::var("PRISMATIC_MCP_URL") {
            config.api_url = api_url;
        }

        if let Ok(auth_token) = std::env::var("PRISMATIC_MCP_TOKEN") {
            if !auth_token.is_empty() {
                config.auth_token = Some(auth_token);
            }
        }

        if let Ok(timeout_str) = std::env::var("PRISMATIC_MCP_TIMEOUT") {
            if let Ok(timeout) = timeout_str.parse::<u32>() {
                config.timeout = timeout;
            }
        }

        if let Ok(debug_str) = std::env::var("PRISMATIC_MCP_DEBUG") {
            config.debug = debug_str.to_lowercase() == "true" || debug_str == "1";
        }

        // Validate configuration
        if config.api_url.is_empty() {
            return Err("PRISMATIC_MCP_URL cannot be empty".into());
        }

        if config.timeout == 0 {
            config.timeout = 30; // Default timeout
        }

        if config.debug {
            eprintln!(
                "[PrismaticMCP] Loaded config: api_url={}, timeout={}s, auth={}",
                config.api_url,
                config.timeout,
                config.auth_token.is_some()
            );
        }

        Ok(config)
    }

    /// Create a JSON-RPC command for full MCP protocol support
    fn create_jsonrpc_command(&self, config: &PrismaticConfig) -> Result<zed::Command> {
        let mut args = vec![
            "--fail".to_string(),
            "--silent".to_string(),
            "--show-error".to_string(),
            "--location".to_string(),
            "--max-time".to_string(),
            config.timeout.to_string(),
            "--header".to_string(),
            "Content-Type: application/json".to_string(),
            "--header".to_string(),
            "Accept: application/json".to_string(),
        ];

        // Add authentication if available
        if let Some(ref token) = config.auth_token {
            args.push("--header".to_string());
            args.push(format!("Authorization: Bearer {}", token));
        }

        // Add data from stdin for JSON-RPC requests
        args.push("--data".to_string());
        args.push("@-".to_string());

        // Target URL
        args.push(format!("{}/jsonrpc", config.api_url));

        Ok(zed::Command {
            command: "curl".to_string(),
            args,
            env: self.create_environment_vars(config),
        })
    }

    /// Create an HTTP command for specific endpoints
    fn create_http_command(
        &self,
        config: &PrismaticConfig,
        endpoint: &str,
        method: &str,
        data: Option<&str>,
    ) -> Result<zed::Command> {
        let mut args = vec![
            "--fail".to_string(),
            "--silent".to_string(),
            "--show-error".to_string(),
            "--location".to_string(),
            "--max-time".to_string(),
            config.timeout.to_string(),
            "--header".to_string(),
            "Accept: application/json".to_string(),
        ];

        // HTTP method
        if method != "GET" {
            args.push("--request".to_string());
            args.push(method.to_string());
        }

        // Content-Type for POST/PUT requests
        if method == "POST" || method == "PUT" {
            args.push("--header".to_string());
            args.push("Content-Type: application/json".to_string());
        }

        // Authentication if available
        if let Some(ref token) = config.auth_token {
            args.push("--header".to_string());
            args.push(format!("Authorization: Bearer {}", token));
        }

        // Request data
        if let Some(data) = data {
            args.push("--data".to_string());
            args.push(data.to_string());
        }

        // Target URL
        args.push(format!("{}{}", config.api_url, endpoint));

        Ok(zed::Command {
            command: "curl".to_string(),
            args,
            env: self.create_environment_vars(config),
        })
    }

    /// Create environment variables for the command
    fn create_environment_vars(&self, config: &PrismaticConfig) -> HashMap<String, String> {
        let mut env = HashMap::new();

        env.insert("PRISMATIC_MCP_URL".to_string(), config.api_url.clone());

        if let Some(ref token) = config.auth_token {
            env.insert("PRISMATIC_MCP_TOKEN".to_string(), token.clone());
        }

        env.insert(
            "PRISMATIC_MCP_TIMEOUT".to_string(),
            config.timeout.to_string(),
        );

        if config.debug {
            env.insert("PRISMATIC_MCP_DEBUG".to_string(), "true".to_string());
        }

        // Add request counter for debugging
        env.insert(
            "PRISMATIC_MCP_REQUEST_ID".to_string(),
            self.request_count.to_string(),
        );

        env
    }

    /// Create a tool execution request
    fn create_tool_request(
        &self,
        tool_name: &str,
        params: Value,
        options: Option<McpExecutionOptions>,
    ) -> McpToolRequest {
        McpToolRequest {
            tool: tool_name.to_string(),
            params,
            options,
        }
    }

    /// Create a JSON-RPC request
    fn create_jsonrpc_request(&self, method: &str, params: Option<Value>) -> JsonRpcRequest {
        JsonRpcRequest {
            jsonrpc: "2.0".to_string(),
            id: self.request_count,
            method: method.to_string(),
            params,
        }
    }

    /// Get available MCP tools
    fn get_available_tools(&self) -> Vec<&'static str> {
        vec![
            // Diagnostic tools
            "compile_scan",
            "credo_scan",
            "tests_run",
            "quality_gates",
            // Route management
            "routes_snapshot",
            "routes_coverage",
            "routes_scaffold",
            // Blackboard operations
            "blackboard_put",
            "blackboard_get",
            "blackboard_query",
            // Agent coordination
            "agent_invoke",
            "agent_list",
            "agent_get",
            // Communication
            "chat_post",
            // System information
            "system_describe",
            "system_state",
            "tools_list",
            // Real-time events
            "events_stream",
        ]
    }

    /// Get available MCP resources
    fn get_available_resources(&self) -> Vec<&'static str> {
        vec![
            "blackboard_frames",
            "agent_registry",
            "tools_registry",
            "diagnostic_reports",
            "test_results",
            "route_coverage",
            "quality_metrics",
            "system_state",
            "agent_capabilities",
        ]
    }

    /// Validate tool name
    fn is_valid_tool(&self, tool_name: &str) -> bool {
        self.get_available_tools().contains(&tool_name)
    }

    /// Validate resource name
    fn is_valid_resource(&self, resource_name: &str) -> bool {
        self.get_available_resources().contains(&resource_name)
    }
}

/// Register the extension with Zed
zed::register_extension!(PrismaticMcpExtension);

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_default_config() {
        let config = PrismaticConfig::default();
        assert_eq!(config.api_url, "http://localhost:4000/api/mcp");
        assert!(config.auth_token.is_none());
        assert_eq!(config.timeout, 30);
        assert_eq!(config.max_concurrent, 4);
        assert!(!config.debug);
    }

    #[test]
    fn test_tool_validation() {
        let extension = PrismaticMcpExtension::new();
        assert!(extension.is_valid_tool("compile_scan"));
        assert!(extension.is_valid_tool("agent_invoke"));
        assert!(!extension.is_valid_tool("invalid_tool"));
    }

    #[test]
    fn test_resource_validation() {
        let extension = PrismaticMcpExtension::new();
        assert!(extension.is_valid_resource("blackboard_frames"));
        assert!(extension.is_valid_resource("agent_registry"));
        assert!(!extension.is_valid_resource("invalid_resource"));
    }

    #[test]
    fn test_jsonrpc_request_creation() {
        let extension = PrismaticMcpExtension::new();
        let request = extension.create_jsonrpc_request("tools/list", None);

        assert_eq!(request.jsonrpc, "2.0");
        assert_eq!(request.method, "tools/list");
        assert!(request.params.is_none());
    }

    #[test]
    fn test_tool_request_creation() {
        let extension = PrismaticMcpExtension::new();
        let params = json!({"file": "lib/my_module.ex"});
        let options = Some(McpExecutionOptions {
            dry_run: Some(true),
            priority: Some("normal".to_string()),
            timeout: Some(60),
        });

        let request = extension.create_tool_request("compile_scan", params, options);

        assert_eq!(request.tool, "compile_scan");
        assert!(request.options.is_some());

        let opts = request.options.unwrap();
        assert_eq!(opts.dry_run, Some(true));
        assert_eq!(opts.priority, Some("normal".to_string()));
        assert_eq!(opts.timeout, Some(60));
    }
}
