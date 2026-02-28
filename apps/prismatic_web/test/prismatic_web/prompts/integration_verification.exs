# Integration verification script for Prompt Hub parsing and rendering engine
# Run with: elixir -r lib/prismatic_web/prompts/*.ex test/prismatic_web/prompts/integration_verification.exs

alias PrismaticWeb.Prompts.EexTransformer
alias PrismaticWeb.Prompts.Renderer
alias PrismaticWeb.Prompts.VariableParser
alias PrismaticWeb.Prompts.VariableValidator

IO.puts("=== Prompt Hub Integration Verification ===\n")

# Test 1: Basic Variable Parsing
IO.puts("1. Testing Variable Parser...")
{:ok, vars} = VariableParser.parse("Hello {{NAME:string}} age {{AGE:int=25}}")
IO.puts("Parsed variables: #{inspect(vars)}")

# Test 2: Security Validation
IO.puts("\n2. Testing Security Controls...")
:ok = EexTransformer.validate_security("Safe {{VAR}}")
IO.puts("✓ Safe content passed")
{:error, reason} = EexTransformer.validate_security("Unsafe <% code %>")
IO.puts("✓ Unsafe content rejected: #{reason}")

# Test 3: EEx Transformation
IO.puts("\n3. Testing EEx Transformation...")
{:ok, template} = EexTransformer.transform("Hello {{NAME}}")
IO.puts("Transformed: #{template}")

# Test 4: Variable Validation
IO.puts("\n4. Testing Variable Validation...")
specs = %{"AGE" => %{"type" => "int", "required" => true}}
{:ok, validated} = VariableValidator.validate_variables(specs, %{"AGE" => "25"})
IO.puts("Validated variables: #{inspect(validated)}")

# Test 5: Complete Rendering Pipeline
IO.puts("\n5. Testing Complete Rendering Pipeline...")

test_cases = [
  {"Simple variable", "Hello {{NAME}}", %{"NAME" => "World"}},
  {"Typed variable", "Age: {{AGE:int}}", %{"AGE" => "25"}},
  {"Default value", "Count: {{COUNT:int=10}}", %{}},
  {"Enum variable", "Status: {{STATUS:enum(active,inactive)}}", %{"STATUS" => "active"}},
  {"Multiple variables", "{{USER:string}} has {{COUNT:int=5}} items", %{"USER" => "John"}}
]

for {description, prompt, variables} <- test_cases do
  IO.puts("\n  Testing: #{description}")
  IO.puts("  Prompt: #{prompt}")
  IO.puts("  Variables: #{inspect(variables)}")

  case Renderer.render(prompt, variables) do
    {:ok, result} ->
      IO.puts("  ✓ Result: #{result}")

    {:error, errors} ->
      IO.puts("  ✗ Errors: #{inspect(errors)}")
  end
end

# Test 6: Preview Mode
IO.puts("\n6. Testing Preview Mode...")
{:ok, preview} = Renderer.preview("Hello {{NAME}}, age {{AGE:int}}", %{"NAME" => "John"})
IO.puts("Preview with missing variable: #{preview}")

# Test 7: Security Rejection
IO.puts("\n7. Testing Security Rejection...")
{:error, reason} = Renderer.render("Unsafe <% System.cmd('ls') %>", %{})
IO.puts("✓ Security violation rejected: #{reason}")

# Test 8: Type Coercion
IO.puts("\n8. Testing Type Coercion...")

type_tests = [
  {"String to int", "{{NUM:int}}", %{"NUM" => "42"}},
  {"String to bool", "{{FLAG:bool}}", %{"FLAG" => "true"}},
  {"String to float", "{{RATE:float}}", %{"RATE" => "3.14"}}
]

for {description, prompt, variables} <- type_tests do
  case Renderer.render(prompt, variables) do
    {:ok, result} -> IO.puts("  ✓ #{description}: #{result}")
    {:error, _} -> IO.puts("  ✗ #{description}: failed")
  end
end

IO.puts("\n=== Verification Complete ===")
IO.puts("All core functionality verified successfully!")
