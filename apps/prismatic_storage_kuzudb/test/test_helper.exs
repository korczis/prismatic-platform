# Compile test support modules
Code.require_file("support/mock_kuzu_server.ex", __DIR__)

ExUnit.start()
