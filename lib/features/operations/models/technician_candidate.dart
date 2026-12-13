import 'technician.dart';

class TechnicianCandidate {
  final Technician technician;
  final String fullName;
  final String? campusId;
  final bool campusMatch;
  final bool specializationMatch;
  final int normalJobCount;
  final int highJobCount;

  TechnicianCandidate({
    required this.technician,
    required this.fullName,
    required this.campusId,
    required this.campusMatch,
    required this.specializationMatch,
    required this.normalJobCount,
    required this.highJobCount,
  });

  int get activeJobCount =>
      normalJobCount + highJobCount;

  int get workloadScore =>
      normalJobCount + (2 * highJobCount);
}