import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../core/constants.dart';
import '../../models/food_log.dart';
import '../../providers/food_log_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/claude_service.dart';
import '../../services/supabase_service.dart';
import 'package:uuid/uuid.dart';

class AddFoodScreen extends ConsumerStatefulWidget {
  const AddFoodScreen({super.key});

  @override
  ConsumerState<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends ConsumerState<AddFoodScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Photo tab state
  XFile? _selectedImage;
  Uint8List? _imageBytes;
  bool _isAnalyzing = false;
  Map<String, dynamic>? _analysisResult;

  // Manual tab state
  final _manualFormKey = GlobalKey<FormState>();
  final _foodNameController = TextEditingController();
  final _caloriesController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _selectedMealType = 'lunch';
  bool _isAnalyzingName = false;
  Map<String, dynamic>? _nameAnalysisResult;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    _foodNameController.dispose();
    _caloriesController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _analyzeByName() async {
    final name = _foodNameController.text.trim();
    if (name.isEmpty) return;
    setState(() { _isAnalyzingName = true; _nameAnalysisResult = null; });
    try {
      final apiKey = dotenv.env['CLAUDE_API_KEY'] ?? '';
      final claude = ClaudeService(apiKey);
      final result = await claude.analyzeFoodByName(name);
      setState(() {
        _nameAnalysisResult = result;
        _foodNameController.text = result['food_name'] ?? name;
        _caloriesController.text = (result['calories'] ?? '').toString();
        _descriptionController.text = result['description'] ?? '';
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Analysis failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzingName = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (file == null) return;

    final bytes = await file.readAsBytes();
    setState(() {
      _selectedImage = file;
      _imageBytes = bytes;
      _analysisResult = null;
    });

    await _analyzeImage(bytes);
  }

  Future<void> _analyzeImage(Uint8List bytes) async {
    setState(() => _isAnalyzing = true);
    try {
      final apiKey = dotenv.env['CLAUDE_API_KEY'] ?? '';
      final claude = ClaudeService(apiKey);
      final result = await claude.analyzeFoodPhoto(bytes, 'image/jpeg');
      setState(() {
        _analysisResult = result;
        _foodNameController.text = result['food_name'] ?? '';
        _caloriesController.text =
            (result['calories'] ?? '').toString();
        _descriptionController.text = result['description'] ?? '';
      });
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

  Future<void> _saveFromPhoto() async {
    if (_imageBytes == null) return;

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() => _isSaving = true);
    try {
      String? imageUrl;
      // Upload image
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      imageUrl = await SupabaseService.instance
          .uploadFoodImage(user.id, _imageBytes!, fileName);

      final log = FoodLog(
        id: const Uuid().v4(),
        userId: user.id,
        foodName: _foodNameController.text.trim().isEmpty
            ? 'Unknown food'
            : _foodNameController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        calories: int.tryParse(_caloriesController.text),
        mealType: _selectedMealType,
        imageUrl: imageUrl,
        source: 'photo',
        loggedAt: DateTime.now(),
        aiAnalysis: _analysisResult ?? {},
        createdAt: DateTime.now(),
      );

      await ref.read(foodLogNotifierProvider.notifier).addLog(log);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Meal logged!'),
            backgroundColor: Colors.green,
          ),
        );
        context.pop();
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

  Future<void> _saveManual() async {
    if (!_manualFormKey.currentState!.validate()) return;

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() => _isSaving = true);
    try {
      final log = FoodLog(
        id: const Uuid().v4(),
        userId: user.id,
        foodName: _foodNameController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        calories: int.tryParse(_caloriesController.text),
        mealType: _selectedMealType,
        source: 'manual',
        loggedAt: DateTime.now(),
        aiAnalysis: _nameAnalysisResult ?? {},
        createdAt: DateTime.now(),
      );

      await ref.read(foodLogNotifierProvider.notifier).addLog(log);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Meal logged!'),
            backgroundColor: Colors.green,
          ),
        );
        context.pop();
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
        title: const Text('Log a Meal'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '📷 Photo'),
            Tab(text: '✏️ Manual'),
            Tab(text: '📧 Email'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPhotoTab(theme),
          _buildManualTab(theme),
          _buildEmailTab(theme),
        ],
      ),
    );
  }

