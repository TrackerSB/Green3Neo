import 'package:get_it/get_it.dart';
import 'package:green3neo/features/feature_registration.dart';
import 'package:green3neo/interface/backend_api/api/feature.dart';

class FeatureCatalog {
  Future<void> registerEnabledFeatures() async {
    final registrations = GetIt.instance.getAll<FeatureRegistration>().toList();

    // Profile-dependent features need LoadedProfile registered first.
    registrations.sort((a, b) {
      final aIsProfile = a.associatedFeature() == Feature.profiles;
      final bIsProfile = b.associatedFeature() == Feature.profiles;
      if (aIsProfile == bIsProfile) {
        return 0;
      }
      return aIsProfile ? -1 : 1;
    });

    for (final registration in registrations) {
      await registration.register();
    }
  }
}
