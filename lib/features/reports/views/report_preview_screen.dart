import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:printing/printing.dart';

import '../../../core/models/qa_models.dart';
import '../../../core/services/testpilot_state_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/tp_buttons.dart';
import '../../../shared/widgets/tp_scaffold.dart';
import '../../test_execution/controllers/test_execution_controller.dart';
import '../services/report_generator.dart';

/// Module F — Markdown & PDF QA Report Preview, Save, and Share screen.
class ReportPreviewScreen extends StatelessWidget {
  const ReportPreviewScreen({super.key, this.sessionOverride});

  final TestSession? sessionOverride;

  @override
  Widget build(BuildContext context) {
    final argSession = Get.arguments is TestSession ? Get.arguments as TestSession : null;
    final stateSession = Get.isRegistered<TestPilotStateService>()
        ? Get.find<TestPilotStateService>()
            .sessionForRun(Get.find<TestPilotStateService>().selectedRunId.value)
        : null;
    final session = sessionOverride ??
        argSession ??
        stateSession ??
        (Get.isRegistered<TestExecutionController>()
            ? Get.find<TestExecutionController>().activeSession
            : null);

    if (session == null) {
      return const TpScaffold(
        showBack: true,
        title: 'QA Report',
        body: Center(child: Text('No test session available.')),
      );
    }

    final markdown = ReportGenerator.generateMarkdown(session);

    return DefaultTabController(
      length: 2,
      child: TpScaffold(
        showBack: true,
        title: 'QA Report',
        subtitle: session.app.appName,
        bottomBar: TpBottomActionBar(
          child: Row(
            children: <Widget>[
              Expanded(
                child: TpSecondaryButton(
                  label: 'Save .md',
                  icon: Icons.save_alt,
                  onPressed: () async {
                    final file =
                        await ReportGenerator.saveMarkdownFile(session);
                    Get.snackbar(
                      'Saved',
                      'Saved as ${ReportGenerator.markdownFileName}',
                      snackPosition: SnackPosition.BOTTOM,
                    );
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TpPrimaryButton(
                  label: 'Share PDF',
                  icon: Icons.ios_share,
                  onPressed: () async {
                    final bytes = await ReportGenerator.generatePdf(session);
                    await Printing.sharePdf(
                      bytes: bytes,
                      filename: 'testpilot-report-${session.id}.pdf',
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        body: Column(
          children: <Widget>[
            const TabBar(
              indicatorColor: AppColors.yellow500,
              labelColor: AppColors.yellow500,
              unselectedLabelColor: AppColors.textSecondary,
              tabs: <Widget>[
                Tab(text: 'Markdown'),
                Tab(text: 'PDF Preview'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: <Widget>[
                  Markdown(
                    data: markdown,
                    padding: const EdgeInsets.all(AppSpacing.margin),
                  ),
                  PdfPreview(
                    build: (_) => ReportGenerator.generatePdf(session),
                    allowPrinting: true,
                    allowSharing: true,
                    canChangePageFormat: false,
                    canChangeOrientation: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
