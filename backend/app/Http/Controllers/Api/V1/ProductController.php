<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Product;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ProductController extends Controller
{
    /**
     * Dapatkan Katalog Produk (dengan Filter, Pencarian, Sorting, dan Eager Loading Varian)
     */
    public function index(Request $request): JsonResponse
    {
        $query = Product::with(['category', 'activeVariants'])
            ->where('is_available', true);

        // Filter Kategori (bisa berdasarkan ID atau Nama Kategori)
        if ($request->filled('category_id') || $request->filled('category')) {
            $catFilter = $request->input('category_id') ?: $request->input('category');
            if (is_numeric($catFilter)) {
                $query->where('id_category', $catFilter);
            } else {
                $query->whereHas('category', function ($q) use ($catFilter) {
                    $q->where('category_name', 'like', "%{$catFilter}%");
                });
            }
        }

        // Pencarian (search keyword)
        if ($request->filled('search') || $request->filled('q')) {
            $keyword = trim($request->input('search') ?: $request->input('q'));
            $query->where(function ($q) use ($keyword) {
                $q->where('product_name', 'like', "%{$keyword}%")
                  ->orWhere('description', 'like', "%{$keyword}%");
            });
        }

        // Sorting
        $sortBy = $request->input('sort_by');
        if ($sortBy === 'price_asc') {
            $query->orderBy('price', 'asc');
        } elseif ($sortBy === 'price_desc') {
            $query->orderBy('price', 'desc');
        } else {
            // Default: terbaru
            $query->orderBy('id_product', 'desc');
        }

        // Pagination
        $perPage = (int) $request->input('per_page', 12);
        $products = $query->paginate($perPage);

        $formattedData = $products->getCollection()->map(function ($product) {
            return $this->transformProduct($product);
        });

        return response()->json([
            'success' => true,
            'message' => 'Katalog produk berhasil dimuat.',
            'data' => $formattedData,
            'meta' => [
                'current_page' => $products->currentPage(),
                'last_page' => $products->lastPage(),
                'per_page' => $products->perPage(),
                'total' => $products->total(),
            ],
        ]);
    }

    /**
     * Dapatkan Detail Satu Produk
     */
    public function show($id): JsonResponse
    {
        $product = Product::with(['category', 'variants'])->find($id);

        if (!$product) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail produk berhasil diambil.',
            'data' => $this->transformProduct($product, true),
        ]);
    }

    /**
     * Transformasi Objek Produk ke Format Standar API
     */
    private function transformProduct(Product $product, bool $includeAllVariants = false): array
    {
        $variants = $includeAllVariants ? $product->variants : $product->activeVariants;

        return [
            'id_product' => $product->id_product,
            'id_category' => $product->id_category,
            'category_name' => $product->category?->category_name ?? '',
            'product_name' => $product->product_name,
            'price' => (int) $product->price,
            'stock' => (int) $product->stock,
            'available_stock' => $product->total_available_stock,
            'sizes' => $product->sizes ?? '',
            'colors' => $product->colors ?? '',
            'size_list' => $product->size_list,
            'color_list' => $product->color_list,
            'description' => $product->description ?? '',
            'image_url' => $product->image_url ?? '',
            'is_available' => (bool) $product->is_available,
            'updated_at' => $product->updated_at?->toIso8601String(),
            'variants' => $variants->map(function ($v) {
                return [
                    'id_variant' => $v->id_variant,
                    'sku' => $v->sku,
                    'size' => $v->size,
                    'color' => $v->color,
                    'stock' => (int) $v->stock,
                    'reserved_stock' => (int) $v->reserved_stock,
                    'available_stock' => $v->available_stock,
                    'is_active' => (bool) $v->is_active,
                ];
            }),
        ];
    }
}

