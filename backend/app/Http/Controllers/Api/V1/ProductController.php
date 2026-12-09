<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Product;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class ProductController extends Controller
{
    private const DEFAULT_PER_PAGE = 12;
    private const MAX_PER_PAGE = 50;

    /**
     * Dapatkan Katalog Produk Aktif (dengan Filter, Pencarian, Sorting, Validasi Pagination, dan Varian Aktif)
     */
    public function index(Request $request): JsonResponse
    {
        $validator = Validator::make($request->query(), [
            'per_page' => 'nullable|integer|min:1|max:' . self::MAX_PER_PAGE,
            'page' => 'nullable|integer|min:1',
            'sort_by' => 'nullable|string|in:latest,newest,price_asc,price_desc',
            'category_id' => 'nullable|integer|min:1',
            'category' => 'nullable|string|max:100',
            'search' => 'nullable|string|max:100',
            'q' => 'nullable|string|max:100',
        ], [
            'per_page.integer' => 'Parameter per_page harus berupa bilangan bulat.',
            'per_page.min' => 'Parameter per_page minimal 1.',
            'per_page.max' => 'Parameter per_page maksimal ' . self::MAX_PER_PAGE . '.',
            'page.integer' => 'Parameter page harus berupa bilangan bulat.',
            'page.min' => 'Parameter page minimal 1.',
            'sort_by.in' => 'Parameter sort_by tidak valid.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Parameter query tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $query = Product::with(['category', 'activeVariants'])
            ->where('is_available', true);

        // Filter Kategori (bisa berdasarkan ID atau Nama Kategori)
        if ($request->filled('category_id') || $request->filled('category')) {
            $catFilter = $request->input('category_id') ?: $request->input('category');
            if (is_numeric($catFilter)) {
                $query->where('id_category', (int) $catFilter);
            } else {
                $query->whereHas('category', function ($q) use ($catFilter) {
                    $q->where('category_name', 'like', "%{$catFilter}%");
                });
            }
        }

        // Pencarian (search keyword)
        if ($request->filled('search') || $request->filled('q')) {
            $keyword = trim((string) ($request->input('search') ?: $request->input('q')));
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

        // Pagination tervalidasi
        $perPage = (int) $request->input('per_page', self::DEFAULT_PER_PAGE);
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
     * Dapatkan Detail Satu Produk Aktif (tidak mengekspos produk atau varian nonaktif pada endpoint publik)
     */
    public function show($id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $product = Product::with(['category', 'activeVariants'])
            ->where('is_available', true)
            ->find((int) $id);

        if (!$product) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail produk berhasil diambil.',
            'data' => $this->transformProduct($product),
        ]);
    }

    /**
     * Transformasi Objek Produk ke Format Standar API
     */
    private function transformProduct(Product $product): array
    {
        $variants = $product->relationLoaded('activeVariants')
            ? $product->activeVariants
            : $product->variants->where('is_active', true)->values();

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
            })->values(),
        ];
    }
}
