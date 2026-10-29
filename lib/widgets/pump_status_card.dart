import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class PumpStatusCard extends StatelessWidget {
  final int pumpNumber;
  final bool isActive;

  const PumpStatusCard({
    super.key,
    required this.pumpNumber,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppPalette.of(context).panel,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Row 1: icon + title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color:
                        isActive
                            ? AppPalette.of(context).ink.withValues(alpha: 0.2)
                            : AppPalette.of(context).ink.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.water_drop,
                    color:
                        isActive
                            ? AppPalette.of(context).ink
                            : AppPalette.of(context).muted,
                    size: 18,
                  ),
                ),
                Flexible(
                  child: Text(
                    'Pump $pumpNumber',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppPalette.of(context).muted,
                    ),
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Row 2: status badge + animated dot
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color:
                        isActive
                            ? AppPalette.of(context).ink.withValues(alpha: 0.2)
                            : AppPalette.of(context).ink.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isActive ? 'ON' : 'OFF',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w500,
                      color:
                          isActive
                              ? AppPalette.of(context).ink
                              : AppPalette.of(context).muted,
                    ),
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeInOut,
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        isActive
                            ? AppPalette.of(context).ink
                            : AppPalette.of(context).muted,
                    boxShadow:
                        isActive
                            ? [
                              BoxShadow(
                                color: AppPalette.of(
                                  context,
                                ).ink.withValues(alpha: 0.5),
                                blurRadius: 4,
                                spreadRadius: 1,
                              ),
                            ]
                            : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
