//enhanced enum types for supabase-app dart side conversion
enum WorkOrderStatus {
  pending('pending'),
  assigned('assigned'),
  inProgress('in_progress'),
  awaitingVerification('awaiting_verification'),
  closed('closed'),
  cancelled('cancelled');

  final String value;

  const WorkOrderStatus(this.value);

  static WorkOrderStatus fromString(String value) {
    return WorkOrderStatus.values.firstWhere(
          (status) => status.value == value,
    );
  }
}