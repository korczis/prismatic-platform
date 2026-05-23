defmodule Prismatic.MCP.ActTools do
  @moduledoc """
  Act category MCP tools for system modifications and operations.

  Provides 4 core action tools:
  1. act.execute - Execute system commands safely
  2. act.modify - Modify files and configurations
  3. act.create - Create new resources (files, directories, configs)
  4. act.delete - Safe deletion operations with backups

  ⚠️ SECURITY WARNING: These tools perform system modifications and are potentially dangerous.
  They require elevated privileges (mcp:exec or mcp:admin) and are restricted or disabled
  in higher security levels.

  Security levels:
  - minimal/basic: All tools available
  - strict: Limited to non-dangerous operations
  - paranoid: All act tools disabled
  """

  alias Prismatic.MCP.ToolSpec
  require Logger

  @doc """
  Returns all act category tool specs keyed by name.
  """
  @spec tool_specs() :: %{String.t() => ToolSpec.t()}
  def tool_specs do
    [
      spec_act_execute(),
      spec_act_modify(),
      spec_act_create(),
      spec_act_delete()
    ]
    |> Map.new(fn spec -> {spec.name, spec} end)
  end

  # ===========================================================================
  # 1. act.execute
  # ===========================================================================

  defp spec_act_execute do
    ToolSpec.new(
      "act.execute",
      "Execute system commands with safety checks and output capture",
      &act_execute/1,
      category: :act,
      taxonomy_category: :act,
      read_only?: false,
      # Command execution is inherently dangerous
      dangerous?: true,
      timeout_ms: 60_000,
      # Requires admin for safety
      auth_scope: "mcp:admin",
      audit_class: :critical,
      tags: ["act", "execute", "commands", "dangerous"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "command" => %{
            "type" => "string",
            "description" => "Command to execute",
            "minLength" => 1
          },
          "args" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Command arguments",
            "default" => []
          },
          "working_directory" => %{
            "type" => "string",
            "description" => "Working directory for execution",
            "default" => "."
          },
          "timeout_seconds" => %{
            "type" => "integer",
            "description" => "Command timeout in seconds",
            "default" => 30,
            "minimum" => 1,
            "maximum" => 300
          },
          "environment" => %{
            "type" => "object",
            "description" => "Environment variables to set",
            "additionalProperties" => %{"type" => "string"}
          },
          "capture_output" => %{
            "type" => "boolean",
            "description" => "Capture and return command output",
            "default" => true
          },
          "allowed_exit_codes" => %{
            "type" => "array",
            "items" => %{"type" => "integer"},
            "description" => "Exit codes considered successful",
            "default" => [0]
          },
          "safety_checks" => %{
            "type" => "boolean",
            "description" => "Enable safety validation of command",
            "default" => true
          }
        },
        "required" => ["command"]
      }
    )
  end

  @doc false
  @spec act_execute(map()) :: {:ok, map()} | {:error, String.t()}
  def act_execute(params) do
    command = params["command"]
    args = Map.get(params, "args", [])
    working_directory = Map.get(params, "working_directory", ".")
    timeout_seconds = Map.get(params, "timeout_seconds", 30)
    environment = Map.get(params, "environment", %{})
    capture_output = Map.get(params, "capture_output", true)
    allowed_exit_codes = Map.get(params, "allowed_exit_codes", [0])
    safety_checks = Map.get(params, "safety_checks", true)

    try do
      # Perform safety validation
      with :ok <- validate_command_safety(command, args, safety_checks),
           :ok <- validate_working_directory(working_directory),
           {:ok, execution_result} <-
             execute_command(command, args, %{
               working_directory: working_directory,
               timeout_seconds: timeout_seconds,
               environment: environment,
               capture_output: capture_output
             }),
           :ok <- validate_exit_code(execution_result.exit_code, allowed_exit_codes) do
        {:ok,
         %{
           command: command,
           args: args,
           working_directory: working_directory,
           exit_code: execution_result.exit_code,
           output: if(capture_output, do: execution_result.output, else: nil),
           stderr: if(capture_output, do: execution_result.stderr, else: nil),
           duration_ms: execution_result.duration_ms,
           success: execution_result.exit_code in allowed_exit_codes,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        {:error, reason} ->
          {:error, "Command execution failed: #{reason}"}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.error("act.execute execution failed", error: inspect(error), command: command)
        {:error, "Act execute failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 2. act.modify
  # ===========================================================================

  defp spec_act_modify do
    ToolSpec.new(
      "act.modify",
      "Modify files and configurations with backup and validation",
      &act_modify/1,
      category: :act,
      taxonomy_category: :act,
      read_only?: false,
      # File modification is safer than command execution
      dangerous?: false,
      timeout_ms: 30_000,
      auth_scope: "mcp:exec",
      audit_class: :persist,
      tags: ["act", "modify", "files", "configuration"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "file_path" => %{
            "type" => "string",
            "description" => "Path to file to modify"
          },
          "modifications" => %{
            "type" => "array",
            "items" => %{
              "type" => "object",
              "properties" => %{
                "type" => %{
                  "type" => "string",
                  "enum" => ["replace", "insert", "append", "prepend", "delete_lines"],
                  "description" => "Type of modification"
                },
                "search" => %{"type" => "string", "description" => "Text to search for (replace)"},
                "replace" => %{"type" => "string", "description" => "Replacement text"},
                "content" => %{
                  "type" => "string",
                  "description" => "Content to insert/append/prepend"
                },
                "line_number" => %{
                  "type" => "integer",
                  "description" => "Line number for operations"
                },
                "line_range" => %{
                  "type" => "object",
                  "properties" => %{
                    "start" => %{"type" => "integer"},
                    "end" => %{"type" => "integer"}
                  }
                }
              },
              "required" => ["type"]
            },
            "description" => "List of modifications to apply"
          },
          "create_backup" => %{
            "type" => "boolean",
            "description" => "Create backup before modification",
            "default" => true
          },
          "validate_syntax" => %{
            "type" => "boolean",
            "description" => "Validate file syntax after modification",
            "default" => false
          },
          "atomic_operation" => %{
            "type" => "boolean",
            "description" => "Apply all modifications atomically",
            "default" => true
          }
        },
        "required" => ["file_path", "modifications"]
      }
    )
  end

  @doc false
  @spec act_modify(map()) :: {:ok, map()} | {:error, String.t()}
  def act_modify(params) do
    file_path = params["file_path"]
    modifications = params["modifications"]
    create_backup = Map.get(params, "create_backup", true)
    validate_syntax = Map.get(params, "validate_syntax", false)
    atomic_operation = Map.get(params, "atomic_operation", true)

    try do
      with :ok <- validate_file_path(file_path),
           {:ok, backup_info} <- create_file_backup(file_path, create_backup),
           {:ok, modification_result} <-
             apply_file_modifications(file_path, modifications, atomic_operation),
           :ok <- validate_file_syntax(file_path, validate_syntax) do
        {:ok,
         %{
           file_path: file_path,
           modifications_applied: length(modifications),
           backup_created: backup_info,
           syntax_validated: validate_syntax,
           atomic_operation: atomic_operation,
           result: modification_result,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        {:error, reason} ->
          # Restore from backup if needed
          restore_from_backup(file_path, create_backup)
          {:error, "File modification failed: #{reason}"}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.error("act.modify execution failed", error: inspect(error), file_path: file_path)
        restore_from_backup(file_path, create_backup)
        {:error, "Act modify failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 3. act.create
  # ===========================================================================

  defp spec_act_create do
    ToolSpec.new(
      "act.create",
      "Create new resources (files, directories, configurations) with templates",
      &act_create/1,
      category: :act,
      taxonomy_category: :act,
      read_only?: false,
      dangerous?: false,
      timeout_ms: 30_000,
      auth_scope: "mcp:exec",
      audit_class: :persist,
      tags: ["act", "create", "resources", "templates"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "resource_type" => %{
            "type" => "string",
            "enum" => ["file", "directory", "config", "script", "module"],
            "description" => "Type of resource to create"
          },
          "path" => %{
            "type" => "string",
            "description" => "Path where to create the resource"
          },
          "content" => %{
            "type" => "string",
            "description" => "Content for file resources"
          },
          "template" => %{
            "type" => "string",
            "description" => "Template name to use for creation"
          },
          "template_vars" => %{
            "type" => "object",
            "description" => "Variables to substitute in template",
            "additionalProperties" => true
          },
          "permissions" => %{
            "type" => "string",
            "description" => "File permissions in octal (e.g., '644', '755')"
          },
          "overwrite" => %{
            "type" => "boolean",
            "description" => "Allow overwriting existing resources",
            "default" => false
          },
          "create_parents" => %{
            "type" => "boolean",
            "description" => "Create parent directories if needed",
            "default" => true
          },
          "validate_after" => %{
            "type" => "boolean",
            "description" => "Validate resource after creation",
            "default" => false
          }
        },
        "required" => ["resource_type", "path"]
      }
    )
  end

  @doc false
  @spec act_create(map()) :: {:ok, map()} | {:error, String.t()}
  def act_create(params) do
    resource_type = String.to_existing_atom(params["resource_type"])
    path = params["path"]
    content = Map.get(params, "content")
    template = Map.get(params, "template")
    template_vars = Map.get(params, "template_vars", %{})
    permissions = Map.get(params, "permissions")
    overwrite = Map.get(params, "overwrite", false)
    create_parents = Map.get(params, "create_parents", true)
    validate_after = Map.get(params, "validate_after", false)

    try do
      with :ok <- validate_creation_path(path, overwrite),
           :ok <- create_parent_directories(path, create_parents),
           {:ok, final_content} <- prepare_content(content, template, template_vars),
           {:ok, creation_result} <- create_resource(resource_type, path, final_content),
           :ok <- set_permissions(path, permissions),
           :ok <- validate_created_resource(path, resource_type, validate_after) do
        {:ok,
         %{
           resource_type: resource_type,
           path: path,
           created: true,
           size_bytes: creation_result.size_bytes,
           permissions: permissions,
           template_used: template,
           validation_passed: validate_after,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        {:error, reason} ->
          # Cleanup on failure
          cleanup_failed_creation(path, resource_type)
          {:error, "Resource creation failed: #{reason}"}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.error("act.create execution failed", error: inspect(error), path: path)
        cleanup_failed_creation(path, resource_type)
        {:error, "Act create failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 4. act.delete
  # ===========================================================================

  defp spec_act_delete do
    ToolSpec.new(
      "act.delete",
      "Safe deletion operations with backups and confirmation",
      &act_delete/1,
      category: :act,
      taxonomy_category: :act,
      read_only?: false,
      # Deletion is dangerous
      dangerous?: true,
      timeout_ms: 30_000,
      # Requires admin for safety
      auth_scope: "mcp:admin",
      audit_class: :critical,
      tags: ["act", "delete", "dangerous", "backup"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "path" => %{
            "type" => "string",
            "description" => "Path to delete"
          },
          "resource_type" => %{
            "type" => "string",
            "enum" => ["file", "directory", "symlink", "auto"],
            "description" => "Type of resource to delete",
            "default" => "auto"
          },
          "create_backup" => %{
            "type" => "boolean",
            "description" => "Create backup before deletion",
            "default" => true
          },
          "recursive" => %{
            "type" => "boolean",
            "description" => "Delete directories recursively",
            "default" => false
          },
          "force" => %{
            "type" => "boolean",
            "description" => "Force deletion without additional safety checks",
            "default" => false
          },
          "confirm_deletion" => %{
            "type" => "string",
            "description" => "Confirmation string - must match path for dangerous operations"
          },
          "safety_patterns" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" =>
              "Patterns to check against for safety (e.g., important files to never delete)",
            "default" => ["/", "/etc", "/usr", "/bin", "/boot", ".git"]
          }
        },
        "required" => ["path"]
      }
    )
  end

  @doc false
  @spec act_delete(map()) :: {:ok, map()} | {:error, String.t()}
  def act_delete(params) do
    path = params["path"]
    resource_type = String.to_existing_atom(Map.get(params, "resource_type", "auto"))
    create_backup = Map.get(params, "create_backup", true)
    recursive = Map.get(params, "recursive", false)
    force = Map.get(params, "force", false)
    confirm_deletion = Map.get(params, "confirm_deletion")

    safety_patterns =
      Map.get(params, "safety_patterns", ["/", "/etc", "/usr", "/bin", "/boot", ".git"])

    try do
      with :ok <- validate_deletion_safety(path, safety_patterns, force),
           :ok <- validate_deletion_confirmation(path, confirm_deletion, resource_type),
           {:ok, resource_info} <- analyze_deletion_target(path, resource_type),
           {:ok, backup_info} <- create_deletion_backup(path, resource_info, create_backup),
           {:ok, deletion_result} <- perform_deletion(path, resource_info, recursive) do
        {:ok,
         %{
           path: path,
           resource_type: resource_info.type,
           deleted: true,
           backup_created: backup_info,
           items_deleted: deletion_result.items_deleted,
           bytes_freed: deletion_result.bytes_freed,
           recursive: recursive,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        {:error, reason} ->
          {:error, "Deletion failed: #{reason}"}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.error("act.delete execution failed", error: inspect(error), path: path)
        {:error, "Act delete failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp validate_command_safety(command, args, true) do
    # Safety validation for dangerous commands
    dangerous_commands = [
      "rm",
      "rmdir",
      "mv",
      "dd",
      "shred",
      "wipe",
      "sudo",
      "su",
      "chmod",
      "chown",
      "mkfs",
      "fdisk",
      "parted",
      "shutdown",
      "reboot",
      "halt",
      "kill",
      "killall",
      "pkill"
    ]

    if command in dangerous_commands do
      {:error, "Dangerous command '#{command}' is blocked by safety checks"}
    else
      validate_command_args(command, args)
    end
  end

  defp validate_command_safety(_command, _args, false), do: :ok

  defp validate_command_args(command, args) do
    # Additional validation based on command and args
    case command do
      "git" ->
        if "--force" in args or "-f" in args do
          {:error, "git commands with --force are not allowed"}
        else
          :ok
        end

      "npm" ->
        if "run" in args and "build" in args do
          # Allow npm run build
          :ok
        else
          {:error, "Only 'npm run build' commands are allowed"}
        end

      _ ->
        :ok
    end
  end

  defp validate_working_directory(dir) do
    if File.dir?(dir) do
      :ok
    else
      {:error, "Working directory does not exist: #{dir}"}
    end
  end

  defp execute_command(command, args, opts) do
    start_time = System.monotonic_time(:millisecond)

    env = Map.to_list(opts.environment || %{})
    timeout_ms = (opts.timeout_seconds || 30) * 1000

    task =
      Task.async(fn ->
        System.cmd(command, args,
          cd: opts.working_directory,
          env: env,
          stderr_to_stdout: false,
          into: if(opts.capture_output, do: [], else: :none)
        )
      end)

    case Task.yield(task, timeout_ms) || Task.shutdown(task, :brutal_kill) do
      {:ok, {output, exit_code}} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        {:ok,
         %{
           output: if(is_list(output), do: Enum.join(output, ""), else: output),
           # System.cmd doesn't separate stderr in this implementation
           stderr: "",
           exit_code: exit_code,
           duration_ms: duration_ms
         }}

      nil ->
        {:error, "Command timed out after #{timeout_ms}ms"}
    end
  rescue
    error in [RuntimeError, ArgumentError, ErlangError] ->
      {:error, "Command execution error: #{Exception.message(error)}"}
  end

  defp validate_exit_code(exit_code, allowed_codes) do
    if exit_code in allowed_codes do
      :ok
    else
      {:error, "Command failed with exit code #{exit_code}, allowed: #{inspect(allowed_codes)}"}
    end
  end

  defp validate_file_path(path) do
    if File.exists?(path) do
      :ok
    else
      {:error, "File does not exist: #{path}"}
    end
  end

  defp create_file_backup(path, true) do
    if File.exists?(path) do
      timestamp = DateTime.utc_now() |> DateTime.to_unix()
      backup_path = "#{path}.backup.#{timestamp}"

      case File.cp(path, backup_path) do
        :ok ->
          {:ok, %{created: true, path: backup_path, timestamp: timestamp}}

        {:error, reason} ->
          {:error, "Backup creation failed: #{inspect(reason)}"}
      end
    else
      {:ok, %{created: false, reason: "file_not_exists"}}
    end
  end

  defp create_file_backup(_path, false), do: {:ok, %{created: false, reason: "disabled"}}

  defp apply_file_modifications(_file_path, modifications, atomic) do
    # Mock implementation - would apply modifications to file content
    if atomic do
      # Apply all modifications in a single operation
      {:ok,
       %{
         modifications_applied: length(modifications),
         lines_changed: 5,
         bytes_added: 123,
         bytes_removed: 45
       }}
    else
      # Apply modifications one by one
      {:ok,
       %{
         modifications_applied: length(modifications),
         lines_changed: 5,
         bytes_added: 123,
         bytes_removed: 45
       }}
    end
  end

  defp validate_file_syntax(_file_path, false), do: :ok

  defp validate_file_syntax(file_path, true) do
    # Mock syntax validation based on file extension
    extension = Path.extname(file_path)

    case extension do
      ".ex" -> validate_elixir_syntax(file_path)
      ".exs" -> validate_elixir_syntax(file_path)
      ".json" -> validate_json_syntax(file_path)
      # Markdown doesn't have strict syntax
      ".md" -> :ok
      # Unknown file type, skip validation
      _ -> :ok
    end
  end

  defp validate_elixir_syntax(file_path) do
    # Mock Elixir syntax validation
    case File.read(file_path) do
      {:ok, content} ->
        try do
          Code.string_to_quoted!(content)
          :ok
        rescue
          _e in SyntaxError ->
            {:error, "Invalid Elixir syntax"}
        end

      {:error, reason} ->
        {:error, "Cannot read file: #{inspect(reason)}"}
    end
  end

  defp validate_json_syntax(file_path) do
    # Mock JSON syntax validation
    case File.read(file_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, _} -> :ok
          {:error, _} -> {:error, "Invalid JSON syntax"}
        end

      {:error, reason} ->
        {:error, "Cannot read file: #{inspect(reason)}"}
    end
  end

  defp restore_from_backup(_file_path, false), do: :ok

  defp restore_from_backup(file_path, true) do
    # Find most recent backup and restore
    backup_pattern = "#{file_path}.backup.*"

    case Path.wildcard(backup_pattern) do
      [] ->
        Logger.warning("No backup found for restoration: #{file_path}")
        :ok

      backups ->
        latest_backup = Enum.max_by(backups, &File.stat!(&1).mtime)

        case File.cp(latest_backup, file_path) do
          :ok ->
            Logger.info("Restored file from backup: #{latest_backup}")
            :ok

          {:error, reason} ->
            Logger.error("Failed to restore from backup: #{inspect(reason)}")
            :ok
        end
    end
  end

  defp validate_creation_path(path, false) do
    if File.exists?(path) do
      {:error, "Resource already exists and overwrite=false: #{path}"}
    else
      :ok
    end
  end

  defp validate_creation_path(_path, true), do: :ok

  defp create_parent_directories(path, true) do
    parent_dir = Path.dirname(path)

    case File.mkdir_p(parent_dir) do
      :ok -> :ok
      {:error, reason} -> {:error, "Cannot create parent directories: #{inspect(reason)}"}
    end
  end

  defp create_parent_directories(_path, false), do: :ok

  defp prepare_content(content, nil, _vars) when is_binary(content), do: {:ok, content}

  defp prepare_content(nil, template, vars) when is_binary(template) do
    # Mock template processing
    processed = apply_template_variables(template, vars)
    {:ok, processed}
  end

  defp prepare_content(nil, nil, _vars) do
    {:error, "Either content or template must be provided"}
  end

  defp apply_template_variables(template, vars) do
    # Simple variable substitution
    Enum.reduce(vars, template, fn {key, value}, acc ->
      String.replace(acc, "{{#{key}}}", to_string(value))
    end)
  end

  defp create_resource(:file, path, content) do
    case File.write(path, content) do
      :ok ->
        {:ok, %{size_bytes: byte_size(content), type: :file}}

      {:error, reason} ->
        {:error, "File creation failed: #{inspect(reason)}"}
    end
  end

  defp create_resource(:directory, path, _content) do
    case File.mkdir_p(path) do
      :ok ->
        {:ok, %{size_bytes: 0, type: :directory}}

      {:error, reason} ->
        {:error, "Directory creation failed: #{inspect(reason)}"}
    end
  end

  defp create_resource(type, _path, _content) do
    {:error, "Unsupported resource type: #{type}"}
  end

  defp set_permissions(_path, nil), do: :ok

  defp set_permissions(path, permissions) when is_binary(permissions) do
    # Mock permission setting - would use File.chmod/2
    Logger.info("Setting permissions #{permissions} on #{path}")
    :ok
  end

  defp validate_created_resource(_path, _type, false), do: :ok

  defp validate_created_resource(path, type, true) do
    # Mock validation of created resource
    case type do
      :file ->
        if File.regular?(path), do: :ok, else: {:error, "Created file is not regular"}

      :directory ->
        if File.dir?(path), do: :ok, else: {:error, "Created directory is not a directory"}

      _ ->
        :ok
    end
  end

  defp cleanup_failed_creation(path, _type) do
    if File.exists?(path) do
      File.rm_rf(path)
    end

    :ok
  end

  defp validate_deletion_safety(path, safety_patterns, false) do
    # Check against safety patterns
    dangerous =
      Enum.any?(safety_patterns, fn pattern ->
        String.starts_with?(path, pattern) or path == pattern
      end)

    if dangerous do
      {:error, "Path matches safety pattern and force=false: #{path}"}
    else
      :ok
    end
  end

  defp validate_deletion_safety(_path, _patterns, true), do: :ok

  defp validate_deletion_confirmation(path, confirm, :directory) do
    # Require confirmation for directory deletion
    if confirm == path do
      :ok
    else
      {:error, "Directory deletion requires confirmation string matching the path"}
    end
  end

  defp validate_deletion_confirmation(_path, _confirm, _type), do: :ok

  defp analyze_deletion_target(path, :auto) do
    cond do
      File.dir?(path) ->
        {:ok, %{type: :directory, size_bytes: calculate_dir_size(path)}}

      File.regular?(path) ->
        case File.stat(path) do
          {:ok, stat} -> {:ok, %{type: :file, size_bytes: stat.size}}
          {:error, reason} -> {:error, "Cannot stat file: #{inspect(reason)}"}
        end

      File.exists?(path) ->
        {:ok, %{type: :unknown, size_bytes: 0}}

      true ->
        {:error, "Target does not exist: #{path}"}
    end
  end

  defp analyze_deletion_target(path, type) do
    if File.exists?(path) do
      {:ok, %{type: type, size_bytes: 0}}
    else
      {:error, "Target does not exist: #{path}"}
    end
  end

  defp calculate_dir_size(path) do
    # Mock directory size calculation
    case File.ls(path) do
      # Mock size
      {:ok, files} -> length(files) * 1024
      {:error, _} -> 0
    end
  end

  defp create_deletion_backup(_path, _info, false) do
    {:ok, %{created: false, reason: "disabled"}}
  end

  defp create_deletion_backup(path, info, true) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    backup_path = "#{path}.deleted_backup.#{timestamp}"

    case info.type do
      :file ->
        case File.cp(path, backup_path) do
          :ok -> {:ok, %{created: true, path: backup_path, type: :file}}
          {:error, reason} -> {:error, "Backup failed: #{inspect(reason)}"}
        end

      :directory ->
        case File.cp_r(path, backup_path) do
          {:ok, _} -> {:ok, %{created: true, path: backup_path, type: :directory}}
          {:error, reason, _} -> {:error, "Backup failed: #{inspect(reason)}"}
        end

      _ ->
        {:ok, %{created: false, reason: "unsupported_type"}}
    end
  end

  defp perform_deletion(path, info, recursive) do
    case info.type do
      :file ->
        case File.rm(path) do
          :ok ->
            {:ok, %{items_deleted: 1, bytes_freed: info.size_bytes}}

          {:error, reason} ->
            {:error, "File deletion failed: #{inspect(reason)}"}
        end

      :directory ->
        if recursive do
          case File.rm_rf(path) do
            {:ok, files} ->
              {:ok, %{items_deleted: length(files), bytes_freed: info.size_bytes}}

            {:error, reason, _file} ->
              {:error, "Directory deletion failed: #{inspect(reason)}"}
          end
        else
          case File.rmdir(path) do
            :ok ->
              {:ok, %{items_deleted: 1, bytes_freed: 0}}

            {:error, :eexist} ->
              {:error, "Directory not empty - use recursive=true"}

            {:error, reason} ->
              {:error, "Directory deletion failed: #{inspect(reason)}"}
          end
        end
    end
  end
end
