ExUnit.start()

# Initialize TestRepo ETS table after test modules are compiled
ExUnit.after_suite(fn _ ->
  :ok
end)
