import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/models/api_page.dart';
import '../../../core/models/evidence.dart';
import '../../../core/network/api_client.dart';

class EvidenceRepository {
  EvidenceRepository(this._api);

  final ApiClient _api;

  Future<ApiPage<EvidenceItem>> list({String? incidentId, int page = 0, int size = 20}) async {
    final data = await _api.get('/evidence', query: {
      'incidentId': ?incidentId,
      'page': page,
      'size': size,
    }) as Map<String, dynamic>;
    return ApiPage.fromJson(data, EvidenceItem.fromJson);
  }

  Future<EvidenceItem> metadata(String id) async {
    final data = await _api.get('/evidence/$id') as Map<String, dynamic>;
    return EvidenceItem.fromJson(data);
  }

  Future<EvidenceItem> upload({
    required String filePath,
    required String type,
    String? incidentId,
    double? latitude,
    double? longitude,
    int? durationSeconds,
  }) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: p.basename(filePath)),
    });
    final data = await _api.post(
      '/evidence',
      data: form,
      query: {
        'type': type,
        'incidentId': ?incidentId,
        'latitude': ?latitude,
        'longitude': ?longitude,
        'durationSeconds': ?durationSeconds,
      },
    ) as Map<String, dynamic>;
    return EvidenceItem.fromJson(data);
  }

  Future<void> delete(String id) => _api.delete('/evidence/$id');

  /// Downloads the (access-controlled) content to a temp file so it can be played
  /// back locally without leaking the token into a URL.
  Future<String> download(String id) async {
    final dio = _api.refreshClient();
    final token = await _api.tokens.readAccessToken();
    final dir = await getTemporaryDirectory();
    final path = p.join(dir.path, 'evidence_$id.bin');
    try {
      await dio.download(
        '${ApiClient.apiPrefix}/evidence/$id/content',
        path,
        options: Options(headers: {
          if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        }),
      );
      return path;
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  /// Deletes a downloaded temp file if present.
  Future<void> deleteLocalCopy(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
