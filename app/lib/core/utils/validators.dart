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

/// A [FormFieldValidator] for choosing a NEW password (register, reset and
/// change-password flows): mirrors the server's minimum rule so all three
/// screens stay in sync.
String? newPasswordValidator(String? value) {
  if (value == null || value.length < 8) {
    return 'Password must be at least 8 characters';
  }
  return null;
}

/// Normalizes user-typed money text so human formatting parses: strips
/// thousands-separator commas and spaces ("1,500.50" → "1500.50") plus
/// surrounding whitespace. Shared by every amount field's validator and
/// submit parse so the two always agree.
String normalizeAmountText(String value) =>
    value.replaceAll(',', '').replaceAll(' ', '').trim();

/// Parses user-typed money text, tolerant of commas and spaces. Returns null
/// when the text is empty or not a number.
double? parseAmount(String? value) {
  if (value == null) return null;
  final text = normalizeAmountText(value);
  return text.isEmpty ? null : double.tryParse(text);
}
