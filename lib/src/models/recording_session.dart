class RecordingSession {
  final String id;
  final String patientId;
  final String patientName;
  final String userId;
  final DateTime startTime;
  final DateTime? endTime;
  final int duration; // in seconds
  final int chunkCount;
  final String status; // 'recording', 'completed', 'failed'
  final String? localFilePath;
  final String? sessionId;
  final String? transcription; // Audio transcription/caption
  final String? patientEmail;
  final Map<String, dynamic>? patientMetadata;

  RecordingSession({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.userId,
    required this.startTime,
    this.endTime,
    required this.duration,
    required this.chunkCount,
    required this.status,
    this.localFilePath,
    this.sessionId,
    this.transcription,
    this.patientEmail,
    this.patientMetadata,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'patientId': patientId,
      'patientName': patientName,
      'userId': userId,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime?.toIso8601String(),
      'duration': duration,
      'chunkCount': chunkCount,
      'status': status,
      'localFilePath': localFilePath,
      'sessionId': sessionId,
      'transcription': transcription,
      'patientEmail': patientEmail,
      'patientMetadata': patientMetadata,
    };
  }

  factory RecordingSession.fromJson(Map<String, dynamic> json) {
    return RecordingSession(
      id: json['id'] as String,
      patientId: json['patientId'] as String,
      patientName: json['patientName'] as String,
      userId: json['userId'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: json['endTime'] != null
          ? DateTime.parse(json['endTime'] as String)
          : null,
      duration: json['duration'] as int,
      chunkCount: json['chunkCount'] as int,
      status: json['status'] as String,
      localFilePath: json['localFilePath'] as String?,
      sessionId: json['sessionId'] as String?,
      transcription: json['transcription'] as String?,
      patientEmail: json['patientEmail'] as String?,
      patientMetadata: json['patientMetadata'] as Map<String, dynamic>?,
    );
  }

  RecordingSession copyWith({
    String? id,
    String? patientId,
    String? patientName,
    String? userId,
    DateTime? startTime,
    DateTime? endTime,
    int? duration,
    int? chunkCount,
    String? status,
    String? localFilePath,
    String? sessionId,
    String? transcription,
    String? patientEmail,
    Map<String, dynamic>? patientMetadata,
  }) {
    return RecordingSession(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      userId: userId ?? this.userId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      duration: duration ?? this.duration,
      chunkCount: chunkCount ?? this.chunkCount,
      status: status ?? this.status,
      localFilePath: localFilePath ?? this.localFilePath,
      sessionId: sessionId ?? this.sessionId,
      transcription: transcription ?? this.transcription,
      patientEmail: patientEmail ?? this.patientEmail,
      patientMetadata: patientMetadata ?? this.patientMetadata,
    );
  }
}
