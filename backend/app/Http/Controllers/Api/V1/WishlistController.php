<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\ProductResource;
use App\Models\Product;
use App\Models\Wishlist;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class WishlistController extends Controller
{
    /**
     * Daftar wishlist milik Customer yang sedang login.
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();

        $rows = Wishlist::with(['product.category', 'product.activeVariants'])
            ->where('id_user', $user->id_user)
            ->orderByDesc('id_wishlist')
            ->get();

        $data = $rows->map(function (Wishlist $row) use ($request) {
            $product = $row->product;
            return [
                'id_wishlist' => (int) $row->id_wishlist,
                'id_product' => (int) $row->id_product,
                'created_at' => $row->created_at?->toIso8601String(),
                'is_available' => $product !== null && (bool) $product->is_available,
                'product' => $product
                    ? (new ProductResource($product, false))->resolve($request)
                    : null,
            ];
        })->values();

        return response()->json([
            'success' => true,
            'message' => 'Daftar wishlist berhasil dimuat.',
            'data' => $data,
        ]);
    }

    /**
     * Tambahkan produk ke wishlist (idempotent / tidak menduplikasi).
     */
    public function store(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'id_product' => ['required', 'integer', 'min:1'],
        ], [
            'id_product.required' => 'ID produk wajib diisi.',
            'id_product.integer' => 'ID produk tidak valid.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Data wishlist tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $product = Product::with(['category', 'activeVariants'])
            ->find((int) $request->input('id_product'));

        if (!$product || !$product->is_available) {
            return response()->json([
                'success' => false,
                'error_code' => 'product_unavailable',
                'message' => 'Produk tidak ditemukan atau sedang nonaktif.',
            ], 404);
        }

        $user = $request->user();
        $wishlist = Wishlist::firstOrCreate(
            [
                'id_user' => $user->id_user,
                'id_product' => $product->id_product,
            ],
            [
                'created_at' => now(),
            ]
        );

        $status = $wishlist->wasRecentlyCreated ? 201 : 200;

        return response()->json([
            'success' => true,
            'message' => $wishlist->wasRecentlyCreated
                ? 'Produk berhasil ditambahkan ke wishlist.'
                : 'Produk sudah berada di wishlist Anda.',
            'data' => [
                'id_wishlist' => (int) $wishlist->id_wishlist,
                'id_product' => (int) $wishlist->id_product,
                'created_at' => $wishlist->created_at?->toIso8601String(),
                'is_available' => (bool) $product->is_available,
                'product' => (new ProductResource($product, false))->resolve($request),
            ],
        ], $status);
    }

    /**
     * Hapus produk dari wishlist milik Customer yang sedang login.
     */
    public function destroy(Request $request, $productId): JsonResponse
    {
        if (!ctype_digit((string) $productId)) {
            return response()->json([
                'success' => false,
                'message' => 'ID produk tidak valid.',
            ], 404);
        }

        $user = $request->user();
        $deleted = Wishlist::where('id_user', $user->id_user)
            ->where('id_product', (int) $productId)
            ->delete();

        if ($deleted === 0) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan pada wishlist Anda.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Produk berhasil dihapus dari wishlist.',
        ]);
    }
}
