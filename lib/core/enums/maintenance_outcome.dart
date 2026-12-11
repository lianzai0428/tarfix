enum MaintenanceOutcome {
  completed('completed'),
  partiallyCompleted('partially_completed'),
  replacementRequired('replacement_required'),
  unableToComplete('unable_to_complete');

  final String value;

  const MaintenanceOutcome(this.value);

  static MaintenanceOutcome fromString(String value) {
    return MaintenanceOutcome.values.firstWhere(
          (outcome) => outcome.value == value,
    );
  }
}