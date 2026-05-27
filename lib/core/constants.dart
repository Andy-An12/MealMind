class AppConstants {
  static const String appName = 'AI Diet Coach';

  // Interest categories
  static const List<Map<String, String>> interestCategories = [
    {
      'id': 'health',
      'label': 'Health Management',
      'icon': '🏃',
      'description': 'Calorie and nutrient balance tracking'
    },
    {
      'id': 'muscle',
      'label': 'Muscle Building',
      'icon': '💪',
      'description': 'Protein intake and workout diet'
    },
    {
      'id': 'diet',
      'label': 'Weight Loss',
      'icon': '⚖️',
      'description': 'Calorie control and weight management'
    },
    {
      'id': 'vegetarian',
      'label': 'Vegetarian',
      'icon': '🥗',
      'description': 'Plant-based and vegetarian meals'
    },
    {
      'id': 'preference',
      'label': 'Food Preferences',
      'icon': '❤️',
      'description': 'Track and discover your favourite foods'
    },
    {
      'id': 'suggestion',
      'label': 'What to Eat?',
      'icon': '🤔',
      'description': 'Personalised food suggestions'
    },
  ];

  // Vegetarian types
  static const List<Map<String, String>> vegetarianTypes = [
    {
      'id': 'flexitarian',
      'label': 'Flexitarian',
      'description': 'Mostly plant-based, occasional meat allowed',
    },
    {
      'id': 'pescatarian',
      'label': 'Pescatarian',
      'description': 'Fish & seafood allowed, no other meat',
    },
    {
      'id': 'lacto_ovo',
      'label': 'Lacto-Ovo Vegetarian',
      'description': 'Dairy & eggs allowed, no meat or fish',
    },
    {
      'id': 'lacto',
      'label': 'Lacto Vegetarian',
      'description': 'Dairy allowed, no eggs, meat or fish',
    },
    {
      'id': 'ovo',
      'label': 'Ovo Vegetarian',
      'description': 'Eggs allowed, no dairy, meat or fish',
    },
    {
      'id': 'vegan',
      'label': 'Vegan',
      'description': 'No animal products of any kind',
    },
  ];

  static const List<String> mealTypes = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];
  static const List<String> mealTypeIds = [
    'breakfast',
    'lunch',
    'dinner',
    'snack'
  ];

  static const List<String> religions = [
    'None',
    'Christianity',
    'Catholicism',
    'Buddhism',
    'Islam',
    'Hinduism',
    'Judaism',
    'Other'
  ];

  static const List<String> nationalities = [
    'American',
    'British',
    'Australian',
    'Canadian',
    'Korean',
    'Japanese',
    'Chinese',
    'French',
    'Italian',
    'German',
    'Spanish',
    'Brazilian',
    'Indian',
    'Other'
  ];

  static String getMealTypeLabel(String? mealTypeId) {
    final index = mealTypeIds.indexOf(mealTypeId ?? '');
    if (index == -1) return 'Other';
    return mealTypes[index];
  }

  static String getMealTypeId(String label) {
    final index = mealTypes.indexOf(label);
    if (index == -1) return 'snack';
    return mealTypeIds[index];
  }

  static String getCategoryLabel(String id) {
    for (final cat in interestCategories) {
      if (cat['id'] == id) return cat['label'] ?? id;
    }
    return id;
  }

  static String getCategoryIcon(String id) {
    for (final cat in interestCategories) {
      if (cat['id'] == id) return cat['icon'] ?? '';
    }
    return '';
  }
}
