import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/app_theme.dart';
import 'data/database_helper.dart';
import 'data/sakuchat_repository.dart';
import 'nlp/sakuchat_engine.dart';
import 'nlp/tfidf_classifier.dart';
import 'providers/budget_provider.dart';
import 'providers/category_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/dictionary_provider.dart';
import 'providers/finance_provider.dart';
import 'providers/recurring_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/update_provider.dart';
import 'services/native_bridge.dart';
import 'ui/screens/chat_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  DatabaseHelper.ensureInitializedForPlatform();

  // Launch frame 1 immediately without blocking on model JSON parsing.
  final repository = SakuChatRepository(DatabaseHelper());
  runApp(SakuChatApp(repository: repository));
}

class SakuChatApp extends StatefulWidget {
  final SakuChatRepository repository;
  final TfidfClassifier? classifier;

  const SakuChatApp({
    super.key,
    required this.repository,
    this.classifier,
  });

  @override
  State<SakuChatApp> createState() => _SakuChatAppState();
}

class _SakuChatAppState extends State<SakuChatApp> {
  late final ThemeProvider _themeProvider;
  late final CategoryProvider _categoryProvider;
  late final BudgetProvider _budgetProvider;
  late final RecurringProvider _recurringProvider;
  late final FinanceProvider _financeProvider;
  late final DictionaryProvider _dictionaryProvider;
  late final ChatProvider _chatProvider;
  late final UpdateProvider _updateProvider;
  Future<TfidfClassifier>? _modelFuture;

  @override
  void initState() {
    super.initState();
    _themeProvider = ThemeProvider(widget.repository);
    _categoryProvider = CategoryProvider(widget.repository);
    _budgetProvider = BudgetProvider(widget.repository);
    _recurringProvider = RecurringProvider(widget.repository);
    _financeProvider = FinanceProvider(widget.repository);
    _dictionaryProvider = DictionaryProvider(widget.repository);
    _updateProvider = UpdateProvider(widget.repository);

    final engine = SakuChatEngine(
      classifier: widget.classifier,
      classifierLoader: _getOrLoadModel,
      repository: widget.repository,
    );

    _chatProvider = ChatProvider(
      repository: widget.repository,
      engine: engine,
      onDataMutated: _onDataMutated,
    );

    _bootstrapCritical();
  }

  /// Loads & parses nlp_model.json in a background isolate right after frame 1.
  /// Falls back to main-thread parsing if compute() fails, and resets future on error.
  Future<TfidfClassifier> _getOrLoadModel() {
    if (widget.classifier != null) {
      return Future.value(widget.classifier!);
    }
    return _modelFuture ??= _loadModelOffMainThread().catchError((Object e) {
      _modelFuture = null;
      throw e;
    });
  }

  Future<TfidfClassifier> _loadModelOffMainThread() async {
    final jsonStr = await rootBundle.loadString('assets/nlp_model.json');
    try {
      return await compute(parseTfidfModelInIsolate, jsonStr);
    } catch (e) {
      debugPrint('Isolate model parse fallback to main thread: $e');
      return TfidfClassifier.fromJsonString(jsonStr);
    }
  }

  /// Only load what ChatScreen frame 1 genuinely needs.
  /// Budgets, Dictionary, full Recurring list, and Dashboard load lazily on open.
  Future<void> _bootstrapCritical() async {
    if (widget.classifier == null) {
      // Warm up ML model concurrently off the main thread.
      _getOrLoadModel();
    }
    try {
      await Future.wait([
        _themeProvider.load(),
        _chatProvider.loadInitial(),
        _financeProvider.refreshStripOnly(markDashboardDirty: true),
        _categoryProvider.refresh(),
        _recurringProvider.refreshDueOnly(),
      ]);

      // Handle any QRIS/bank receipt shared during cold-start
      final initialShare = await NativeBridge.getInitialShare();
      if (initialShare != null) {
        await _chatProvider.handleSharedReceipt(initialShare);
      }

      // Non-blocking silent update check (max 1x/24h on Android, 0ms startup impact)
      _updateProvider.initAndCheckSilentlyIfDue();
    } catch (e, st) {
      debugPrint('Bootstrap error: $e\n$st');
    }
  }

  Future<void> _onDataMutated() async {
    await Future.wait([
      _financeProvider.refreshStripOnly(markDashboardDirty: true),
      _recurringProvider.refreshDueOnly(),
    ]);
  }

  @override
  void dispose() {
    NativeBridge.setShareListener(null);
    _chatProvider.dispose();
    _financeProvider.dispose();
    _dictionaryProvider.dispose();
    _categoryProvider.dispose();
    _budgetProvider.dispose();
    _recurringProvider.dispose();
    _themeProvider.dispose();
    _updateProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _themeProvider),
        ChangeNotifierProvider.value(value: _categoryProvider),
        ChangeNotifierProvider.value(value: _budgetProvider),
        ChangeNotifierProvider.value(value: _recurringProvider),
        ChangeNotifierProvider.value(value: _financeProvider),
        ChangeNotifierProvider.value(value: _dictionaryProvider),
        ChangeNotifierProvider.value(value: _chatProvider),
        ChangeNotifierProvider.value(value: _updateProvider),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) => MaterialApp(
          title: 'SakuChat',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme(),
          darkTheme: AppTheme.darkTheme(),
          themeMode: themeProvider.themeMode,
          home: const ChatScreen(),
        ),
      ),
    );
  }
}
