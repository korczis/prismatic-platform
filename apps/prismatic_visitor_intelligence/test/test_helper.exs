# Initialize ETS tables for tests
Code.require_file("support/ets_test_helper.ex", __DIR__)
PrismaticVisitorIntelligence.Test.ETSHelper.init_tables()

ExUnit.start(exclude: [:skip, :integration, :slow, :skip_unless_ets])
