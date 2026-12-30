import 'package:flutter/material.dart';

import '../../ui/readable_surface.dart';
import 'dry_run.dart';
import 'trace_run.dart';

/// Plays one dry run on its own page.
class DryRunScreen extends StatefulWidget {
  const DryRunScreen({super.key, required this.item, this.textScale = 1});
  final PracticeDryRun item;
  final double textScale;

  @override
  State<DryRunScreen> createState() => _DryRunScreenState();
}

class _DryRunScreenState extends State<DryRunScreen>
    with SingleTickerProviderStateMixin {
  late final _player = DryRunPlayer(widget.item.build(), this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _player.reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ReadableSurface(
    scale: widget.textScale,
    child: Scaffold(
      appBar: AppBar(title: Text(widget.item.title)),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: DryRunControls(player: _player),
            ),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            children: [
              Text(
                widget.item.intro,
                style: const TextStyle(fontSize: 16, height: 1.5),
              ),
              const SizedBox(height: 12),
              DryRunView(player: _player, code: widget.item.code),
            ],
          ),
        ),
      ),
    ),
  );
}
