import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/models/feedback_record.dart';
import '../../core/models/inference_record.dart';
import '../../services/app_state.dart';

class InferenceScreen extends StatefulWidget {
  final AppState appState;
  const InferenceScreen({super.key, required this.appState});

  @override
  State<InferenceScreen> createState() => _InferenceScreenState();
}

class _InferenceScreenState extends State<InferenceScreen> {
  final _controller = TextEditingController(text: 'Sample customer record #1');
  InferenceRecord? _last;
  bool _feedbackGiven = false;

  Future<void> _runInference() async {
    final record = await widget.appState.runInference(_controller.text);
    setState(() {
      _last = record;
      _feedbackGiven = false;
    });
  }

  Future<void> _giveFeedback(FeedbackType type) async {
    if (_last?.id == null) return;
    await widget.appState.submitFeedback(inferenceId: _last!.id!, type: type);
    setState(() => _feedbackGiven = true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Feedback recorded')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Run Inference')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              labelText: 'Input',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _runInference,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Run Inference'),
          ),
          const SizedBox(height: 24),
          if (_last != null) _ResultCard(record: _last!),
          if (_last != null) ...[
            const SizedBox(height: 16),
            const Text('Was this prediction correct?'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _feedbackGiven ? null : () => _giveFeedback(FeedbackType.correct),
                    icon: const Icon(Icons.thumb_up_outlined),
                    label: const Text('Correct'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _feedbackGiven ? null : () => _giveFeedback(FeedbackType.incorrect),
                    icon: const Icon(Icons.thumb_down_outlined),
                    label: const Text('Incorrect'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final InferenceRecord record;
  const _ResultCard({required this.record});

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('HH:mm:ss');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _row('Prediction', record.prediction),
            _row('Confidence', '${(record.confidence * 100).toStringAsFixed(1)}%'),
            _row('Model Version', record.modelVersion),
            _row('Timestamp', fmt.format(record.timestamp)),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.grey)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
