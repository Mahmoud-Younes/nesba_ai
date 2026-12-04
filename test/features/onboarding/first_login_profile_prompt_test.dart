import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/features/onboarding/logic/first_login_profile_prompt.dart';

class _Profiles implements ProfileRepository {
  _Profiles(this.profile);

  UserProfile? profile;
  bool fail = false;

  @override
  Future<UserProfile?> read() async {
    if (fail) throw StateError('offline');
    return profile;
  }

  @override
  Stream<UserProfile> watch() => const Stream<UserProfile>.empty();
}

void main() {
  late int opened;
  late int skipped;

  setUp(() {
    opened = 0;
    skipped = 0;
  });

  Future<bool> run(_Profiles profiles, {void Function()? whileOpen}) =>
      runFirstLoginProfilePrompt(
        profiles: profiles,
        openForm: () async {
          opened++;
          whileOpen?.call();
        },
        markSkipped: () async {
          skipped++;
          profiles.profile = const UserProfile(profileSkipped: true);
        },
      );

  test('a new account sees the form once, and backing out counts as skip', () async {
    final _Profiles profiles = _Profiles(const UserProfile());

    expect(await run(profiles), isTrue);
    expect(await run(profiles), isFalse);

    expect(opened, 1);
    expect(skipped, 1);
  });

  test('saved stats are kept and never marked skipped', () async {
    final _Profiles profiles = _Profiles(null);

    await run(profiles, whileOpen: () {
      profiles.profile = const UserProfile(weightKg: 70, heightCm: 175, age: 30);
    });

    expect(opened, 1);
    expect(skipped, 0);
  });

  test('accounts that skipped or already have stats are not asked', () async {
    await run(_Profiles(const UserProfile(profileSkipped: true)));
    await run(_Profiles(const UserProfile(weightKg: 70)));

    expect(opened, 0);
  });

  test('a failed read shows nothing and does not throw', () async {
    final _Profiles profiles = _Profiles(null)..fail = true;

    expect(await run(profiles), isFalse);
    expect(opened, 0);
  });
}
