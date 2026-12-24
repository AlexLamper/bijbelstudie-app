import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../data/admin_repository.dart';
import '../domain/admin_entities.dart';
import 'admin_common.dart';
import 'admin_providers.dart';

/// One account as a tappable row - used by both the users tab and the recent
/// signups card on the overview.
class AdminAccountRow extends StatelessWidget {
  const AdminAccountRow({
    super.key,
    required this.account,
    this.trailing,
    this.showRule = true,
  });

  final AdminAccount account;

  /// Small right-hand text: the signup age on the overview, the note count in
  /// the list.
  final String? trailing;

  final bool showRule;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AdminPersonRow(
      initial: account.initial,
      name: account.displayName,
      line: account.email,
      avatarSize: 38,
      showRule: showRule,
      onTap: () => showAdminUserSheet(context, account),
      trailing: [
        if (account.hasBillingIssue || account.needsReconcile)
          LucideIcon(LucideIcons.circleAlert, size: 16, color: AppTheme.flame),
        if (account.isAdmin) const AdminTag('Beheerder', tone: AdminTone.teal),
        if (account.isPro) const AdminTag('Pro', tone: AdminTone.pro),
        if (trailing != null) Text(trailing!, style: AppTheme.small),
        LucideIcon(LucideIcons.chevronRight, size: 17, color: AppTheme.inkFaint),
      ],
    );
  }
}

/// A person on one line: circle, name, what is known, and what follows.
class AdminPersonRow extends StatelessWidget {
  const AdminPersonRow({
    super.key,
    required this.initial,
    required this.name,
    required this.line,
    required this.onTap,
    this.trailing = const [],
    this.avatarSize = 36,
    this.showRule = true,
  });

  final String initial;
  final String name;
  final String line;
  final VoidCallback onTap;
  final List<Widget> trailing;
  final double avatarSize;
  final bool showRule;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: showRule
            ? BoxDecoration(
                border: Border(bottom: BorderSide(color: AppTheme.rule)),
              )
            : null,
        child: Row(
          children: [
            AdminAvatar(initial, size: avatarSize),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.body.copyWith(
                      color: AppTheme.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.small,
                  ),
                ],
              ),
            ),
            for (final item in trailing) ...[const SizedBox(width: 6), item],
          ],
        ),
      ),
    );
  }
}

/// Opens the account detail sheet: every field the website's user table shows,
/// plus the two flags an admin may flip and the delete action.
Future<void> showAdminUserSheet(BuildContext context, AdminAccount account) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _AdminUserSheet(account: account),
  );
}

class _AdminUserSheet extends ConsumerStatefulWidget {
  const _AdminUserSheet({required this.account});

  final AdminAccount account;

  @override
  ConsumerState<_AdminUserSheet> createState() => _AdminUserSheetState();
}

class _AdminUserSheetState extends ConsumerState<_AdminUserSheet> {
  late AdminAccount _account = widget.account;
  bool _busy = false;

