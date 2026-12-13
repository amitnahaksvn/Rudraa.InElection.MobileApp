import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/english_date.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../data/comment_repository.dart';
import '../domain/comment.dart';
import '../../../core/widgets/app_back_button.dart';

/// The commenters the reader has blocked, to unblock from. Blocking is done
/// from a comment's menu.
class BlockedAccountsPage extends StatefulWidget {
  final CommentRepository? repository;
  const BlockedAccountsPage({super.key, this.repository});

  @override
  State<BlockedAccountsPage> createState() => _BlockedAccountsPageState();
}

class _BlockedAccountsPageState extends State<BlockedAccountsPage> {
  late final CommentRepository _repo =
      widget.repository ?? CommentRepository.shared;
  List<BlockedCommenter>? _blocked;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final list = await _repo.getBlocked();
      if (mounted) setState(() => _blocked = list);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _unblock(BlockedCommenter b) async {
    try {
      await _repo.unblock(b.userId);
      if (!mounted) return;
      setState(
        () => _blocked = [
          for (final x in _blocked ?? const <BlockedCommenter>[])
            if (x.userId != b.userId) x,
        ],
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(tr('Something went wrong. Please try again.')),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final blocked = _blocked;
    return Scaffold(
      backgroundColor: c.page,
      appBar: AppBar(
        backgroundColor: c.page,
        foregroundColor: c.ink,
        leading: appBarBack(context),
        title: Text(
          tr('Blocked accounts'),
          style: GoogleFonts.publicSans(fontWeight: FontWeight.w700),
        ),
      ),
      body: _failed
          ? Center(
              child: TextButton(onPressed: _load, child: Text(tr('Try again'))),
            )
          : blocked == null
          ? const Center(child: CircularProgressIndicator())
          : blocked.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  tr('You haven’t blocked anyone.'),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 15),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: blocked.length,
              separatorBuilder: (_, _) => Divider(height: 1, color: c.border),
              itemBuilder: (context, i) {
                final b = blocked[i];
                return ListTile(
                  key: ValueKey('blocked:${b.userId}'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: c.accentSoft,
                    child: Icon(Icons.block, color: c.accent),
                  ),
                  title: Text(
                    b.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.publicSans(
                      color: c.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    englishDate('d MMM y').format(b.blockedAt),
                    style: GoogleFonts.publicSans(
                      color: c.inkSoft,
                      fontSize: 12.5,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: () => _unblock(b),
                    child: Text(tr('Unblock')),
                  ),
                );
              },
            ),
    );
  }
}
