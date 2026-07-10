import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// App name + version/build, resolved once per app run. Shared by the profile
/// About row and the update gate (which compares the running build number
/// against GET /meta/app-version).
final packageInfoProvider =
    FutureProvider<PackageInfo>((_) => PackageInfo.fromPlatform());
