ExUnit.start()

# Ensure required applications are started for integration tests
Application.ensure_all_started(:prismatic)
Application.ensure_all_started(:prismatic_ir_pvm_web)
