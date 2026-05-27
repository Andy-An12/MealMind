import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:uuid/uuid.dart';
import '../../providers/food_log_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/claude_service.dart';
import '../../models/food_log.dart';
import '../../core/constants.dart';

class EmailImportScreen extends ConsumerStatefulWidget {
  const EmailImportScreen({super.key});

  @override
  ConsumerState<EmailImportScreen> createState() =>
      _EmailImportScreenState();
}

class _EmailImportScreenState
    extends ConsumerState<EmailImportScreen> {
  final _emailController = TextEditingController();
  bool _isAnalyzing = false;
  List<Map<String, dynamic>>? _parsedOrders;
  final Set<int> _selectedOrders = {};
  bool _isSaving = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _analyzeEmail() async {
    if (_emailController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please paste email content')),
      );
      return;
    }

    setState(() {
      _isAnalyzing = true;
      _parsedOrders = null;
      _selectedOrders.clear();
    });

    try {
      final apiKey = dotenv.env['CLAUDE_API_KEY'] ?? '';
      final claude = ClaudeService(apiKey);
      final result =
          await claude.parseEmailForFood(_emailController.text);

      final orders =
          (result['orders'] as List<dynamic>?)
              ?.map((o) => o as Map<String, dynamic>)
              .toList() ??
          [];

      setState(() {
        _parsedOrders = orders;
        // Select all by default
        _selectedOrders.addAll(
            Iterable<int>.generate(orders.length));
      });

      if (orders.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No food orders found in the email.'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Analysis failed: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _addSelectedOrders() async {
    if (_selectedOrders.isEmpty || _parsedOrders == null) return;

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() => _isSaving = true);
    try {
      int savedCount = 0;
      for (final index in _selectedOrders) {
        final order = _parsedOrders![index];
        DateTime loggedAt;
        try {
          loggedAt = DateTime.parse(
              order['order_date'] ?? DateTime.now().toString());
        } catch (_) {
          loggedAt = DateTime.now();
        }

        final log = FoodLog(
          id: const Uuid().v4(),
          userId: user.id,
          foodName: order['food_name'] ?? 'Unknown food',
          description: order['description'],
          calories: order['calories_estimate'] is int
              ? order['calories_estimate'] as int
              : int.tryParse(
                  order['calories_estimate']?.toString() ?? ''),
          mealType: 'dinner', // default for delivery
          source: 'email',
          loggedAt: loggedAt,
          createdAt: DateTime.now(),
        );

        await ref.read(foodLogNotifierProvider.notifier).addLog(log);
        savedCount++;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$savedCount meal(s) added!'),
            backgroundColor: Colors.green,
          ),
        );
        setState(() {
          _parsedOrders = null;
          _selectedOrders.clear();
          _emailController.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Import from Email'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Instructions
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.blue.shade100),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline,
                          color: Colors.blue.shade600, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'How to use',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _instructionRow('1', 'Open your delivery confirmation email'),
                  const SizedBox(height: 6),
                  _instructionRow('2', 'Select all and copy the email content'),
                  const SizedBox(height: 6),
                  _instructionRow('3', 'Paste it below and tap Analyse'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Email text field
            TextField(
              controller: _emailController,
              maxLines: 8,
              decoration: InputDecoration(
                hintText:
                    'Paste email content here...\n\nExample:\nOrder Confirmation\nOrder #12345\nChicken burger x1\nTotal: \$15.00',
                hintStyle: TextStyle(
                  color: Colors.grey.shade400,
                  fontSize: 13,
                  height: 1.5,
                ),
                alignLabelWithHint: true,
                contentPadding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _isAnalyzing ? null : _analyzeEmail,
              icon: _isAnalyzing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.search),
              label: Text(_isAnalyzing ? 'Analysing...' : 'Analyse'),
            ),
            const SizedBox(height: 20),
            if (_isAnalyzing)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    CircularProgressIndicator(
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    const Text('Analysing your email...'),
                  ],
                ),
              ),
            if (_parsedOrders != null && !_isAnalyzing) ...[
              if (_parsedOrders!.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Text('🔍',
                            style: TextStyle(fontSize: 40)),
                        const SizedBox(height: 12),
                        Text(
                          'No food orders found.\nTry a different email.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Found ${_parsedOrders!.length} order(s)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          if (_selectedOrders.length ==
                              _parsedOrders!.length) {
                            _selectedOrders.clear();
                          } else {
                            _selectedOrders.addAll(
                                Iterable<int>.generate(
                                    _parsedOrders!.length));
                          }
                        });
                      },
                      child: Text(
                        _selectedOrders.length ==
                                _parsedOrders!.length
                            ? 'Deselect All'
                            : 'Select All',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ..._parsedOrders!.asMap().entries.map(
                  (entry) => _buildOrderCard(
                      theme, entry.key, entry.value),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _selectedOrders.isEmpty || _isSaving
                      ? null
                      : _addSelectedOrders,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.add),
                  label: Text(_isSaving
                      ? 'Saving...'
                      : 'Add ${_selectedOrders.length} selected'),
                ),
              ],
            ],
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _instructionRow(String number, String text) {
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: Colors.blue.shade600,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: Colors.blue.shade700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOrderCard(
      ThemeData theme, int index, Map<String, dynamic> order) {
    final isSelected = _selectedOrders.contains(index);

    return GestureDetector(
      onTap: () {
        setState(() {
          if (isSelected) {
            _selectedOrders.remove(index);
          } else {
            _selectedOrders.add(index);
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primaryContainer.withOpacity(0.5)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Checkbox(
              value: isSelected,
              onChanged: (v) {
                setState(() {
                  if (v == true) {
                    _selectedOrders.add(index);
                  } else {
                    _selectedOrders.remove(index);
                  }
                });
              },
              activeColor: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order['food_name'] ?? 'Unknown food',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  if (order['description'] != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      order['description'],
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (order['calories_estimate'] != null) ...[
                        Icon(
                          Icons.local_fire_department_outlined,
                          size: 14,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '~${order['calories_estimate']} kcal',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (order['order_date'] != null) ...[
                        Icon(Icons.calendar_today,
                            size: 12, color: Colors.grey.shade500),
                        const SizedBox(width: 2),
                        Text(
                          order['order_date'],
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
