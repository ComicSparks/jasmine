import 'package:flutter/material.dart';

class PagerCapsule extends StatelessWidget {
  final int page;
  final int pages;
  final bool quiet;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onJump;

  const PagerCapsule({
    super.key,
    required this.page,
    required this.pages,
    this.quiet = false,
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
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: quiet ? FontWeight.w500 : FontWeight.w600,
                color: enabled ? textColor : mute,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 42,
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(
        color: quiet ? Colors.transparent : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: quiet
              ? scheme.outlineVariant.withValues(alpha: .22)
              : scheme.outlineVariant.withValues(alpha: .4),
        ),
        boxShadow: quiet
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Row(
        children: [
          side('‹ 上一页', page > 1, onPrev),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onJump,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 72),
              child: Center(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$page',
                        style: TextStyle(
                          fontSize: 15,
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
          side('下一页 ›', page < pages, onNext),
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
