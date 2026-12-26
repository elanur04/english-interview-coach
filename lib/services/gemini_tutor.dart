import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/chat_message.dart';
import 'live_tutor.dart';
import 'tutor.dart';

/// Google Gemini üzerinden canlı sohbet.
class GeminiTutor extends LiveTutor {
  GeminiTutor({required this.apiKey, required this.model, http.Client? client})
    : _client = client ?? http.Client();

  final String apiKey;
  final String model;
  final http.Client _client;

  static const _timeout = Duration(seconds: 40);

  @override
  Future<String> complete(String system, List<ChatMessage> turns) async {
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
    );
    final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              // Anahtar adres satırına değil başlığa yazılır ki kayıtlara düşmesin.
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode(requestBody(system, turns)),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const TutorException(
        'Cevap gecikti. Bağlantını kontrol edip tekrar dene.',
      );
    } on http.ClientException {
      throw const TutorException('İnternete bağlanılamadı.');
    } catch (_) {
      throw const TutorException('Bota ulaşılamadı. Tekrar dene.');
    }

    final status = response.statusCode;
    if (status != 200) {
      throw TutorException(_explain(status), retryable: status >= 500);
    }
    return extractText(utf8.decode(response.bodyBytes));
  }

  static Map<String, Object> requestBody(
    String system,
    List<ChatMessage> turns,
  ) => {
    'systemInstruction': {
      'parts': [
        {'text': system},
      ],
    },
    'contents': [
      for (final m in turns)
        {
          'role': m.fromUser ? 'user' : 'model',
          'parts': [
            {'text': m.text},
          ],
        },
    ],
    'generationConfig': {'responseMimeType': 'application/json'},
  };

  static String extractText(String body) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final candidate = (json['candidates'] as List).first as Map;
      final parts = (candidate['content'] as Map)['parts'] as List;
      return [
        for (final p in parts)
          if (p is Map && p['text'] is String && p['thought'] != true)
            p['text'] as String,
      ].join();
    } catch (_) {
      throw const TutorException(
        'Bot bu mesaja cevap veremedi. Başka türlü sor.',
      );
    }
  }

  static String _explain(int status) => switch (status) {
    400 || 401 || 403 => 'API anahtarı kabul edilmedi. Ayarlardan kontrol et.',
    404 => 'Bu model bulunamadı. Ayarlardan model adını kontrol et.',
    429 => 'Kullanım sınırına ulaşıldı. Biraz bekleyip tekrar dene.',
    >= 500 => 'Gemini şu an yanıt vermiyor. Birazdan tekrar dene.',
    _ => 'Beklenmeyen bir hata oluştu ($status).',
  };
}
