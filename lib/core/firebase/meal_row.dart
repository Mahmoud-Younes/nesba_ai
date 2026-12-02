import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';

/// Typed shape of one meal document. UI rows are mapped from this type by the
/// shared mapper; no feature builds Firestore field strings itself.
class MealRow {
  const MealRow({
    required this.id,
    required this.name,
    required this.type,
    required this.kcal,
    required this.loggedAt,
    required this.dayKey,
    this.sync = 'ok',
    this.timeText = '',
    this.alternatives = const <RawAlternative>[],
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatG = 0,
  });

  final String id;
  final String name;
  final String type;
  final int kcal;
  final DateTime loggedAt;
  final String dayKey;
  final String sync;
  final String timeText;
  final List<RawAlternative> alternatives;

  /// Macro grams as analysed. Whole grams, like the kcal beside them —
  /// the UI never shows a fraction of a gram, and the estimate does not
  /// carry that precision anyway.
  ///
  /// Default 0 so a meal written before these fields existed still
  /// parses: an upgraded document reads as "no breakdown recorded"
  /// rather than failing to load.
  final int proteinG;
  final int carbsG;
  final int fatG;

  /// Estimated meal type from the clock and the size of the meal. Time of
  /// day decides breakfast, lunch or dinner; a small meal or one eaten
  /// between meals or late at night counts as a snack.
  static String typeFor(DateTime time, int kcal) {
    if (kcal > 0 && kcal <= 200) return 'snack';
    final int minutes = time.hour * 60 + time.minute;
    if (minutes >= 5 * 60 && minutes < 11 * 60) return 'breakfast';
    if (minutes >= 11 * 60 && minutes < 16 * 60) return 'lunch';
    if (minutes >= 18 * 60 && minutes < 23 * 60) return 'dinner';
    return 'snack';
  }

  static const List<String> _knownTypes = <String>[
    'breakfast',
    'lunch',
    'dinner',
    'snack',
  ];

  static String? _storedType(Object? value) =>
      value is String && _knownTypes.contains(value) ? value : null;

  /// The day bucket is stored at write time in the user's local calendar.
  static String dayKeyFor(DateTime local) =>
      DateFormat('yyyy-MM-dd').format(local);

  /// Rolling seven-day window ending today, newest key first.
  static List<String> lastSevenDayKeys([DateTime? now]) {
    final DateTime today = now ?? DateTime.now();
    return List<String>.generate(
      7,
      (int index) => dayKeyFor(today.subtract(Duration(days: index))),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    FirestoreSchema.nameField: name,
    FirestoreSchema.typeField: type,
    FirestoreSchema.kcalField: kcal,
    FirestoreSchema.loggedAtField: Timestamp.fromDate(loggedAt),
    FirestoreSchema.dayKeyField: dayKey,
    FirestoreSchema.syncField: sync,
    FirestoreSchema.proteinField: proteinG,
    FirestoreSchema.carbsField: carbsG,
    FirestoreSchema.fatField: fatG,
    FirestoreSchema.alternativesField: alternatives
        .map((RawAlternative item) => item.toMap())
        .toList(),
  };

  factory MealRow.fromDoc(DocumentSnapshot<Object?> doc) {
    final Map<String, dynamic> data = doc.data()! as Map<String, dynamic>;
    final Timestamp stamp = data[FirestoreSchema.loggedAtField] as Timestamp;
    final DateTime loggedAt = stamp.toDate();
    final Object? raw = data[FirestoreSchema.alternativesField];
    return MealRow(
      id: doc.id,
      name: data[FirestoreSchema.nameField] as String? ?? '',
      type:
          _storedType(data[FirestoreSchema.typeField]) ??
          typeFor(
            loggedAt,
            (data[FirestoreSchema.kcalField] as num? ?? 0).round(),
          ),
      kcal: (data[FirestoreSchema.kcalField] as num? ?? 0).round(),
      loggedAt: loggedAt,
      dayKey:
          data[FirestoreSchema.dayKeyField] as String? ?? dayKeyFor(loggedAt),
      sync: data[FirestoreSchema.syncField] as String? ?? 'ok',
      timeText: DateFormat('HH:mm').format(loggedAt),
      // Read through num so a double written by the analyser is accepted
      // as readily as an int.
      proteinG: (data[FirestoreSchema.proteinField] as num? ?? 0).round(),
      carbsG: (data[FirestoreSchema.carbsField] as num? ?? 0).round(),
      fatG: (data[FirestoreSchema.fatField] as num? ?? 0).round(),
      alternatives: raw is List
          ? raw
                .map(
                  (Object? item) =>
                      RawAlternative.fromMap(item as Map<String, dynamic>),
                )
                .toList()
          : const <RawAlternative>[],
    );
  }
}
