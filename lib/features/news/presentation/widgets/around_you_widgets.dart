import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/around_you.dart';

/// The state Around You is showing, over the top of its stories; a tap changes it.
class AroundYouChip extends StatelessWidget {
  static const chipKey = ValueKey('aroundYouState');

  const AroundYouChip({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: AroundYou.state,
    builder: (context, state, _) => state == null
        ? const SizedBox.shrink()
        : Semantics(
            button: true,
            child: Material(
              key: chipKey,
              color: const Color(0xE6031E30),
              shape: const StadiumBorder(
                side: BorderSide(color: Color(0x994FD0E4)),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => pickAroundYouState(context),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.place_rounded,
                        size: 18,
                        color: Color(0xFF4FD0E4),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${localName(state)} · ${tr('Change')}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
  );
}

/// What Around You shows with no state: a way to share one, or pick one.
class AroundYouAsk extends StatelessWidget {
  final AppColorScheme colors;

  const AroundYouAsk({super.key, required this.colors});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.place_outlined, size: 40, color: colors.accent),
          const SizedBox(height: 12),
          Text(
            tr('See the news from your state'),
            textAlign: TextAlign.center,
            style: AppTypography.body(colors.ink, size: 17),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => useAroundYouLocation(context),
            child: Text(tr('Use my location')),
          ),
          TextButton(
            onPressed: () => pickAroundYouState(context),
            child: Text(tr('Choose your state')),
          ),
        ],
      ),
    ),
  );
}

Future<void> useAroundYouLocation(BuildContext context) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (await AroundYou.useLocation()) return;
  messenger?.showSnackBar(
    SnackBar(
      content: Text(tr('Location is unavailable. Choose your state instead.')),
    ),
  );
}

/// The list of states, with the phone's own location first.
Future<void> pickAroundYouState(BuildContext context) async {
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SizedBox(
      height: MediaQuery.sizeOf(sheet).height * 0.7,
      child: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.my_location_rounded),
            title: Text(tr('Use my location')),
            onTap: () => Navigator.pop(sheet, ''),
          ),
          for (final name in AroundYou.states)
            ListTile(
              title: Text(localName(name)),
              selected: name == AroundYou.state.value,
              trailing: name == AroundYou.state.value
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.pop(sheet, name),
            ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  if (picked.isEmpty) {
    await useAroundYouLocation(context);
  } else {
    await AroundYou.choose(picked);
  }
}
