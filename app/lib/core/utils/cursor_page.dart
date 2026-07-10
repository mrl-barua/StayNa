/// Cursor pagination primitives shared by every server-paginated list
/// (bills, tickets, notifications, ...), modeled on the payments feature's
/// `PaymentPage` / `PaymentHistoryState` pair. The server envelope is
/// `{ items, nextCursor }` where `nextCursor` is passed back as `cursor`
/// for the next page and is null once the last page has been reached.
class CursorPage<T> {
  const CursorPage({required this.items, this.nextCursor});

  factory CursorPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parseItem,
  ) =>
      CursorPage(
        items: [
          for (final item in (json['items'] as List? ?? []))
            parseItem(item as Map<String, dynamic>),
        ],
        nextCursor: json['nextCursor'] as String?,
      );

  final List<T> items;
  final String? nextCursor;

  bool get hasMore => nextCursor != null;
}

/// Accumulated pages as a screen loads more: the loaded [items], the cursor
/// for the next fetch, and whether a tail fetch is in flight. [hasMore] is
/// false once the cursor is null.
class CursorPageState<T> {
  const CursorPageState({
    required this.items,
    required this.nextCursor,
    this.loadingMore = false,
  });

  factory CursorPageState.fromPage(CursorPage<T> page) =>
      CursorPageState(items: page.items, nextCursor: page.nextCursor);

  final List<T> items;
  final String? nextCursor;
  final bool loadingMore;

  bool get hasMore => nextCursor != null;

  CursorPageState<T> copyWith({
    List<T>? items,
    String? nextCursor,
    bool clearCursor = false,
    bool? loadingMore,
  }) {
    return CursorPageState(
      items: items ?? this.items,
      nextCursor: clearCursor ? null : (nextCursor ?? this.nextCursor),
      loadingMore: loadingMore ?? this.loadingMore,
    );
  }
}
