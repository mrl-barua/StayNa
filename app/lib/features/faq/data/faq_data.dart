import '../domain/faq_entry.dart';

/// Static FAQ copy (IMPROVEMENTS.md §2) — no backend, no asset file. Every
/// answer describes actual implemented behavior; nothing here is aspirational.
const List<FaqEntry> faqEntries = [
  FaqEntry(
    audience: FaqAudience.both,
    question: 'How does a tenant join a boarding house?',
    answer:
        'Owners create an invite when adding a tenant to a room — a '
        'one-time code with an expiry date, shown in a copyable dialog. The '
        'tenant enters that code on the registration screen, along with '
        'their name, email, and password, to activate their account and '
        'link it to the room.',
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: 'How do I submit a rent payment?',
    answer:
        'Open the bill from Bills and tap Submit payment. Enter the amount '
        'paid and attach a photo of your receipt or deposit slip — a proof '
        'photo is required. Partial payments are allowed; if you pay more '
        'than the remaining balance, the extra still needs your owner\'s '
        'approval. The payment shows as Pending review until your owner '
        'decides.',
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: 'Why is my payment still pending, or why was it rejected?',
    answer:
        'Every submitted payment waits for your owner to check the proof '
        'before it posts to the bill. If it\'s rejected, the reason your '
        'owner gave appears right on the payment row so you know what to '
        'fix before resubmitting.',
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: 'How do I get a receipt for a payment?',
    answer:
        'Once your owner accepts a payment, a receipt icon appears on that '
        'payment\'s row in the bill detail — tap it to generate and share a '
        'PDF receipt.',
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: 'Can I see a full statement of my account?',
    answer:
        'Tap the document icon at the top of Bills for your Statement of '
        'Account — a dated ledger of every charge and payment, with a PDF '
        'export. It\'s available when your owner is on the Pro plan.',
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: 'How do I report a maintenance issue or ask a billing question?',
    answer:
        'Tap + on Tickets, pick a category, add a title and description, '
        'and optionally attach up to 3 photos. Your owner is notified and '
        'can reply on the same thread — track it from Open to In progress '
        'to Resolved.',
  ),
  FaqEntry(
    audience: FaqAudience.tenant,
    question: 'Who adds guests staying with me, and is there a fee?',
    answer:
        'Your owner adds guests against your tenancy — a name, an optional '
        'photo, and usually a monthly fee added to your room. If you need a '
        'guest added or removed, ask your owner; it isn\'t self-service.',
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question: 'How do I review a submitted payment?',
    answer:
        'Open it from the Payments tab\'s Pending list. Accept posts it to '
        'the bill\'s ledger and notifies the tenant; Reject requires a '
        'reason, which the tenant then sees on their end.',
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question: 'How do I move a tenant to a different room?',
    answer:
        'Open the tenant\'s detail and choose Transfer room, then pick the '
        'new room and an effective date. The old room gets a prorated '
        'close-out bill and the new room a prorated bill at its rate — '
        'bills that already have accepted payments are never touched.',
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question: 'How does moving a tenant out work?',
    answer:
        'From the tenant\'s detail, use the move-out action. You can apply '
        'any deposit or advance held toward outstanding bills and add a '
        'note; the room slot frees up immediately and the tenancy is '
        'archived with its history kept.',
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question: 'Can I cancel or correct a bill after issuing it?',
    answer:
        'Yes — void it from the bill detail with a reason the tenant will '
        'see. Any accepted payments on that bill are removed from the '
        'tenant\'s ledger and statements; pending ones are auto-rejected and '
        'the tenant is notified.',
  ),
  FaqEntry(
    audience: FaqAudience.owner,
    question:
        'Where do I set grace periods, accepted payment methods, or '
        'late-payment rules?',
    answer:
        'On each tenant\'s detail screen, under Payment terms. Whatever you '
        'set there — grace period, accepted methods, late rules — also '
        'shows to that tenant on their own My Room screen.',
  ),
];
