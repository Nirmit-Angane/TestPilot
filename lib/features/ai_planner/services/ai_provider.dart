/// Response returned by an [AIProvider] implementation.
class AIResponse {
  const AIResponse({
    required this.rawText,
    required this.providerName,
    this.isAvailable = true,
    this.unavailableReason,
  });

  final String rawText;
  final String providerName;
  final bool isAvailable;
  final String? unavailableReason;
}

/// Provider-independent interface for generating structured test plans.
abstract class AIProvider {
  Future<AIResponse> generate({
    required String systemPrompt,
    required String userPrompt,
  });
}

/// Default honest adapter used when no on-device LLM runtime is loaded.
///
/// Causes [ScenarioGenerator] to fall back cleanly to [RuleBasedPlanner] and
/// label scenarios as `rule_based`.
class UnavailableOnDeviceAIProvider implements AIProvider {
  const UnavailableOnDeviceAIProvider();

  @override
  Future<AIResponse> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    return const AIResponse(
      rawText: '',
      providerName: 'none',
      isAvailable: false,
    );
  }
}
