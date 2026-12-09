<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\ProductResource;
use App\Models\Product;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class ProductController extends Controller
{
    private const DEFAULT_PER_PAGE = 12;
    private const MAX_PER_PAGE = 50;

    /**
     * Dapatkan Katalog Produk Aktif (Filter kategori, pencarian, ketersediaan stok, sorting, pagination).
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
            'in_stock' => 'nullable|in:0,1,true,false',
        ], [
            'per_page.integer' => 'Parameter per_page harus berupa bilangan bulat.',
            'per_page.min' => 'Parameter per_page minimal 1.',
            'per_page.max' => 'Parameter per_page maksimal ' . self::MAX_PER_PAGE . '.',
            'page.integer' => 'Parameter page harus berupa bilangan bulat.',
            'page.min' => 'Parameter page minimal 1.',
            'sort_by.in' => 'Parameter sort_by tidak valid.',
            'in_stock.in' => 'Parameter in_stock harus bernilai true/false atau 1/0.',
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

        // Filter Kategori (berdasarkan ID numerik atau nama kategori)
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

        // Filter ketersediaan stok tersedia (physical stock > reserved stock)
        if ($request->filled('in_stock')) {
            $inStock = filter_var($request->input('in_stock'), FILTER_VALIDATE_BOOLEAN, FILTER_NULL_ON_FAILURE);
            if ($inStock === true) {
                $query->where(function ($q) {
                    $q->whereHas('activeVariants', function ($vq) {
                        $vq->whereRaw('stock > reserved_stock');
                    })->orWhere(function ($fallback) {
                        $fallback->whereDoesntHave('variants')
                            ->where('stock', '>', 0);
                    });
                });
            } elseif ($inStock === false) {
                $query->whereDoesntHave('activeVariants', function ($vq) {
                    $vq->whereRaw('stock > reserved_stock');
                });
            }
        }

        // Pencarian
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
            $query->orderBy('id_product', 'desc');
        }

        $perPage = (int) $request->input('per_page', self::DEFAULT_PER_PAGE);
        $products = $query->paginate($perPage);

        $formattedData = $products->getCollection()
            ->map(fn (Product $product) => (new ProductResource($product, false))->resolve($request))
            ->values();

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
     * Dapatkan Detail Satu Produk Aktif (tidak mengekspos produk/varian nonaktif pada endpoint publik).
     */
    public function show(Request $request, $id): JsonResponse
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
            'data' => (new ProductResource($product, false))->resolve($request),
        ]);
    }
}
