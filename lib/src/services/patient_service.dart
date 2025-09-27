import 'package:dio/dio.dart';

import 'api_client.dart';

class PatientService {
  PatientService._();
  static final PatientService instance = PatientService._();

  Future<Response<dynamic>> getPatients({required String userId}) {
    print('👥 PATIENT SERVICE: Getting patients for userId: $userId');
    return ApiClient.instance.dio.get(
      '${ApiClient.instance.baseUrl}/v1/patients', // Correct API endpoint
      queryParameters: {'userId': userId},
      options: Options(
        validateStatus: (status) {
          return status != null && status < 500; // Accept redirects
        },
      ),
    );
  }

  Future<Response<dynamic>> getUserIdByEmail({required String email}) {
    print('🔍 PATIENT SERVICE: Getting user ID for email: $email');
    return ApiClient.instance.dio.get(
      '${ApiClient.instance.backendUrl}/users/asd3fd2faec',
      queryParameters: {'email': email},
    );
  }

  Future<Response<dynamic>> createPatient({
    required String name,
    required String userId,
  }) {
    print('➕ PATIENT SERVICE: Creating patient - name: $name, userId: $userId');

    // Use correct API endpoint for patient creation
    return ApiClient.instance.dio.post(
      '${ApiClient.instance.baseUrl}/v1/add-patient-ext', // Correct API endpoint
      data: {'name': name, 'userId': userId},
      options: Options(
        headers: {'Content-Type': 'application/json'},
        validateStatus: (status) {
          return status != null && status < 500; // Accept redirects
        },
      ),
    );
  }

  Future<Response<dynamic>> getPatientDetails({required String patientId}) {
    return ApiClient.instance.dio.get(
      '${ApiClient.instance.baseUrl}/v1/patient-details/$patientId',
    );
  }

  Future<Response<dynamic>> getPatientSessions({required String patientId}) {
    return ApiClient.instance.dio.get(
      '${ApiClient.instance.baseUrl}/v1/fetch-session-by-patient/$patientId',
    );
  }

  Future<Response<dynamic>> getAllSessions({required String userId}) {
    return ApiClient.instance.dio.get(
      '${ApiClient.instance.baseUrl}/v1/all-session',
      queryParameters: {'userId': userId},
    );
  }
}
