import 'package:dio/dio.dart';

import 'api_client.dart';

class RecordingService {
  RecordingService._();
  static final RecordingService instance = RecordingService._();

  Future<Response<dynamic>> createSession({
    required String patientId,
    required String userId,
    required String patientName,
    required String startTimeIso,
    String status = 'recording',
    required String templateId,
  }) {
    return ApiClient.instance.dio.post(
      '${ApiClient.instance.baseUrl}/v1/upload-session',
      data: {
        'patientId': patientId,
        'userId': userId,
        'patientName': patientName,
        'status': status,
        'startTime': startTimeIso,
        'templateId': templateId,
      },
    );
  }

  Future<Response<dynamic>> getPresignedUrl({
    required String sessionId,
    required int chunkNumber,
    required String mimeType,
  }) {
    return ApiClient.instance.dio.post(
      '${ApiClient.instance.baseUrl}/v1/get-presigned-url',
      data: {
        'sessionId': sessionId,
        'chunkNumber': chunkNumber.toString(), // Convert int to string
        'mimeType': mimeType,
      },
    );
  }

  Future<Response<dynamic>> uploadChunkToPresignedUrl({
    required String url,
    required List<int> bytes,
    required String mimeType,
  }) async {
    final dio = Dio();
    return dio.put(
      url,
      data: Stream.fromIterable([bytes]),
      options: Options(
        headers: {'Content-Type': mimeType},
        responseType: ResponseType.plain,
      ),
    );
  }

  Future<Response<dynamic>> notifyChunkUploaded({
    required String sessionId,
    required String gcsPath,
    required int chunkNumber,
    required bool isLast,
    required int totalChunksClient,
    required String publicUrl,
    required String mimeType,
    required String selectedTemplate,
    required String selectedTemplateId,
    String model = 'fast',
  }) {
    return ApiClient.instance.dio.post(
      '${ApiClient.instance.baseUrl}/v1/notify-chunk-uploaded',
      data: {
        'sessionId': sessionId,
        'gcsPath': gcsPath,
        'chunkNumber': chunkNumber.toString(), // Convert int to string
        'isLast': isLast,
        'totalChunksClient': totalChunksClient
            .toString(), // Convert int to string
        'publicUrl': publicUrl,
        'mimeType': mimeType,
        'selectedTemplate': selectedTemplate,
        'selectedTemplateId': selectedTemplateId,
        'model': model,
      },
    );
  }
}
