import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/goal_writer.dart';

/// The question `onlyIfAbsent` asks inside the write transaction.
///
/// Only the legacy migration passes that flag, and getting this wrong
/// drags a user back to a number they left behind in local preferences.
void main() {
  Map<String, dynamic> doc(Object? goal) => <String, dynamic>{
    FirestoreSchema.dailyGoalField: goal,
  };

  group('holdsGoal', () {
    test('a positive goal is one worth keeping', () {
      expect(holdsGoal(doc(1800)), isTrue);
      expect(holdsGoal(doc(1800.0)), isTrue);
    });

    test('a missing document or field is not a goal', () {
      expect(holdsGoal(null), isFalse);
      expect(holdsGoal(<String, dynamic>{}), isFalse);
      expect(holdsGoal(doc(null)), isFalse);
    });

    test('zero and negative numbers are not goals', () {
      // These are the unusable states the migration exists to replace.
      expect(holdsGoal(doc(0)), isFalse);
      expect(holdsGoal(doc(-200)), isFalse);
    });

    test('a non-number left by an older write is not a goal', () {
      expect(holdsGoal(doc('1800')), isFalse);
    });
  });
}
