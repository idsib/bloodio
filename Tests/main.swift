import Foundation

testEngine()
try await testClient()
if CommandLine.arguments.contains("--live") { try await testPublicAddons() }
