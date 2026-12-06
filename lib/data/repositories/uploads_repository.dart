import 'dart:io';

import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../models/misc.dart';

enum UploadPurpose { receipt, ticket }

class UploadsRepository {
  UploadsRepository(this._api);

  final ApiClient _api;

  Future<UploadedFile> upload(File file, UploadPurpose purpose) async => (await _api.upload(
    '/uploads',
    file: file,
    fields: {'purpose': purpose.name},
    parse: (d) => UploadedFile.fromJson(asMap(d)),
  )).data;
}
