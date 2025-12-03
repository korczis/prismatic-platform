# Configure test support path
Code.require_file("support/real_backends.ex", __DIR__)
Code.require_file("support/storage_factory.ex", __DIR__)

ExUnit.start()
