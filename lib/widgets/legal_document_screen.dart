// Shared layout for the terms and privacy policy.

import 'package:flutter/material.dart';

import 'app_ui.dart';

class LegalInfo {
  LegalInfo._();

  static const String contactEmail = 'irrigauge@gmail.com';

  /// Update the date when either document changes.
  static const String lastUpdated = 'September 05, 2026';
}

/// List item with a bold introductory label.
class LegalPoint {
  final String lead;
  final String text;

  const LegalPoint(this.lead, this.text);
}

class LegalSection {
  final String title;
  final List<String> paragraphs;
  final List<LegalPoint> points;

  /// Paragraphs displayed after the list.
  final List<String> after;

  const LegalSection(
    this.title, {
    this.paragraphs = const [],
    this.points = const [],
    this.after = const [],
  });
}

class LegalDocumentScreen extends StatelessWidget {
  final String title;
  final String intro;
  final List<LegalSection> sections;

  /// Optional link between the terms and privacy policy.
  final Widget? footer;

  const LegalDocumentScreen({
    super.key,
    required this.title,
    required this.intro,
    required this.sections,
    this.footer,
  });

  static const TextStyle _body = TextStyle(
    fontSize: 13.5,
    height: 1.55,
    color: Color(0xE0FFFFFF),
  );

  @override
  Widget build(BuildContext context) {
    return SubPageScaffold(
      title: title,
      child: SelectionArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Last updated ${LegalInfo.lastUpdated}',
                style: TextStyle(fontSize: 12, color: Colors.white60),
              ),
            ),
            const SizedBox(height: 12),
            AppGlassCard(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(intro, style: _body),
                  for (var i = 0; i < sections.length; i++) ...[
                    const SizedBox(height: 24),
                    _SectionView(number: i + 1, section: sections[i]),
                  ],
                ],
              ),
            ),
            if (footer != null) ...[const SizedBox(height: 20), footer!],
          ],
        ),
      ),
    );
  }
}

class _SectionView extends StatelessWidget {
  final int number;
  final LegalSection section;

  const _SectionView({required this.number, required this.section});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$number. ${section.title}',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        for (final p in section.paragraphs) _paragraph(p),
        for (final point in section.points) _PointRow(point: point),
        for (final p in section.after) _paragraph(p),
      ],
    );
  }

  Widget _paragraph(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: LegalDocumentScreen._body),
  );
}

class _PointRow extends StatelessWidget {
  final LegalPoint point;

  const _PointRow({required this.point});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 9, right: 10),
            child: Container(
              width: 4,
              height: 4,
              decoration: const BoxDecoration(
                color: Colors.white54,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${point.lead} ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  TextSpan(text: point.text),
                ],
              ),
              style: LegalDocumentScreen._body,
            ),
          ),
        ],
      ),
    );
  }
}

class LegalCrossLink extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const LegalCrossLink({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: AppTile(icon: icon, title: title, onTap: onTap),
    );
  }
}
