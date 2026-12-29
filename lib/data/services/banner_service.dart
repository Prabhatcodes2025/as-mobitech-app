import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/config/api_config.dart';
import '../models/banner_model.dart';

class BannerService {
  final ApiClient _apiClient;

  BannerService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  /// Fetch published website homepage banners.
  Future<List<BannerModel>> getHomeHeroBanners({
    int limit = 10,
  }) async {
    return getBanners(
      source: 'homepage',
      limit: limit.clamp(1, 10).toInt(),
    );
  }

  Future<List<BannerModel>> getBanners({
    int? limit,
    List<String>? identifiers,
    int? channelId,
    String? source,
  }) async {
    final queryParams = <String, String>{};

    if (source != null && source.trim().isNotEmpty) {
      queryParams['source'] = source.trim();
    }

    if (limit != null) {
      queryParams['limit'] = limit.toString();
    }

    if (identifiers != null && identifiers.isNotEmpty) {
      queryParams['identifiers'] = identifiers.join(',');
    }

    if (channelId != null) {
      queryParams['channel_id'] = channelId.toString();
    }

    final response = await _apiClient.get(
      ApiConfig.banners,
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );

    if (response['success'] == false) {
      throw ApiException(
        message: response['message'] ?? 'Failed to retrieve banners',
        code: response['error_code'] ?? 'BANNERS_FETCH_FAILED',
        errors: response['errors'] as Map<String, dynamic>?,
      );
    }

    final dynamic data = response['data'];

    final List<dynamic> items;

    if (data is List) {
      items = data;
    } else if (data is Map<String, dynamic>) {
      final dynamic inner =
          data['data'] ?? data['items'] ?? data['banners'] ?? data['results'];

      items = inner is List ? inner : const [];
    } else {
      items = const [];
    }

    final banners = <BannerModel>[];

    for (final item in items) {
      if (item is Map<String, dynamic>) {
        final banner = BannerModel.fromJson(item);
        banners.add(banner);
      }
    }

    // Preserve the published website slider order.
    if (source == 'homepage') {
      return banners
          .where((banner) => banner.imageUrl.trim().isNotEmpty)
          .toList();
    }

    // Preserve existing behavior for other banner requests.
    banners.sort((a, b) {
      final aHas = a.imageUrl.trim().isNotEmpty;
      final bHas = b.imageUrl.trim().isNotEmpty;

      if (aHas == bHas) return 0;

      return bHas ? 1 : -1;
    });

    return banners;
  }
}
