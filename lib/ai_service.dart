import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AIService {
  // Flutter Web sur le PC : 127.0.0.1 ; émulateur Android : 10.0.2.2.
  // Pour un téléphone physique, saisir l'adresse IP du PC sur le réseau local.
  static String get baseUrl => kIsWeb
      ? 'http://127.0.0.1:8001'
      : 'http://10.0.2.2:8001';

  static Future<String> generate(String prompt) async {
    final response = await http.post(
      Uri.parse('$baseUrl/generate'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'prompt': prompt}),
    ).timeout(const Duration(seconds: 100));

    final data = jsonDecode(utf8.decode(response.bodyBytes))
        as Map<String, dynamic>;

    if (response.statusCode != 200) {
      throw Exception(data['detail'] ?? 'Erreur serveur');
    }
    return data['answer'] as String;
  }
}