  /// Runs one write, then refreshes the list so the row shows server truth
  /// rather than an optimistic guess. [describe] builds the success message.
  Future<void> _run(
    Future<void> Function() action, {
    required String describe,
    AdminAccount? next,
    bool close = false,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (next != null && mounted) setState(() => _account = next);
      ref.invalidate(adminUsersProvider);
      ref.invalidate(adminStatsProvider);
      if (!mounted) return;
      if (close) Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(describe)));
    } catch (error) {
      if (!mounted) return;
      final message = error is AdminException
          ? error.message
          : 'Er ging iets mis. Probeer het opnieuw.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "1 maand Pro cadeau", or with [week] "1 week Pro cadeau": Pro that ends by
  /// itself, which the reader unpacks on the next visit. Confirmed
  /// first because this hands a real person paid access from a list of rows.
  Future<void> _confirmGift({bool week = false}) async {
    final again = _account.compedProUntil != null;
    final span = week ? 'week' : 'maand';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          !again
              ? '1 $span Pro cadeau?'
              : week
              ? '1 week Pro erbij geven?'
              : '1 maand Pro opnieuw geven?',
        ),
        content: Text(
          '${_account.displayName} (${_account.email}) krijgt een $span Pro, '
          '${again && week ? 'bovenop het lopende cadeau' : 'vanaf vandaag'}. Het stopt daarna vanzelf en er wordt nooit iets '
          'afgeschreven.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuleren'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Geven'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(
      () async {
        final until = await ref
            .read(adminRepositoryProvider)
            .grantFreePro(_account.id, week: week);
        // The server owns the date, so take the one it answered with rather
        // than compute a second one here.
        if (mounted) {
          setState(() {
            _account = _account.copyWith(
              subscribed: true,
              isComped: true,
              compedProUntil: until,
            );
          });
        }
      },
      describe: again
          ? (week
                ? 'Een week Pro erbij gegeven'
                : 'Pro cadeau opnieuw gegeven, een maand vanaf vandaag')
          : 'Pro cadeau gegeven, een $span vanaf vandaag',
    );
  }

  /// "Pro voor altijd": Pro with no end date. The server's plain
  /// `subscribed: true` (lib/adminUsers.ts) does exactly that and also clears
  /// a running month grant, so a gifted month can be turned into a permanent
  /// one here. Confirmed first, like the month, because it hands a real person
  /// paid access with nothing that ever takes it back by itself.
  Future<void> _confirmForever() async {
    final fromMonth = _account.compedProUntil != null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pro voor altijd geven?'),
        content: Text(
          '${_account.displayName} (${_account.email}) krijgt Pro zonder '
          'einddatum${fromMonth ? '; het lopende cadeau wordt daarmee vervangen' : ''}. '
          'Er wordt nooit iets afgeschreven. Het blijft aan tot je Pro-toegang '
          'hier zelf uitzet.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuleren'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Geven'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(
      () => ref
          .read(adminRepositoryProvider)
          .grantPermanentPro(_account.id),
      describe: 'Pro voor altijd gegeven',
      next: _account.copyWith(subscribed: true, isComped: true),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Account verwijderen?'),
        content: Text(
          '${_account.displayName} (${_account.email}) wordt permanent '
          'verwijderd. Notities worden ook gewist.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuleren'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Verwijderen',
              style: TextStyle(color: AppTheme.destructive),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(
      () => ref.read(adminRepositoryProvider).deleteUser(_account.id),
      describe: '${_account.email} verwijderd',
      close: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppTheme.ruleStrong,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
              Row(
                children: [
                  AdminAvatar(account.initial, size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.displayName,
                          style: AppTheme.h2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          account.email,
                          style: AppTheme.meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (account.isPro) const AdminTag('Pro', tone: AdminTone.pro),
                  if (account.isAdmin)
                    const AdminTag('Beheerder', tone: AdminTone.teal),
                  if (account.compedProUntil != null)
                    AdminTag('Cadeau tot ${adminDate(account.compedProUntil)}')
                  else if (account.hasPermanentComp)
                    const AdminTag('Pro voor altijd')
                  else if (account.isComped)
                    const AdminTag('Gratis toegekend'),
                  if (account.storePremium)
                    AdminTag(
                      account.storePremiumPlatform == 'apple'
                          ? 'App Store'
                          : account.storePremiumPlatform == 'google'
                          ? 'Play Store'
                          : 'Store',
                    ),
                  if (account.hasBillingIssue)
                    const AdminTag('Betaalprobleem', tone: AdminTone.bad),
                  if (account.needsReconcile)
                    const AdminTag('Betaald zonder Pro', tone: AdminTone.bad),
                  if (account.cancelAtPeriodEnd) const AdminTag('Zegt op'),
                ],
              ),
              const SizedBox(height: 12),
              AdminCard.rows(
                child: Column(
                  children: [
                    AdminStatRow(
                      label: 'Aangemeld',
                      value: adminDate(account.createdAt),
                    ),
                    AdminStatRow(
                      label: 'Aangemaakt op',
                      value: account.signupPlatform?.label ?? 'Onbekend',
                    ),
                    AdminStatRow(
                      label: 'Laatst actief',
                      value: adminRelative(account.lastActiveAt),
                    ),
                    // One row per client the account has been used on, the
                    // most recent first. None at all reads "nog niet gezien".
                    if (account.platformsSeenAt.isEmpty)
                      const AdminStatRow(
                        label: 'Gebruikt op',
                        value: 'Nog niet gezien',
                      )
                    else
                      for (final seen in account.platformsByRecency)
                        AdminStatRow(
                          label: 'Laatst op ${seen.key.label}',
                          value: adminRelative(seen.value),
                        ),
                    AdminStatRow(
                      label: 'Abonnementsstatus',
                      value: account.subscriptionStatus ?? '-',
                    ),
                    AdminStatRow(
                      label: 'Interval',
                      value: switch (account.subscriptionInterval) {
                        'monthly' => 'Maandelijks',
                        'annual' => 'Jaarlijks',
                        _ => '-',
                      },
                    ),
                    AdminStatRow(
                      label: 'Loopt tot',
                      value: adminDate(account.currentPeriodEnd),
                    ),
                    if (account.compedProUntil != null)
                      AdminStatRow(
                        label: 'Pro cadeau tot',
                        value: adminDate(account.compedProUntil),
                      )
                    else if (account.hasPermanentComp)
                      const AdminStatRow(
                        label: 'Pro cadeau tot',
                        value: 'Voor altijd',
                      ),
                    AdminStatRow(
                      label: 'Stripe-klant',
                      value: account.hasStripe ? 'Ja' : 'Nee',
                    ),
                    AdminStatRow(
                      label: 'Streak',
                      value: '${adminNumber(account.streak)} dagen',
                    ),
                    AdminStatRow(
                      label: 'Laatste streakdag',
                      value: adminDate(account.lastStreakDate),
                    ),
                    AdminStatRow(
                      label: 'Notities',
                      value: adminNumber(account.noteCount),
                    ),
                    AdminStatRow(
                      label: 'Onboarding afgerond',
                      value: account.onboardingCompleted ? 'Ja' : 'Nee',
                      showRule: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text('Beheer', style: AppTheme.h3),
              const SizedBox(height: 4),
              Text(
                'Pro handmatig aanzetten is een gratis toekenning; de eerste '
                'Stripe-webhook overschrijft hem weer.',
                style: AppTheme.caption,
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pro-toegang'),
                subtitle: Text(
                  account.storePremium
                      ? 'Store-abonnement staat hier los van'
                      : 'Zet `subscribed` aan of uit',
                  style: AppTheme.caption,
                ),
                value: account.subscribed,
                activeThumbColor: Colors.white,
                activeTrackColor: AppTheme.teal,
                onChanged: _busy
                    ? null
                    : (value) => _run(
                        () => ref
                            .read(adminRepositoryProvider)
                            .updateUser(account.id, subscribed: value),
                        describe: value
                            ? 'Pro-toegang aangezet'
                            : 'Pro-toegang uitgezet',
                        next: account.copyWith(subscribed: value),
                      ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Beheerder'),
                subtitle: Text(
                  'Je kunt je eigen rechten niet intrekken',
                  style: AppTheme.caption,
                ),
                value: account.isAdmin,
                activeThumbColor: Colors.white,
                activeTrackColor: AppTheme.teal,
                onChanged: _busy
                    ? null
                    : (value) => _run(
                        () => ref
                            .read(adminRepositoryProvider)
                            .updateUser(account.id, isAdmin: value),
                        describe: value
                            ? 'Beheerder gemaakt'
                            : 'Beheerdersrechten ingetrokken',
                        next: account.copyWith(isAdmin: value),
                      ),
              ),
              if (account.canReceiveComp) ...[
                const SizedBox(height: 14),
                Text(
                  account.compedProUntil == null
                      ? 'Een cadeau stopt vanzelf. Daarna valt het account terug '
                            'naar gratis en wordt er nooit iets afgeschreven. De '
                            'gebruiker pakt het uit zodra die de app of website '
                            'opent.'
                      : 'Een week komt bij de huidige periode op. Een maand '
                            'opnieuw geven zet de einddatum op een maand vanaf '
                            'vandaag.',
                  style: AppTheme.caption,
                ),
                const SizedBox(height: 8),
                // A month on top of a permanent grant would put an end date
                // on Pro that is meant to last, so it is not offered then.
                if (!account.hasPermanentComp) ...[
                  AppButton(
                    kind: AppButtonKind.secondary,
                    label: account.compedProUntil == null
                        ? '1 week Pro cadeau'
                        : '1 week Pro erbij geven',
                    onPressed: _busy ? null : () => _confirmGift(week: true),
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    kind: AppButtonKind.secondary,
                    label: account.compedProUntil == null
                        ? '1 maand Pro cadeau'
                        : '1 maand Pro opnieuw geven',
                    onPressed: _busy ? null : _confirmGift,
                  ),
                ],
                if (!account.hasPermanentComp) ...[
                  const SizedBox(height: 10),
                  AppButton(
                    kind: AppButtonKind.secondary,
                    label: account.compedProUntil == null
                        ? 'Pro voor altijd'
                        : 'Maak Pro voor altijd',
                    onPressed: _busy ? null : _confirmForever,
                  ),
                ] else
                  Text(
                    'Dit account heeft Pro voor altijd. Zet Pro-toegang '
                    'hierboven uit om het in te trekken.',
                    style: AppTheme.caption,
                  ),
              ],
              const SizedBox(height: 14),
              AppButton(
                    kind: AppButtonKind.danger,
                label: 'Account verwijderen',
                onPressed: _busy ? null : _confirmDelete,
              ),
              const SizedBox(height: 10),
              AppButton(
                kind: AppButtonKind.secondary,
                label: 'Sluiten',
                onPressed: () => Navigator.of(context).pop(),
              ),
              if (_busy) ...[
                const SizedBox(height: 14),
                Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
