import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_app/core/constants/api_constants.dart';
import 'package:mobile_app/features/chat/domain/message.dart';

class ChatRepository {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  String get baseUrl => _dio.options.baseUrl;

  Stream<Map<String, dynamic>> sendMessageStream(
    String text,
    int sessionId, {
    Map<String, String>? metadata,
  }) async* {
    try {
      final combinedMetadata = {
        'time': DateTime.now().toIso8601String(),
        'location': 'Local',
        'weather': 'clear',
        if (metadata != null) ...metadata,
      };

      final response = await _dio.post(
        '/chat',
        data: {
          'message': text,
          'session_id': sessionId,
          'metadata': combinedMetadata,
        },
        options: Options(responseType: ResponseType.stream),
      );

      final stream = response.data.stream;
      String buffer = "";

      await for (final List<int> chunk in stream) {
        final decoded = utf8.decode(chunk);
        buffer += decoded;

        final lines = buffer.split("\n\n");
        buffer = lines.removeLast(); // Keep half-finished line

        for (final line in lines) {
          if (line.startsWith("data: ")) {
            final jsonStr = line.replaceFirst("data: ", "").trim();
            if (jsonStr.isNotEmpty) {
              yield Map<String, dynamic>.from(jsonDecode(jsonStr));
            }
          }
        }
      }
    } catch (e) {
      yield {'text': "Disconnected...", 'mood': 'thoughtful'};
    }
  }

  Future<List<ChatMessage>> getHistory(int sessionId) async {
    try {
      final response = await _dio.get(
        '/history',
        queryParameters: {'session_id': sessionId},
      );
      if (response.statusCode == 200) {
        final List data = response.data;
        return data
            .map(
              (m) =>
                  ChatMessage(text: m['message'], isUser: m['role'] == 'user'),
            )
            .toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getSessions() async {
    try {
      final response = await _dio.get('/sessions');
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(response.data);
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> createSession(String title) async {
    try {
      final response = await _dio.post('/sessions', data: {'title': title});
      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(response.data);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<bool> clearChat(int sessionId) async {
    try {
      final response = await _dio.delete(
        '/chat/clear',
        queryParameters: {'session_id': sessionId},
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<Map<String, dynamic>> generateImage({
    required String prompt,
    required String size,
    required String style,
  }) async {
    try {
      final response = await _dio.post(
        '/generate-image',
        data: {'prompt': prompt, 'size': size, 'style': style},
      );

      final data = response.data;
      if (response.statusCode == 200 &&
          (data['status'] == 'success' || data['image_url'] != null)) {
        return {
          'success': true,
          'image_url': data['image_url'],
          'prompt': data['prompt'] ?? prompt,
        };
      }
      return {
        'success': false,
        'error': 'Server was unable to process the image. Please try again.',
      };
    } on DioException catch (e) {
      String errorMessage = 'Connection issue. Please check your internet.';

      if (e.response != null) {
        if (e.response?.statusCode == 500) {
          errorMessage =
              'The AI server is having trouble. Please try again in a moment.';
        } else if (e.response?.data is Map) {
          errorMessage = e.response?.data['detail'] ?? errorMessage;
        }
      } else if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        errorMessage = 'Server took too long to respond. Try a simpler prompt.';
      }
      return {'success': false, 'error': errorMessage};
    } catch (e) {
      return {'success': false, 'error': 'An unexpected error occurred.'};
    }
  }
}

// Create a provider for our repository
final chatRepositoryProvider = Provider((ref) => ChatRepository());
