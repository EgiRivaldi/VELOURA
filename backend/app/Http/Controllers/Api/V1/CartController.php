<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\ProductResource;
use App\Models\Cart;
use App\Models\Product;
use App\Models\ProductVariant;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;

class CartController extends Controller
{
    /**
     * Muat seluruh item keranjang milik Customer beserta status harga & ketersediaan terbaru.
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $rows = Cart::with(['product.category', 'product.activeVariants', 'variant'])
            ->where('id_user', $user->id_user)
            ->orderByDesc('id_cart')
            ->get();

        $subtotal = 0;
        $totalQuantity = 0;
        $warnings = [];

        $items = $rows->map(function (Cart $row) use ($request, &$subtotal, &$totalQuantity, &$warnings) {
            $product = $row->product;
            $variant = $row->variant;
            $qty = (int) $row->quantity;

            $unitPrice = $product ? (int) $product->price : 0;
            $lineTotal = $unitPrice * $qty;
            $availableStock = $variant ? (int) $variant->available_stock : 0;

            $issues = [];
            if (!$product || !$product->is_available) {
                $issues[] = 'Produk sudah dinonaktifkan.';
            }
            if (!$variant || !$variant->is_active) {
                $issues[] = 'Varian produk sudah tidak aktif.';
            } elseif ($qty > $availableStock) {
                $issues[] = "Stok tersedia saat ini ({$availableStock}) kurang dari jumlah di keranjang ({$qty}).";
            }

            $priceChanged = $row->unit_price_snapshot !== null && (int) $row->unit_price_snapshot !== $unitPrice;
            if ($priceChanged) {
                $warnings[] = "Harga '{$product?->product_name}' diperbarui menjadi Rp "
                    . number_format($unitPrice, 0, ',', '.') . '.';
            }

            if (empty($issues)) {
                $subtotal += $lineTotal;
                $totalQuantity += $qty;
            }

            return [
                'id_cart' => (int) $row->id_cart,
                'id_user' => (int) $row->id_user,
                'id_product' => (int) $row->id_product,
                'id_variant' => $row->id_variant !== null ? (int) $row->id_variant : null,
                'selected_size' => (string) $row->selected_size,
                'selected_color' => (string) $row->selected_color,
                'quantity' => $qty,
                'unit_price' => $unitPrice,
                'previous_unit_price' => $row->unit_price_snapshot !== null ? (int) $row->unit_price_snapshot : null,
                'price_changed' => $priceChanged,
                'line_total' => $lineTotal,
                'available_stock' => $availableStock,
                'is_available' => empty($issues),
                'issues' => $issues,
                'added_at' => $row->added_at?->toIso8601String(),
                'product' => $product
                    ? (new ProductResource($product, false))->resolve($request)
                    : null,
            ];
        })->values();

        return response()->json([
            'success' => true,
            'message' => 'Keranjang belanja berhasil dimuat.',
            'data' => [
                'items' => $items,
                'total_quantity' => $totalQuantity,
                'subtotal_price' => $subtotal,
                'warnings' => $warnings,
            ],
        ]);
    }

    /**
     * Tambah item ke keranjang (TIDAK mengubah stock fisik maupun reserved_stock).
     */
    public function store(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'id_product' => ['required', 'integer', 'min:1'],
            'id_variant' => ['nullable', 'integer', 'min:1'],
            'selected_size' => ['nullable', 'string', 'max:32'],
            'selected_color' => ['nullable', 'string', 'max:50'],
            'quantity' => ['required', 'integer', 'min:1', 'max:100'],
        ], [
            'id_product.required' => 'Produk wajib dipilih.',
            'quantity.required' => 'Jumlah produk wajib diisi.',
            'quantity.integer' => 'Jumlah produk harus bilangan bulat.',
            'quantity.min' => 'Jumlah produk minimal 1.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Data item keranjang tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $product = Product::find((int) $request->input('id_product'));
        if (!$product || !$product->is_available) {
            return response()->json([
                'success' => false,
                'error_code' => 'product_inactive',
                'message' => 'Produk tidak ditemukan atau sedang nonaktif.',
            ], 422);
        }

        $variant = $this->resolveActiveVariant(
            $product,
            $request->input('id_variant') !== null ? (int) $request->input('id_variant') : null,
            $request->input('selected_size'),
            $request->input('selected_color')
        );

        if (!$variant) {
            return response()->json([
                'success' => false,
                'error_code' => 'invalid_variant',
                'message' => 'Varian produk (warna/ukuran) tidak ditemukan atau sedang tidak aktif.',
            ], 422);
        }

        $requestedQty = (int) $request->input('quantity');
        $availableStock = (int) $variant->available_stock;
        $user = $request->user();

        $result = DB::transaction(function () use ($user, $product, $variant, $requestedQty, $availableStock) {
            $existing = Cart::where('id_user', $user->id_user)
                ->where('id_variant', $variant->id_variant)
                ->lockForUpdate()
                ->first();

            $targetQty = $existing ? ((int) $existing->quantity + $requestedQty) : $requestedQty;
            if ($targetQty > $availableStock) {
                return ['error' => "Jumlah melebihi stok tersedia ({$availableStock} pcs untuk varian {$variant->color} / {$variant->size})."];
            }

            if ($existing) {
                $existing->update([
                    'quantity' => $targetQty,
                    'unit_price_snapshot' => (int) $product->price,
                    'updated_at' => now(),
                ]);
                return ['cart' => $existing->fresh(), 'created' => false];
            }

            $cart = Cart::create([
                'id_user' => $user->id_user,
                'id_product' => $product->id_product,
                'id_variant' => $variant->id_variant,
                'selected_size' => $variant->size,
                'selected_color' => $variant->color,
                'quantity' => $targetQty,
                'unit_price_snapshot' => (int) $product->price,
                'added_at' => now(),
                'updated_at' => now(),
            ]);

            return ['cart' => $cart, 'created' => true];
        });

        if (isset($result['error'])) {
            return response()->json([
                'success' => false,
                'error_code' => 'insufficient_stock',
                'message' => $result['error'],
                'data' => ['available_stock' => $availableStock],
            ], 422);
        }

        /** @var Cart $cart */
        $cart = $result['cart'];
        $cart->load(['product.category', 'product.activeVariants', 'variant']);

        return response()->json([
            'success' => true,
            'message' => 'Produk berhasil ditambahkan ke keranjang.',
            'data' => [
                'id_cart' => (int) $cart->id_cart,
                'id_user' => (int) $cart->id_user,
                'id_product' => (int) $cart->id_product,
                'id_variant' => (int) $cart->id_variant,
                'selected_size' => (string) $cart->selected_size,
                'selected_color' => (string) $cart->selected_color,
                'quantity' => (int) $cart->quantity,
                'unit_price' => (int) $product->price,
                'line_total' => (int) $product->price * (int) $cart->quantity,
                'available_stock' => $availableStock,
                'product' => (new ProductResource($cart->product, false))->resolve($request),
            ],
        ], $result['created'] ? 201 : 200);
    }

