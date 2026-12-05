import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/user_document.dart';

/// The rule [ensureUserDoc] applies, tested without a Firestore project.
void main() {
  Map<String, dynamic> defaults({String? email, String? displayName}) =>
      <String, dynamic>{
        FirestoreSchema.authProviderField: 'google.com',
        FirestoreSchema.localeField: 'ar',
        FirestoreSchema.emailField: email,
        FirestoreSchema.displayNameField: displayName,
      };

  group('backfillPatch', () {
    test('writes every supplied field into an empty document', () {
      final Map<String, dynamic> patch = backfillPatch(
        existing: <String, dynamic>{},
        defaults: defaults(email: 'a@b.c', displayName: 'Osama'),
      );

      expect(patch[FirestoreSchema.authProviderField], 'google.com');
      expect(patch[FirestoreSchema.localeField], 'ar');
      expect(patch[FirestoreSchema.emailField], 'a@b.c');
      expect(patch[FirestoreSchema.displayNameField], 'Osama');
    });

    test('never writes a null for a field the provider did not supply', () {
      final Map<String, dynamic> patch = backfillPatch(
        existing: <String, dynamic>{},
        defaults: defaults(),
      );

      // Absent, not present-and-null: an explicit null would be stored
      // and would block the backfill below for the life of the account.
      expect(patch.containsKey(FirestoreSchema.emailField), isFalse);
      expect(patch.containsKey(FirestoreSchema.displayNameField), isFalse);
      expect(patch[FirestoreSchema.localeField], 'ar');
    });

    test('leaves a value that is already there alone', () {
      final Map<String, dynamic> patch = backfillPatch(
        existing: <String, dynamic>{
          FirestoreSchema.localeField: 'en',
          FirestoreSchema.emailField: 'old@b.c',
        },
        defaults: defaults(email: 'new@b.c', displayName: 'Osama'),
      );

      expect(patch.containsKey(FirestoreSchema.localeField), isFalse);
      expect(patch.containsKey(FirestoreSchema.emailField), isFalse);
      expect(patch[FirestoreSchema.displayNameField], 'Osama');
    });

    test('fills a field an earlier write left as an explicit null', () {
      final Map<String, dynamic> patch = backfillPatch(
        existing: <String, dynamic>{
          FirestoreSchema.displayNameField: null,
          FirestoreSchema.localeField: 'ar',
        },
        defaults: defaults(displayName: 'Osama'),
      );

      // The regression this guards: a key present with a null value is
      // a gap, not a decision, so the name the account has now lands.
      expect(patch[FirestoreSchema.displayNameField], 'Osama');
    });

    test('is empty when the document already holds everything', () {
      final Map<String, dynamic> patch = backfillPatch(
        existing: <String, dynamic>{
          FirestoreSchema.authProviderField: 'password',
          FirestoreSchema.localeField: 'ar',
        },
        defaults: defaults(),
      );

      expect(patch, isEmpty);
    });
  });
}
