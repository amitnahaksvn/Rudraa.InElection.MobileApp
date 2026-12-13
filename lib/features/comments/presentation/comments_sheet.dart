import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../auth/presentation/pages/phone_page.dart';
import '../data/comment_repository.dart';
import '../data/comments_realtime.dart';
import '../../profile/presentation/cubit/profile_cubit.dart';
import '../domain/comment.dart';
import '../../../core/localization/app_localizations.dart';
import 'comment_translation.dart';
import 'comments_cubit.dart';

/// The most a comment may hold; the API refuses more.
const int _maxLength = 2200;

/// Quick reactions above the keyboard, as Instagram offers them. The heart is
/// one that is always drawn as a coloured emoji: the red-heart character is
/// drawn as plain text, white or black, on iOS.
const _quickEmoji = ['💗', '🙌', '🔥', '👏', '😢', '😍', '😮', '😂'];

/// Opens [articleId]'s comments over the current screen. [repository] and
/// [realtime] are for tests; the sheet otherwise talks to the live API, and
/// follows other people's comments as they are posted.
Future<void> showCommentsSheet(
  BuildContext context,
  String articleId, {
  CommentRepository? repository,
  CommentsRealtime? realtime,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  builder: (_) => BlocProvider(
    create: (_) =>
        CommentsCubit(
            articleId,
            repository,
            realtime ?? SignalRCommentsRealtime(),
          )
          ..load()
          ..startRealtime(),
    child: const _CommentsSheet(),
  ),
);

class _CommentsSheet extends StatelessWidget {
  const _CommentsSheet();

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scroll) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        child: Padding(
          // The sheet rides above the keyboard.
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          // Its own Scaffold, so a message lands above the composer rather than
          // under the sheet.
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            backgroundColor: colors.surface,
            body: BlocListener<CommentsCubit, CommentsState>(
              listenWhen: (a, b) => a.notice != b.notice && b.notice != null,
              listener: (context, state) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(tr(state.notice!))));
                context.read<CommentsCubit>().clearNotice();
              },
              child: Column(
                children: [
                  _Header(colors: colors),
                  Divider(height: 1, color: colors.border),
                  Expanded(
                    child: _CommentList(scroll: scroll, colors: colors),
                  ),
                  Divider(height: 1, color: colors.border),
                  _Composer(colors: colors),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The width of the slot on each side of the title: wide enough for the sort control.
const double _sortSlot = 96;

class _Header extends StatelessWidget {
  final AppColorScheme colors;
  const _Header({required this.colors});

  @override
  Widget build(BuildContext context) {
    final sort = context.select((CommentsCubit c) => c.state.sort);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(top: 10, bottom: 6),
          decoration: BoxDecoration(
            color: colors.inkFaint.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        // The title centred, as on Instagram, with the sort at the right edge. Both
        // sides have a slot of the same width, so the title stays in the middle and
        // the sort can never land on top of it.
        SizedBox(
          height: 44,
          child: Row(
            children: [
              const SizedBox(width: _sortSlot),
              Expanded(
                child: Center(
                  child: Text(
                    tr('Comments'),
                    style: TextStyle(
                      color: colors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: _sortSlot,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: PopupMenuButton<CommentSort>(
                    tooltip: tr('Sort comments'),
                    initialValue: sort,
                    position: PopupMenuPosition.under,
                    onSelected: (s) {
                      if (s != sort) {
                        context.read<CommentsCubit>().load(sort: s);
                      }
                    },
                    itemBuilder: (_) => [
                      for (final s in CommentSort.values)
                        PopupMenuItem(value: s, child: Text(tr(s.label))),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            tr(sort.label),
                            style: TextStyle(
                              color: colors.accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Icon(
                            Icons.keyboard_arrow_down,
                            size: 18,
                            color: colors.accent,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommentList extends StatelessWidget {
  final ScrollController scroll;
  final AppColorScheme colors;
  const _CommentList({required this.scroll, required this.colors});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CommentsCubit>();
    return BlocBuilder<CommentsCubit, CommentsState>(
      builder: (context, state) {
        if (state.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.failed) {
          return _Message(
            colors: colors,
            title: tr('Couldn’t load comments'),
            body: tr('Check your connection and try again.'),
            action: TextButton(onPressed: cubit.load, child: Text(tr('Retry'))),
          );
        }
        if (state.items.isEmpty) {
          return _Message(
            colors: colors,
            title: tr('No comments yet'),
            body: state.isClosed
                ? tr('Comments are turned off for this story.')
                : tr('Start the conversation.'),
          );
        }
        final pending = state.pending.length;
        return Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.extentAfter < 300) cubit.loadMore();
                // New comments appear on their own only for a reader at the top.
                cubit.setAtTop(n.metrics.pixels <= 80);
                return false;
              },
              child: ListView.builder(
                controller: scroll,
                padding: const EdgeInsets.only(top: 10, bottom: 10),
                itemCount: state.items.length + (state.loadingMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i >= state.items.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    );
                  }
                  final comment = state.items[i];
                  return _Thread(
                    comment: comment,
                    replies: state.replies[comment.id],
                    colors: colors,
                  );
                },
              ),
            ),
            // A comment someone just posted, which has come in at the top on its own: a small
            // message that goes by itself, like the one Facebook gives.
            if (state.fresh > 0 && pending == 0)
              Positioned(
                top: 6,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: _FreshComment(count: state.fresh, colors: colors),
                  ),
                ),
              ),
            // Comments other people posted meanwhile wait behind this, so the list never
            // moves under the reader; tapping it brings them in and returns to the top.
            if (pending > 0)
              Positioned(
                top: 6,
                left: 0,
                right: 0,
                child: Center(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: () {
                      cubit.showPending();
                      if (scroll.hasClients) {
                        scroll.animateTo(
                          0,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                    icon: const Icon(Icons.arrow_upward, size: 16),
                    label: Text(
                      pending == 1 ? '1 new comment' : '$pending new comments',
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The small message over the list when a new comment has just arrived.
class _FreshComment extends StatelessWidget {
  final int count;
  final AppColorScheme colors;
  const _FreshComment({required this.count, required this.colors});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOut,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, -8 * (1 - t)), child: child),
    ),
    child: Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.accent,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.mode_comment_outlined,
                size: 14,
                color: colors.onAccent,
              ),
              const SizedBox(width: 6),
              Text(
                count == 1
                    ? tr('New comment')
                    : trf('{n} new comments', {'n': '$count'}),
                style: TextStyle(
                  color: colors.onAccent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  final AppColorScheme colors;
  final String title;
  final String body;
  final Widget? action;
  const _Message({
    required this.colors,
    required this.title,
    required this.body,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.ink,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.inkFaint, fontSize: 14),
          ),
          if (action != null) action!,
        ],
      ),
    ),
  );
}

/// A top-level comment with its replies underneath, Instagram-style: a
/// "View N replies" line that opens them, indented, and "Hide" to close.
class _Thread extends StatelessWidget {
  final Comment comment;
  final RepliesState? replies;
  final AppColorScheme colors;
  const _Thread({required this.comment, this.replies, required this.colors});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CommentsCubit>();
    final r = replies ?? const RepliesState();
    final remaining = comment.replyCount - r.items.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CommentTile(comment: comment, colors: colors),
        if (comment.replyCount > 0)
          Padding(
            padding: const EdgeInsets.only(left: 64, bottom: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (r.expanded)
                  for (final reply in r.items)
                    _CommentTile(comment: reply, colors: colors, small: true),
                if (r.loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (!r.expanded)
                  _ReplyLink(
                    colors: colors,
                    label: comment.replyCount == 1
                        ? tr('View 1 reply')
                        : trf('View {n} replies', {
                            'n': '${comment.replyCount}',
                          }),
                    onTap: () => cubit.toggleReplies(comment),
                  )
                else ...[
                  if (r.hasMore && remaining > 0)
                    _ReplyLink(
                      colors: colors,
                      label: remaining == 1
                          ? tr('View 1 more reply')
                          : trf('View {n} more replies', {'n': '$remaining'}),
                      onTap: () => cubit.loadMoreReplies(comment),
                    ),
                  _ReplyLink(
                    colors: colors,
                    label: tr('Hide replies'),
                    onTap: () => cubit.toggleReplies(comment),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ReplyLink extends StatelessWidget {
  final AppColorScheme colors;
  final String label;
  final VoidCallback onTap;
  const _ReplyLink({
    required this.colors,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 24, height: 1, color: colors.inkFaint),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: colors.inkFaint,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

class _CommentTile extends StatelessWidget {
  final Comment comment;
  final AppColorScheme colors;
  final bool small;
  const _CommentTile({
    required this.comment,
    required this.colors,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CommentsCubit>();
    final closed = context.select((CommentsCubit c) => c.state.isClosed);
    final c = comment;
    final faint = TextStyle(color: colors.inkFaint, fontSize: 12);
    return InkWell(
      onLongPress: () => _showOptions(context, c),
      child: Padding(
        // Tighter on a reply, and under a comment: the "Reply" word and the replies link below
        // each bring their own tap padding, which together left a wide gap.
        padding: EdgeInsets.fromLTRB(
          small ? 0 : 16,
          small ? 6 : 8,
          12,
          small ? 4 : 2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Avatar(name: c.authorName, size: small ? 26 : 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name and time on a line of their own, the text under them,
                  // and the options at its end for anyone who doesn't think to
                  // press and hold.
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          c.authorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(timeAgo(c.createdAt), style: faint),
                      // Pinned comments sit above all the others in either order, so
                      // say so in words rather than leave it to a small icon.
                      if (c.isPinned) ...[
                        const SizedBox(width: 8),
                        Icon(Icons.push_pin, size: 12, color: colors.inkFaint),
                        const SizedBox(width: 2),
                        Text(tr('Pinned'), style: faint),
                      ],
                      const SizedBox(width: 4),
                      Semantics(
                        button: true,
                        label: tr('More options'),
                        child: GestureDetector(
                          key: const ValueKey('comment-more'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _showOptions(context, c),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.more_horiz,
                              size: 16,
                              color: colors.inkFaint,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  TranslatableCommentText(
                    comment: c,
                    colors: colors,
                    style: TextStyle(
                      color: colors.ink,
                      fontSize: 14,
                      height: 1.35,
                    ),
                    prefix: c.replyToName == null
                        ? null
                        : TextSpan(
                            text: '@${c.replyToName} ',
                            style: TextStyle(
                              color: colors.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (!closed)
                        GestureDetector(
                          // A little taller than the word, so it is easy to hit.
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _guarded(context, () {
                            cubit.startReply(c);
                            _composerFocus.requestFocus();
                          }),
                          child: Padding(
                            padding: const EdgeInsets.only(
                              top: 4,
                              bottom: 4,
                              right: 16,
                            ),
                            child: Text(
                              tr('Reply'),
                              style: faint.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      if (c.isEdited)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(tr('Edited'), style: faint),
                        ),
                      if (c.isHidden)
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              tr('Under review — only you see this'),
                              overflow: TextOverflow.ellipsis,
                              style: faint,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            // The reactions at the right edge: dislike, then the heart with its
            // count under it. Only the reader's own dislike is shown; the tally
            // is not published.
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () =>
                        _guarded(context, () => cubit.toggleDislike(c)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
                      child: Icon(
                        c.dislikedByMe
                            ? Icons.thumb_down
                            : Icons.thumb_down_off_alt_outlined,
                        size: 17,
                        color: c.dislikedByMe ? colors.accent : colors.inkFaint,
                      ),
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _guarded(context, () => cubit.toggleLike(c)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                      child: SizedBox(
                        width: 24,
                        child: Column(
                          children: [
                            Icon(
                              c.likedByMe
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              size: 19,
                              color: c.likedByMe
                                  ? const Color(0xFFE53950)
                                  : colors.inkFaint,
                            ),
                            if (c.likeCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Text(
                                  '${c.likeCount}',
                                  style: TextStyle(
                                    color: colors.inkFaint,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The comment's menu, from the ⋯ or a long press: copy for anyone, edit and
/// delete on your own comment, report and block on someone else's.
Future<void> _showOptions(BuildContext context, Comment c) async {
  final cubit = context.read<CommentsCubit>();
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.copy),
            title: Text(tr('Copy')),
            onTap: () => Navigator.pop(sheet, 'copy'),
          ),
          if (c.isMine) ...[
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(tr('Edit')),
              onTap: () => Navigator.pop(sheet, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(tr('Delete')),
              onTap: () => Navigator.pop(sheet, 'delete'),
            ),
          ] else ...[
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(tr('Report')),
              onTap: () => Navigator.pop(sheet, 'report'),
            ),
            if (c.authorId.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.block),
                title: Text(tr('Block')),
                onTap: () => Navigator.pop(sheet, 'block'),
              ),
          ],
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case 'copy':
      await Clipboard.setData(ClipboardData(text: c.body));
    case 'edit':
      final text = await _askText(context, tr('Edit comment'), c.body);
      if (text != null) await cubit.edit(c, text);
    case 'delete':
      final sure = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(tr('Delete comment?')),
          content: c.isReply
              ? null
              : Text(tr('Its replies will be removed too.')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: Text(tr('Cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(tr('Delete')),
            ),
          ],
        ),
      );
      if (sure == true) await cubit.delete(c);
    case 'report':
      await _guarded(context, () async {
        final reason = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder: (sheet) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    tr('Why are you reporting this?'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final e in commentReportReasons.entries)
                  ListTile(
                    title: Text(tr(e.value)),
                    onTap: () => Navigator.pop(sheet, e.key),
                  ),
              ],
            ),
          ),
        );
        if (reason != null) await cubit.report(c, reason);
      });
    case 'block':
      await _guarded(context, () async {
        final sure = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: Text(trf('Block {name}?', {'name': c.authorName})),
            content: Text(
              tr(
                'You won’t see their comments or replies, and they won’t be told. You can unblock them any time from Blocked accounts.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: Text(tr('Cancel')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(d, true),
                child: Text(tr('Block')),
              ),
            ],
          ),
        );
        if (sure == true) await cubit.block(c);
      });
  }
}

Future<String?> _askText(BuildContext context, String title, String initial) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: _maxLength,
        minLines: 1,
        maxLines: 6,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: Text(tr('Cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(d, controller.text),
          child: Text(tr('Save')),
        ),
      ],
    ),
  );
}

/// Runs [action] for a signed-in reader; a guest is taken to sign in first.
/// Reading is open to everyone, writing is not.
Future<void> _guarded(
  BuildContext context,
  FutureOr<void> Function() action,
) async {
  if (TokenStorage.isAuthenticated) {
    await action();
    return;
  }
  final signedIn = await Navigator.of(
    context,
  ).push<bool>(MaterialPageRoute(builder: (_) => const PhonePage()));
  if (signedIn == true && context.mounted) {
    // Reload, so the comments know who is reading now: their own are theirs,
    // their likes are filled in.
    await context.read<CommentsCubit>().load();
  }
}

final FocusNode _composerFocus = FocusNode();

class _Composer extends StatefulWidget {
  final AppColorScheme colors;
  const _Composer({required this.colors});

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    // The emoji strip shows while the reader is typing, and not otherwise.
    _composerFocus.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _composerFocus.removeListener(_onFocus);
    _controller.dispose();
    super.dispose();
  }

  void _insert(String emoji) {
    final sel = _controller.selection;
    final text = _controller.text;
    final at = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    _controller.value = TextEditingValue(
      text: text.replaceRange(at, end, emoji),
      selection: TextSelection.collapsed(offset: at + emoji.length),
    );
  }

  Future<void> _post() async {
    final cubit = context.read<CommentsCubit>();
    final posted = await cubit.post(_controller.text);
    if (posted) {
      _controller.clear();
      if (mounted) FocusScope.of(context).unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final state = context.watch<CommentsCubit>().state;

    if (state.isClosed) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            tr('Comments are turned off for this story.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.inkSoft),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: ValueListenableBuilder<int>(
        valueListenable: TokenStorage.changes,
        builder: (context, _, _) {
          if (!TokenStorage.isAuthenticated) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => _guarded(context, () {}),
                  child: Text(tr('Sign in to join the conversation')),
                ),
              ),
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Quick reactions, only while typing. The slot is always in the
              // column — empty, and collapsed, otherwise — so the text field below
              // keeps its place and its focus when the strip comes and goes.
              AnimatedSize(
                duration: const Duration(milliseconds: 150),
                alignment: Alignment.topCenter,
                child: _composerFocus.hasFocus
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final e in _quickEmoji)
                              InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => _insert(e),
                                child: Padding(
                                  padding: const EdgeInsets.all(3),
                                  child: Text(
                                    e,
                                    style: const TextStyle(fontSize: 22),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Whose comment this will be, as on Instagram.
                    Padding(
                      padding: const EdgeInsets.only(right: 10, bottom: 4),
                      child: _MyAvatar(colors: colors),
                    ),
                    Expanded(
                      // One outlined, rounded box: who is being answered is its first
                      // line, the reply is typed under it, and "Post" ends the row.
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: colors.border),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Always in the column, empty when nobody is being
                            // answered, rather than added when a reply starts: a
                            // child inserted before the field shifts it a place
                            // down, and the framework can then rebuild it from
                            // nothing, dropping its focus.
                            if (state.replyingTo == null)
                              const SizedBox.shrink()
                            else
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 8, 6, 0),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        trf('Replying to {name}', {
                                          'name': state.replyingTo!.authorName,
                                        }),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: colors.accent,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: context
                                          .read<CommentsCubit>()
                                          .cancelReply,
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: Icon(
                                          Icons.close,
                                          size: 16,
                                          semanticLabel: tr('Cancel reply'),
                                          color: colors.inkFaint,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _controller,
                                    focusNode: _composerFocus,
                                    minLines: 1,
                                    maxLines: 4,
                                    maxLength: _maxLength,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    keyboardType: TextInputType.multiline,
                                    style: TextStyle(
                                      color: colors.ink,
                                      fontSize: 14.5,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: state.replyingTo == null
                                          ? tr('Add a comment…')
                                          : tr('Add a reply…'),
                                      hintStyle: TextStyle(
                                        color: colors.inkFaint,
                                      ),
                                      counterText: '',
                                      isDense: true,
                                      // The box around it draws the shape.
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      contentPadding: EdgeInsets.fromLTRB(
                                        16,
                                        state.replyingTo == null ? 11 : 6,
                                        4,
                                        11,
                                      ),
                                    ),
                                  ),
                                ),
                                ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: _controller,
                                  builder: (context, value, _) {
                                    final empty = value.text.trim().isEmpty;
                                    if (state.posting) {
                                      return const Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          8,
                                          0,
                                          14,
                                          12,
                                        ),
                                        child: SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      );
                                    }
                                    return TextButton(
                                      onPressed: empty ? null : _post,
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(52, 40),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        foregroundColor: colors.accent,
                                      ),
                                      child: Text(
                                        tr('Post'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The reader's own avatar beside the box: their initial, or a plain person when their name
/// isn't known (a guest never sees the box, and a test may have no profile at all).
class _MyAvatar extends StatelessWidget {
  final AppColorScheme colors;
  const _MyAvatar({required this.colors});

  @override
  Widget build(BuildContext context) {
    var name = '';
    try {
      name = context.read<ProfileCubit>().state.profile.fullName;
    } catch (_) {}
    if (name.isNotEmpty) return _Avatar(name: name, size: 32);
    return CircleAvatar(
      radius: 16,
      backgroundColor: colors.surface2,
      child: Icon(Icons.person, size: 18, color: colors.inkFaint),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String name;
  final double size;
  const _Avatar({required this.name, required this.size});

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    // A colour per name, so the same person looks the same everywhere.
    final hue = (name.codeUnits.fold<int>(0, (a, b) => a * 31 + b) % 360)
        .toDouble();
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: HSLColor.fromAHSL(1, hue, 0.45, 0.45).toColor(),
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// How long ago, as Instagram writes it: now, 5m, 2h, 3d, 4w, then the year.
String timeAgo(DateTime then, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(then);
  if (d.inSeconds < 60) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  if (d.inDays < 7) return '${d.inDays}d';
  if (d.inDays < 365) return '${d.inDays ~/ 7}w';
  return '${d.inDays ~/ 365}y';
}
