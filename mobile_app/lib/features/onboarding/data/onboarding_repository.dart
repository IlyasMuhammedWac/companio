import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_app/core/constants/api_constants.dart';

class OnboardingRepository {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  Future<bool> onboard({
    required String name,
    required String gender,
    required List<String> hobbies,
  }) async {
    try {
      final response = await _dio.post(
        '/onboard',
        data: {'name': name, 'gender': gender, 'hobbies': hobbies},
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<Map<String, dynamic>> checkProfile() async {
    try {
      final response = await _dio.get('/profile');
      if (response.statusCode == 200) {
        return response.data;
      }
      return {'onboarded': false};
    } catch (e) {
      return {'onboarded': false};
    }
  }
}

final onboardingRepositoryProvider = Provider((ref) => OnboardingRepository());
