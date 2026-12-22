import 'package:flutter/material.dart';

import '../models/product.dart';
import 'orders_screen.dart';

class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: AppBar(
        title: const Text('ZATEPA Products'),
        actions: [
          IconButton(
            icon: const Icon(Icons.local_shipping),
            tooltip: 'Orders & Dispatch',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OrdersScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: productCatalog.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final product = productCatalog[index];
          return Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              leading: _ProductImage(product: product, size: 48),
              title: Text(
                product.name,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
              ),
              subtitle: Text(
                product.inStock ? 'Inapatikana' : 'Imeisha stock',
                style: TextStyle(
                  color: product.inStock
                      ? Colors.green.shade700
                      : Colors.red.shade600,
                  fontSize: 12,
                ),
              ),
              trailing: Text(
                formatTzs(product.price),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.black87,
                ),
              ),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProductOverviewScreen(product: product),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class ProductOverviewScreen extends StatelessWidget {
  final Product product;

  const ProductOverviewScreen({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final stockColor =
        product.inStock ? Colors.green.shade700 : Colors.red.shade600;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: AppBar(title: const Text('Product overview')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: _ProductImage(product: product, size: 180),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    product.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    product.description,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 22),
                  Text(
                    formatTzs(product.price),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Chip(
                    avatar: Icon(
                      product.inStock
                          ? Icons.check_circle_outline
                          : Icons.remove_circle_outline,
                      color: stockColor,
                    ),
                    label: Text(
                      product.inStock ? 'In stock' : 'Out of stock',
                      style: TextStyle(color: stockColor),
                    ),
                    backgroundColor: stockColor.withValues(alpha: 0.1),
                    side: BorderSide.none,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  final Product product;
  final double size;

  const _ProductImage({required this.product, required this.size});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: Colors.green.withValues(alpha: 0.12),
      child: ClipOval(
        child: Image.asset(
          product.imagePath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Icon(
            Icons.inventory_2_outlined,
            color: Colors.green,
            size: size * 0.55,
          ),
        ),
      ),
    );
  }
}
