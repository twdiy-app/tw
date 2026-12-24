import 'package:app/app/app_dependencies.dart';
import 'package:app/app/create_conflict.dart';
import 'package:app/ui/form/form_submission_controller.dart';
import 'package:material_ui/material_ui.dart';

class const SampleGarageDialog({super.key, required final String userId}) extends StatefulWidget {
  static const declineButtonKey = ValueKey('sample-garage-decline');
  static const addButtonKey = ValueKey('sample-garage-add');

  static Future<bool> show(BuildContext context, String userId) async =>
      await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => SampleGarageDialog(userId: userId),
      ) ??
      false;

  @override
  State<SampleGarageDialog> createState() => _SampleGarageDialogState();
}

class _SampleGarageDialogState extends State<SampleGarageDialog> {
  final _submission = FormSubmissionController();
  var _dontShowAgain = false;
  var _preferenceSaved = false;
  var _creationAttempted = false;
  String? _error;

  bool get _shouldSavePreference => _dontShowAgain && !_preferenceSaved;

  @override
  void dispose() {
    _submission.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _submission,
    builder: (_, _) => _Prompt(
      dontShowAgain: _dontShowAgain,
      isSubmitting: _submission.isSubmitting,
      onChanged: _preferenceSaved ? null : (value) => setState(() => _dontShowAgain = value!),
      onDecline: () => _submit(create: false),
      onApprove: () => _submit(create: true),
      error: _error,
    ),
  );

  Future<void> _submit({required bool create}) async {
    final dependencies = AppDependencies.read(context);
    final result = await _submission.submit(() async {
      if (_shouldSavePreference) {
        await dependencies.userRepo.update(widget.userId, sampleGaragePromptDisabled: true);
        _preferenceSaved = true;
      }
      if (!create || !mounted) return;
      _creationAttempted = true;
      try {
        await dependencies.sampleGarageService.create();
      } on CreateConflict {
        // A vehicle already exists. Refresh the garage to show it.
      }
    });
    if (!mounted) return;
    switch (result) {
      case SubmissionSuccess():
        Navigator.of(context).pop(_creationAttempted);
      case SubmissionFailure():
        setState(() {
          _error = _shouldSavePreference
              ? 'Could not save your preference. Please try again.'
              : 'Could not add all sample data. Please try again.';
        });
      case SubmissionIgnored():
        return;
    }
  }
}

class const _Prompt({
  required final bool dontShowAgain,
  required final bool isSubmitting,
  required final ValueChanged<bool?>? onChanged,
  required final VoidCallback onDecline,
  required final VoidCallback onApprove,
  required final String? error,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PopScope<bool>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !isSubmitting) onDecline();
    },
    child: AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(24),
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      title: const Text('Add a sample vehicle?'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Explore service history and maintenance reminders with a sample Toyota. '
            'You can delete it anytime.',
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text("Don't show again"),
            value: dontShowAgain,
            onChanged: isSubmitting ? null : onChanged,
          ),
          if (isSubmitting)
            const LinearProgressIndicator(semanticsLabel: 'Saving')
          else if (error != null)
            Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ),
      actions: [
        TextButton(
          key: SampleGarageDialog.declineButtonKey,
          onPressed: isSubmitting ? null : onDecline,
          child: const Text('Not now'),
        ),
        FilledButton(
          key: SampleGarageDialog.addButtonKey,
          onPressed: isSubmitting ? null : onApprove,
          child: const Text('Add sample vehicle'),
        ),
      ],
    ),
  );
}
