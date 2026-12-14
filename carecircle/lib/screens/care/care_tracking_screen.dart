import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'family_care_lifecycle_screen.dart';

/// Backwards-compatible route wrapper. Real tracking requires a persisted
/// backend request ID; this screen never simulates status changes locally.
class CareTrackingScreen extends StatelessWidget {
  final String elderlyName;
  final String service;
  final DateTime date;
  final TimeOfDay time;
  final String address;
  final String duration;
  final String mobility;
  final String language;
  final String instructions;
  final bool familySharing;
  final int initialStep;
  final int? requestId;

  const CareTrackingScreen({
    super.key,
    required this.elderlyName,
    required this.service,
    required this.date,
    required this.time,
    required this.address,
    required this.duration,
    required this.mobility,
    required this.language,
    required this.instructions,
    required this.familySharing,
    this.initialStep = 0,
    this.requestId,
  });

  @override
  Widget build(BuildContext context) {
    if (requestId != null) {
      return FamilyCareLifecycleScreen(requestId: requestId!);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Care tracking')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.link_off_rounded,
                  size: 54, color: CareCircleColors.textSecondary),
              const SizedBox(height: 16),
              const Text(
                'This screen is not linked to a saved care request.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Open the request from Care History or from the request confirmation screen to see its live backend status.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: CareCircleColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Go back'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
