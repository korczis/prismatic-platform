ExUnit.start()

# Configure Mox for testing
Mox.defmock(PrismaticPerimeter.MockAttackSurface, for: PrismaticPerimeter.AttackSurface.MonitorBehaviour)
Mox.defmock(PrismaticPerimeter.MockThreatIntel, for: PrismaticPerimeter.ThreatIntelligence.AggregatorBehaviour)
