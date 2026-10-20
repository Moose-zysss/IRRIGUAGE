import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_info.dart';
import '../widgets/app_ui.dart';

class VersionScreen extends StatelessWidget {
  const VersionScreen({super.key});

  Future<void> _copyVersion(BuildContext context) async {
    await Clipboard.setData(
      ClipboardData(text: '${AppInfo.appName} ${AppInfo.fullVersion}'),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Version info copied'),
        backgroundColor: AppUi.teal,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SubPageScaffold(
      title: 'Version & release notes',
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
        children: [
          const AppSectionLabel('Installed version'),
          AppGlassCard(
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      AppInfo.version,
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        'Build ${AppInfo.buildNumber}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                    const Spacer(),
                    const _Chip('Latest', Colors.greenAccent),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () => _copyVersion(context),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copy version info'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const AppSectionLabel('Reading version numbers'),
          const AppGlassCard(
            child: Column(
              children: [
                _Rule(
                  'MAJOR',
                  '2.0.0',
                  'Large changes. You may need to do something after updating.',
                ),
                SizedBox(height: 12),
                _Rule(
                  'MINOR',
                  '1.2.0',
                  'New features. Everything you already use keeps working.',
                ),
                SizedBox(height: 12),
                _Rule('PATCH', '1.1.1', 'Bug fixes and small tweaks.'),
                SizedBox(height: 14),
                AppDivider(),
                SizedBox(height: 12),
                Text(
                  'The build number goes up with every build, even when the '
                  'version stays the same.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white70,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const AppSectionLabel('Release notes'),
          for (var i = 0; i < AppInfo.releaseNotes.length; i++) ...[
            _ReleaseCard(note: AppInfo.releaseNotes[i], isLatest: i == 0),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  final ReleaseNote note;
  final bool isLatest;

  const _ReleaseCard({required this.note, required this.isLatest});

  @override
  Widget build(BuildContext context) {
    return AppGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'v${note.version}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              if (isLatest) const _Chip('Latest', Colors.greenAccent),
              const Spacer(),
              Text(
                note.date,
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            note.summary,
            style: const TextStyle(
              fontSize: 13,
              color: Colors.white70,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          const AppDivider(),
          const SizedBox(height: 12),
          for (var i = 0; i < note.changes.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == note.changes.length - 1 ? 0 : 12,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 78, child: _tag(note.changes[i].type)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      note.changes[i].text,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _tag(ChangeType type) {
    switch (type) {
      case ChangeType.added:
        return const Align(
          alignment: Alignment.topLeft,
          child: _Chip('NEW', Colors.greenAccent),
        );
      case ChangeType.improved:
        return const Align(
          alignment: Alignment.topLeft,
          child: _Chip('IMPROVED', Colors.lightBlueAccent),
        );
      case ChangeType.fixed:
        return const Align(
          alignment: Alignment.topLeft,
          child: _Chip('FIXED', Colors.orangeAccent),
        );
    }
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;

  const _Chip(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  final String name;
  final String example;
  final String body;

  const _Rule(this.name, this.example, this.body);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 64,
          child: Text(
            name,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Colors.greenAccent,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$example  ',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                TextSpan(
                  text: body,
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
      ],
    );
  }
}
