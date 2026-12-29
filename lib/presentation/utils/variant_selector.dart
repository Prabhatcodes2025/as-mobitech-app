import 'package:flutter/material.dart';
import '../../data/models/product_model.dart';
import '../../data/services/product_service.dart';

class VariantSelector {
  static Future<ProductModel?> select(
    BuildContext context,
    ProductModel product,
  ) async {
    if (!product.hasVariants && product.variants.isEmpty) {
      return product;
    }

    if (!context.mounted) return null;

    final future = ProductService()
        .getProductDetail(product.id)
        .timeout(const Duration(seconds: 20));

    return showModalBottomSheet<ProductModel>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (dialogContext) {
        return SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: SizedBox(
            height: MediaQuery.of(dialogContext).size.height * .65,
            child: FutureBuilder<ProductModel>(
              future: future,
              builder: (context, snapshot) {
                if (snapshot.connectionState !=
                    ConnectionState.done) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                final detail = snapshot.data ?? product;

                final models = <int, ProductModel>{
                  detail.id: detail,
                  for (final model in product.variants)
                    model.id: model,
                  for (final model in detail.variants)
                    model.id: model,
                }.values.toList();

                return Column(
                  children: [
                    Row(children: [const Expanded(child: Text('Select Variant', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))), IconButton(onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close))]),
                    if (snapshot.hasError)
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Could not refresh models. '
                          'Close and retry to load all models.',
                        ),
                      ),
                    if (models.length == 1)
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'No additional models received.',
                        ),
                      ),
                    Expanded(
                      child: ListView.separated(
                        itemCount: models.length,
                        separatorBuilder: (_, __) =>
                            const Divider(),
                        itemBuilder: (context, index) {
                          final model = models[index];

                          return Row(
                            children: [
                              SizedBox(
                                width: 72,
                                height: 80,
                                child: model.primaryImage.isEmpty
                                    ? const Icon(Icons.image)
                                    : Image.network(
                                        model.primaryImage,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(Icons.image),
                                      ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      model.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '\u20B9${model.effectivePrice.toStringAsFixed(2)}',
                                    ),
                                    Text(
                                      'MOQ: ${model.minimumOrderQuantity}',
                                    ),
                                    Text(
                                      model.canPurchase
                                          ? 'Available'
                                          : 'Unavailable',
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                onPressed: model.canPurchase
                                    ? () => Navigator.pop(
                                          dialogContext,
                                          model,
                                        )
                                    : null,
                                child: const Text('ADD'),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          )));
      },
    );
  }
}
