/// Which role(s) an FAQ entry applies to; [FaqScreen] filters by the
/// signed-in user's role, always including [both].
enum FaqAudience { tenant, owner, both }

class FaqEntry {
  const FaqEntry({
    required this.audience,
    required this.question,
    required this.answer,
  });

  final FaqAudience audience;
  final String question;
  final String answer;
}
