import 'package:dio/dio.dart';

import 'api_client.dart';

class TemplateService {
  TemplateService._();
  static final TemplateService instance = TemplateService._();

  Future<Response<dynamic>> getUserTemplates({required String userId}) {
    return ApiClient.instance.dio.get(
      '${ApiClient.instance.baseUrl}/v1/fetch-default-template-ext',
      queryParameters: {'userId': userId},
    );
  }
}
