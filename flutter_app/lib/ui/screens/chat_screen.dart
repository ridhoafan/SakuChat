import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../domain/models.dart';
import '../../providers/chat_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/recurring_provider.dart';
import '../../providers/update_provider.dart';
import '../../services/app_updater_service.dart';
import '../../services/native_bridge.dart';
import '../widgets/transaction_card.dart';
import '../widgets/update_dialog.dart';
import 'dashboard_screen.dart';
import 'settings_dictionary_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final FocusNode _focusNode = FocusNode();
  bool _balanceExpanded = false;
  bool _showBackToBottom = false;
  bool _showCommandBar = false;

  static const List<String> _quickSamples = [
    'es krim 4rb',
    'kopi 10k lewat bca',
    'gajian setengah juta',
    'kopi 15rb, parkir 2rb',
    'saldo',
  ];

  static const List<({String cmd, String label, IconData icon})>
      _slashCommands = [
    (cmd: 'saldo', label: 'Saldo', icon: Icons.account_balance_wallet_outlined),
    (cmd: 'rekap', label: 'Rekap', icon: Icons.summarize_outlined),
    (cmd: 'budget', label: 'Budget', icon: Icons.pie_chart_outline_rounded),
    (cmd: 'batal', label: 'Batal', icon: Icons.undo_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    NativeBridge.setShareListener(_onWarmShareReceived);
  }

  Future<void> _onWarmShareReceived(Map<String, dynamic> payload) async {
    if (!mounted) return;
    HapticFeedback.lightImpact();
    final chatProvider = context.read<ChatProvider>();
    final outcome = await chatProvider.handleSharedReceipt(payload);
    _scrollToBottom();
    if (!mounted || outcome.createdTransactionIds.isEmpty) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 74),
          content: const Text('Struk QRIS otomatis tercatat.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              HapticFeedback.selectionClick();
              chatProvider.undoTransactionIds(outcome.createdTransactionIds);
            },
          ),
        ),
      );
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final offset = _scrollCtrl.offset;
    final shouldShow = offset > 160;
    if (shouldShow != _showBackToBottom) {
      setState(() => _showBackToBottom = shouldShow);
    }

    // Lazy paginate older messages when nearing the top (maxScrollExtent in reverse list)
    final maxExtent = _scrollCtrl.position.maxScrollExtent;
    if (maxExtent > 0 && offset >= maxExtent - 180) {
      context.read<ChatProvider>().loadMoreOlder();
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _send([String? overrideText]) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();
    if (overrideText == null) {
      _inputCtrl.clear();
    }
    if (_showCommandBar) {
      setState(() => _showCommandBar = false);
    }

    final chatProvider = context.read<ChatProvider>();
    SendMessageOutcome outcome;
    try {
      outcome = await chatProvider.sendMessage(text);
    } catch (e) {
      if (!mounted) return;
      if (overrideText == null) {
        _inputCtrl.text = text;
        _inputCtrl.selection = TextSelection.fromPosition(
          TextPosition(offset: text.length),
        );
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 74),
            content: Text('Gagal menyimpan pesan: $e'),
          ),
        );
      return;
    }
    _scrollToBottom();
    _focusNode.requestFocus();

    if (!mounted || outcome.createdTransactionIds.isEmpty) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 74),
          content: Text(
            outcome.createdTransactionIds.length == 1
                ? 'Transaksi tercatat.'
                : '${outcome.createdTransactionIds.length} transaksi tercatat.',
          ),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              HapticFeedback.selectionClick();
              chatProvider.undoTransactionIds(outcome.createdTransactionIds);
            },
          ),
        ),
      );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      if (_scrollCtrl.offset <= 2) return;
      _scrollCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final border = AppTheme.borderOf(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: border),
        ),
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset(
                'assets/icon/sakuchat_icon.png',
                width: 32,
                height: 32,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('SakuChat'),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Offline · Siap catat',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.inkSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Dashboard & Riwayat',
            icon: const Icon(Icons.dashboard_rounded),
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DashboardScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Pengaturan & Menu',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SettingsDictionaryScreen(),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Surgical rebuild: Balance Strip only rebuilds when balance values change
          Selector<FinanceProvider,
              ({BalanceSummary overall, BalanceSummary monthly, int today})>(
            selector: (_, f) => (
              overall: f.overallBalance,
              monthly: f.currentMonthBalance,
              today: f.todayExpense,
            ),
            builder: (context, data, _) => _CompactBalanceStrip(
              overall: data.overall,
              monthly: data.monthly,
              todaySpend: data.today,
              expanded: _balanceExpanded,
              onToggle: () {
                HapticFeedback.selectionClick();
                setState(() => _balanceExpanded = !_balanceExpanded);
              },
            ),
          ),

          // Surgical rebuild: Subtle In-App Update pill banner when a newer GitHub Release is available
          Selector<UpdateProvider, ({bool show, AppReleaseInfo? release})>(
            selector: (_, u) => (show: u.showBanner, release: u.availableRelease),
            builder: (context, data, _) {
              if (!data.show || data.release == null) {
                return const SizedBox.shrink();
              }
              return _UpdateAvailableBanner(
                release: data.release!,
                onTap: () => showUpdateDialog(context),
                onDismiss: () => context.read<UpdateProvider>().dismissBanner(),
              );
            },
          ),

          // Surgical rebuild: Due recurring banner
          Selector<RecurringProvider, List<RecurringRule>>(
            selector: (_, r) => r.dueRules,
            builder: (context, dueRules, _) {
              if (dueRules.isEmpty) return const SizedBox.shrink();
              return _DueRecurringBanner(
                rules: dueRules,
                onConfirm: (rule) async {
                  HapticFeedback.lightImpact();
                  await context.read<ChatProvider>().confirmRecurringRule(rule);
                  _scrollToBottom();
                },
                onSkip: (rule) {
                  HapticFeedback.selectionClick();
                  context.read<RecurringProvider>().skipDueRule(rule);
                },
              );
            },
          ),

          // Timeline with reverse ListView + floating Back-to-Bottom button
          Expanded(
            child: Stack(
              children: [
                RepaintBoundary(
                  child: Consumer<ChatProvider>(
                    builder: (context, chatProvider, _) {
                      if (chatProvider.isLoading) {
                        return const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          ),
                        );
                      }
                      final messages = chatProvider.messages;
                      if (messages.isEmpty) {
                        return _WelcomeEmptyState(onSampleTap: _send);
                      }

                      final extraLoader = chatProvider.isLoadingMore ? 1 : 0;
                      return ListView.builder(
                        controller: _scrollCtrl,
                        reverse: true,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                        itemCount: messages.length + extraLoader,
                        itemBuilder: (context, index) {
                          if (index >= messages.length) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            );
                          }

                          final chronoIdx = messages.length - 1 - index;
                          final msg = messages[chronoIdx];
                          final showDateSeparator = chronoIdx == 0 ||
                              !DateFormatter.isSameDay(
                                messages[chronoIdx - 1].createdAt,
                                msg.createdAt,
                              );

                          final bubble = msg.isUser
                              ? _UserBubble(message: msg)
                              : _BotBubble(
                                  message: msg,
                                  transactions: chatProvider
                                      .transactionsForBotMessage(msg.id),
                                );

                          if (!showDateSeparator) return bubble;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _DateSeparatorPill(date: msg.createdAt),
                              bubble,
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),

                // Floating Back-to-Bottom pill
                Positioned(
                  right: 16,
                  bottom: 14,
                  child: IgnorePointer(
                    ignoring: !_showBackToBottom,
                    child: AnimatedScale(
                      scale: _showBackToBottom ? 1.0 : 0.75,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: AnimatedOpacity(
                        opacity: _showBackToBottom ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 160),
                        child: Material(
                          color: AppTheme.cardOf(context),
                          elevation: 4,
                          shadowColor: Colors.black26,
                          shape: StadiumBorder(
                            side: BorderSide(color: border),
                          ),
                          child: InkWell(
                            customBorder: const StadiumBorder(),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _scrollToBottom();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: AppTheme.primaryTextOf(context),
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    'Terbaru',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.inkPrimaryOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Collapsible quick slash-command strip
          AnimatedSize(
            duration: const Duration(milliseconds: 170),
            curve: Curves.easeOutCubic,
            child: _showCommandBar
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                    decoration: BoxDecoration(
                      color: AppTheme.cardOf(context),
                      border: Border(top: BorderSide(color: border)),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _slashCommands.map((c) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(c.icon, size: 15),
                              label: Text(c.label),
                              backgroundColor: AppTheme.surfaceOf(context),
                              side: BorderSide(color: border),
                              onPressed: () => _send(c.cmd),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),

          // Composer bar
          Selector<ChatProvider, bool>(
            selector: (_, c) => c.isSending,
            builder: (context, isSending, _) => _ChatInputBar(
              controller: _inputCtrl,
              focusNode: _focusNode,
              isSending: isSending,
              commandBarOpen: _showCommandBar,
              onToggleCommands: () {
                HapticFeedback.selectionClick();
                setState(() => _showCommandBar = !_showCommandBar);
              },
              onSend: _send,
            ),
          ),
        ],
      ),
    );
  }
}

class _UpdateAvailableBanner extends StatelessWidget {
  final AppReleaseInfo release;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  const _UpdateAvailableBanner({
    required this.release,
    required this.onTap,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.primarySoftOf(context).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.system_update_rounded,
            size: 18,
            color: AppTheme.primaryTextOf(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Text(
                'Update ${release.tagName} tersedia (${release.apkSizeMb.toStringAsFixed(1)} MB) · Ketuk untuk pasang',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.inkPrimaryOf(context),
                ),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: AppTheme.inkSecondaryOf(context),
            ),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}

class _DateSeparatorPill extends StatelessWidget {
  final DateTime date;

  const _DateSeparatorPill({required this.date});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 6, bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3.5),
        decoration: BoxDecoration(
          color: AppTheme.cardOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderOf(context)),
        ),
        child: Text(
          DateFormatter.formatRelativeDate(date),
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSecondaryOf(context),
          ),
        ),
      ),
    );
  }
}

class _DueRecurringBanner extends StatelessWidget {
  final List<RecurringRule> rules;
  final Future<void> Function(RecurringRule) onConfirm;
  final void Function(RecurringRule) onSkip;

  const _DueRecurringBanner({
    required this.rules,
    required this.onConfirm,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final rule = rules.first;
    final extraCount = rules.length - 1;
    final isDark = AppTheme.isDark(context);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF172554) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF3B82F6).withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.event_repeat_rounded,
            color: Color(0xFF2563EB),
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  extraCount > 0
                      ? 'Jatuh Tempo (${rules.length} jadwal)'
                      : 'Jadwal Rutin Jatuh Tempo',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFF93C5FD)
                        : const Color(0xFF1D4ED8),
                  ),
                ),
                Text(
                  '${rule.title} · ${RupiahFormatter.format(rule.amount)}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.inkPrimaryOf(context),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => onSkip(rule),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Lewati'),
          ),
          const SizedBox(width: 4),
          FilledButton(
            onPressed: () => onConfirm(rule),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
            child: const Text('Catat'),
          ),
        ],
      ),
    );
  }
}

