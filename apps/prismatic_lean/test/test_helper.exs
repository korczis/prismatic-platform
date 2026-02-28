ExUnit.start()

# Skip external tests if Lean executable is not available
unless System.find_executable("lean") do
  ExUnit.configure(exclude: [:external])
end
