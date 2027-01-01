import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/analytics/analytics.dart';
import '../../premium/present/paywall_route.dart';
import '../../premium/present/pro_access_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/press_down.dart';
import '../../bible/present/bible_providers.dart';
import '../../onboarding/present/tour_controller.dart';
import '../data/ai_repository.dart';
import 'ai_conversation_store.dart';
import 'ai_disclaimer.dart';
import 'ai_report_sheet.dart';
import 'ai_suggested_question.dart';
import '../../../i18n/i18n.dart';

/// The AI-assistent tab of the study page.
///
/// Mirrors `components/study/AiAssistant.tsx`: the open chapter is sent as
/// context with every question, the free tier is capped at five questions a
/// day, and the cap is reported by the server rather than guessed here.
class AiAssistantPane extends ConsumerStatefulWidget {
  const AiAssistantPane({super.key, this.surface = 'study_ai', this.tabs, this.tabIndex = 0});

  /// When the pane is one tab of a `TabBarView`: the controller and this pane's
  /// place in it. A swipe builds the pane before the reader has arrived, so the
  /// disclaimer waits until the tab has actually settled.
  final TabController? tabs;
  final int tabIndex;

  /// Which screen hosts the pane, attached to AI-answer reports:
  /// `study_ai` (split reader) or `lesson_ai` (lesson screen).
  final String surface;

  @override
  ConsumerState<AiAssistantPane> createState() => _AiAssistantPaneState();
}