    /**
     * Perbarui kuantitas item keranjang milik Customer.
     */
    public function update(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Item keranjang tidak ditemukan.',
            ], 404);
        }

        $validator = Validator::make($request->all(), [
            'quantity' => ['required', 'integer', 'min:1', 'max:100'],
        ], [
            'quantity.required' => 'Jumlah produk wajib diisi.',
            'quantity.integer' => 'Jumlah produk harus bilangan bulat.',
            'quantity.min' => 'Jumlah produk minimal 1.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Jumlah item tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $cart = Cart::with(['product', 'variant'])->find((int) $id);
        if (!$cart) {
            return response()->json([
                'success' => false,
                'message' => 'Item keranjang tidak ditemukan.',
            ], 404);
        }

        if ((int) $cart->id_user !== (int) $request->user()->id_user) {
            return response()->json([
                'success' => false,
                'error_code' => 'forbidden_cart_access',
                'message' => 'Anda tidak memiliki izin mengubah keranjang akun lain.',
            ], 403);
        }

        if (!$cart->product || !$cart->product->is_available) {
            return response()->json([
                'success' => false,
                'error_code' => 'product_inactive',
                'message' => 'Produk sudah dinonaktifkan.',
            ], 422);
        }

        if (!$cart->variant || !$cart->variant->is_active) {
            return response()->json([
                'success' => false,
                'error_code' => 'variant_inactive',
                'message' => 'Varian produk sudah tidak aktif.',
            ], 422);
        }

        $newQty = (int) $request->input('quantity');
        $availableStock = (int) $cart->variant->available_stock;
        if ($newQty > $availableStock) {
            return response()->json([
                'success' => false,
                'error_code' => 'insufficient_stock',
                'message' => "Jumlah melebihi stok tersedia ({$availableStock} pcs).",
                'data' => ['available_stock' => $availableStock],
            ], 422);
        }

        $cart->update([
            'quantity' => $newQty,
            'unit_price_snapshot' => (int) $cart->product->price,
            'updated_at' => now(),
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Jumlah item keranjang berhasil diperbarui.',
            'data' => [
                'id_cart' => (int) $cart->id_cart,
                'quantity' => (int) $cart->quantity,
                'unit_price' => (int) $cart->product->price,
                'line_total' => (int) $cart->product->price * (int) $cart->quantity,
                'available_stock' => $availableStock,
            ],
        ]);
    }

    /**
     * Hapus satu item keranjang milik Customer.
     */
    public function destroy(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Item keranjang tidak ditemukan.',
            ], 404);
        }

        $cart = Cart::find((int) $id);
        if (!$cart) {
            return response()->json([
                'success' => false,
                'message' => 'Item keranjang tidak ditemukan.',
            ], 404);
        }

        if ((int) $cart->id_user !== (int) $request->user()->id_user) {
            return response()->json([
                'success' => false,
                'error_code' => 'forbidden_cart_access',
                'message' => 'Anda tidak memiliki izin menghapus item keranjang akun lain.',
            ], 403);
        }

        $cart->delete();

        return response()->json([
            'success' => true,
            'message' => 'Item berhasil dihapus dari keranjang.',
        ]);
    }

    /**
     * Kosongkan seluruh keranjang milik Customer.
     */
    public function clear(Request $request): JsonResponse
    {
        Cart::where('id_user', $request->user()->id_user)->delete();

        return response()->json([
            'success' => true,
            'message' => 'Keranjang belanja berhasil dikosongkan.',
        ]);
    }

    private function resolveActiveVariant(
        Product $product,
        ?int $idVariant,
        ?string $size,
        ?string $color
    ): ?ProductVariant {
        if ($idVariant !== null) {
            return ProductVariant::where('id_variant', $idVariant)
                ->where('id_product', $product->id_product)
                ->where('is_active', true)
                ->first();
        }

        $query = ProductVariant::where('id_product', $product->id_product)
            ->where('is_active', true);

        if ($size !== null && trim($size) !== '') {
            $query->whereRaw('LOWER(size) = ?', [mb_strtolower(trim($size))]);
        }
        if ($color !== null && trim($color) !== '') {
            $query->whereRaw('LOWER(color) = ?', [mb_strtolower(trim($color))]);
        }

        return $query->first();
    }
}
