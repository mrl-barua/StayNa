import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';

final profilesRepositoryProvider = Provider<ProfilesRepository>(
  (ref) => ProfilesRepository(ref.watch(dioProvider)),
);

class ProfilesRepository {
  ProfilesRepository(this._dio);

  final Dio _dio;

  /// Self-service edit (owner or tenant): name, phone, and/or avatar photo.
  /// Sent as multipart; omitted fields are left untouched server-side.
  Future<void> updateMe({
    String? name,
    String? phone,
    XFile? photo,
  }) async {
    final form = FormData.fromMap({
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (photo != null)
        'photo': await MultipartFile.fromFile(photo.path, filename: photo.name),
    });
    await _dio.patch('/profiles/me', data: form);
  }

  /// Owner-managed private fields for one of the owner's tenants.
  Future<void> updateTenantProfile(
    String tenancyId, {
    String? permanentAddress,
    String? idType,
    String? idNumber,
  }) {
    return _dio.patch('/profiles/tenants/$tenancyId', data: {
      'permanentAddress': permanentAddress ?? '',
      'idType': idType ?? '',
      'idNumber': idNumber ?? '',
    });
  }
}
