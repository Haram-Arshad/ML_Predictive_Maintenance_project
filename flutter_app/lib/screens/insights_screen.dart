import 'package:flutter/material.dart';

import '../models/pump_status.dart';
import '../services/firestore_service.dart';
import '../widgets/fade_indexed_stack.dart';
import '../widgets/page_header.dart';
import 'drift_screen.dart';
import 'trends_screen.dart';

enum InsightsView { score, drift }

/// One tab for both analysis views: score history and drift.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key, required this.pump, required this.service});

  final AsyncSnapshot<PumpStatus?> pump;
  final FirestoreService service;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  InsightsView _view = InsightsView.score;

  String get _subtitle {
    if (_view == InsightsView.score) return 'Score history and limit';
    final drift = widget.pump.data?.drift;
    if (drift == null) return 'Drift is not available yet';
    final maxStd =
        drift.topSensors.fold<double>(0, (m, s) => s.value > m ? s.value : m);
    if (drift.sensorsOver3Std > 0 || maxStd >= 3) {
      return 'Drifting away from the training data';
    }
    if (maxStd >= 2) return 'Watch: some sensors are moving away';
    return 'Stable, like the training data';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: PageHeader(
            eyebrow: 'PUMP 1',
            title: 'Insights',
            subtitle: _subtitle,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SegmentedButton<InsightsView>(
            showSelectedIcon: false,
            expandedInsets: EdgeInsets.zero,
            segments: const [
              ButtonSegment(
                value: InsightsView.score,
                icon: Icon(Icons.query_stats_outlined),
                label: Text('Score'),
              ),
              ButtonSegment(
                value: InsightsView.drift,
                icon: Icon(Icons.insights_outlined),
                label: Text('Drift'),
              ),
            ],
            selected: {_view},
            onSelectionChanged: (s) => setState(() => _view = s.first),
          ),
        ),
        Expanded(
          // both views stay alive (no re-subscribing to Firestore)
          child: FadeIndexedStack(
            index: _view.index,
            children: [
              TrendsView(pump: widget.pump, service: widget.service),
              DriftView(pump: widget.pump),
            ],
          ),
        ),
      ],
    );
  }
}