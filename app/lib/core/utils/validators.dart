/// Pragmatic email shape: `local@domain.tld`. Not RFC-pedantic — it rejects the
/// obvious junk the old `!v.contains('@')` check let through (bare `@`, missing
/// TLD, embedded whitespace) without trying to validate every legal RFC address.
///
/// - local part: 1+ chars excluding whitespace/`@`
/// - domain label(s): alphanumerics + hyphens, dot-separated
/// - TLD: 2+ letters
final RegExp _emailPattern = RegExp(
  r'^[^\s@]+@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?'
  r'(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)*'
  r'\.[A-Za-z]{2,}$',
);

/// Returns true when [value] looks like a usable email address. Surrounding
/// whitespace is trimmed first (matching how the forms submit `.trim()`ed text).
bool isValidEmail(String value) => _emailPattern.hasMatch(value.trim());

/// A [FormFieldValidator] for email fields: returns null when valid, otherwise
/// a short error message. Reused by the login and register screens so the rule
/// stays in one place.
String? emailValidator(String? value) {
  if (value == null || !isValidEmail(value)) {
    return 'Enter a valid email address';
  }
  return null;
}
