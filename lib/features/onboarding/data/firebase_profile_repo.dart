import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';

/// Read-only profile access, as the shared interface promises.
///
/// There is no write path here on purpose: the goal field has exactly one
/// writer and the rest of the profile has another, so a reader that could
/// also write would be a third way to change the same document.
class FirebaseProfileRepo implements ProfileRepository {
  FirebaseProfileRepo(this._session);

  final AuthSession _session;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      FirebaseFirestore.instance.collection(FirestoreSchema.users).doc(uid);

  @override
  Future<UserProfile?> read() async {
    final String? uid = _session.uid;
    if (uid == null) return null;
    final DocumentSnapshot<Map<String, dynamic>> snapshot = await _doc(
      uid,
    ).get();
    final Map<String, dynamic>? data = snapshot.data();
    // No document is a real answer — a signed-in user with no profile yet.
    if (data == null) return null;
    return UserProfile.fromMap(data);
  }

  @override
  Stream<UserProfile> watch() {
    // The stream follows the signed-in user and closes on sign-out, so a
    // document subscription can never outlive the session that opened it
    // and leak one account's profile into the next one's screen.
    late final StreamController<UserProfile> controller;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? document;
    StreamSubscription<AuthStatus>? session;

    Future<void> stop() async {
      await document?.cancel();
      document = null;
    }

    void start(AuthStatus status) {
      if (status == AuthStatus.unknown) return;
      final String? uid = status == AuthStatus.signedIn ? _session.uid : null;
      if (uid == null) {
        unawaited(stop());
        unawaited(controller.close());
        return;
      }
      if (document != null) return;
      document = _doc(uid).snapshots().listen((
        DocumentSnapshot<Map<String, dynamic>> snapshot,
      ) {
        controller.add(
          UserProfile.fromMap(snapshot.data() ?? <String, dynamic>{}),
        );
      }, onError: controller.addError);
    }

    controller = StreamController<UserProfile>(
      onListen: () => session = _session.status.listen(start),
      onCancel: () async {
        await stop();
        await session?.cancel();
      },
    );
    return controller.stream;
  }
}
