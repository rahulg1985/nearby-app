/// Launch moderation (§13.7): on-device, free-tier. A maintained wordlist
/// screens chat text before delivery; report/block + manual review handle
/// the rest. A paid classifier is added only when volume justifies it.
library;

const _blockedWords = <String>{
  // Placeholder seed list — expand before public launch. Kept small and
  // unambiguous to avoid false positives on names/places.
  'scamlink', 'free-money-now', 'send-gift-card',
};

/// Returns true if [text] should be held for review instead of delivered.
bool chatTextNeedsReview(String text) {
  final lower = text.toLowerCase();
  return _blockedWords.any(lower.contains);
}
