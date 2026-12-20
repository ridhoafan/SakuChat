import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../domain/models.dart';
import '../../providers/category_provider.dart';
import '../../providers/chat_provider.dart';
import 'edit_transaction_sheet.dart';

class TransactionCard extends StatelessWidget {
  final TransactionItem transaction;

  const TransactionCard({super.key, required this.transaction});

  @override
  Widget build(BuildContext context) {
    final typeColor = TransactionTypes.colorFor(transaction.type);
    final catProvider = context.watch<CategoryProvider>();
    final catColor = catProvider.colorFor(transaction.category);
    final isToday = DateFormatter.isSameDay(
      transaction.transactionDate,
      DateTime.now(),
    );

    final quickChips = transaction.suggestedCategories.isNotEmpty
        ? transaction.suggestedCategories
        : const [
            AppCategories.food,
            AppCategories.transport,
            AppCategories.shopping,
          ];

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppTheme.surfaceOf(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: transaction.needsReview
                ? const Color(0xFFF59E0B).withValues(alpha: 0.75)
                : AppTheme.borderOf(context),
            width: transaction.needsReview ? 1.2 : 1,
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Editorial vertical accent bar
              Container(width: 3.5, color: typeColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: category icon + label + source/review pill
                      Row(
                        children: [
                          Icon(
                            catProvider.iconFor(transaction.category),
                            size: 13.5,
                            color: catColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${transaction.type} · ${transaction.category}',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.inkSecondaryOf(context),
                              ),
                            ),
                          ),
                          if (transaction.needsReview)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.isDark(context)
                                    ? const Color(0xFF451A03)
                                    : const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Perlu cek?',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.isDark(context)
                                      ? const Color(0xFFFCD34D)
                                      : const Color(0xFFB45309),
                                ),
                              ),
                            )
                          else
                            Text(
                              PredictionSources.labelFor(
                                transaction.predictionSource,
                              ),
                              style: TextStyle(
                                fontSize: 10,
                                color: AppTheme.inkMutedOf(context),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Main row: note + tabular amount
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Expanded(
                            child: Text(
                              transaction.note,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.inkPrimaryOf(context),
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            RupiahFormatter.formatSigned(
                              transaction.amount,
                              transaction.type,
                            ),
                            style: AppTheme.moneyStyle(
                              fontSize: 15,
                              color: typeColor,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),

                      // Footer: optional relative date + edit button
                      Row(
                        children: [
                          if (!isToday) ...[
                            Icon(
                              Icons.schedule_rounded,
                              size: 11.5,
                              color: AppTheme.inkMutedOf(context),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              DateFormatter.formatRelativeDate(
                                transaction.transactionDate,
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.inkSecondaryOf(context),
                              ),
                            ),
                          ],
                          const Spacer(),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              showEditTransactionSheet(context, transaction);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.edit_outlined,
                                    size: 12.5,
                                    color: AppTheme.primaryTextOf(context),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    'Ubah',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.primaryTextOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (transaction.needsReview) ...[
                        const SizedBox(height: 8),
                        const Divider(height: 1),
                        const SizedBox(height: 7),
                        Text(
                          'Pilih kategori (langsung dipelajari):',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.inkSecondaryOf(context),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: quickChips.map((cat) {
                            return ActionChip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              backgroundColor: AppTheme.cardOf(context),
                              side: BorderSide(
                                color: AppTheme.borderOf(context),
                              ),
                              avatar: Icon(
                                catProvider.iconFor(cat),
                                size: 13.5,
                                color: catProvider.colorFor(cat),
                              ),
                              label: Text(
                                cat,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.inkPrimaryOf(context),
                                ),
                              ),
                              onPressed: () async {
                                HapticFeedback.selectionClick();
                                final feedback = await context
                                    .read<ChatProvider>()
                                    .quickCorrectCategory(transaction, cat);
                                if (feedback != null && context.mounted) {
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(feedback),
                                        behavior: SnackBarBehavior.floating,
                                        margin: const EdgeInsets.fromLTRB(
                                          12,
                                          0,
                                          12,
                                          74,
                                        ),
                                      ),
                                    );
                                }
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ],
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
