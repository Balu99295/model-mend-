import 'package:flutter/material.dart';

import '../../core/models/feedback_record.dart';
import '../../core/models/inference_record.dart';
import '../../services/app_state.dart';

class FeedbackScreen extends StatefulWidget {
  final AppState appState;
  const FeedbackScreen({super.key, required this.appState});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  InferenceRecord? _selected;
  FeedbackCategory _category = FeedbackCategory.wrongPrediction;
  final _commentController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final recent = widget.appState.recentInferences;

    return Scaffold(
      appBar: AppBar(title: const Text('Report Feedback')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Select a recent prediction', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (recent.isEmpty) const Text('No inferences yet — run one from the Inference tab.'),
          for (final r in recent)
            Card(
              color: _selected?.id == r.id ? Theme.of(context).colorScheme.primaryContainer : null,
              child: ListTile(
                title: Text(r.prediction),
                subtitle: Text('Confidence: ${(r.confidence * 100).toStringAsFixed(0)}%'),
                onTap: () => setState(() => _selected = r),
              ),
            ),
          if (_selected != null) ...[
            const Divider(height: 32),
            Text('Was this correct?', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => _submit(FeedbackType.correct),
                    child: const Text('YES'),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: OutlinedButton(
                    onPressed: null,
                    child: Text('NO — see below'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('If incorrect, why?', style: Theme.of(context).textTheme.titleSmall),
            Wrap(
              spacing: 8,
              children: FeedbackCategory.values.where((c) => c != FeedbackCategory.none).map((c) {
                return ChoiceChip(
                  label: Text(_categoryLabel(c)),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commentController,
              decoration: const InputDecoration(
                labelText: 'Comment (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _submit(FeedbackType.incorrect),
              icon: const Icon(Icons.report_gmailerrorred),
              label: const Text('Submit Incorrect Feedback'),
            ),
          ],
        ],
      ),
    );
  }

  String _categoryLabel(FeedbackCategory c) {
    switch (c) {
      case FeedbackCategory.wrongPrediction:
        return 'Wrong prediction';
      case FeedbackCategory.wrongCategory:
        return 'Wrong category';
      case FeedbackCategory.lowConfidence:
        return 'Low confidence';
      case FeedbackCategory.other:
        return 'Other';
      case FeedbackCategory.none:
        return '';
    }
  }

  Future<void> _submit(FeedbackType type) async {
    if (_selected?.id == null) return;
    await widget.appState.submitFeedback(
      inferenceId: _selected!.id!,
      type: type,
      category: type == FeedbackType.incorrect ? _category : FeedbackCategory.none,
      comment: _commentController.text.trim().isEmpty ? null : _commentController.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Feedback submitted')));
    setState(() {
      _selected = null;
      _commentController.clear();
    });
  }
}
