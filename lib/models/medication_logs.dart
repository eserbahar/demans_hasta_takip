/// Filters `medication_logs` rows (newest first) down to doses that still
/// count as given. A cancellation voids every earlier "taken" log of the same
/// medication; a dose given again after the cancellation counts normally.
List<Map<String, dynamic>> activeDoseLogs(Iterable<Map<String, dynamic>> newestFirst) {
  final cancelled = <String>{};
  final active = <Map<String, dynamic>>[];
  for (final row in newestFirst) {
    final medicationId = row['medication_id'] as String;
    if (row['status'] == 'cancelled') {
      cancelled.add(medicationId);
    } else if (row['status'] == 'taken' && !cancelled.contains(medicationId)) {
      active.add(row);
    }
  }
  return active;
}