class _AiAssistantPaneState extends ConsumerState<AiAssistantPane> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  // The transcript, the quota and the error state all live in
  // [aiConversationStoreProvider], not here. This pane is one tab of a
  // `TabBarView`: its element is destroyed as soon as the reader swipes two
  // tabs away or leaves the study page, and anything held in this State goes
  // with it. Only the composer and the scroll position are view state and may
  // be rebuilt.

  static final _suggestions = [
    tr('ai.ai_assistant_pane.wat-is-de-kern-van-dit'),
    tr('ai.ai_assistant_pane.welke-historische-context-helpt-hier'),
    tr('ai.ai_assistant_pane.hoe-pas-ik-dit-toe-in'),
  ];

  @override
  void initState() {
    super.initState();
    // A read of a notifier, never a watch, and deferred one microtask so the
    // first frame is not rebuilt from inside its own build.
    Future.microtask(() {
      if (!mounted) return;
      ref.read(aiConversationStoreProvider.notifier).loadQuota();
    });
    // Returning to a conversation that is still there should land on the
    // newest answer rather than the top of the transcript.
    _scrollToEnd(animate: false);
    widget.tabs?.animation?.addListener(_showDisclaimerWhenVisible);
    widget.tabs?.addListener(_showDisclaimerWhenVisible);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showDisclaimerWhenVisible());
  }

  void _showDisclaimerWhenVisible() {
    if (!mounted) return;
    final tabs = widget.tabs;
    if (tabs != null &&
        (tabs.indexIsChanging ||
            tabs.index != widget.tabIndex ||
            (tabs.animation!.value - widget.tabIndex).abs() > 0.01)) {
      return;
    }
    ensureAiDisclaimer(context);
  }

  @override
  void dispose() {
    widget.tabs?.animation?.removeListener(_showDisclaimerWhenVisible);
    widget.tabs?.removeListener(_showDisclaimerWhenVisible);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// What a question asked right now is about, and so where its answer is
  /// filed. Reading another chapter or another translation is another key, so
  /// a kept answer can never be shown against the wrong text.
  AiContextKey _contextKey() {
    final location = ref.read(readerLocationProvider);
    return AiContextKey(
      surface: widget.surface,
      versionId: location.versionId,
      book: location.book,
      chapter: location.chapter,
    );
  }

  Future<void> _send(String raw) async {
    final message = raw.trim();
    if (message.isEmpty) return;
    // No question leaves before the disclaimer has been acknowledged.
    if (!await ensureAiDisclaimer(context) || !mounted) return;

    final key = _contextKey();
    final store = ref.read(aiConversationStoreProvider);
    // The onboarding guide waits for an answer here. Captured now: the pane
    // can be gone by the time the answer lands.
    final guide = ref.read(tourControllerProvider.notifier);
    if (store.blocked != null) {
      guide.signal(GuideSignal.aiFailed);
      return;
    }
    // A question already in flight for this chapter is not sent twice.
    if (store.conversationFor(key).isSending) return;
    guide.signal(GuideSignal.aiAsked);

    // Dismiss the soft keyboard now that the send is actually going ahead -
    // covers the send button, the field's own submit action, and the
    // suggestion chips alike, since all three land here.
    FocusScope.of(context).unfocus();
    _controller.clear();
    _scrollToEnd();

    // The request is owned by the store, so an answer that lands while this
    // pane is unmounted is kept instead of thrown away with the widget.
    final restore = await ref
        .read(aiConversationStoreProvider.notifier)
        .ask(key: key, message: message);
    // A question handed back never reached the model: offline, the daily
    // limit, an error. The guide moves on either way.
    guide.signal(restore == null ? GuideSignal.aiAnswered : GuideSignal.aiFailed);
    if (!mounted) return;
    // A question that never reached the model goes back into the composer, so
    // retrying is one tap and nothing the reader typed is lost.
    if (restore != null && _controller.text.isEmpty) {
      _controller.text = restore;
    }
    _scrollToEnd();
  }

  void _scrollToEnd({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final end = _scrollController.position.maxScrollExtent;
      if (!animate) {
        _scrollController.jumpTo(end);
        return;
      }
      _scrollController.animateTo(
        end,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Watched, so moving to another chapter repaints against that chapter's
    // own conversation rather than the one just left.
    final location = ref.watch(readerLocationProvider);
    final store = ref.watch(aiConversationStoreProvider);
    final conversation = store.conversationFor(
      AiContextKey(
        surface: widget.surface,
        versionId: location.versionId,
        book: location.book,
        chapter: location.chapter,
      ),
    );

    final turns = conversation.turns;
    final sending = conversation.isSending;
    final quota = store.quota;
    final blocked = store.blocked;

    // A standing block outranks a per-question error: it is the reason the
    // question could not be sent at all.
    final notice = blocked ?? conversation.error;
    final showLoginCta = blocked != null
        ? store.blockedIsAuth
        : conversation.errorKind == AiErrorKind.auth;
    // An assistant that cannot answer at all must not hold the onboarding
    // guide on its question step: it counts as tried.
    if (blocked != null && ref.watch(tourControllerProvider.select((g) => g.active))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(tourControllerProvider.notifier).signal(GuideSignal.aiFailed);
      });
    }
    final extraQuestion = ref.watch(aiSuggestedQuestionProvider);
    // A subscriber at their limit is not offered Pro again (3.1.1).
    final showProCta =
        blocked == null &&
        conversation.errorKind == AiErrorKind.quota &&
        !ref.watch(hasProProvider);

    return Column(
      children: [
        if (blocked == null && quota != null && !quota.unlimited)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            color: AppTheme.tealFaint,
            child: Text(
              // `cap` is the server's: 1 when the AI is this reader's
              // personal limit after the reverse trial, else the free 3.
              quota.cap == 1
                  ? tr('ai.ai_assistant_pane.nog-van-1-gratis-vraag-vandaag', {'remaining': quota.remaining})
                  : tr('ai.ai_assistant_pane.nog-van-gratis-vragen-vandaag', {'remaining': quota.remaining, 'cap': quota.cap}),
              textAlign: TextAlign.center,
              style: AppTheme.small.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.tealStrong,
              ),
            ),
          ),
        Expanded(
          child: turns.isEmpty
              ? _EmptyPrompt(
                  onPick: _send,
                  suggestions: [
                    if (extraQuestion != null) extraQuestion,
                    ..._suggestions,
                  ],
                  enabled: blocked == null,
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: turns.length + (sending ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index >= turns.length) return const _TypingBubble();
                    final turn = turns[index];
                    if (turn.isUser) return _TurnBubble(turn: turn);
                    final previous = index > 0 ? turns[index - 1] : null;
                    return _TurnBubble(
                      turn: turn,
                      onReport: () => showAiReportSheet(
                        context,
                        answer: turn.content,
                        question: previous != null && previous.isUser
                            ? previous.content
                            : '',
                        surface: widget.surface,
                        model: turn.model,
                      ),
                    );
                  },
                ),
        ),
        if (notice != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppTheme.destructive.withValues(alpha: 0.07),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    notice,
                    style: AppTheme.meta.copyWith(color: AppTheme.danger),
                  ),
                ),
                if (showProCta)
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: AppButton(
                      label: tr('ai.ai_assistant_pane.pro'),
                      size: AppButtonSize.small,
                      expand: false,
                      onPressed: () {
                        ref.read(analyticsProvider).track(
                          AnalyticsEvents.paywallCtaClicked,
                          {'surface': 'ai_limit'},
                        );
                        openPaywall(context, gate: PaywallGate.aiLimit);
                      },
                    ),
                  ),
                if (showLoginCta)
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: AppButton(
                      label: tr('ai.ai_assistant_pane.inloggen'),
                      size: AppButtonSize.small,
                      expand: false,
                      onPressed: () => context.push('/login'),
                    ),
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: Text(
            tr('ai.ai_assistant_pane.ai-kan-fouten-maken-controleer-met'),
            textAlign: TextAlign.center,
            style: AppTheme.small,
          ),
        ),
        const RuleLine(),
        TourAnchor(
          id: TourAnchorIds.aiComposer,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    enabled: blocked == null,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: InputDecoration(
                      hintText: blocked == null
                          ? tr('ai.ai_assistant_pane.stel-een-vraag-over-dit-hoofdstuk')
                          : tr('ai.ai_assistant_pane.niet-beschikbaar'),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _SendButton(
                  onTap: sending || blocked != null
                      ? null
                      : () => _send(_controller.text),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The square green arrow beside the question.
class _SendButton extends StatelessWidget {
  const _SendButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final enabled = onTap != null;
    final radius = BorderRadius.circular(AppTheme.radiusMd);
    return Semantics(
      button: true,
      enabled: enabled,
      label: tr('ai.ai_assistant_pane.versturen'),
      excludeSemantics: true,
      child: PressDown(
        enabled: enabled,
        depth: 4,
        radius: radius,
        edge: enabled ? AppTheme.tealEdge : AppTheme.rule,
        onTap: AppHaptics.tap(onTap),
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: enabled ? AppTheme.lightTeal : AppTheme.rule,
            borderRadius: radius,
          ),
          child: RotatedBox(
            quarterTurns: 3,
            child: LucideIcon(
              LucideIcons.arrowRight,
              size: 20,
              color: enabled ? Colors.white : AppTheme.inkFaint,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyPrompt extends StatelessWidget {
  const _EmptyPrompt({
    required this.onPick,
    required this.suggestions,
    required this.enabled,
  });

  final void Function(String prompt) onPick;
  final List<String> suggestions;

  /// False while the assistant cannot answer at all. A suggestion that quietly
  /// does nothing when tapped is worse than one that is visibly unavailable.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      children: [
        Center(
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.tealTint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: LucideIcon(LucideIcons.bot, size: 24, color: AppTheme.tealStrong),
          ),
        ),
        const SizedBox(height: 14),
        Text(tr('ai.ai_assistant_pane.ai-assistent'), textAlign: TextAlign.center, style: AppTheme.h2),
        const SizedBox(height: 6),
        Text(
          tr('ai.ai_assistant_pane.stel-een-vraag-over-het-hoofdstuk'),
          textAlign: TextAlign.center,
          style: AppTheme.body,
        ),
        const SizedBox(height: 20),
        for (final (index, suggestion) in suggestions.indexed)
          _anchorFirst(
            index == 0,
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Opacity(
                opacity: enabled ? 1 : .5,
                child: AppTile(
                  onTap: enabled ? () => onPick(suggestion) : null,
                  child: Text(
                    suggestion,
                    style: AppTheme.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// The onboarding guide's hand taps the first suggestion.
  static Widget _anchorFirst(bool first, Widget chip) =>
      first ? TourAnchor(id: TourAnchorIds.aiSuggestion, child: chip) : chip;
}

class _TurnBubble extends StatelessWidget {
  const _TurnBubble({required this.turn, this.onReport});

  final AiTurn turn;

  /// Opens the report sheet. Set for assistant answers only.
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final isUser = turn.isUser;

    final bubble = Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: onReport == null ? 10 : 2),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        decoration: BoxDecoration(
          color: isUser ? AppTheme.tealFill : AppTheme.surface,
          border: isUser ? null : Border.all(color: AppTheme.rule),
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        ),
        child: SelectableText(
          turn.content,
          style: TextStyle(
            fontFamily: AppTheme.sansFontName,
            fontSize: 14.5,
            height: 1.6,
            color: isUser ? Colors.white : AppTheme.ink,
          ),
        ),
      ),
    );

    final report = onReport;
    if (report == null) return bubble;

    // Always visible rather than tucked in a long-press menu: the bubble's
    // long-press already selects text, and a report that has to be discovered
    // is not one a reader can be expected to find.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bubble,
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextButton.icon(
            onPressed: report,
            icon: LucideIcon(LucideIcons.flag, size: 14, color: AppTheme.inkMuted),
            label: Text(
              tr('ai.ai_assistant_pane.melden'),
              semanticsLabel: tr('ai.ai_assistant_pane.ai-antwoord-melden'),
              style: AppTheme.small,
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
      ],
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          border: Border.all(color: AppTheme.rule),
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        ),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppTheme.teal,
          ),
        ),
      ),
    );
  }
}
