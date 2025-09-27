class PatientHistory {
  final String patientId;
  final String diagnosis;
  final List<String> medications;
  final List<String> allergies;
  final String medicalNotes;
  final DateTime lastVisit;

  PatientHistory({
    required this.patientId,
    required this.diagnosis,
    required this.medications,
    required this.allergies,
    required this.medicalNotes,
    required this.lastVisit,
  });
}
