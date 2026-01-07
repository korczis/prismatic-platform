#!/usr/bin/env elixir

# Script to fix OpenAPI schema references in all controllers
# This ensures Swagger UI can properly render the API documentation

defmodule OpenApiRefFixer do
  @doc """
  Fix all operation definitions in a controller file to use proper schema references
  """
  def fix_controller(file_path) do
    content = File.read!(file_path)

    # Pattern to match operation definitions with schema modules
    # This regex finds patterns like: "application/json", ModuleName}
    pattern = ~r/("application\/json",)\s+([A-Z][A-Za-z0-9_]*)\}/

    fixed_content =
      Regex.replace(pattern, content, fn full_match, json_part, module_name ->
        # Convert module name to proper reference
        # Map common module names to their schema names
        schema_name =
          case module_name do
            "RegisterRequest" -> "RegisterRequest"
            "RegisterResponse" -> "RegisterResponse"
            "LoginRequest" -> "LoginRequest"
            "LoginResponse" -> "LoginResponse"
            "RefreshRequest" -> "RefreshRequest"
            "RefreshResponse" -> "RefreshResponse"
            "ForgotPasswordRequest" -> "ForgotPasswordRequest"
            "ResetPasswordRequest" -> "ResetPasswordRequest"
            "MessageResponse" -> "MessageResponse"
            "LogoutRequest" -> "LogoutRequest"
            "LogoutResponse" -> "LogoutResponse"
            "ErrorResponse" -> "AuthErrorResponse"
            "AccountLockedResponse" -> "AccountLockedResponse"
            _ -> module_name
          end

        # Return the fixed reference
        ~s(#{json_part}\n                   %OpenApiSpex.Reference{"$ref": "#/components/schemas/#{schema_name}"}})
      end)

    # Special handling for responses array syntax
    fixed_content =
      Regex.replace(
        ~r/(\w+:)\s+\{"([^"]+)",\s+"application\/json",\s+([A-Z][A-Za-z0-9_]*)\}/,
        fixed_content,
        fn full_match, status, desc, module_name ->
          schema_name =
            case module_name do
              "ErrorResponse" -> "AuthErrorResponse"
              other -> other
            end

          ~s(#{status} {"#{desc}", "application/json",
              %OpenApiSpex.Reference{"$ref": "#/components/schemas/#{schema_name}"}})
        end
      )

    {file_path, fixed_content}
  end

  def write_fixes(fixes) do
    Enum.each(fixes, fn {file_path, content} ->
      IO.puts("Fixing #{file_path}...")
      File.write!(file_path, content)
    end)
  end
end

# Controllers to fix
controllers = [
  "/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/api/v1/auth_controller.ex",
  "/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/api/v1/user_controller.ex",
  "/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/api/v1/billing_controller.ex",
  "/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/api/v1/analysis_controller.ex"
]

IO.puts("Fixing OpenAPI schema references in controllers...")
IO.puts("")

fixes = Enum.map(controllers, &OpenApiRefFixer.fix_controller/1)
OpenApiRefFixer.write_fixes(fixes)

IO.puts("")
IO.puts("✅ Fixed #{length(fixes)} controller files")
IO.puts("")
IO.puts("Next steps:")
IO.puts("1. Run: mix compile")
IO.puts("2. Restart server: mix phx.server")
IO.puts("3. Visit: http://localhost:4000/api/swaggerui")
IO.puts("4. Verify Execute buttons are visible")
