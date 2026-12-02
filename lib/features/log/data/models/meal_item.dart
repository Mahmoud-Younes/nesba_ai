enum MealUnit { piece, cup, gram, spoon }

class MealItem {
  const MealItem({
    required this.name,
    required this.quantityMultiplier,
    required this.unit,
    required this.kcal,
    this.grams,
    this.isLowConfidence = false,
    this.isEdited = false,
  });

  final String name;
  final double quantityMultiplier;
  final int? grams;
  final MealUnit unit;
  final int kcal;
  final bool isLowConfidence;
  final bool isEdited;

  /// Plain-map form stored with a saved meal; isEdited is not kept (a saved
  /// meal is history, the edit marker only matters while correcting).
  Map<String, dynamic> toMap() => <String, dynamic>{
    'name': name,
    'quantityMultiplier': quantityMultiplier,
    'grams': grams,
    'unit': unit.name,
    'kcal': kcal,
    'isLowConfidence': isLowConfidence,
  };

  factory MealItem.fromMap(Map<String, dynamic> map) {
    final Object? unit = map['unit'];
    return MealItem(
      name: map['name'] as String? ?? '',
      quantityMultiplier: (map['quantityMultiplier'] as num? ?? 1).toDouble(),
      grams: (map['grams'] as num?)?.round(),
      unit: MealUnit.values.firstWhere(
        (MealUnit value) => value.name == unit,
        orElse: () => MealUnit.piece,
      ),
      kcal: (map['kcal'] as num? ?? 0).round(),
      isLowConfidence: map['isLowConfidence'] as bool? ?? false,
    );
  }

  MealItem copyWith({
    String? name,
    double? quantityMultiplier,
    int? grams,
    MealUnit? unit,
    int? kcal,
    bool? isLowConfidence,
    bool? isEdited,
  }) {
    return MealItem(
      name: name ?? this.name,
      quantityMultiplier: quantityMultiplier ?? this.quantityMultiplier,
      grams: grams ?? this.grams,
      unit: unit ?? this.unit,
      kcal: kcal ?? this.kcal,
      isLowConfidence: isLowConfidence ?? this.isLowConfidence,
      isEdited: isEdited ?? this.isEdited,
    );
  }
}
