import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/repositories/party_repository.dart';
import '../../domain/entities/party.dart';
import '../bloc/party_bloc.dart';
import '../bloc/party_event.dart';
import '../bloc/party_state.dart';
import 'party_detail_page.dart';

class PartyListPage extends StatelessWidget {
  const PartyListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          PartyBloc(PartyRepository(ApiClient()))..add(const PartiesLoadRequested()),
      child: const _PartyListView(),
    );
  }
}

class _PartyListView extends StatelessWidget {
  const _PartyListView();

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(colors: colors),
            Expanded(
              child: BlocBuilder<PartyBloc, PartyState>(
                builder: (context, state) {
                  if (state.status == PartyStatus.loading ||
                      state.status == PartyStatus.initial) {
                    return Center(
                      child: CircularProgressIndicator(color: colors.accent),
                    );
                  }
                  if (state.status == PartyStatus.error) {
                    return _ErrorView(
                      message: state.errorMessage ?? 'Error loading parties',
                      colors: colors,
                      onRetry: () => context
                          .read<PartyBloc>()
                          .add(const PartiesLoadRequested()),
                    );
                  }
                  return _PartyGrid(parties: state.parties, colors: colors);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final AppColorScheme colors;
  const _Header({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Icon(Icons.arrow_back_ios_new, size: 18, color: colors.ink),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text('Explore Parties',
                style: AppTypography.headline(colors.ink, size: 20)),
          ),
        ],
      ),
    );
  }
}

class _PartyGrid extends StatelessWidget {
  final List<Party> parties;
  final AppColorScheme colors;

  const _PartyGrid({required this.parties, required this.colors});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: parties.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) => _PartyTile(
        party: parties[i],
        colors: colors,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PartyDetailPage(party: parties[i]),
          ),
        ),
      ),
    );
  }
}

class _PartyTile extends StatelessWidget {
  final Party party;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _PartyTile({
    required this.party,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final leanColor = colors.leaningColor(party.leanLabel);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            _PartyAvatar(party: party, leanColor: leanColor),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(party.name,
                      style: AppTypography.bodyMed(colors.ink),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    party.ideologySummary ?? party.partyType ?? '',
                    style: AppTypography.caption(colors.inkSoft),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _LeanBadge(label: party.leanLabel, color: leanColor),
                const SizedBox(height: 4),
                if (party.partyType != null)
                  Text(
                    party.partyType!,
                    style: AppTypography.caption(colors.inkFaint)
                        .copyWith(fontSize: 10),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PartyAvatar extends StatelessWidget {
  final Party party;
  final Color leanColor;

  const _PartyAvatar({required this.party, required this.leanColor});

  @override
  Widget build(BuildContext context) {
    final abbr = party.abbreviation ?? party.partyCode.substring(0, 2);
    final fallback = Text(abbr, style: AppTypography.bodyMed(leanColor, size: 13));

    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: leanColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: leanColor.withValues(alpha: 0.3)),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: party.logoImageUrl != null
          ? CachedNetworkImage(
              imageUrl: party.logoImageUrl!,
              width: 46,
              height: 46,
              fit: BoxFit.cover,
              errorWidget: (ctx, url, err) => fallback,
            )
          : fallback,
    );
  }
}

class _LeanBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _LeanBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: AppTypography.caption(color).copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final AppColorScheme colors;
  final VoidCallback onRetry;

  const _ErrorView({
    required this.message,
    required this.colors,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: colors.inkFaint),
            const SizedBox(height: 12),
            Text(message,
                style: AppTypography.body(colors.inkSoft),
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('Retry', style: AppTypography.bodyMed(colors.onAccent)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
