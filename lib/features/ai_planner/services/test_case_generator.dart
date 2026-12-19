import '../../../core/models/qa_models.dart';

/// Expands each [TestScenario] into executable [TestCase] entries.
class TestCaseGenerator {
  const TestCaseGenerator();

  List<TestScenario> populateTestCases(List<TestScenario> scenarios) {
    return scenarios.map((TestScenario sc) {
      if (sc.testCases.isNotEmpty) return sc;
      final cases = sc.steps.asMap().entries.map((MapEntry<int, PlannedStep> e) {
        return TestCase(
          id: '${sc.id}_tc_${e.key + 1}',
          scenarioId: sc.id,
          title: e.value.action,
          expectedResult: e.value.expected,
          status: TestCaseStatus.notExecuted,
        );
      }).toList();
      return sc.copyWith(testCases: cases);
    }).toList();
  }
}
