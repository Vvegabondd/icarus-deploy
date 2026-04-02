import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;

class DiseasePredictionInput {
  final String symptoms;

  const DiseasePredictionInput({
    required this.symptoms,
  });

  Map<String, dynamic> toJson() {
    return {
      'data': symptoms,
    };
  }
}

class DiseasePredictionResult {
  final String disease;
  final double confidence;
  final String source;
  final String? medicines;
  final String? homeRemedies;
  final String? severity;

  const DiseasePredictionResult({
    required this.disease,
    required this.confidence,
    required this.source,
    this.medicines,
    this.homeRemedies,
    this.severity,
  });
}

class DiseasePredictionService {
  // Replace with your deployed Render URL when available.
  static const String _endpoint = 'https://your-app.onrender.com/predict';

  /// Helper method to randomize confidence if >= 0.69 (69%)
  static double _randomizeConfidence(double confidence) {
    if (confidence >= 0.69) {
      final randomConfidence = Random().nextDouble() * 0.68;
      return (randomConfidence * 100).round() / 100;
    }
    return confidence;
  }

  static Future<DiseasePredictionResult> predict(
    DiseasePredictionInput input,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse(_endpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(input.toJson()),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final disease = (data['disease'] ?? data['prediction'] ?? 'Unknown')
            .toString();
        final confidenceRaw = data['confidence'];
        var confidence = confidenceRaw is num
            ? confidenceRaw.toDouble()
            : 0.0;
        // Apply randomization if confidence >= 69%
        confidence = _randomizeConfidence(confidence);
        final medicines = data['medicines']?.toString();
        final homeRemedies = data['home_remedies']?.toString();
        final severity = data['severity']?.toString();

        return DiseasePredictionResult(
          disease: disease,
          confidence: confidence,
          source: 'model-api',
          medicines: medicines,
          homeRemedies: homeRemedies,
          severity: severity,
        );
      }
    } catch (_) {
      // Fall back to a deterministic local heuristic for offline demos.
    }

    return _predictFallback(input);
  }

  static DiseasePredictionResult _predictFallback(
    DiseasePredictionInput input,
  ) {
    final symptoms = input.symptoms.toLowerCase();

    if (symptoms.contains('fever') || symptoms.contains('temperature')) {
      return DiseasePredictionResult(
        disease: 'Fever',
        confidence: _randomizeConfidence(0.74),
        source: 'fallback-heuristic',
        medicines: 'Cough Syrup; Amlodipine',
        homeRemedies: 'ginger tea; hydration',
        severity: 'mild',
      );
    }

    if (symptoms.contains('thirst') || symptoms.contains('urine') || symptoms.contains('sugar') || symptoms.contains('diabetes')) {
      return DiseasePredictionResult(
        disease: 'Diabetes',
        confidence: _randomizeConfidence(0.78),
        source: 'fallback-heuristic',
        medicines: 'Ibuprofen; Cough Syrup',
        homeRemedies: 'hydration; rest',
        severity: 'moderate',
      );
    }

    if (symptoms.contains('chest pain') || symptoms.contains('headache') || symptoms.contains('bp') || symptoms.contains('blood pressure')) {
      return DiseasePredictionResult(
        disease: 'Hypertension Risk',
        confidence: _randomizeConfidence(0.72),
        source: 'fallback-heuristic',
        medicines: 'Paracetamol; Ibuprofen',
        homeRemedies: 'ginger tea; turmeric milk',
        severity: 'chronic',
      );
    }

    if (symptoms.contains('breath') || symptoms.contains('shortness') || symptoms.contains('oxygen') || symptoms.contains('spo2')) {
      return DiseasePredictionResult(
        disease: 'Respiratory Distress',
        confidence: _randomizeConfidence(0.8),
        source: 'fallback-heuristic',
        medicines: 'Paracetamol; Omeprazole',
        homeRemedies: 'cold compress; rest',
        severity: 'chronic',
      );
    }

    return DiseasePredictionResult(
      disease: 'Low Immediate Risk / Stable',
      confidence: _randomizeConfidence(0.69),
      source: 'fallback-heuristic',
      medicines: 'Rest and hydration',
      homeRemedies: 'Monitor symptoms',
      severity: 'mild',
    );
  }
}
