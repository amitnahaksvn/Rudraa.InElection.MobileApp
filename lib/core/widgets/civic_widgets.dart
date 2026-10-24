import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/keyboard.dart';
import '../localization/app_localizations.dart';

AppColorScheme civicColors(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppColorScheme.dark
    : AppColorScheme.light;

/// Shared hierarchy for the civic modules. Content stays readable on tablets.
class CivicHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  const CivicHeader({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final back = Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The way back sits on the title's line, level with it.
          Row(
            children: [
              if (back)
                IconButton(
                  tooltip: tr('Back'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.headline(c.ink, size: 28),
                ),
              ),
            ],
          ),
          // The button already leaves room beneath the title.
          if (!back) const SizedBox(height: 6),
          Padding(
            padding: EdgeInsets.only(left: back ? 56 : 8),
            child: Text(
              subtitle,
              style: AppTypography.body(c.inkSoft, size: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class CivicFilters<T> extends StatelessWidget {
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;
  const CivicFilters({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: options.entries
            .map(
              (e) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: selected == e.key,
                  showCheckmark: false,
                  shape: const StadiumBorder(),
                  selectedColor: civicColors(context).ink,
                  backgroundColor: civicColors(context).surface,
                  checkmarkColor: civicColors(context).accent,
                  labelStyle: AppTypography.bodyMed(
                    selected == e.key
                        ? civicColors(context).surface
                        : civicColors(context).inkSoft,
                    size: 13,
                  ),
                  side: BorderSide(
                    color: selected == e.key
                        ? civicColors(context).ink
                        : civicColors(context).border,
                  ),
                  onSelected: (_) => onSelected(e.key),
                ),
              ),
            )
            .toList(),
      ),
    ),
  );
}

class CivicSearch extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final ValueChanged<String>? onSubmitted;
  const CivicSearch({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
    this.onSubmitted,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: TextField(
      onTapOutside: dismissKeyboard,
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      style: AppTypography.body(civicColors(context).ink, size: 14),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controller == null
            ? null
            : ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller!,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: tr('Clear search'),
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () {
                          controller!.clear();
                          onChanged('');
                        },
                      ),
              ),
        filled: true,
        fillColor: civicColors(context).surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: civicColors(context).border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: civicColors(context).accent,
            width: 1.5,
          ),
        ),
      ),
    ),
  );
}

/// Secondary explanations remain available without competing with records.
class CivicHelp extends StatelessWidget {
  final String title, text;
  const CivicHelp({super.key, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        visualDensity: VisualDensity.compact,
        leading: Icon(Icons.info_outline_rounded, size: 18, color: c.inkSoft),
        title: Text(title, style: AppTypography.caption(c.inkSoft)),
        children: [Text(text, style: AppTypography.body(c.inkSoft, size: 13))],
      ),
    );
  }
}

class CivicMetric extends StatelessWidget {
  final String value, label;
  final Color? color;
  const CivicMetric({
    super.key,
    required this.value,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: AppTypography.headline(color ?? c.ink, size: 21)),
        const SizedBox(height: 5),
        Text(
          label,
          style: AppTypography.caption(c.inkSoft).copyWith(fontSize: 12),
        ),
      ],
    );
  }
}

/// The same personal-support entry point on Explore and in the scheme library.
class CivicSupportBanner extends StatelessWidget {
  final VoidCallback onTap;
  final bool compact;
  const CivicSupportBanner({
    super.key,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFF0A5756),
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: compact
            ? Row(
                children: [
                  const Icon(
                    Icons.volunteer_activism_outlined,
                    color: Color(0xFFBDE9DE),
                    size: 28,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Find support for you',
                          style: AppTypography.headline(Colors.white, size: 18),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Check my eligibility',
                          style: AppTypography.caption(const Color(0xFFD2E9E7)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.volunteer_activism_outlined,
                    color: Color(0xFFBDE9DE),
                    size: 30,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Find support for you',
                    style: AppTypography.headline(Colors.white, size: 24),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Discover schemes that could fit your life.',
                    style: AppTypography.body(
                      const Color(0xFFD2E9E7),
                      size: 14,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Check my eligibility',
                          style: AppTypography.bodyMed(Colors.white, size: 14),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ],
                  ),
                ],
              ),
      ),
    ),
  );
}

class CivicMessage extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback? onRetry;
  const CivicMessage({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
  });
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            onRetry == null ? Icons.manage_search : Icons.cloud_off_outlined,
            size: 36,
            color: civicColors(context).accent,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.headline(civicColors(context).ink, size: 19),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(tr('Try again')),
            ),
          ],
        ],
      ),
    ),
  );
}

class CivicNote extends StatelessWidget {
  final String text;
  final IconData icon;
  const CivicNote(this.text, {super.key, this.icon = Icons.info_outline});
  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: c.accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: AppTypography.body(c.inkSoft, size: 13)),
          ),
        ],
      ),
    );
  }
}

/// A shared reading width for full-page civic browsing on larger displays.
class CivicViewport extends StatelessWidget {
  final Widget child;
  const CivicViewport({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 840),
      child: child,
    ),
  );
}
