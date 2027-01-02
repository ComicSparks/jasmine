import 'package:flutter/material.dart';

import 'text_tabs.dart';

class PagerCapsule extends StatelessWidget {
  final int page;
  final int pages;
  final bool quiet;
  final bool divided;
  final bool compact;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onJump;

  const PagerCapsule({
    super.key,
    required this.page,
    required this.pages,
    this.quiet = false,
    this.divided = true,
    this.compact = false,
    this.onPrev,
    this.onNext,
    this.onJump,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textColor = quiet ? scheme.onSurfaceVariant : scheme.onSurface;
    final mute = scheme.onSurface.withOpacity(.35);
    Widget side(String text, bool enabled, VoidCallback? onTap) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: quiet ? FontWeight.w500 : FontWeight.w600,
              color: enabled ? textColor : mute,
            ),
          ),
        ),
      );
    }

    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: divided
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  width: .6,
                  style: BorderStyle.solid,
                  color: softDividerColor(context),
                ),
              ),
            )
          : null,
      child: Row(
        children: [
          side(compact ? '‹' : '‹ 上一页', page > 1, onPrev),
          if (compact)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onJump,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$page',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              quiet ? FontWeight.w600 : FontWeight.w700,
                          color: quiet
                              ? scheme.onSurfaceVariant
                              : scheme.primary,
                        ),
                      ),
                      TextSpan(
                        text: ' / $pages',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onJump,
                child: Center(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$page',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                quiet ? FontWeight.w600 : FontWeight.w700,
                            color: quiet
                                ? scheme.onSurfaceVariant
                                : scheme.primary,
                          ),
                        ),
                        TextSpan(
                          text: ' / $pages',
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          side(compact ? '›' : '下一页 ›', page < pages, onNext),
          if (compact) const Spacer(),
        ],
      ),
    );
  }
}

class NextPageCapsule extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final bool busy;
  final bool enabled;

  const NextPageCapsule({
    super.key,
    required this.text,
    this.onTap,
    this.busy = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = enabled && !busy;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Material(
        color: Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .22)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: active ? onTap : null,
          child: SizedBox(
            height: 42,
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.primary,
                      ),
                    )
                  : Text(
                      text,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: active
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface.withOpacity(.35),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
