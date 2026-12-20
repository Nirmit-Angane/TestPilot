# TestPilot — Report Generation

Module location: `lib/features/reports/`

## Capabilities
- **`ReportGenerator.generateMarkdown(TestSession)`**: Produces a 19-section structured Markdown report and saves it via `saveMarkdownFile(session)` as `testpilot-report.md` in the app documents directory.
- **`ReportGenerator.generatePdf(TestSession)`**: Uses `package:pdf` and `package:printing` to build a multi-page branded A4 PDF with summary table, bug cards, embedded local screenshots (when present), reproduction steps, and session/page footers.
- **`ReportPreviewScreen`**: Renders live Markdown (`flutter_markdown`) and PDF (`PdfPreview`) tabs with Save `.md` and Share PDF buttons.
- **Verification Accuracy:** Strictly distinguishes `Confirmed failure`, `Suspected issue`, `AI observation requiring manual verification`, `Test not executed`, and `Test skipped` from recorded session data.
