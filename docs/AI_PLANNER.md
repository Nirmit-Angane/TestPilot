# TestPilot — AI Test Planner

Module location: `lib/features/ai_planner/`

## Components
- **`AIProvider`** (`services/ai_provider.dart`): Abstract provider-independent interface (`Future<AIResponse> generate(...)`). Ships with `UnavailableOnDeviceAIProvider` until an on-device runtime is benchmarked.
- **`TestInstructionParser`** (`services/test_instruction_parser.dart`): Extracts flows (`Login`, `Sign up`, `Product search`, `Add to cart`, `Checkout validation`, etc.) and edge-case hints (`invalid`, `empty`, `long text`).
- **`OutputValidator`** (`validators/output_validator.dart`): Validates JSON structure (`objective`, non-empty `scenarios`, `priority`, `steps` with `action` and `expected`).
- **`SafetyGuard`** (`validators/safety_guard.dart`): Independent safety filter blocking real payments, transfers, OTP/CAPTCHA/biometric bypasses, and destructive account actions.
- **`RuleBasedPlanner`** (`services/rule_based_planner.dart`): Deterministic fallback planner when no AI model is loaded or AI JSON fails validation after 1 retry.
- **`ScenarioGenerator` & `TestCaseGenerator`**: Orchestrates AI generation → validation (1 retry) → `SafetyGuard` → `RuleBasedPlanner` fallback, tagging every scenario with `source: 'ai' | 'rule_based'`.
- **`AiTestPlanPreviewScreen`**: Lets the QA tester review, add, or remove scenarios before starting execution.
