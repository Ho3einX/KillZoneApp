import 'dart:io';

import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../models/misc.dart';

/// Upload purposes. [wire] is the exact `purpose` value the API expects; it is
/// a string literal so it cannot be affected by `--obfuscate`.
enum UploadPurpose {
  receipt('receipt'),
  ticket('ticket');

  const UploadPurpose(this.wire);

  final String wire;
}

class UploadsRepository {
  UploadsRepository(this._api);

  final ApiClient _api;

  Future<UploadedFile> upload(File file, UploadPurpose purpose) async => (await _api.upload(
    '/uploads',
    file: file,
    fields: {'purpose': purpose.wire},
    parse: (d) => UploadedFile.fromJson(asMap(d)),
  )).data;
}
