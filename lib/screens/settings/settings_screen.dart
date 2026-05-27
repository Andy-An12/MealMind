import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _allergyController = TextEditingController();
  final _preferredFoodController = TextEditingController();

  String? _selectedGender;
  String? _selectedReligion;
  String? _selectedNationality;
  String? _selectedVegetarianType;
  Set<String> _selectedCategories = {};
  List<String> _allergies = [];
  List<String> _preferredFoods = [];
  bool _isLoading = false;
  bool _initialized = false;

  @override
  void dispose() {
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _allergyController.dispose();
    _preferredFoodController.dispose();
    super.dispose();
  }

  void _initFromProfile(UserProfile profile) {
    if (_initialized) return;
    _ageController.text = profile.age?.toString() ?? '';
    _heightController.text = profile.heightCm?.toString() ?? '';
    _weightController.text = profile.weightKg?.toString() ?? '';
    _selectedGender = profile.gender;

    // DB에 저장된 값이 현재 옵션 목록에 없으면 null로 초기화
    // (언어 변경 등으로 옵션 값이 바뀐 경우 에러 방지)
    _selectedReligion = AppConstants.religions.contains(profile.religion)
        ? profile.religion
        : null;
    _selectedNationality = AppConstants.nationalities.contains(profile.nationality)
        ? profile.nationality
        : null;
    _selectedVegetarianType = AppConstants.vegetarianTypes
            .any((vt) => vt['id'] == profile.vegetarianType)
        ? profile.vegetarianType
        : null;

    _selectedCategories = Set.from(profile.interestCategories);
    _allergies = List.from(profile.foodAllergies);
    _preferredFoods = List.from(profile.preferredFoods);
    _initialized = true;
  }

  Future<void> _save() async {
    setState(() => _isLoading = true);
    try {
      final current = ref.read(profileNotifierProvider).valueOrNull;
      if (current == null) return;

      final updated = current.copyWith(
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
        vegetarianType: _selectedCategories.contains('vegetarian')
            ? _selectedVegetarianType
            : null,
        clearVegetarianType: !_selectedCategories.contains('vegetarian'),
        interestCategories: _selectedCategories.toList(),
        foodAllergies: _allergies,
        preferredFoods: _preferredFoods,
      );

      await ref.read(profileNotifierProvider.notifier).updateProfile(updated);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saved'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authNotifierProvider.notifier).signOut();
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
    final profileAsync = ref.watch(profileNotifierProvider);

    return profileAsync.when(
      data: (profile) {
        if (profile != null) _initFromProfile(profile);
        return _buildContent(theme, profile);
      },
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, __) => _buildContent(theme, null),
    );
  }

  Widget _buildContent(ThemeData theme, UserProfile? profile) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile Settings'),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _save,
            child: _isLoading
                ? const SizedBox(
                    width: 20, height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Email (read-only)
            if (profile != null) ...[
              _SectionTitle('Account'),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.email_outlined),
                  title: Text(
                    ref.read(currentUserProvider)?.email ?? '',
                    style: theme.textTheme.bodyMedium,
                  ),
                  subtitle: const Text('Email'),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Basic info
            _SectionTitle('Basic Info'),
            const SizedBox(height: 12),

            // Gender
            Text('Gender', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _GenderButton(label: 'Male', icon: '👨', value: 'male',
                    selected: _selectedGender == 'male',
                    onTap: () => setState(() => _selectedGender = 'male'))),
                const SizedBox(width: 12),
                Expanded(child: _GenderButton(label: 'Female', icon: '👩', value: 'female',
                    selected: _selectedGender == 'female',
                    onTap: () => setState(() => _selectedGender = 'female'))),
              ],
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _ageController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Age', prefixIcon: Icon(Icons.cake_outlined), suffixText: 'yrs'),
            ),
            const SizedBox(height: 12),

            Row(children: [
              Expanded(child: TextFormField(
                controller: _heightController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Height', prefixIcon: Icon(Icons.height), suffixText: 'cm'),
              )),
              const SizedBox(width: 12),
              Expanded(child: TextFormField(
                controller: _weightController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Weight', prefixIcon: Icon(Icons.monitor_weight_outlined), suffixText: 'kg'),
              )),
            ]),

            // Calorie goal preview
            if (_canCalculateCalories()) ...[
              const SizedBox(height: 12),
              _buildCaloriePreview(theme),
            ],

            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedReligion,
              decoration: const InputDecoration(labelText: 'Religion', prefixIcon: Icon(Icons.church_outlined)),
              hint: const Text('Select'),
              items: AppConstants.religions.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (v) => setState(() => _selectedReligion = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedNationality,
              decoration: const InputDecoration(labelText: 'Nationality', prefixIcon: Icon(Icons.flag_outlined)),
              hint: const Text('Select'),
              items: AppConstants.nationalities.map((n) => DropdownMenuItem(value: n, child: Text(n))).toList(),
              onChanged: (v) => setState(() => _selectedNationality = v),
            ),

            const SizedBox(height: 24),

            // Interests
            _SectionTitle('Interests'),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 2.8,
              ),
              itemCount: AppConstants.interestCategories.length,
              itemBuilder: (context, index) {
                final cat = AppConstants.interestCategories[index];
                final id = cat['id']!;
                final isSelected = _selectedCategories.contains(id);
                return GestureDetector(
                  onTap: () => setState(() {
                    if (isSelected) {
                      _selectedCategories.remove(id);
                      if (id == 'vegetarian') _selectedVegetarianType = null;
                    } else {
                      _selectedCategories.add(id);
                    }
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: isSelected ? theme.colorScheme.primaryContainer : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? theme.colorScheme.primary : Colors.grey.shade200,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(children: [
                      Text(cat['icon']!, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 8),
                      Flexible(child: Text(cat['label']!,
                        style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600,
                          color: isSelected ? theme.colorScheme.primary : Colors.black87,
                        ), overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
                );
              },
            ),

            // Vegetarian type (shown when vegetarian is selected)
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              child: _selectedCategories.contains('vegetarian')
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        Row(children: [
                          const Text('🥗', style: TextStyle(fontSize: 16)),
                          const SizedBox(width: 6),
                          Text('Vegetarian Type',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            )),
                        ]),
                        const SizedBox(height: 8),
                        ...AppConstants.vegetarianTypes.map((vt) {
                          final selected = _selectedVegetarianType == vt['id'];
                          return GestureDetector(
                            onTap: () => setState(() =>
                                _selectedVegetarianType = vt['id']),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: selected
                                    ? theme.colorScheme.primaryContainer
                                    : Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected
                                      ? theme.colorScheme.primary
                                      : Colors.grey.shade200,
                                  width: selected ? 2 : 1,
                                ),
                              ),
                              child: Row(children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(vt['label']!,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: selected
                                              ? theme.colorScheme.primary
                                              : Colors.black87,
                                        )),
                                      const SizedBox(height: 2),
                                      Text(vt['description']!,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade500,
                                        )),
                                    ],
                                  ),
                                ),
                                if (selected)
                                  Icon(Icons.check_circle,
                                      color: theme.colorScheme.primary,
                                      size: 20),
                              ]),
                            ),
                          );
                        }),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),

            const SizedBox(height: 24),

            // Food allergies
            _SectionTitle('Food Allergies'),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextFormField(
                controller: _allergyController,
                decoration: const InputDecoration(
                  hintText: 'e.g. nuts, seafood',
                  prefixIcon: Icon(Icons.warning_amber_outlined)),
                onFieldSubmitted: _addAllergy,
              )),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: () => _addAllergy(_allergyController.text), icon: const Icon(Icons.add)),
            ]),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: _allergies.map((a) => Chip(
                label: Text(a),
                onDeleted: () => setState(() => _allergies.remove(a)),
                deleteIcon: const Icon(Icons.close, size: 16),
              )).toList(),
            ),

            const SizedBox(height: 24),

            // Preferred foods
            _SectionTitle('Preferred Foods'),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextFormField(
                controller: _preferredFoodController,
                decoration: const InputDecoration(
                  hintText: 'e.g. chicken, pasta',
                  prefixIcon: Icon(Icons.favorite_border)),
                onFieldSubmitted: _addPreferredFood,
              )),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: () => _addPreferredFood(_preferredFoodController.text), icon: const Icon(Icons.add)),
            ]),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: _preferredFoods.map((f) => Chip(
                label: Text(f),
                onDeleted: () => setState(() => _preferredFoods.remove(f)),
                deleteIcon: const Icon(Icons.close, size: 16),
              )).toList(),
            ),

            const SizedBox(height: 32),

            // Save button
            ElevatedButton(
              onPressed: _isLoading ? null : _save,
              child: _isLoading
                  ? const SizedBox(
                      height: 20, width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Save Changes'),
            ),
            const SizedBox(height: 12),

            // Sign out
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout, color: Colors.red),
              label: const Text('Sign Out', style: TextStyle(color: Colors.red)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                side: const BorderSide(color: Colors.red),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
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
      child: Row(children: [
        const Text('🔥', style: TextStyle(fontSize: 24)),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Calorie Goal', style: theme.textTheme.bodySmall),
          Text('${tdee.round()} kcal / day',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800, color: theme.colorScheme.primary)),
        ]),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Text(title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700));
  }
}

class _GenderButton extends StatelessWidget {
  final String label, icon, value;
  final bool selected;
  final VoidCallback onTap;

  const _GenderButton({
    required this.label, required this.icon, required this.value,
    required this.selected, required this.onTap,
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
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(icon, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(
            fontWeight: FontWeight.w600,
            color: selected ? theme.colorScheme.primary : Colors.black87,
          )),
        ]),
      ),
    );
  }
}
