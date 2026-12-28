import 'package:material_ui/material_ui.dart';

import '../app/state/confirmed_session.dart';
import '../design_system/theme/bateriku_theme.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_app_header.dart';
import '../design_system/widgets/bateriku_navigation.dart';
import 'state_preview_booking.dart';
import 'state_preview_fixtures.dart';
import 'state_preview_orders.dart';
import 'state_preview_progress.dart';

class StatePreviewApp extends StatefulWidget {
  const StatePreviewApp({super.key});

  @override
  State<StatePreviewApp> createState() => _StatePreviewAppState();
}

class _StatePreviewAppState extends State<StatePreviewApp> {
  final _session = ConfirmedSession(accountId: StateFixtures.accountA);
  int _section = 0;

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Bateriku State QA',
    theme: BaterikuTheme.verifiedLight,
    home: Scaffold(
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const BaterikuAppHeader(title: 'State QA'),
            Padding(
              padding: const EdgeInsets.all(BaterikuSpace.space8),
              child: Wrap(
                spacing: BaterikuSpace.space8,
                runSpacing: BaterikuSpace.space8,
                children: [
                  for (final (index, label) in [
                    'Data',
                    'Booking',
                    'Progress',
                  ].indexed)
                    BaterikuTab(
                      label: label,
                      selected: _section == index,
                      onSelected: () => setState(() => _section = index),
                    ),
                ],
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _section,
                children: [
                  ExcludeFocus(
                    excluding: _section != 0,
                    child: StatePreviewOrders(session: _session),
                  ),
                  ExcludeFocus(
                    excluding: _section != 1,
                    child: StatePreviewBooking(session: _session),
                  ),
                  ExcludeFocus(
                    excluding: _section != 2,
                    child: StatePreviewProgress(session: _session),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
