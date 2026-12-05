import '../../../core/models/api_page.dart';
import '../../../core/models/community.dart';
import '../../../core/network/api_client.dart';

/// Request to create a community report — mirrors `CommunityDtos.CreateReportRequest`.
class CreateReportRequest {
  const CreateReportRequest({
    required this.category,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.riskLevel,
    this.attachmentKey,
    this.anonymous = false,
  });

  final String category;
  final String description;
  final double latitude;
  final double longitude;
  final String riskLevel;
  final String? attachmentKey;
  final bool anonymous;

  Map<String, dynamic> toJson() => {
        'category': category,
        'description': description,
        'latitude': latitude,
        'longitude': longitude,
        'riskLevel': riskLevel,
        'attachmentKey': attachmentKey,
        'anonymous': anonymous,
      };
}

class CommunityRepository {
  CommunityRepository(this._api);

  final ApiClient _api;

  Future<List<ReportCategoryOption>> categories() async {
    final data = await _api.get('/community/categories') as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(ReportCategoryOption.fromJson)
        .toList(growable: false);
  }

  Future<CommunityReport> create(CreateReportRequest request) async {
    final data = await _api.post('/community/reports', data: request.toJson())
        as Map<String, dynamic>;
    return CommunityReport.fromJson(data);
  }

  Future<ApiPage<CommunityReport>> mine({int page = 0, int size = 20}) async {
    final data = await _api.get('/community/reports/mine', query: {'page': page, 'size': size})
        as Map<String, dynamic>;
    return ApiPage.fromJson(data, CommunityReport.fromJson);
  }

  Future<void> archive(String id) => _api.delete('/community/reports/$id');

  Future<List<CommunityMapMarker>> map({
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
  }) async {
    final data = await _api.get('/community/map', query: {
      'minLat': minLat,
      'maxLat': maxLat,
      'minLng': minLng,
      'maxLng': maxLng,
    }) as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(CommunityMapMarker.fromJson)
        .toList(growable: false);
  }
}