  Widget _buildPhotoTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Image picker area
          GestureDetector(
            onTap: () => _showImageSourceSheet(),
            child: Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.grey.shade300,
                  style: BorderStyle.solid,
                  width: 2,
                ),
              ),
              child: _imageBytes != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(_imageBytes!, fit: BoxFit.cover),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.camera_alt_outlined,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Take or choose a photo',
                          style: TextStyle(color: Colors.grey.shade500),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Camera'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Gallery'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ),
            ],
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
                  const Text('AI is analysing your food...'),
                ],
              ),
            ),
          if (_imageBytes != null && !_isAnalyzing) ...[
            _buildConfirmationForm(theme),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isSaving ? null : _saveFromPhoto,
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save'),
            ),
          ],
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildConfirmationForm(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_analysisResult != null) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color:
                  theme.colorScheme.primaryContainer.withOpacity(0.4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome,
                    color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'AI analysis complete! Please review below.',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        TextFormField(
          controller: _foodNameController,
          decoration: const InputDecoration(
            labelText: 'Food name',
            prefixIcon: Icon(Icons.restaurant),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _caloriesController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Calories (kcal)',
            prefixIcon: Icon(Icons.local_fire_department_outlined),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _selectedMealType,
          decoration: const InputDecoration(
            labelText: 'Meal type',
            prefixIcon: Icon(Icons.schedule_outlined),
          ),
          items: List.generate(
            AppConstants.mealTypeIds.length,
            (i) => DropdownMenuItem(
              value: AppConstants.mealTypeIds[i],
              child: Text(AppConstants.mealTypes[i]),
            ),
          ),
          onChanged: (v) =>
              setState(() => _selectedMealType = v ?? 'lunch'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _descriptionController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Notes (optional)',
            prefixIcon: Icon(Icons.notes_outlined),
            alignLabelWithHint: true,
          ),
        ),
        if (_analysisResult != null &&
            _analysisResult!['nutrition'] != null) ...[
          const SizedBox(height: 16),
          _buildNutritionInfo(theme, _analysisResult!['nutrition']),
        ],
      ],
    );
  }

  Widget _buildNutritionInfo(
      ThemeData theme, Map<String, dynamic> nutrition) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Nutrition Info',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _nutritionItem(
                  theme, 'Protein', '${nutrition['protein'] ?? 0}g'),
              _nutritionItem(
                  theme, 'Carbs', '${nutrition['carbs'] ?? 0}g'),
              _nutritionItem(
                  theme, 'Fat', '${nutrition['fat'] ?? 0}g'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _nutritionItem(ThemeData theme, String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildManualTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _manualFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Food name input + analyse button
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _foodNameController,
                    textInputAction: TextInputAction.search,
                    onFieldSubmitted: (_) => _analyzeByName(),
                    decoration: const InputDecoration(
                      labelText: 'Food name',
                      hintText: 'e.g. pasta, chicken salad, sushi',
                      prefixIcon: Icon(Icons.restaurant),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Please enter a food name' : null,
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: SizedBox(
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isAnalyzingName ? null : _analyzeByName,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(64, 56),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: _isAnalyzingName
                          ? const SizedBox(
                              width: 20, height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.auto_awesome, size: 18),
                                SizedBox(height: 2),
                                Text('Analyse', style: TextStyle(fontSize: 11)),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            ),

            // AI analysis result
            if (_nameAnalysisResult != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.auto_awesome, color: theme.colorScheme.primary, size: 16),
                      const SizedBox(width: 6),
                      Text('AI Analysis',
                        style: TextStyle(fontWeight: FontWeight.w700, color: theme.colorScheme.primary)),
                    ]),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _nutritionItem(theme, '🔥 Cal',
                            '${_nameAnalysisResult!['calories'] ?? 0} kcal'),
                        _nutritionItem(theme, '💪 Protein',
                            '${(_nameAnalysisResult!['nutrition'] as Map?)?['protein'] ?? 0}g'),
                        _nutritionItem(theme, '🌾 Carbs',
                            '${(_nameAnalysisResult!['nutrition'] as Map?)?['carbs'] ?? 0}g'),
                        _nutritionItem(theme, '🥑 Fat',
                            '${(_nameAnalysisResult!['nutrition'] as Map?)?['fat'] ?? 0}g'),
                      ],
                    ),
                    if (_nameAnalysisResult!['description'] != null) ...[
                      const SizedBox(height: 8),
                      Text(_nameAnalysisResult!['description'],
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onPrimaryContainer)),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedMealType,
              decoration: const InputDecoration(
                labelText: 'Meal type',
                prefixIcon: Icon(Icons.schedule_outlined),
              ),
              items: List.generate(
                AppConstants.mealTypeIds.length,
                (i) => DropdownMenuItem(
                  value: AppConstants.mealTypeIds[i],
                  child: Text(AppConstants.mealTypes[i]),
                ),
              ),
              onChanged: (v) => setState(() => _selectedMealType = v ?? 'lunch'),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: (_isSaving || _isAnalyzingName) ? null : _saveManual,
              child: _isSaving
                  ? const SizedBox(
                      height: 20, width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Save'),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildEmailTab(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('📧', style: TextStyle(fontSize: 60)),
          const SizedBox(height: 16),
          Text(
            'Import from Email',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Paste a delivery confirmation email\nand AI will automatically detect your order.',
            style: TextStyle(
              color: Colors.grey.shade600,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: () {
              context.pop();
              context.push('/email-import');
            },
            icon: const Icon(Icons.email_outlined),
            label: const Text('Go to Email Import'),
          ),
        ],
      ),
    );
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: const Text('Take a photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Choose from gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
