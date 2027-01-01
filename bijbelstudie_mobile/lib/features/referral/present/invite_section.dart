import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../premium/present/pro_access_provider.dart';
import '../../profile/present/profile_provider.dart';
import '../../profile/present/profile_screen.dart' show ProfileSectionHeading;
import '../data/referral_repository.dart';
import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

String _day(DateTime date) => dayMonth(date);

/// "Nodig een vriend uit" on Profiel: the section header and its card, or
/// nothing at all while the invite data is unavailable - an older server, no
/// connection - so the profile never shows a broken card.
///
/// Sharing is optional and unlocks nothing the reader already had
/// (guideline 3.2.2); the link goes to the website's /uitnodiging page, never
/// to a checkout.
class InviteSection extends ConsumerWidget {
  const InviteSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(referralOverviewProvider).value;
    if (overview == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 22),
        ProfileSectionHeading(tr('referral.invite_section.nodig-een-vriend-uit')),
        const SizedBox(height: 10),
        _InviteCard(overview: overview),
      ],
    );
  }
}

class _InviteCard extends ConsumerStatefulWidget {
  const _InviteCard({required this.overview});

  final ReferralOverview overview;

  @override
  ConsumerState<_InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends ConsumerState<_InviteCard> {
  final _codeController = TextEditingController();
  bool _claiming = false;
  ClaimOutcome? _outcome;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _share(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
    try {
      await Share.share(widget.overview.shareText, sharePositionOrigin: origin);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('referral.invite_section.delen-is-niet-gelukt'))),
        );
      }
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.overview.url));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('referral.invite_section.link-gekopieerd'))),
      );
    }
  }

  Future<void> _claim() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _claiming = true;
      _outcome = null;
    });
    final outcome = await ref.read(referralRepositoryProvider).claim(code);
    if (!mounted) return;
    setState(() {
      _claiming = false;
      _outcome = outcome;
    });
    if (outcome.ok) {
      // Pro is read from /me; refetching it opens every paywall at once.
      ref.invalidate(profileProvider);
      ref.invalidate(referralOverviewProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final overview = widget.overview;
    // Pro members (paying, trial, comp) give the week; no sales pitch to them.
    final isPro = ref.watch(hasProProvider);

    return AppCard(
      padding: const EdgeInsets.all(16),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Both weeks land the moment the friend's account is linked
          // (`claimReferral` on the server). `youEarn` is false for a paying
          // member and for an inviter at the monthly cap, and then only the
          // friend's week is promised.
          _HighlightWeek(
            overview.youEarn
                ? tr('referral.invite_section.maakt-een-vriend-via-jouw-link')
                : isPro
                ? tr('referral.invite_section.geef-een-vriend-een-week-pro')
                : tr('referral.invite_section.maakt-een-vriend-via-jouw-link-2'),
            style: AppTheme.bodyMuted.copyWith(
              fontSize: 14.5,
              height: 1.5,
              color: AppTheme.inkSoft,
            ),
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (buttonContext) => SiteButton(
              label: tr('referral.invite_section.deel-je-link'),
              icon: Icons.ios_share,
              onPressed: () => _share(buttonContext),
            ),
          ),
          const SizedBox(height: 12),
          // The link itself, as on the website's card, with copy as an icon
          // control - two labelled buttons side by side do not fit a phone.
          Container(
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              color: AppTheme.paperSunken,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              border: Border.all(color: AppTheme.rule),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    overview.url.replaceFirst('https://', ''),
                    style: AppTheme.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy, size: 18),
                  tooltip: tr('referral.invite_section.kopieer-link'),
                  color: AppTheme.teal,
                  onPressed: _copy,
                ),
              ],
            ),
          ),
          if (overview.joined > 0 || (overview.youEarn && overview.proUntil != null)) ...[
            const SizedBox(height: 12),
            if (overview.joined > 0)
              Text(
                // No "al aan de slag" count any more: the inviter's week now
                // lands at signup, so `active` no longer means activity.
                tr('referral.invite_section.via-jouw-link', {'joined': overview.joined, 'vrienden': overview.joined == 1 ? tr('referral.invite_section.vriend') : tr('referral.invite_section.vrienden')}),
                style: AppTheme.caption,
              ),
            if (overview.youEarn && overview.proUntil != null)
              Text(tr('referral.invite_section.je-hebt-pro-tot', {'proUntil': _day(overview.proUntil!)}), style: AppTheme.caption),
          ],
          if (overview.canClaim) ...[
            const SizedBox(height: 14),
            const RuleLine(),
            const SizedBox(height: 12),
            Text(tr('referral.invite_section.heb-je-zelf-een-uitnodigingscode'), style: AppTheme.bodyStrong),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      hintText: tr('referral.invite_section.abcd-2345'),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _claim(),
                  ),
                ),
                const SizedBox(width: 10),
                SiteButton(
                  label: tr('referral.invite_section.gebruiken'),
                  height: 44,
                  expand: false,
                  loading: _claiming,
                  onPressed: _claim,
                ),
              ],
            ),
          ],
          if (_outcome != null) ...[
            const SizedBox(height: 8),
            Text(
              _outcome!.ok && _outcome!.proUntil != null
                  ? tr('referral.invite_section.je-week-pro-is-gestart-tot', {'proUntil': _day(_outcome!.proUntil!)})
                  : _outcome!.message,
              style: AppTheme.caption.copyWith(
                color: _outcome!.ok ? AppTheme.teal : AppTheme.inkMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// [text] with "een week Pro" in the app's green, so the gift is what the eye
/// lands on.
class _HighlightWeek extends StatelessWidget {
  const _HighlightWeek(this.text, {required this.style});

  final String text;
  final TextStyle style;

  static final _phrase = tr('referral.invite_section.een-week-pro');

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final at = text.indexOf(_phrase);
    if (at < 0) return Text(text, style: style);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(
            // Kept on one line: a split phrase would not stand out.
            text: _phrase.replaceAll(' ', '\u00a0'),
            style: TextStyle(color: AppTheme.tealStrong, fontWeight: FontWeight.w700),
          ),
          TextSpan(text: text.substring(at + _phrase.length)),
        ],
      ),
      style: style,
    );
  }
}
