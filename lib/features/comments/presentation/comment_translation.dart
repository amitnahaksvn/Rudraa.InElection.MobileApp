import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/storage/onboarding_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../data/comment_repository.dart';
import '../domain/comment.dart';

/// The script a language is written in, by the Unicode block its letters
/// come from. Hindi shares Devanagari with Marathi and others; for deciding
/// whether a comment needs translating, the script is what counts.
enum _Script { latin, devanagari, telugu, odia, other }

_Script _scriptOfLanguage(String code) => switch (code) {
  'en' => _Script.latin,
  'hi' => _Script.devanagari,
  'te' => _Script.telugu,
  'or' => _Script.odia,
  _ => _Script.other,
};

_Script _scriptOfRune(int rune) {
  if ((rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A)) {
    return _Script.latin;
  }
  if (rune >= 0x0900 && rune <= 0x097F) return _Script.devanagari;
  if (rune >= 0x0C00 && rune <= 0x0C7F) return _Script.telugu;
  if (rune >= 0x0B00 && rune <= 0x0B7F) return _Script.odia;
  // Digits, punctuation, emoji, spaces and other scripts say nothing here.
  return _Script.other;
}

/// Whether to offer "Translate" under [text] for a reader of [languageCode]:
/// when most of its letters are in another script than the reader's. A
/// comment that is only emoji, numbers or a link is never offered. Hindi
/// written in Latin letters ("bahut badhiya") is offered to a Hindi reader,
/// as the translator writes it in Devanagari.
bool offersTranslation(String text, String languageCode) {
  final counts = <_Script, int>{};
  for (final rune in text.runes) {
    final script = _scriptOfRune(rune);
    if (script != _Script.other) counts[script] = (counts[script] ?? 0) + 1;
  }
  if (counts.isEmpty) return false;
  final letters = counts.values.fold<int>(0, (a, b) => a + b);
  if (letters < 2) return false;
  final own = counts[_scriptOfLanguage(languageCode)] ?? 0;
  return own * 2 < letters;
}

/// A comment's text with a "Translate" link under it, as on X: tapping shows
/// the comment in the reader's language, and "Show original" goes back.
/// Nothing is translated until the reader asks.
class TranslatableCommentText extends StatefulWidget {
  final Comment comment;
  final TextSpan? prefix;
  final TextStyle style;
  final AppColorScheme colors;
  final CommentRepository? repository;

  const TranslatableCommentText({
    super.key,
    required this.comment,
    required this.style,
    required this.colors,
    this.prefix,
    this.repository,
  });

  @override
  State<TranslatableCommentText> createState() =>
      _TranslatableCommentTextState();
}

enum _Shown { original, loading, translated, sameLanguage }

class _TranslatableCommentTextState extends State<TranslatableCommentText> {
  _Shown _shown = _Shown.original;
  String? _translated;

  @override
  void didUpdateWidget(TranslatableCommentText old) {
    super.didUpdateWidget(old);
    // An edit arrived: the translation was of the old text.
    if (old.comment.body != widget.comment.body) {
      _shown = _Shown.original;
      _translated = null;
    }
  }

  Future<void> _translate() async {
    final language = OnboardingStorage.languageCode;
    setState(() => _shown = _Shown.loading);
    try {
      final result = await (widget.repository ?? CommentRepository.shared)
          .translate(widget.comment, language);
      if (!mounted) return;
      setState(() {
        _translated = result.text;
        _shown = result.isSameLanguage
            ? _Shown.sameLanguage
            : _Shown.translated;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _shown = _Shown.original);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(tr('Couldn’t translate this comment. Try again.')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.comment;
    final language = OnboardingStorage.languageCode;
    final offered = offersTranslation(c.body, language);
    final translated = _shown == _Shown.translated && _translated != null;
    final link = TextStyle(
      color: widget.colors.accent,
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: widget.style,
            children: [
              if (widget.prefix != null) widget.prefix!,
              TextSpan(text: translated ? _translated : c.body),
            ],
          ),
        ),
        if (offered)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: switch (_shown) {
              _Shown.loading => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  tr('Translating…'),
                  style: link.copyWith(color: widget.colors.inkFaint),
                ),
              ),
              _Shown.sameLanguage => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  tr('Already in your language'),
                  style: link.copyWith(color: widget.colors.inkFaint),
                ),
              ),
              _ => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: translated
                    ? () => setState(() => _shown = _Shown.original)
                    : _translate,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    translated ? tr('Show original') : tr('Translate'),
                    style: link,
                  ),
                ),
              ),
            },
          ),
      ],
    );
  }
}
