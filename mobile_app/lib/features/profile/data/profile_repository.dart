import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_app/core/constants/api_constants.dart';

class ProfileRepository {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  Future<Map<String, dynamic>> getProfile() async {
    try {
      final response = await _dio.get('/profile');
      if (response.statusCode == 200) {
        return response.data;
      }
      return {};
    } catch (e) {
      return {};
    }
  }

  Future<bool> updateProfile({
    String? name,
    String? gender,
    String? aiName,
    List<String>? hobbies,
  }) async {
    try {
      final response = await _dio.put(
        '/profile',
        data: {
          'name': name,
          'gender': gender,
          'ai_name': aiName,
          'hobbies': hobbies,
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}

final profileRepositoryProvider = Provider((ref) => ProfileRepository());
