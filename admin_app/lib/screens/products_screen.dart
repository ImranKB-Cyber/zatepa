import 'package:flutter/material.dart';
import 'orders_screen.dart';
class Product {
  final String name;
  final int price;
  final bool inStock;
  final String imagePath;
  

  const Product({
    required this.name,
    required this.price,
    required this.imagePath,
    this.inStock = true,
  });
}

class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  final List<Product> _products = const [
    Product(name: 'Basmat Rice (CTS)', price: 85000, inStock: true, imagePath: 'images/Basmati_Rice.png'),
    Product(name: 'Milk Powder (CTS)', price: 85000, inStock: true, imagePath: 'images/Milk_powder.png'),
    Product(name: 'Instant coffee (CTS)', price: 65000, inStock: true, imagePath: 'images/Instant_coffee.png'),
    Product(name: 'Brown sugar (CTS)', price: 25000, inStock: true, imagePath: 'images/Brown_sugar.png'),
    Product(name: 'Salt Sachets (CTS)', price: 18000, inStock: true, imagePath: 'images/Salt_sachets.png'),
    Product(name: 'Black Pepper (CTS)', price: 45000, inStock: false, imagePath: 'images/Black_pepper.png'),
    Product(name: 'Cutlery packs (CTS)', price: 65000, inStock: true, imagePath: 'images/Cutlery_pack.png'),
  ];

  String _formatPrice(int amount) {
    final str = amount.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(str[i]);
    }
    return 'TZS ${buffer.toString()}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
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
                MaterialPageRoute(builder: (context) => const OrdersScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _products.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = _products[index];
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
              leading: CircleAvatar(
              radius: 24,
              backgroundColor: Colors.green.withValues(alpha: 0.12),
              child: ClipOval(
                child: Image.asset(
                  item.imagePath,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.inventory_2_outlined,
                    color: Colors.green,
                  ),
                ),
              ),
            ),
              title: Text(
                item.name,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
              ),
              subtitle: Text(
                item.inStock ? 'Inapatikana' : 'Imeisha stock',
                style: TextStyle(
                  color: item.inStock ? Colors.green.shade700 : Colors.red.shade600,
                  fontSize: 12,
                ),
              ),
              trailing: Text(
                _formatPrice(item.price),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.black87,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
