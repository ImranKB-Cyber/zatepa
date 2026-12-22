class Product {
  final String name;
  final int price;
  final bool inStock;
  final String imagePath;
  final String description;

  const Product({
    required this.name,
    required this.price,
    required this.imagePath,
    required this.description,
    this.inStock = true,
  });
}

const productCatalog = [
  Product(
    name: 'Basmat Rice (CTS)',
    price: 85000,
    imagePath: 'images/Basmati_Rice.png',
    description: 'Premium basmati rice, suitable for everyday meals and catering.',
  ),
  Product(
    name: 'Milk Powder (CTS)',
    price: 85000,
    imagePath: 'images/Milk_powder.png',
    description: 'Convenient milk powder for home, office, and food service use.',
  ),
  Product(
    name: 'Instant coffee (CTS)',
    price: 65000,
    imagePath: 'images/Instant_coffee.png',
    description: 'Instant coffee for a quick, rich cup whenever you need one.',
  ),
  Product(
    name: 'Brown sugar (CTS)',
    price: 25000,
    imagePath: 'images/Brown_sugar.png',
    description: 'Brown sugar for drinks, baking, and everyday cooking.',
  ),
  Product(
    name: 'Salt Sachets (CTS)',
    price: 18000,
    imagePath: 'images/Salt_sachets.png',
    description: 'Convenient individual salt sachets for meals and takeaway orders.',
  ),
  Product(
    name: 'Black Pepper (CTS)',
    price: 45000,
    inStock: false,
    imagePath: 'images/Black_pepper.png',
    description: 'Ground black pepper, currently out of stock.',
  ),
  Product(
    name: 'Cutlery packs (CTS)',
    price: 65000,
    imagePath: 'images/Cutlery_pack.png',
    description: 'Disposable cutlery packs for catering and takeaway service.',
  ),
];

String formatTzs(int amount) {
  final digits = amount.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return 'TZS $buffer';
}
