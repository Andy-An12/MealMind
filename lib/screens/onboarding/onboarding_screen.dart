import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants.dart';
import '../../providers/profile_provider.dart';
import '../../providers/auth_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isLoading = false;

  // Step 2: Categories
  final Set<String> _selectedCategories = {};

  // Step 3: Profile
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  String? _selectedGender;
  String? _selectedReligion;
  String? _selectedNationality;

  // Step 4: Allergies
  final _allergyController = TextEditingController();
  final List<String> _allergies = [];

  // Step 4: Preferred Foods
  final _preferredFoodController = TextEditingController();
  final List<String> _preferredFoods = [];

  @override
  void dispose() {
    _pageController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _allergyController.dispose();
    _preferredFoodController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < 4) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  bool _canProceed() {
    if (_currentPage == 1 && _selectedCategories.isEmpty) return false;
    return true;
  }

  Future<void> _complete() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(profileNotifierProvider.notifier).completeOnboarding(
            categories: _selectedCategories.toList(),
            age: _ageController.text.isNotEmpty
                ? int.tryParse(_ageController.text)
                : null,
            gender: _selectedGender,
            heightCm: _heightController.text.isNotEmpty
                ? double.tryParse(_heightController.text)
                : null,
            weightKg: _weightController.text.isNotEmpty
                ? double.tryParse(_weightController.text)
                : null,
            religion: _selectedReligion,
            nationality: _selectedNationality,
            allergies: _allergies,
            preferredFoods: _preferredFoods,
          );
      if (mounted) context.go('/home');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An error occurred: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _addAllergy(String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty && !_allergies.contains(trimmed)) {
      setState(() {
        _allergies.add(trimmed);
        _allergyController.clear();
      });
    }
  }

  void _addPreferredFood(String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty && !_preferredFoods.contains(trimmed)) {
      setState(() {
        _preferredFoods.add(trimmed);
        _preferredFoodController.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            // Progress indicator
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_currentPage > 0)
                        IconButton(
                          icon: const Icon(Icons.arrow_back_ios),
                          onPressed: _prevPage,
                        )
                      else
                        const SizedBox(width: 48),
                      Text(
                        '${_currentPage + 1} / 5',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.grey.shade500,
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await ref
                              .read(profileNotifierProvider.notifier)
                              .completeOnboarding(
                                categories: [],
                                allergies: [],
                                preferredFoods: [],
                              );
                          if (mounted) context.go('/home');
                        },
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (_currentPage + 1) / 5,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation(
                        theme.colorScheme.primary),
                    borderRadius: BorderRadius.circular(4),
                    minHeight: 6,
                  ),
                ],
              ),
            ),
            // Page content
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (p) => setState(() => _currentPage = p),
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildWelcomePage(theme),
                  _buildCategoriesPage(theme),
                  _buildProfilePage(theme),
                  _buildAllergiesPage(theme),
                  _buildCompletionPage(theme),
                ],
              ),
            ),
            // Bottom buttons
            if (_currentPage < 4)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: ElevatedButton(
                  onPressed: _canProceed() ? _nextPage : null,
                  child: Text(
                    _currentPage == 3 ? 'Finish' : 'Next',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomePage(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🥗', style: TextStyle(fontSize: 80)),
          const SizedBox(height: 32),
          Text(
            'Welcome!',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'AI Diet Coach will help you manage your nutrition.\n\nAnswer a few questions to get personalised recommendations.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: Colors.grey.shade600,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withOpacity(0.3),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _featureRow('📷', 'Auto-analyse calories from food photos'),
                const SizedBox(height: 12),
                _featureRow('📧', 'Log meals from delivery confirmation emails'),
                const SizedBox(height: 12),
                _featureRow('🤖', 'AI-powered personalised meal recommendations'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureRow(String icon, String text) {
    return Row(
      children: [
        Text(icon, style: const TextStyle(fontSize: 20)),
        const SizedBox(width: 12),
        Text(text, style: const TextStyle(fontSize: 14)),
      ],
    );
  }

  Widget _buildCategoriesPage(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text(
            'Select your interests',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Please select at least one',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.4,
            ),
            itemCount: AppConstants.interestCategories.length,
            itemBuilder: (context, index) {
              final cat = AppConstants.interestCategories[index];
              final id = cat['id']!;
              final isSelected = _selectedCategories.contains(id);

              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (isSelected) {
                      _selectedCategories.remove(id);
                    } else {
                      _selectedCategories.add(id);
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? theme.colorScheme.primaryContainer
                        : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : Colors.grey.shade200,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        cat['icon']!,
                        style: const TextStyle(fontSize: 28),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        cat['label']!,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: isSelected
                              ? theme.colorScheme.primary
                              : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProfilePage(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text(
            'Tell us about yourself',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Used to calculate your calorie goal (optional)',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),

          // Gender
          Text('Gender', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _GenderButton(
                  label: 'Male',
                  icon: '👨',
                  value: 'male',
                  selected: _selectedGender == 'male',
                  onTap: () => setState(() => _selectedGender = 'male'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _GenderButton(
                  label: 'Female',
                  icon: '👩',
                  value: 'female',
                  selected: _selectedGender == 'female',
                  onTap: () => setState(() => _selectedGender = 'female'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Age
          TextFormField(
            controller: _ageController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Age',
              prefixIcon: Icon(Icons.cake_outlined),
              hintText: 'e.g. 25',
              suffixText: 'yrs',
            ),
          ),
          const SizedBox(height: 16),

          // Height / Weight
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _heightController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Height',
                    prefixIcon: Icon(Icons.height),
                    hintText: 'e.g. 170',
                    suffixText: 'cm',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _weightController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Weight',
                    prefixIcon: Icon(Icons.monitor_weight_outlined),
                    hintText: 'e.g. 65',
                    suffixText: 'kg',
                  ),
                ),
              ),
            ],
          ),

          // Calorie goal preview
          if (_canCalculateCalories()) ...[
            const SizedBox(height: 20),
            _buildCaloriePreview(theme),
          ],

          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _selectedReligion,
            decoration: const InputDecoration(
              labelText: 'Religion',
              prefixIcon: Icon(Icons.church_outlined),
            ),
            items: AppConstants.religions
                .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                .toList(),
            onChanged: (v) => setState(() => _selectedReligion = v),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _selectedNationality,
            decoration: const InputDecoration(
              labelText: 'Nationality',
              prefixIcon: Icon(Icons.flag_outlined),
            ),
            items: AppConstants.nationalities
                .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                .toList(),
            onChanged: (v) => setState(() => _selectedNationality = v),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  bool _canCalculateCalories() {
    return _ageController.text.isNotEmpty &&
        _heightController.text.isNotEmpty &&
        _weightController.text.isNotEmpty &&
        _selectedGender != null;
  }

  Widget _buildCaloriePreview(ThemeData theme) {
    final age = int.tryParse(_ageController.text);
    final height = double.tryParse(_heightController.text);
    final weight = double.tryParse(_weightController.text);
    if (age == null || height == null || weight == null) return const SizedBox();

    final double bmr;
    if (_selectedGender == 'male') {
      bmr = 88.362 + (13.397 * weight) + (4.799 * height) - (5.677 * age);
    } else {
      bmr = 447.593 + (9.247 * weight) + (3.098 * height) - (4.330 * age);
    }
    double tdee = bmr * 1.375;
    if (_selectedCategories.contains('diet')) tdee -= 300;
    if (_selectedCategories.contains('muscle')) tdee += 300;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Text('🔥', style: TextStyle(fontSize: 24)),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Calorie Goal',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              Text(
                '${tdee.round()} kcal / day',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAllergiesPage(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text(
            'Food Allergies & Preferences',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Used for personalised recommendations (optional)',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          // Allergies
          Text(
            'Food Allergies',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _allergyController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. nuts, seafood, dairy',
                    prefixIcon: Icon(Icons.warning_amber_outlined),
                  ),
                  onFieldSubmitted: _addAllergy,
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () => _addAllergy(_allergyController.text),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _allergies
                .map((a) => Chip(
                      label: Text(a),
                      onDeleted: () =>
                          setState(() => _allergies.remove(a)),
                      deleteIcon: const Icon(Icons.close, size: 16),
                    ))
                .toList(),
          ),
          const SizedBox(height: 24),
          // Preferred Foods
          Text(
            'Preferred Foods',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _preferredFoodController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. chicken, pasta, sushi',
                    prefixIcon: Icon(Icons.favorite_border),
                  ),
                  onFieldSubmitted: _addPreferredFood,
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () =>
                    _addPreferredFood(_preferredFoodController.text),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _preferredFoods
                .map((f) => Chip(
                      label: Text(f),
                      onDeleted: () =>
                          setState(() => _preferredFoods.remove(f)),
                      deleteIcon: const Icon(Icons.close, size: 16),
                    ))
                .toList(),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildCompletionPage(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🎉', style: TextStyle(fontSize: 80)),
          const SizedBox(height: 32),
          Text(
            'All Set!',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Start your journey with AI Diet Coach\nand build healthier eating habits!',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: Colors.grey.shade600,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 40),
          ElevatedButton(
            onPressed: _isLoading ? null : _complete,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Get Started'),
          ),
        ],
      ),
    );
  }
}

class _GenderButton extends StatelessWidget {
  final String label;
  final String icon;
  final String value;
  final bool selected;
  final VoidCallback onTap;

  const _GenderButton({
    required this.label,
    required this.icon,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.primaryContainer : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? theme.colorScheme.primary : Colors.grey.shade200,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selected ? theme.colorScheme.primary : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
