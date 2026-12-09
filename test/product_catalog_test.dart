import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/data/repositories/product_repository.dart';

void main() {
  group('Product Repository & Catalog Tests (Tahap 2)', () {
    late MockProductRepository productRepo;

    setUp(() {
      productRepo = MockProductRepository();
    });

    test('getProducts returns at least 12 demo products across all categories',
        () async {
      final products = await productRepo.getProducts();
      expect(products.length, greaterThanOrEqualTo(12));
    });

    test('Each of the 4 categories contains at least 3 products', () async {
      final bags = await productRepo.getProducts(categoryId: 'cat_tas');
      final shoes = await productRepo.getProducts(categoryId: 'cat_sepatu');
      final sandals = await productRepo.getProducts(categoryId: 'cat_sandal');
      final wallets = await productRepo.getProducts(categoryId: 'cat_dompet');

      expect(bags.length, greaterThanOrEqualTo(3));
      expect(shoes.length, greaterThanOrEqualTo(3));
      expect(sandals.length, greaterThanOrEqualTo(3));
      expect(wallets.length, greaterThanOrEqualTo(3));
    });

    test('Search products by keyword filters correctly', () async {
      final results = await productRepo.getProducts(query: 'heels');
      expect(results.isNotEmpty, isTrue);
      expect(
        results.any((p) => p.productName.toLowerCase().contains('heels')),
        isTrue,
      );
    });

    test('Sort products by price ascending', () async {
      final sorted = await productRepo.getProducts(sortBy: 'price_asc');
      expect(sorted.length, greaterThanOrEqualTo(2));
      for (int i = 0; i < sorted.length - 1; i++) {
        expect(sorted[i].price, lessThanOrEqualTo(sorted[i + 1].price));
      }
    });

    test('Sort products by price descending', () async {
      final sorted = await productRepo.getProducts(sortBy: 'price_desc');
      expect(sorted.length, greaterThanOrEqualTo(2));
      for (int i = 0; i < sorted.length - 1; i++) {
        expect(sorted[i].price, greaterThanOrEqualTo(sorted[i + 1].price));
      }
    });

    test('Product out of stock condition is correctly detected', () async {
      final adminRes = await productRepo.getAdminProducts();
      final outOfStockProduct =
          adminRes.products.firstWhere((p) => p.isOutOfStock);

      expect(outOfStockProduct.stock, equals(0));
      expect(outOfStockProduct.isAvailable, isFalse);
    });

    test('Product sizes and colors string parsing into lists works properly',
        () async {
      final product = await productRepo.getProductById('prd_spt_01');
      expect(product, isNotNull);
      expect(product!.sizeList, containsAll(['36', '37', '38', '39', '40']));
      expect(product.colorList, contains('Pink Nude'));
    });

    test('Product without specific sizes defaults to One Size', () async {
      final bag = await productRepo.getProductById('prd_tas_01');
      expect(bag, isNotNull);
      expect(bag!.sizeList, equals(['One Size']));
    });

    test('Formatted Rupiah price outputs standard Indonesian currency pattern',
        () async {
      final bag = await productRepo.getProductById('prd_tas_01');
      expect(bag, isNotNull);
      expect(bag!.formattedPrice, equals('Rp 249.000'));
    });
  });
}

