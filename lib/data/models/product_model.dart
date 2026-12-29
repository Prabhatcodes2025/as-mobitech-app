
double? _doubleValue(dynamic value) {
  return double.tryParse(value?.toString() ?? '');
}

int? _intValue(dynamic value) {
  return int.tryParse(value?.toString() ?? '');
}

bool _boolValue(dynamic value, {bool fallback = false}) {
  if (value == null) return fallback;
  return value == true || value == 1 ||
      value.toString().toLowerCase() == 'true' ||
      value.toString() == '1';
}

Map<String, dynamic> _mapValue(dynamic value) {
  return value is Map
      ? Map<String, dynamic>.from(value)
      : <String, dynamic>{};
}

List<dynamic> _listValue(dynamic value) {
  return value is List ? List<dynamic>.from(value) : [];
}

/// Product Dimensions Model
class ProductDimensions {
  final double? length;
  final double? width;
  final double? height;

  ProductDimensions({
    this.length,
    this.width,
    this.height,
  });

  factory ProductDimensions.fromJson(Map<String, dynamic> json) {
    return ProductDimensions(
      length: _doubleValue(json['length']),
      width: _doubleValue(json['width']),
      height: _doubleValue(json['height']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'length': length,
      'width': width,
      'height': height,
    };
  }
}

/// Product Reviews Summary Model
class ReviewsSummary {
  final double averageRating;
  final int totalReviews;

  ReviewsSummary({
    this.averageRating = 0.0,
    this.totalReviews = 0,
  });

  factory ReviewsSummary.fromJson(Map<String, dynamic> json) {
    return ReviewsSummary(
      averageRating: _doubleValue(json['average_rating']) ?? 0.0,
      totalReviews: _intValue(json['total_reviews']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'average_rating': averageRating,
      'total_reviews': totalReviews,
    };
  }
}

/// Product Meta Model
class ProductMeta {
  final String? metaTitle;
  final String? metaDescription;
  final String? metaKeywords;

  ProductMeta({
    this.metaTitle,
    this.metaDescription,
    this.metaKeywords,
  });

  factory ProductMeta.fromJson(Map<String, dynamic> json) {
    return ProductMeta(
      metaTitle: json['meta_title']?.toString(),
      metaDescription: json['meta_description']?.toString(),
      metaKeywords: json['meta_keywords']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'meta_title': metaTitle,
      'meta_description': metaDescription,
      'meta_keywords': metaKeywords,
    };
  }
}

/// Product Model
class ProductModel {
  final int id;
  final String sku;
  final String name;
  final String slug;
  final String? description;
  final String? shortDescription;
  final double price;
  final double? specialPrice;
  final double finalPrice;
  final double discountPercentage;
  final String currency;
  final String stockStatus;
  final int quantity;
  final bool inStock;
  final bool isFeatured;
  final bool isNew;
  final String? weight;
  final ProductDimensions dimensions;
  final dynamic brand;
  final List<dynamic> categories;
  final List<dynamic> images;
  final List<dynamic> attributes;
  final ReviewsSummary reviewsSummary;
  final ProductMeta meta;
  final String createdAt;
  final String updatedAt;

  // MOQ and variant fields
  final int minQuantity;
  final int? maxQuantity;
  final bool manageStock;
  final bool hasVariants;
  final List<ProductModel> variants;
  final String? image;
  final String type;

  ProductModel({
    required this.id,
    required this.sku,
    required this.name,
    required this.slug,
    this.description,
    this.shortDescription,
    required this.price,
    this.specialPrice,
    required this.finalPrice,
    required this.discountPercentage,
    required this.currency,
    required this.stockStatus,
    required this.quantity,
    required this.inStock,
    required this.isFeatured,
    required this.isNew,
    this.weight,
    required this.dimensions,
    this.brand,
    required this.categories,
    required this.images,
    this.attributes = const [],
    required this.reviewsSummary,
    required this.meta,
    required this.createdAt,
    required this.updatedAt,
    this.minQuantity = 1,
    this.maxQuantity,
    this.manageStock = true,
    this.hasVariants = false,
    this.variants = const [],
    this.image,
    this.type = 'simple',
  });

