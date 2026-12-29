import 'package:flutter/material.dart';
import '../../data/models/product_model.dart';
import '../utils/catalog_cart_controller.dart';

class CatalogQuantityControl extends StatelessWidget {
  final ProductModel product;
  final bool explicitModel;
  final CatalogCartController controller;

  const CatalogQuantityControl({
    super.key,
    required this.product,
    required this.controller,
    this.explicitModel = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final qty = controller.quantity(product.id);
        final busy = controller.isProductBusy(product.id);
        final locked = controller.busy;

        if (controller.failed) {
          return SizedBox(
            width: double.infinity,
            height: 36,
            child: OutlinedButton(
              onPressed: locked ? null : controller.refresh,
              child: const Text('Retry cart'),
            ),
          );
        }

        if ((product.hasVariants && !explicitModel) || qty == 0) {
          return SizedBox(
            width: double.infinity,
            height: 36,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                side: const BorderSide(color: Color(0xFFDC2626)),
                padding: EdgeInsets.zero,
              ),
              onPressed: locked ||
                      (!(product.hasVariants && !explicitModel) && !product.canPurchase)
                  ? null
                  : () => controller.add(context, product, explicitModel: explicitModel),
              child: Text(
                busy ? 'Loading...' : (product.hasVariants && !explicitModel)
                    ? 'Select Variant'
                    : product.canPurchase
                        ? 'ADD +'
                        : 'Unavailable',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          );
        }


        return Container(
          height: 36,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFDC2626)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 36,
                ),
                onPressed: locked
                    ? null
                    : () => controller.change(context, product, -1),
                icon: Icon(
                  Icons.remove,
                  color: const Color(0xFFDC2626),
                  size: 18,
                ),
              ),
              Expanded(
                child: Text(
                  '$qty',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: const Color(0xFFDC2626),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 36,
                ),
                onPressed: locked ||
                        !product.isValidQuantity(qty + 1)
                    ? null
                    : () => controller.change(context, product, 1),
                icon: Icon(
                  Icons.add,
                  color: const Color(0xFFDC2626),
                  size: 18,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