class _CompactBalanceStrip extends StatelessWidget {
  final BalanceSummary overall;
  final BalanceSummary monthly;
  final int todaySpend;
  final bool expanded;
  final VoidCallback onToggle;

  const _CompactBalanceStrip({
    required this.overall,
    required this.monthly,
    required this.todaySpend,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final border = AppTheme.borderOf(context);
    final spendRatio = monthly.totalIncome > 0
        ? (monthly.totalExpense / monthly.totalIncome).clamp(0.0, 1.0)
        : 0.0;

    return Material(
      color: AppTheme.cardOf(context),
      child: InkWell(
        onTap: onToggle,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: border)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: 'Total Duit',
                      value: RupiahFormatter.format(overall.availableBalance),
                      valueColor: overall.availableBalance < 0
                          ? TransactionTypes.colorFor(TransactionTypes.expense)
                          : AppTheme.inkPrimaryOf(context),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 26,
                    color: border,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  Expanded(
                    child: _MiniStat(
                      label: 'Spend Bulan Ini',
                      value: RupiahFormatter.format(monthly.totalExpense),
                      valueColor:
                          TransactionTypes.colorFor(TransactionTypes.expense),
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppTheme.inkMutedOf(context),
                      size: 20,
                    ),
                  ),
                ],
              ),
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 180),
                crossFadeState: expanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: const SizedBox.shrink(),
                secondChild: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceOf(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SubStat(
                                label: 'Masuk (Bln)',
                                value: RupiahFormatter.formatCompact(
                                  monthly.totalIncome,
                                ),
                                color: TransactionTypes.colorFor(
                                  TransactionTypes.income,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _SubStat(
                                label: 'Spend Hari Ini',
                                value: RupiahFormatter.formatCompact(
                                  todaySpend,
                                ),
                                color: TransactionTypes.colorFor(
                                  TransactionTypes.expense,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _SubStat(
                                label: 'Sisa Kas (Bln)',
                                value: RupiahFormatter.formatCompact(
                                  monthly.availableBalance,
                                ),
                                color: AppTheme.inkPrimaryOf(context),
                              ),
                            ),
                          ],
                        ),
                        if (monthly.totalIncome > 0) ...[
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: spendRatio,
                              minHeight: 4,
                              backgroundColor: TransactionTypes.colorFor(
                                TransactionTypes.income,
                              ).withValues(alpha: 0.2),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                spendRatio >= 0.9
                                    ? const Color(0xFFE11D48)
                                    : AppTheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSecondaryOf(context),
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.moneyStyle(
            fontSize: 15.5,
            color: valueColor,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }
}

class _SubStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SubStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: AppTheme.inkSecondaryOf(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTheme.moneyStyle(
            fontSize: 12.5,
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _WelcomeEmptyState extends StatelessWidget {
  final Future<void> Function(String) onSampleTap;

  const _WelcomeEmptyState({required this.onSampleTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppTheme.primarySoftOf(context),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 28,
                color: AppTheme.primaryTextOf(context),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Pantau Total Duit & Spend',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppTheme.inkPrimaryOf(context),
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Catat pengeluaran & pemasukan secepat chat. 100% offline, super ringan, langsung tersimpan.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: AppTheme.inkSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Ketuk untuk langsung coba:',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.inkMutedOf(context),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: _ChatScreenState._quickSamples.map((sample) {
                return ActionChip(
                  backgroundColor: AppTheme.cardOf(context),
                  side: BorderSide(color: AppTheme.borderOf(context)),
                  label: Text(
                    sample,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.inkPrimaryOf(context),
                    ),
                  ),
                  onPressed: () => onSampleTap(sample),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  final ChatMessage message;

  const _UserBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: const BoxDecoration(
          color: AppTheme.primary,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(5),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              message.textContent,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              DateFormatter.formatTime(message.createdAt),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 9.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BotBubble extends StatelessWidget {
  final ChatMessage message;
  final List<TransactionItem> transactions;

  const _BotBubble({
    required this.message,
    required this.transactions,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.9,
        ),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.cardOf(context),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(5),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
          border: Border.all(color: AppTheme.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 13,
                  color: AppTheme.primaryTextOf(context),
                ),
                const SizedBox(width: 5),
                Text(
                  'SakuChat',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryTextOf(context),
                  ),
                ),
                const Spacer(),
                Text(
                  DateFormatter.formatTime(message.createdAt),
                  style: TextStyle(
                    fontSize: 9.5,
                    color: AppTheme.inkMutedOf(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              message.textContent,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: AppTheme.inkPrimaryOf(context),
              ),
            ),
            if (message.messageType == 'transaction_card' &&
                transactions.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '(Transaksi ini telah dihapus / dibatalkan)',
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: AppTheme.inkMutedOf(context),
                  ),
                ),
              ),
            for (final tx in transactions) TransactionCard(transaction: tx),
          ],
        ),
      ),
    );
  }
}

class _ChatInputBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isSending;
  final bool commandBarOpen;
  final VoidCallback onToggleCommands;
  final VoidCallback onSend;

  const _ChatInputBar({
    required this.controller,
    required this.focusNode,
    required this.isSending,
    required this.commandBarOpen,
    required this.onToggleCommands,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final border = AppTheme.borderOf(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        decoration: BoxDecoration(
          color: AppTheme.cardOf(context),
          border: Border(top: BorderSide(color: border)),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Perintah cepat',
              onPressed: onToggleCommands,
              style: IconButton.styleFrom(
                backgroundColor: commandBarOpen
                    ? AppTheme.primarySoftOf(context)
                    : AppTheme.surfaceOf(context),
                foregroundColor: commandBarOpen
                    ? AppTheme.primaryTextOf(context)
                    : AppTheme.inkSecondaryOf(context),
                side: BorderSide(
                  color: commandBarOpen ? AppTheme.primary : border,
                ),
              ),
              icon: Icon(
                commandBarOpen ? Icons.close_rounded : Icons.bolt_rounded,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: 'kopi 10k lewat bca, gajian 5jt...',
                  hintStyle: TextStyle(
                    color: AppTheme.inkMutedOf(context),
                    fontSize: 13.5,
                  ),
                  filled: true,
                  fillColor: AppTheme.surfaceOf(context),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide(color: border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(
                      color: AppTheme.primary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 42,
              height: 42,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                ),
                onPressed: isSending ? null : onSend,
                child: isSending
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.arrow_upward_rounded, size: 21),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