  int get minimumOrderQuantity =>
      minQuantity < 1 ? 1 : minQuantity;

  int? get maximumOrderQuantity {
    if (!manageStock) return maxQuantity;

    if (maxQuantity == null) return quantity;

    return maxQuantity! < quantity
        ? maxQuantity!
        : quantity;
  }

  bool get canPurchase {
    if (!inStock || type == 'quote') return false;

    final maximum = maximumOrderQuantity;

    return maximum == null ||
        maximum >= minimumOrderQuantity;
  }

  bool isValidQuantity(int value) {
    if (!canPurchase || value < minimumOrderQuantity) {
      return false;
    }

    final maximum = maximumOrderQuantity;

    return maximum == null || value <= maximum;
  }

  double get effectivePrice => finalPrice;

  String get primaryImage {
    if (image != null && image!.isNotEmpty) {
      return image!;
    }

    for (final item in images) {
      if (item is String && item.isNotEmpty) {
        return item;
      }

      if (item is Map) {
        final url = item['url']?.toString() ??
            item['path']?.toString() ??
            item['thumbnail']?.toString() ??
            '';

        if (url.isNotEmpty) return url;
      }
    }

    return '';
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final regularPrice = _doubleValue(json['price']) ?? 0.0;
    final specialPrice = _doubleValue(json['special_price']);

    final finalPrice =
        _doubleValue(json['final_price']) ??
        specialPrice ??
        regularPrice;

    final parsedVariants = _listValue(json['variants'])
        .whereType<Map>()
        .map((item) => ProductModel.fromJson(
              Map<String, dynamic>.from(item),
            ))
        .toList();

    final minimum = _intValue(json['min_quantity']) ?? 1;

    final parsedImages = _listValue(json['images']);
    final image = json['image']?.toString();

    if (parsedImages.isEmpty &&
        image != null &&
        image.isNotEmpty) {
      parsedImages.add({
        'url': image,
        'path': image,
        'thumbnail': image,
      });
    }

    return ProductModel(
      id: _intValue(json['id']) ?? 0,
      sku: json['sku']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unnamed Product',
      slug: json['slug']?.toString() ?? '',
      description: json['description']?.toString(),
      shortDescription: json['short_description']?.toString(),
      price: regularPrice,
      specialPrice: specialPrice,
      finalPrice: finalPrice,
      discountPercentage:
          _doubleValue(json['discount_percentage']) ?? 0.0,
      currency: json['currency']?.toString() ?? 'INR',
      stockStatus:
          json['stock_status']?.toString() ?? 'out_of_stock',
      quantity: _intValue(json['quantity']) ?? 0,
      inStock: _boolValue(
        json['in_stock'],
        fallback: json['stock_status'] == 'in_stock',
      ),
      isFeatured: _boolValue(json['is_featured']),
      isNew: _boolValue(json['is_new']),
      weight: json['weight']?.toString(),
      dimensions: ProductDimensions.fromJson(
        _mapValue(json['dimensions']),
      ),
      brand: json['brand'],
      categories: _listValue(json['categories']),
      images: parsedImages,
      attributes: _listValue(json['attributes']),
      reviewsSummary: ReviewsSummary.fromJson(
        _mapValue(json['reviews_summary']),
      ),
      meta: ProductMeta.fromJson(
        _mapValue(json['meta']),
      ),
      createdAt: json['created_at']?.toString() ?? '',
      updatedAt: json['updated_at']?.toString() ?? '',
      minQuantity: minimum < 1 ? 1 : minimum,
      maxQuantity: _intValue(json['max_quantity']),
      manageStock: _boolValue(
        json['manage_stock'],
        fallback: true,
      ),
      hasVariants:
          _boolValue(json['has_variants']) ||
          parsedVariants.isNotEmpty,
      variants: parsedVariants,
      image: image,
      type: json['type']?.toString() ?? 'simple',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sku': sku,
      'name': name,
      'slug': slug,
      'description': description,
      'short_description': shortDescription,
      'price': price,
      'special_price': specialPrice,
      'final_price': finalPrice,
      'discount_percentage': discountPercentage,
      'currency': currency,
      'stock_status': stockStatus,
      'quantity': quantity,
      'in_stock': inStock,
      'is_featured': isFeatured,
      'is_new': isNew,
      'weight': weight,
      'dimensions': dimensions.toJson(),
      'brand': brand,
      'categories': categories,
      'images': images,
      'attributes': attributes,
      'reviews_summary': reviewsSummary.toJson(),
      'meta': meta.toJson(),
      'created_at': createdAt,
      'updated_at': updatedAt,
      'min_quantity': minQuantity,
      'max_quantity': maxQuantity,
      'manage_stock': manageStock,
      'has_variants': hasVariants,
      'variants': variants.map((item) => item.toJson()).toList(),
      'image': image,
      'type': type,
    };
  }
}

/// Pagination Meta Model
class PaginationMeta {
  final int currentPage;
  final int perPage;
  final int total;
  final int lastPage;
  final int from;
  final int to;
  final String timestamp;
  final String version;

