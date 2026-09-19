import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 20, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (Navigator.of(context).canPop())
            IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.headline(c.ink, size: 26)),
                const SizedBox(height: 6),
                Text(subtitle, style: AppTypography.body(c.inkSoft, size: 13)),
              ],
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
  Widget build(BuildContext context) => SingleChildScrollView(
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
                selectedColor: civicColors(context).accentSoft,
                backgroundColor: civicColors(context).surface,
                checkmarkColor: civicColors(context).accent,
                labelStyle: AppTypography.bodyMed(
                  selected == e.key
                      ? civicColors(context).accent
                      : civicColors(context).inkSoft,
                  size: 13,
                ),
                side: BorderSide(
                  color: selected == e.key
                      ? civicColors(context).accent
                      : civicColors(context).border,
                ),
                onSelected: (_) => onSelected(e.key),
              ),
            ),
          )
          .toList(),
    ),
  );
}

class CivicSearch extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  const CivicSearch({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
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
              label: const Text('Try again'),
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
