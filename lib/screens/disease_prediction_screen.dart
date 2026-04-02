import 'package:flutter/material.dart';
import '../services/disease_prediction_service.dart';

class DiseasePredictionScreen extends StatefulWidget {
  const DiseasePredictionScreen({Key? key}) : super(key: key);

  @override
  State<DiseasePredictionScreen> createState() => _DiseasePredictionScreenState();
}

class _DiseasePredictionScreenState extends State<DiseasePredictionScreen> {
  final _formKey = GlobalKey<FormState>();

  final _symptomsController = TextEditingController();

  bool _isPredicting = false;
  DiseasePredictionResult? _result;

  @override
  void dispose() {
    _symptomsController.dispose();
    super.dispose();
  }

  Future<void> _predict() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isPredicting = true;
      _result = null;
    });

    final input = DiseasePredictionInput(
      symptoms: _symptomsController.text.trim(),
    );

    final prediction = await DiseasePredictionService.predict(input);

    if (mounted) {
      setState(() {
        _isPredicting = false;
        _result = prediction;
      });
    }
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Required';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Disease Prediction'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Enter Symptoms Only',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _symptomsController,
                minLines: 6,
                maxLines: 10,
                decoration: const InputDecoration(
                  labelText: 'Symptoms',
                  hintText: 'Example: fever, cough, body pain, headache',
                  border: OutlineInputBorder(),
                ),
                validator: _requiredValidator,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _isPredicting ? null : _predict,
                icon: const Icon(Icons.analytics),
                label: Text(_isPredicting ? 'Predicting...' : 'Predict Disease'),
              ),
              const SizedBox(height: 20),
              if (_result != null)
                Card(
                  color: Colors.indigo.shade50,
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Prediction Result',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Disease: ${_result!.disease}',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Confidence: ${(_result!.confidence * 100).toStringAsFixed(1)}%',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        if (_result!.severity != null) ...[
                          Text(
                            'Severity: ${_result!.severity}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.orange),
                          ),
                        ],
                        const SizedBox(height: 12),
                        const Divider(color: Colors.grey),
                        const SizedBox(height: 12),
                        if (_result!.medicines != null) ...[
                          const Text(
                            'Medicines:',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.teal),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _result!.medicines!,
                            style: const TextStyle(fontSize: 14, color: Colors.black87),
                          ),
                          const SizedBox(height: 12),
                        ] else ...[
                          const Text('Medicines: Not specified', style: TextStyle(fontSize: 14, color: Colors.grey)),
                          const SizedBox(height: 12),
                        ],
                        if (_result!.homeRemedies != null) ...[
                          const Text(
                            'Home Remedies:',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.teal),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _result!.homeRemedies!,
                            style: const TextStyle(fontSize: 14, color: Colors.black87),
                          ),
                        ] else ...[
                          const Text('Home Remedies: Not specified', style: TextStyle(fontSize: 14, color: Colors.grey)),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
