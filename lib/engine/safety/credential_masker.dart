/// Masks test passwords and sensitive tokens before persisting steps,
/// bug descriptions, or exported QA reports.
class CredentialMasker {
  const CredentialMasker({this.secrets = const <String>[]});

  final List<String> secrets;

  static final RegExp _apiKeyPattern = RegExp(r'\b(gsk_|ghp_|sk-)[A-Za-z0-9_-]{12,}\b');

  String mask(String input) {
    if (input.isEmpty) return input;
    var masked = input.replaceAll(_apiKeyPattern, '[REDACTED_KEY]');
    for (final secret in secrets) {
      if (secret.length >= 3) {
        masked = masked.replaceAll(secret, '••••••');
      }
    }
    return masked;
  }

  List<String> maskAll(List<String> items) =>
      items.map(mask).toList(growable: false);
}
