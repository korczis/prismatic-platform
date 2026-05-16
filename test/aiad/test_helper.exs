# AIAD Test Helper
#
# ARCHER SUPREME Evolution - Test Infrastructure
# This file loads AIAD modules for testing

# Start ExUnit
ExUnit.start()

# Define the AIAD lib path
aiad_lib_path = Path.join([File.cwd!(), ".aiad", "lib"])

# Load AIAD modules in dependency order
modules = [
  "json.ex",
  "parser.ex",
  "extractor.ex",
  "builder.ex",
  "indexer.ex"
]

for mod <- modules do
  path = Path.join(aiad_lib_path, mod)
  if File.exists?(path) do
    Code.require_file(path)
  end
end

# Optionally load additional modules
optional_modules = [
  "loader.ex",
  "bootstrap.ex",
  "doctor.ex",
  "bridge/parser.ex",
  "bridge/merger.ex"
]

for mod <- optional_modules do
  path = Path.join(aiad_lib_path, mod)
  if File.exists?(path) do
    try do
      Code.require_file(path)
    rescue
      _ in [Code.LoadError, CompileError, RuntimeError, SyntaxError] -> :ok
    end
  end
end

IO.puts("AIAD test modules loaded")
