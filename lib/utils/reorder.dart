/// Moves one item inside [visible], a filtered part of [all], and returns
/// the whole list in its new order.
///
/// Why: Menu management shows one category at a time ("Coffee"), but the
/// menu has a single order for all items. Dragging Mocha to the top of
/// Coffee must move it above the other coffees without moving any pastry.
/// So the places the visible items take in the full list stay the same;
/// only which visible item sits in each place changes.
///
/// ```
/// all:     [Americano, Ensaymada, Latte, Mocha]   (visible = the 3 coffees)
/// move Mocha (2) to the top (0):
/// result:  [Mocha, Ensaymada, Americano, Latte]
/// ```
///
/// [oldIndex] and [newIndex] are positions in [visible]; [newIndex] is
/// where the item ends up (what ReorderableListView's `onReorderItem`
/// gives).
///
/// Dart note: `<T>` makes this a *generic* function: it works for a list
/// of anything (ids, items...), and Dart checks that all three lists hold
/// the same type, a bit like a TypeScript generic.
List<T> moveWithinVisible<T>(
  List<T> all,
  List<T> visible,
  int oldIndex,
  int newIndex,
) {
  final reordered = List<T>.of(visible);
  final moved = reordered.removeAt(oldIndex);
  reordered.insert(newIndex, moved);

  // Hand out the reordered visible items, in turn, to the places where
  // visible items were; everything else stays where it is.
  final visibleSet = visible.toSet();
  var next = 0;
  return [
    for (final item in all)
      if (visibleSet.contains(item)) reordered[next++] else item,
  ];
}
