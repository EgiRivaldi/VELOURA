import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/data/models/product_model.dart';
import 'package:twinslady_kedaton/data/repositories/cart_repository.dart';
import 'package:twinslady_kedaton/features/customer/providers/cart_provider.dart';

void main() {
  group('Cart Repository & State Management Tests (Tahap 2)', () {
    late MockCartRepository cartRepo;
    late ProductModel sampleProduct;
    late ProductModel outOfStockProduct;

    setUp(() {
      cartRepo = MockCartRepository();

      sampleProduct = ProductModel(
        idProduct: 'prd_tas_01',
        idCategory: 'cat_tas',
        productName: 'Claire Shoulder Bag Premium',
        price: 200000,
        stock: 5,
        sizes: 'One Size',
        colors: 'Hitam, Pink Salem',
        description: 'Test description',
        imageUrl: 'assets/images/test.png',
        isAvailable: true,
        updatedAt: DateTime.now(),
      );

      outOfStockProduct = ProductModel(
        idProduct: 'prd_tas_04',
        idCategory: 'cat_tas',
        productName: 'Rosie Crossbody Chic (Habis)',
        price: 250000,
        stock: 0,
        sizes: 'One Size',
        colors: 'Rose Gold',
        description: 'Stok habis',
        imageUrl: 'assets/images/test.png',
        isAvailable: false,
        updatedAt: DateTime.now(),
      );
    });

    test('Add item to cart succeeds and returns valid item', () async {
      final item = await cartRepo.addToCart(
        userId: 'usr_01',
        product: sampleProduct,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        quantity: 2,
      );

      expect(item.idProduct, equals('prd_tas_01'));
      expect(item.quantity, equals(2));
      expect(item.totalPrice, equals(400000));

      final cartList = await cartRepo.getCartItems('usr_01');
      expect(cartList.length, equals(1));
    });

    test('Identical product, size, and color merges into single item with combined quantity',
        () async {
      await cartRepo.addToCart(
        userId: 'usr_01',
        product: sampleProduct,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        quantity: 1,
      );

      await cartRepo.addToCart(
        userId: 'usr_01',
        product: sampleProduct,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        quantity: 2,
      );

      final cartList = await cartRepo.getCartItems('usr_01');
      expect(cartList.length, equals(1));
      expect(cartList.first.quantity, equals(3));
      expect(cartList.first.totalPrice, equals(600000));
    });

    test('Different variant (color or size) creates separate cart item', () async {
      await cartRepo.addToCart(
        userId: 'usr_01',
        product: sampleProduct,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        quantity: 1,
      );

      await cartRepo.addToCart(
        userId: 'usr_01',
        product: sampleProduct,
        selectedSize: 'One Size',
        selectedColor: 'Pink Salem',
        quantity: 1,
      );

      final cartList = await cartRepo.getCartItems('usr_01');
      expect(cartList.length, equals(2));
    });

    test('Cannot add out of stock product to cart', () async {
      expect(
        () async => await cartRepo.addToCart(
          userId: 'usr_01',
          product: outOfStockProduct,
          selectedSize: 'One Size',
          selectedColor: 'Rose Gold',
          quantity: 1,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('Quantity is clamped by available stock', () async {
      final item = await cartRepo.addToCart(
        userId: 'usr_01',
        product: sampleProduct, // stock is 5
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        quantity: 10, // Request more than stock
      );

      expect(item.quantity, equals(5));
    });

    test('Update quantity, remove item, and clear cart operations work',
        () async {
      final item = await cartRepo.addToCart(
        userId: 'usr_01',
        product: sampleProduct,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        quantity: 2,
      );

      await cartRepo.updateQuantity(item.idCart, 4);
      var cartList = await cartRepo.getCartItems('usr_01');
      expect(cartList.first.quantity, equals(4));

      await cartRepo.removeFromCart(item.idCart);
      cartList = await cartRepo.getCartItems('usr_01');
      expect(cartList.isEmpty, isTrue);
    });

    test('CartNotifier state calculates subtotal and quantity accurately',
        () async {
      final notifier = CartNotifier(cartRepo, 'usr_01');

      final success = await notifier.addToCart(
        product: sampleProduct,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        quantity: 2,
      );

      expect(success, isTrue);
      expect(notifier.state.totalQuantity, equals(2));
      expect(notifier.state.subtotal, equals(400000));
      expect(notifier.state.formattedSubtotal, equals('Rp 400.000'));

      await notifier.increaseQuantity(notifier.state.items.first.idCart);
      expect(notifier.state.totalQuantity, equals(3));
      expect(notifier.state.subtotal, equals(600000));

      await notifier.decreaseQuantity(notifier.state.items.first.idCart);
      expect(notifier.state.totalQuantity, equals(2));

      await notifier.clearCart();
      expect(notifier.state.items.isEmpty, isTrue);
      expect(notifier.state.totalQuantity, equals(0));
      expect(notifier.state.subtotal, equals(0));
    });
  });
}

