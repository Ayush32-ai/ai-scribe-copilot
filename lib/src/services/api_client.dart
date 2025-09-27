import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/config.dart';

class ApiClient {
  ApiClient._internal()
    : _dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 30),
          followRedirects: true,
          maxRedirects: 5,
          validateStatus: (status) {
            return status != null &&
                status < 500; // Accept all status codes < 500
          },
        ),
      ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          String token = '';

          // Always try to get Firebase ID token first
          if (FirebaseAuth.instance.currentUser != null) {
            try {
              token =
                  await FirebaseAuth.instance.currentUser!.getIdToken() ?? '';
              print('🔥 FIREBASE TOKEN: ${token.substring(0, 20)}...');
            } catch (e) {
              print('❌ Error getting Firebase ID token: $e');
              // Fallback to saved token
              token = await Config.instance.authTokenOrNull ?? '';
            }
          } else {
            // Fallback to saved token if no Firebase user
            token = await Config.instance.authTokenOrNull ?? '';
          }

          if (token.isNotEmpty) {
            final String headerValue = token.startsWith('Bearer ')
                ? token
                : 'Bearer $token';
            options.headers['Authorization'] = headerValue;
          }

          // Print detailed API request information
          print('\n🚀 ===== API REQUEST =====');
          print('📡 Method: ${options.method}');
          print('🌐 URL: ${options.uri}');
          print('🔑 Headers: ${options.headers}');
          if (options.data != null) {
            print('📦 Body: ${options.data}');
          }
          if (options.queryParameters.isNotEmpty) {
            print('❓ Query Params: ${options.queryParameters}');
          }
          print('========================\n');

          return handler.next(options);
        },
        onResponse: (response, handler) {
          print('\n✅ ===== API RESPONSE =====');
          print('📡 Status: ${response.statusCode}');
          print('🌐 URL: ${response.requestOptions.uri}');
          print('📦 Data: ${response.data}');
          print('========================\n');
          return handler.next(response);
        },
        onError: (error, handler) {
          print('\n❌ ===== API ERROR =====');
          print('📡 Status: ${error.response?.statusCode}');
          print('🌐 URL: ${error.requestOptions.uri}');
          print('📦 Error: ${error.message}');
          if (error.response?.data != null) {
            print('📦 Response Data: ${error.response?.data}');
          }
          print('========================\n');
          return handler.next(error);
        },
      ),
    );
  }

  static final ApiClient instance = ApiClient._internal();

  final Dio _dio;

  Dio get dio => _dio;

  String get baseUrl => Config.instance.baseUrl;
  String get backendUrl => Config.instance.backendUrl;
}