  PaginationMeta({
    required this.currentPage,
    required this.perPage,
    required this.total,
    required this.lastPage,
    required this.from,
    required this.to,
    required this.timestamp,
    required this.version,
  });

  factory PaginationMeta.fromJson(Map<String, dynamic> json) {
    return PaginationMeta(
      currentPage: _intValue(json['current_page']) ?? 0,
      perPage: _intValue(json['per_page']) ?? 0,
      total: _intValue(json['total']) ?? 0,
      lastPage: _intValue(json['last_page']) ?? 0,
      from: _intValue(json['from']) ?? 0,
      to: _intValue(json['to']) ?? 0,
      timestamp: json['timestamp']?.toString() ?? '',
      version: json['version']?.toString() ?? '1.0',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'current_page': currentPage,
      'per_page': perPage,
      'total': total,
      'last_page': lastPage,
      'from': from,
      'to': to,
      'timestamp': timestamp,
      'version': version,
    };
  }
}

/// Pagination Links Model
class PaginationLinks {
  final String? first;
  final String? last;
  final String? prev;
  final String? next;

  PaginationLinks({
    this.first,
    this.last,
    this.prev,
    this.next,
  });

  factory PaginationLinks.fromJson(Map<String, dynamic> json) {
    return PaginationLinks(
      first: json['first']?.toString(),
      last: json['last']?.toString(),
      prev: json['prev']?.toString(),
      next: json['next']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'first': first,
      'last': last,
      'prev': prev,
      'next': next,
    };
  }
}

/// Products Response Model
class ProductsResponse {
  final bool success;
  final String message;
  final List<ProductModel> data;
  final PaginationMeta meta;
  final PaginationLinks links;

  ProductsResponse({
    required this.success,
    required this.message,
    required this.data,
    required this.meta,
    required this.links,
  });

  factory ProductsResponse.fromJson(Map<String, dynamic> json) {
    final products = _listValue(json['data'])
        .whereType<Map>()
        .map((item) => ProductModel.fromJson(
              Map<String, dynamic>.from(item),
            ))
        .toList();

    return ProductsResponse(
      success: _boolValue(json['success']),
      message: json['message']?.toString() ?? '',
      data: products,
      meta: PaginationMeta.fromJson(
        _mapValue(json['meta']),
      ),
      links: PaginationLinks.fromJson(
        _mapValue(json['links']),
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'message': message,
      'data': data.map((item) => item.toJson()).toList(),
      'meta': meta.toJson(),
      'links': links.toJson(),
    };
  }
}
