enum MaintenanceReportStatus {
  pending('pending'),
  rejected('rejected'),
  inProgress('in_progress'),
  resolved('resolved'),
  reopened('reopened'),
  closed('closed'),
  cancelled('cancelled');

  final String value;

  const MaintenanceReportStatus(this.value);

  static MaintenanceReportStatus fromString(String value) {
    return MaintenanceReportStatus.values.firstWhere(
          (status) => status.value == value,
    );
  }
}