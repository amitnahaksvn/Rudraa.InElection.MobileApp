import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../data/feedback_repository.dart';
import '../../../../core/utils/keyboard.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/app_back_button.dart';

/// Where a reader tells the people behind the app what they think, reports a
/// problem, or finds how to write to them directly.
///
/// The form sends straight to the API, so it works for guests and needs no
/// mail app. The address underneath is for everything a form is wrong for.
class FeedbackPage extends StatefulWidget {
  /// Supplied only by tests; the page otherwise talks to the live API.
  final FeedbackRepository? repository;

  const FeedbackPage({super.key, this.repository});

  static const Key messageKey = ValueKey('feedbackMessage');
  static const Key emailKey = ValueKey('feedbackEmail');

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  late final FeedbackRepository _repository =
      widget.repository ??
      const FeedbackRepository(ApiClient(timeout: Duration(seconds: 30)));
  final _message = TextEditingController();
  final _email = TextEditingController();

  FeedbackKind _kind = FeedbackKind.feedback;
  bool _sending = false;
  bool _sent = false;
  String? _messageError;
  String? _emailError;
  AppContact? _contact;

  @override
  void initState() {
    super.initState();
    _repository
        .contact()
        .then((contact) {
          if (mounted) setState(() => _contact = contact);
        })
        .catchError((Object _) {});
  }

  @override
  void dispose() {
    _message.dispose();
    _email.dispose();
    super.dispose();
  }

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> _send() async {
    if (_sending) return;
    final message = _message.text.trim();
    final email = _email.text.trim();
    setState(() {
      _messageError = message.isEmpty ? tr('Write a few words first.') : null;
      _emailError = email.isNotEmpty && !_emailPattern.hasMatch(email)
          ? tr('That doesn’t look like an email address.')
          : null;
    });
    if (_messageError != null || _emailError != null) return;
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    try {
      await _repository.send(
        kind: _kind,
        message: message,
        contactEmail: email,
      );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Your message couldn’t be sent. Check your connection and try again.',
            ),
          ),
        ),
      );
    }
  }

  void _startAnother() => setState(() {
    _sent = false;
    _message.clear();
    _kind = FeedbackKind.feedback;
  });

  Future<void> _writeTo(String email) async {
    final uri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {'subject': '$kAppName feedback'},
    );
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } catch (_) {}
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            trf('No mail app is set up. Write to {email}.', {'email': email}),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final email = _contact?.email;
    return Scaffold(
      backgroundColor: colors.page,
      appBar: AppBar(
        backgroundColor: colors.page,
        surfaceTintColor: colors.bg,
        elevation: 0,
        foregroundColor: colors.ink,
        leading: appBarBack(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Text(
            tr('Feedback & contact'),
            style: GoogleFonts.lora(
              color: colors.ink,
              fontSize: 30,
              fontWeight: FontWeight.w600,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            trf(
              'Tell us what you think of {app}, report something that’s wrong, or suggest what we should add. We read every message.',
              {'app': kAppName},
            ),
            style: GoogleFonts.publicSans(
              color: colors.inkSoft,
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 22),
          if (_sent)
            _Sent(colors: colors, onAnother: _startAnother)
          else
            _form(colors),
          if (email != null) ...[
            const SizedBox(height: 30),
            _Label(tr('Write to us'), colors),
            _EmailCard(
              colors: colors,
              email: email,
              onTap: () => _writeTo(email),
            ),
          ],
        ],
      ),
    );
  }

  Widget _form(AppColorScheme colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Label(tr('What’s it about?'), colors),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final kind in FeedbackKind.values)
            ChoiceChip(
              label: Text(tr(kind.label)),
              selected: _kind == kind,
              onSelected: (_) => setState(() => _kind = kind),
              showCheckmark: false,
              selectedColor: colors.accentSoft,
              backgroundColor: colors.surface,
              side: BorderSide(
                color: _kind == kind ? colors.accent : colors.border,
              ),
              labelStyle: GoogleFonts.publicSans(
                color: _kind == kind ? colors.accent : colors.inkSoft,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
      const SizedBox(height: 18),
      _Label(tr('Your message'), colors),
      _Field(
        key: FeedbackPage.messageKey,
        controller: _message,
        colors: colors,
        hint: tr(_kind.hint),
        minLines: 5,
        maxLines: 10,
        maxLength: 4000,
        errorText: _messageError,
        textCapitalization: TextCapitalization.sentences,
      ),
      const SizedBox(height: 12),
      _Label(tr('Your email (optional)'), colors),
      _Field(
        key: FeedbackPage.emailKey,
        controller: _email,
        colors: colors,
        hint: tr('Only if you’d like a reply'),
        keyboardType: TextInputType.emailAddress,
        errorText: _emailError,
      ),
      const SizedBox(height: 20),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _sending ? null : _send,
          style: FilledButton.styleFrom(
            backgroundColor: colors.accent,
            foregroundColor: colors.onAccent,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: _sending
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.onAccent,
                  ),
                )
              : const Icon(Icons.send_rounded, size: 19),
          label: Text(
            _sending ? tr('Sending…') : tr('Send'),
            style: GoogleFonts.publicSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    ],
  );
}

class _Label extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  const _Label(this.text, this.colors);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 8),
    child: Text(
      text.toUpperCase(),
      style: GoogleFonts.publicSans(
        color: colors.accent,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    ),
  );
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final AppColorScheme colors;
  final String hint;
  final int minLines;
  final int maxLines;
  final int? maxLength;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;

  const _Field({
    super.key,
    required this.controller,
    required this.colors,
    required this.hint,
    this.minLines = 1,
    this.maxLines = 1,
    this.maxLength,
    this.errorText,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      onTapOutside: dismissKeyboard,
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      style: GoogleFonts.publicSans(color: colors.ink, fontSize: 15),
      cursorColor: colors.accent,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.publicSans(color: colors.inkFaint, fontSize: 15),
        errorText: errorText,
        // The limit is there to stop a runaway paste, not to count words.
        counterText: '',
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        enabledBorder: border(colors.border),
        focusedBorder: border(colors.accent),
        errorBorder: border(colors.falseColor),
        focusedErrorBorder: border(colors.falseColor),
      ),
    );
  }
}

/// Shown in place of the form once a message is on its way.
class _Sent extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onAnother;
  const _Sent({required this.colors, required this.onAnother});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: colors.border),
    ),
    child: Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: colors.accentSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check_rounded, size: 32, color: colors.accent),
        ),
        const SizedBox(height: 14),
        Text(
          tr('Thanks — we’ve got it'),
          textAlign: TextAlign.center,
          style: GoogleFonts.lora(
            color: colors.ink,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          trf(
            'Your message is with the {app} team. If you left an email, we’ll reply there.',
            {'app': kAppName},
          ),
          textAlign: TextAlign.center,
          style: GoogleFonts.publicSans(
            color: colors.inkSoft,
            fontSize: 14,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: onAnother,
          style: TextButton.styleFrom(foregroundColor: colors.accent),
          child: Text(tr('Send another message')),
        ),
      ],
    ),
  );
}

class _EmailCard extends StatelessWidget {
  final AppColorScheme colors;
  final String email;
  final VoidCallback onTap;
  const _EmailCard({
    required this.colors,
    required this.email,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: colors.surface,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.accentSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                Icons.mail_outline_rounded,
                size: 19,
                color: colors.accent,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Email us'),
                    style: GoogleFonts.publicSans(
                      color: colors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.publicSans(
                      color: colors.inkSoft,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: colors.inkFaint),
          ],
        ),
      ),
    ),
  );
}
