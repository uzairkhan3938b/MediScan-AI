
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class AIService {

  static const String baseUrl = 'http://10.233.180.2:5000';

  Future<Map<String, dynamic>> predict(
    XFile image, {
    required String analysisType,
  }) async {

    final bytes = await image.readAsBytes();

    final type = analysisType.toLowerCase().trim();

    if (type != 'pneumonia' && type != 'fracture') {
      throw ArgumentError('Invalid analysis type: $analysisType');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/predict/$type'),
    );

    request.files.add(
      http.MultipartFile.fromBytes(
        'image',
        bytes,
        filename: image.name,
      ),
    );

    final response = await request.send().timeout(
      const Duration(seconds: 120),
    );

    final result = await response.stream.bytesToString();

    final decoded = jsonDecode(result);

    if (decoded is! Map) {
      throw Exception('Invalid response from server');
    }

    if (response.statusCode != 200) {
      throw Exception(decoded['error'] ?? 'Prediction failed');
    }

    return Map<String, dynamic>.from(decoded);
  }
}
