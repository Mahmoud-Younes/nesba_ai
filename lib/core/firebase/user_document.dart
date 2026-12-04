import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';

/// Creates the user document once and backfills missing fields for an
/// upgraded user. Existing values are never overwritten.
Future<void> ensureUserDoc({
  required String uid,
  required String authProvider,
  required String locale,
  String? email,
  String? displayName,
}) async {
  final DocumentReference<Map<String, dynamic>> doc = FirebaseFirestore.instance
      .collection(FirestoreSchema.users)
      .doc(uid);
  final DocumentSnapshot<Map<String, dynamic>> snapshot = await doc.get();
  final Map<String, dynamic> existing = snapshot.data() ?? <String, dynamic>{};

  final Map<String, dynamic> defaults = <String, dynamic>{
    FirestoreSchema.authProviderField: authProvider,
    FirestoreSchema.localeField: locale,
    FirestoreSchema.emailField: email,
    FirestoreSchema.displayNameField: displayName,
    FirestoreSchema.createdAtField: FieldValue.serverTimestamp(),
    FirestoreSchema.schemaMarkerField: FirestoreSchema.schemaVersion,
  };

  final Map<String, dynamic> patch = backfillPatch(
    existing: existing,
    defaults: defaults,
  );
  if (patch.isEmpty) return;

  await doc.set(patch, SetOptions(merge: true));
}

/// The fields [defaults] should add to a document already holding
/// [existing], leaving every value that is already there alone.
///
/// Separate from [ensureUserDoc] because the rule is the whole point of
/// that function and the rest of it is a Firestore round trip: this way
/// the rule can be tested without a project behind it.
///
/// A missing value is one that is absent *or null*, which is the part
/// worth stating. A provider that supplies no email or display name
/// would otherwise write an explicit null, Firestore would store it,
/// and every later call would see the key present and skip the field —
/// so the account could never pick up a name it gained afterwards.
/// Nulls are therefore never written, and a null left by an earlier
/// version of this code is treated as the gap it is.
Map<String, dynamic> backfillPatch({
  required Map<String, dynamic> existing,
  required Map<String, dynamic> defaults,
}) {
  final Map<String, dynamic> patch = <String, dynamic>{};
  defaults.forEach((String key, dynamic value) {
    if (value == null) return;
    if (existing[key] == null) patch[key] = value;
  });
  return patch;
}
