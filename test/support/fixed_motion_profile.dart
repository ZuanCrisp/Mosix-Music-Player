import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:mosix/providers/profile_overview_provider.dart';
import 'package:mosix/providers/user_profile_provider.dart';
import 'package:mosix/services/user_profile_store.dart';

/// Same Settings card on each visit without opening a listening database.
final List<Override> fixedMotionProfile = [
  userProfileProvider.overrideWith(_Profile.new),
  profileTraitsProvider.overrideWith((ref) async => const []),
];

class _Profile extends UserProfileNotifier {
  @override
  UserProfile build() => const UserProfile(name: 'Listener', shape: 'clover');
}
