import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants.dart';
import '../../providers/food_log_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/claude_service.dart';
import '../../services/supabase_service.dart';

class RecommendationsScreen extends ConsumerStatefulWidget {
  const RecommendationsScreen({super.key});

  @override
  ConsumerState<RecommendationsScreen> createState() =>
      _RecommendationsScreenState();
}

class _RecommendationsScreenState
    extends ConsumerState<RecommendationsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Meal recommendation state ──
  bool _isGenerating = false;
  Map<String, dynamic>? _mealResult;
  String _selectedMealType = 'lunch';
  final _mealCravingController = TextEditingController();

  // ── Fridge recipe state ──
  Uint8List? _fridgeImageBytes;
  String? _fridgeImageType;
  bool _isAnalyzingFridge = false;
  Map<String, dynamic>? _recipeResult;
  final _recipeCravingController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    _mealCravingController.dispose();
    _recipeCravingController.dispose();
    super.dispose();
  }

  String _getMealEmoji(String type) {
    const map = {'breakfast': '🌅', 'lunch': '☀️', 'dinner': '🌙', 'snack': '🍎'};
    return map[type] ?? '🍽️';
  }

  // ── Meal recommendation ─────────────────────────────────────────

  Future<void> _generateRecommendations() async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final profile = ref.read(profileNotifierProvider).valueOrNull;
    if (profile == null) return;

    setState(() => _isGenerating = true);
    try {
      final service = SupabaseService.instance;
      final recentLogs = await service.getRecentFoodLogs(user.id);
      final todayCalories = ref.read(todaysCaloriesProvider);

      final apiKey = dotenv.env['CLAUDE_API_KEY'] ?? '';
      final claude = ClaudeService(apiKey);
      final result = await claude.getRecommendations(
        profile,
        recentLogs,
        mealType: _selectedMealType,
        todayCalories: todayCalories,
        craving: _mealCravingController.text.trim().isEmpty
            ? null
            : _mealCravingController.text.trim(),
      );

      await service.addRecommendation({
        'user_id': user.id,
        'content': result.toString(),
        'recommendation_type': 'ai',
      });

      setState(() => _mealResult = result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to generate: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  // ── Fridge recipe ───────────────────────────────────────────────

  Future<void> _pickFridgeImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _fridgeImageBytes = bytes;
      _fridgeImageType = picked.mimeType ?? 'image/jpeg';
      _recipeResult = null;
    });
  }

  Future<void> _analyzeAndRecommendRecipes() async {
    if (_fridgeImageBytes == null) return;
    final profile = ref.read(profileNotifierProvider).valueOrNull;
    if (profile == null) return;

    setState(() => _isAnalyzingFridge = true);
    try {
      final apiKey = dotenv.env['CLAUDE_API_KEY'] ?? '';
      final claude = ClaudeService(apiKey);
      final result = await claude.getRecipeFromFridgePhoto(
        _fridgeImageBytes!,
        _fridgeImageType ?? 'image/jpeg',
        profile,
        craving: _recipeCravingController.text.trim().isEmpty
            ? null
            : _recipeCravingController.text.trim(),
      );
      setState(() => _recipeResult = result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Recipe analysis failed: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzingFridge = false);
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take a photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickFridgeImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickFridgeImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Recommendations'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.auto_awesome, size: 18), text: 'Meal Plan'),
            Tab(icon: Icon(Icons.kitchen_outlined, size: 18), text: 'Fridge Recipes'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildMealTab(theme),
          _buildRecipeTab(theme),
        ],
      ),
    );
  }

  // ─── Meal recommendation tab ──────────────────────────────────────

  Widget _buildMealTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary,
                  theme.colorScheme.primary.withValues(alpha: 0.8),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '🤖 AI Personalised Recommendation',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Analysing your profile and meal history\nto recommend a personalised meal plan.',
                  style: TextStyle(color: Colors.white70, height: 1.5),
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: List.generate(AppConstants.mealTypeIds.length, (i) {
                      final id = AppConstants.mealTypeIds[i];
                      final selected = _selectedMealType == id;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedMealType = id),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: selected ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              children: [
                                Text(_getMealEmoji(id),
                                    style: const TextStyle(fontSize: 16)),
                                const SizedBox(height: 2),
                                Text(
                                  AppConstants.mealTypes[i],
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: selected
                                        ? theme.colorScheme.primary
                                        : Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 12),
                _buildCravingInput(
                  controller: _mealCravingController,
                  hint: 'e.g. chicken, pasta, something light...',
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _isGenerating ? null : _generateRecommendations,
                  icon: _isGenerating
                      ? const SizedBox(
                          width: 16, height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.auto_awesome),
                  label: Text(_isGenerating ? 'Analysing...' : 'Get Recommendation'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: theme.colorScheme.primary,
                    minimumSize: const Size(double.infinity, 44),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_isGenerating)
            _buildLoadingCard(theme, 'AI is analysing your diet...\nPlease wait a moment.'),
          if (_mealResult != null && !_isGenerating) ...[
            if (_mealResult!['daily_summary'] != null) ...[
              _buildSummaryCard(theme, _mealResult!['daily_summary']),
              const SizedBox(height: 16),
            ],
            if (_mealResult!['recommendations'] != null) ...[
              Text(
                'Recommendations',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ...(_mealResult!['recommendations'] as List<dynamic>)
                  .asMap()
                  .entries
                  .map((entry) => _buildMealRecommendationCard(
                      theme, entry.value, entry.key)),
              const SizedBox(height: 16),
            ],
            if (_mealResult!['tips'] != null) ...[
              Text(
                'Health Tips',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              _buildTipsCard(theme, _mealResult!['tips']),
            ],
          ],
          if (_mealResult == null && !_isGenerating)
            _buildEmptyPrompt('✨', 'Tap the button above\nto get AI recommendations'),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ─── Fridge recipe tab ────────────────────────────────────────────

  Widget _buildRecipeTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF43A047),
                  const Color(0xFF66BB6A),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '🧊 Fridge Recipes',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Upload a photo of your fridge or ingredients\nto get personalised recipe suggestions.',
                  style: TextStyle(color: Colors.white70, height: 1.5),
                ),
                const SizedBox(height: 16),
                // Photo upload area
                GestureDetector(
                  onTap: _showImageSourceSheet,
                  child: Container(
                    height: 160,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.5),
                        width: 1.5,
                      ),
                    ),
                    child: _fridgeImageBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(
                                  _fridgeImageBytes!,
                                  fit: BoxFit.cover,
                                ),
                                Positioned(
                                  top: 8, right: 8,
                                  child: GestureDetector(
                                    onTap: _showImageSourceSheet,
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Icon(
                                        Icons.edit_outlined,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(Icons.add_photo_alternate_outlined,
                                  color: Colors.white70, size: 40),
                              SizedBox(height: 8),
                              Text(
                                'Add a fridge or ingredients photo',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Tap to use camera or gallery',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                _buildCravingInput(
                  controller: _recipeCravingController,
                  hint: 'e.g. stir-fry, soup, chicken-based...',
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: (_fridgeImageBytes == null || _isAnalyzingFridge)
                      ? null
                      : _analyzeAndRecommendRecipes,
                  icon: _isAnalyzingFridge
                      ? const SizedBox(
                          width: 16, height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.restaurant_menu),
                  label: Text(_isAnalyzingFridge ? 'Analysing...' : 'Get Recipe Ideas'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF43A047),
                    minimumSize: const Size(double.infinity, 44),
                    disabledBackgroundColor: Colors.white.withValues(alpha: 0.4),
                    disabledForegroundColor: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_isAnalyzingFridge)
            _buildLoadingCard(theme, 'AI is identifying ingredients\nand finding recipes...'),
          if (_recipeResult != null && !_isAnalyzingFridge) ...[
            // Detected ingredients
            if (_recipeResult!['detected_ingredients'] != null) ...[
              _buildDetectedIngredientsCard(
                  theme, _recipeResult!['detected_ingredients'] as List<dynamic>),
              const SizedBox(height: 16),
            ],
            // Recipe list
            if (_recipeResult!['recipes'] != null) ...[
              Text(
                'Recommended Recipes',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ...(_recipeResult!['recipes'] as List<dynamic>)
                  .asMap()
                  .entries
                  .map((entry) =>
                      _buildRecipeCard(theme, entry.value, entry.key)),
              const SizedBox(height: 16),
            ],
            // Cooking tips
            if (_recipeResult!['tips'] != null) ...[
              Text(
                'Cooking Tips',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              _buildTipsCard(theme, _recipeResult!['tips']),
            ],
          ],
          if (_recipeResult == null && !_isAnalyzingFridge && _fridgeImageBytes == null)
            _buildEmptyPrompt('🧊', 'Upload a fridge photo to get\npersonalised recipe ideas'),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ─── Shared widgets ───────────────────────────────────────────────

  Widget _buildCravingInput({
    required TextEditingController controller,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Today's Craving",
          style: TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              const Text('🍽️', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  maxLines: 1,
                ),
              ),
              GestureDetector(
                onTap: () => controller.clear(),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (_, value, __) => value.text.isEmpty
                      ? const SizedBox.shrink()
                      : const Icon(Icons.close, color: Colors.white54, size: 16),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingCard(ThemeData theme, String message) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          CircularProgressIndicator(color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPrompt(String emoji, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 60)),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(ThemeData theme, String summary) {
    return Container(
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
              Icon(Icons.analytics_outlined, color: Colors.blue.shade600, size: 20),
              const SizedBox(width: 8),
              Text(
                "Today's Diet Analysis",
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Colors.blue.shade700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(summary, style: const TextStyle(height: 1.5)),
        ],
      ),
    );
  }

  Widget _buildMealRecommendationCard(ThemeData theme, dynamic rec, int index) {
    final colors = [
      [const Color(0xFFE8F5E9), const Color(0xFF2E7D32)],
      [const Color(0xFFFFF3E0), const Color(0xFFE65100)],
      [const Color(0xFFE3F2FD), const Color(0xFF1565C0)],
      [const Color(0xFFF3E5F5), const Color(0xFF6A1B9A)],
      [const Color(0xFFE0F2F1), const Color(0xFF004D40)],
    ];
    final colorPair = colors[index % colors.length];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorPair[0],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rec['title'] ?? 'Recommendation',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: colorPair[1],
            ),
          ),
          const SizedBox(height: 8),
          Text(rec['description'] ?? '', style: const TextStyle(height: 1.5)),
          if (rec['reason'] != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    rec['reason'],
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetectedIngredientsCard(ThemeData theme, List<dynamic> ingredients) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.kitchen_outlined, color: Colors.green.shade700, size: 20),
              const SizedBox(width: 8),
              Text(
                'Detected Ingredients',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Colors.green.shade700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ingredients
                .map((i) => Chip(
                      label: Text(
                        i.toString(),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade800,
                        ),
                      ),
                      backgroundColor: Colors.green.shade100,
                      side: BorderSide.none,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRecipeCard(ThemeData theme, dynamic recipe, int index) {
    final List<List<Color>> colors = [
      [const Color(0xFFE8F5E9), const Color(0xFF2E7D32)],
      [const Color(0xFFFFF8E1), const Color(0xFFE65100)],
      [const Color(0xFFE3F2FD), const Color(0xFF1565C0)],
      [const Color(0xFFF3E5F5), const Color(0xFF6A1B9A)],
      [const Color(0xFFE0F2F1), const Color(0xFF004D40)],
    ];
    final colorPair = colors[index % colors.length];

    final steps = recipe['steps'] as List<dynamic>? ?? [];
    final ingredientsNeeded = recipe['ingredients_needed'] as List<dynamic>? ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: colorPair[0],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                recipe['name'] ?? 'Recipe',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: colorPair[1],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                recipe['description'] ?? '',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _RecipeBadge(
                    icon: Icons.local_fire_department_outlined,
                    label: '${recipe['estimated_calories'] ?? 0}kcal',
                    color: colorPair[1],
                  ),
                  const SizedBox(width: 8),
                  _RecipeBadge(
                    icon: Icons.timer_outlined,
                    label: recipe['cook_time'] ?? '-',
                    color: colorPair[1],
                  ),
                  const SizedBox(width: 8),
                  _RecipeBadge(
                    icon: Icons.bar_chart,
                    label: recipe['difficulty'] ?? '-',
                    color: colorPair[1],
                  ),
                ],
              ),
            ],
          ),
          children: [
            if (ingredientsNeeded.isNotEmpty) ...[
              _RecipeSectionTitle('Ingredients Needed', colorPair[1]),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6, runSpacing: 6,
                children: ingredientsNeeded
                    .map((i) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: (colorPair[1]).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            i.toString(),
                            style: TextStyle(
                              fontSize: 12,
                              color: colorPair[1],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
            ],
            if (steps.isNotEmpty) ...[
              _RecipeSectionTitle('Instructions', colorPair[1]),
              const SizedBox(height: 6),
              ...steps.map((step) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      step.toString(),
                      style: const TextStyle(height: 1.5, fontSize: 13),
                    ),
                  )),
              const SizedBox(height: 8),
            ],
            if (recipe['reason'] != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline,
                      size: 14, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      recipe['reason'],
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTipsCard(ThemeData theme, List<dynamic> tips) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.shade100),
      ),
      child: Column(
        children: tips.asMap().entries.map((entry) {
          return Padding(
            padding: EdgeInsets.only(bottom: entry.key < tips.length - 1 ? 10 : 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${entry.key + 1}.',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Colors.amber.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    entry.value.toString(),
                    style: const TextStyle(height: 1.5),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _RecipeBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _RecipeBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _RecipeSectionTitle extends StatelessWidget {
  final String title;
  final Color color;

  const _RecipeSectionTitle(this.title, this.color);

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 13,
        color: color,
      ),
    );
  }
}
