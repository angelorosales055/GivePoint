class ItemCategoryGuideline {
  const ItemCategoryGuideline({
    required this.categoryName,
    required this.acceptedExamples,
    required this.tip,
  });

  final String categoryName;
  final String acceptedExamples;
  final String tip;
}

class ItemGuidelines {
  ItemGuidelines._();

  static const Map<String, ItemCategoryGuideline> byName = {
    'clothes': ItemCategoryGuideline(
      categoryName: 'Clothes',
      acceptedExamples:
          'Clean shirts, pants, jackets, blankets, slippers, and children’s wear.',
      tip: 'Wash, fold, and pack by size (adult/kids) before drop-off.',
    ),
    'food': ItemCategoryGuideline(
      categoryName: 'Food',
      acceptedExamples:
          'Rice packs, canned goods, noodles, biscuits, milk, and bottled water.',
      tip: 'Ensure items are sealed and at least 2 months before expiry.',
    ),
    'books': ItemCategoryGuideline(
      categoryName: 'Books',
      acceptedExamples:
          'Storybooks, textbooks, reviewers, dictionaries, and educational readers.',
      tip: 'Keep pages dry and bundle sets neatly in bags or boxes.',
    ),
    'school supplies': ItemCategoryGuideline(
      categoryName: 'School supplies',
      acceptedExamples:
          'Notebooks, ballpens, pencils, crayons, pad paper, rulers, and backpacks.',
      tip: 'Unused or gently used bags and kits are especially helpful.',
    ),
    'household items': ItemCategoryGuideline(
      categoryName: 'Household items',
      acceptedExamples:
          'Clean towels, pillows, mats, kitchenware, hygiene kits, and flashlights.',
      tip: 'Wrap fragile items safely and check that appliances still work.',
    ),
    'medical supplies': ItemCategoryGuideline(
      categoryName: 'Medical supplies',
      acceptedExamples:
          'Unopened gauze, 70% alcohol, bandages, face masks, gloves, and sealed OTC kits.',
      tip: 'Never donate expired medicines or opened sterile dressings.',
    ),
    'pet food & supplies': ItemCategoryGuideline(
      categoryName: 'Pet food & supplies',
      acceptedExamples:
          'Dry dog/cat kibble, wet food pouches, clean towels, bowls, and pet soap.',
      tip: 'Sealed bags or cans keep shelter animals safe and healthy.',
    ),
    'other': ItemCategoryGuideline(
      categoryName: 'Other',
      acceptedExamples:
          'Specialty supplies, tarpaulins, baby diapers, or relief materials.',
      tip: 'Message the organization first to confirm storage space.',
    ),
  };

  static ItemCategoryGuideline forName(String name) {
    final key = name.trim().toLowerCase();
    return byName[key] ??
        ItemCategoryGuideline(
          categoryName: name,
          acceptedExamples: 'Clean, usable items in good condition.',
          tip: 'Send a quick message to confirm drop-off timing.',
        );
  }
}
