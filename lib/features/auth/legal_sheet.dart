import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_bottom_sheet.dart';

enum LegalDoc { terms, privacy }

/// Plain-language summaries of the terms and the privacy policy. Every
/// statement here describes what this version of the app actually does;
/// keep it in step with the app when features change.
Future<void> showLegalSheet(BuildContext context, LegalDoc doc) {
  final isTerms = doc == LegalDoc.terms;
  final sections = isTerms
      ? const [
          (
            'Using GrowLedger',
            'GrowLedger helps you record and organise information about your farm. You are responsible for the accuracy of the records you enter.',
          ),
          (
            'Your account',
            'Keep your sign-in details private. You can delete your account and all its records at any time from Profile › Privacy & security › Delete account.',
          ),
          (
            'Marketplace',
            'Listings and buyer requests you post can be seen by other signed-in GrowLedger users. GrowLedger does not take part in deals, payments or deliveries between users.',
          ),
          (
            'Advice & estimates',
            'Weather forecasts, crop stages and other guidance are informational. Always combine them with local expertise before making decisions.',
          ),
        ]
      : const [
          (
            'What we store',
            'Your name and email address; the profile details you choose to add (phone number, province, city, role, crops, photo); and the farm records you enter, such as farms, fields, crops, harvests, money, stock, workers and equipment.',
          ),
          (
            'Location',
            'With your permission, GrowLedger reads your approximate location while the app is open, to show local weather. Your last approximate position is saved on your profile. It is never tracked in the background, and you can turn location off at any time in your phone settings.',
          ),
          (
            'Who receives it',
            'Your account and records are stored with Google Firebase. To get a forecast, your position rounded to about 1 km is sent to Open-Meteo, a weather service. Marketplace posts and offers are visible to the other users involved, as described in the terms.',
          ),
          (
            'What we don\'t do',
            'GrowLedger shows no ads, contains no advertising or analytics trackers, and never sells your data.',
          ),
          (
            'Your control',
            'Edit your profile at any time, copy your records as spreadsheets from Profile › Account settings › Export, and delete your account and all its records from Profile › Privacy & security › Delete account.',
          ),
        ];

  return showAppBottomSheet<void>(
    context: context,
    title: isTerms ? 'Terms of Service' : 'Privacy Policy',
    subtitle: 'Summary',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (title, body) in sections) ...[
          Text(title, style: AppTypography.title),
          const SizedBox(height: 4),
          Text(body, style: AppTypography.bodyMuted),
          const SizedBox(height: 16),
        ],
      ],
    ),
  );
}

/// "By continuing, you agree to our Terms and Privacy Policy" with tappable links.
class LegalLinksText extends StatefulWidget {
  const LegalLinksText({
    super.key,
    required this.prefix,
    this.textAlign = TextAlign.center,
  });

  final String prefix;
  final TextAlign textAlign;

  @override
  State<LegalLinksText> createState() => _LegalLinksTextState();
}

class _LegalLinksTextState extends State<LegalLinksText> {
  late final _terms = TapGestureRecognizer()
    ..onTap = () => showLegalSheet(context, LegalDoc.terms);
  late final _privacy = TapGestureRecognizer()
    ..onTap = () => showLegalSheet(context, LegalDoc.privacy);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final link = AppTypography.caption.copyWith(
      color: AppColors.forest,
      fontWeight: FontWeight.w800,
    );
    return Text.rich(
      TextSpan(
        style: AppTypography.caption,
        children: [
          TextSpan(text: '${widget.prefix} '),
          TextSpan(text: 'Terms of Service', style: link, recognizer: _terms),
          const TextSpan(text: ' and '),
          TextSpan(text: 'Privacy Policy', style: link, recognizer: _privacy),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: widget.textAlign,
    );
  }
}
