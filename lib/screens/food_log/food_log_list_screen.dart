import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../models/food_log.dart';
import '../../providers/food_log_provider.dart';
import '../../core/constants.dart';

class FoodLogListScreen extends ConsumerWidget {
  const FoodLogListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final logsAsync = ref.watch(foodLogNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Food Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(foodLogNotifierProvider.notifier).reload(),
          ),
        ],
      ),
      body: logsAsync.when(
        data: (logs) {
          if (logs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('🍽️', style: TextStyle(fontSize: 60)),
                  const SizedBox(height: 16),
                  Text(
                    'No food logs yet',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => context.push('/add-food'),
                    child: const Text('Log your first meal'),
                  ),
                ],
              ),
            );
          }

          // Group logs by date
          final grouped = <String, List<FoodLog>>{};
          for (final log in logs) {
            final key =
                DateFormat('yyyy-MM-dd').format(log.loggedAt);
            grouped.putIfAbsent(key, () => []).add(log);
          }

          final sortedDates = grouped.keys.toList()
            ..sort((a, b) => b.compareTo(a));

          return RefreshIndicator(
            onRefresh: () =>
                ref.read(foodLogNotifierProvider.notifier).reload(),
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: sortedDates.length,
              itemBuilder: (context, index) {
                final dateKey = sortedDates[index];
                final dayLogs = grouped[dateKey]!;
                final date = DateTime.parse(dateKey);
                final totalCalories = dayLogs.fold<int>(
                    0, (sum, l) => sum + (l.calories ?? 0));

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            DateFormat('MMM d (EEE)')
                                .format(date),
                            style:
                                theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          if (totalCalories > 0)
                            Text(
                              'Total: ${totalCalories} kcal',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    ...dayLogs.map((log) =>
                        _buildFoodLogTile(context, ref, theme, log)),
                    const Divider(height: 1),
                  ],
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 8),
              Text('Something went wrong: $e'),
              TextButton(
                onPressed: () =>
                    ref.read(foodLogNotifierProvider.notifier).reload(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFoodLogTile(BuildContext context, WidgetRef ref,
      ThemeData theme, FoodLog log) {
    return Dismissible(
      key: Key(log.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        color: Colors.red,
        padding: const EdgeInsets.only(right: 20),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.delete_outline, color: Colors.white),
            SizedBox(height: 4),
            Text(
              'Delete',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete'),
            content:
                Text('Delete "${log.foodName}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) async {
        try {
          await ref
              .read(foodLogNotifierProvider.notifier)
              .deleteLog(log.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Deleted')),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to delete: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      },
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: log.imageUrl != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    log.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                      child:
                          Text('🍽️', style: TextStyle(fontSize: 24)),
                    ),
                  ),
                )
              : const Center(
                  child: Text('🍽️', style: TextStyle(fontSize: 24)),
                ),
        ),
        title: Text(
          log.foodName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _sourceIcon(log.source),
                const SizedBox(width: 4),
                Text(
                  '${AppConstants.getMealTypeLabel(log.mealType)} • ${DateFormat('HH:mm').format(log.loggedAt)}',
                  style: TextStyle(
                    color: Colors.grey.shade500,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            if (log.description != null && log.description!.isNotEmpty)
              Text(
                log.description!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                ),
              ),
          ],
        ),
        trailing: log.calories != null
            ? Text(
                '${log.calories}kcal',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                  fontSize: 13,
                ),
              )
            : null,
      ),
    );
  }

  Widget _sourceIcon(String source) {
    switch (source) {
      case 'photo':
        return const Icon(Icons.camera_alt, size: 12, color: Colors.blue);
      case 'email':
        return const Icon(Icons.email, size: 12, color: Colors.orange);
      default:
        return const Icon(Icons.edit, size: 12, color: Colors.grey);
    }
  }
}
