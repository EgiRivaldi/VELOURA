<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\AdjustVariantStockRequest;
use App\Http\Requests\Api\V1\StoreProductRequest;
use App\Http\Requests\Api\V1\UpdateProductRequest;
use App\Http\Requests\Api\V1\UploadProductImageRequest;
use App\Http\Resources\Api\V1\ProductResource;
use App\Http\Resources\Api\V1\ProductVariantResource;
use App\Http\Resources\Api\V1\StockAdjustmentResource;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\StockAdjustment;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;

class AdminProductController extends Controller
{
    private const DEFAULT_PER_PAGE = 20;
    private const MAX_PER_PAGE = 50;

    private const ALLOWED_MIME_TO_EXT = [
        'image/jpeg' => 'jpg',
        'image/png' => 'png',
        'image/webp' => 'webp',
    ];

    private const ALLOWED_IMAGE_TYPES = [
        IMAGETYPE_JPEG,
        IMAGETYPE_PNG,
        IMAGETYPE_WEBP,
    ];

    /**
     * Daftar seluruh produk (aktif dan nonaktif) untuk Admin Toko / Super Admin.
     */
    public function index(Request $request): JsonResponse
    {
        $validator = Validator::make($request->query(), [
            'per_page' => 'nullable|integer|min:1|max:' . self::MAX_PER_PAGE,
            'page' => 'nullable|integer|min:1',
            'category_id' => 'nullable|integer|min:1',
            'search' => 'nullable|string|max:100',
            'status' => 'nullable|string|in:all,active,inactive',
            'stock_status' => 'nullable|string|in:all,in_stock,out_of_stock,low_stock',
            'sort_by' => 'nullable|string|in:latest,newest,price_asc,price_desc,stock_asc,stock_desc',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Parameter query tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $query = Product::with(['category', 'variants'])
            ->withCount('orderItems');

        if ($request->filled('category_id')) {
            $query->where('id_category', (int) $request->input('category_id'));
        }

        if ($request->filled('search')) {
            $keyword = trim((string) $request->input('search'));
            $query->where(function ($q) use ($keyword) {
                $q->where('product_name', 'like', "%{$keyword}%")
                    ->orWhere('description', 'like', "%{$keyword}%")
                    ->orWhereHas('variants', fn ($vq) => $vq->where('sku', 'like', "%{$keyword}%"));
            });
        }

        $status = $request->input('status', 'all');
        if ($status === 'active') {
            $query->where('is_available', true);
        } elseif ($status === 'inactive') {
            $query->where('is_available', false);
        }

        $stockStatus = $request->input('stock_status', 'all');
        if ($stockStatus === 'out_of_stock') {
            $query->whereDoesntHave('activeVariants', fn ($vq) => $vq->whereRaw('stock > reserved_stock'));
        } elseif ($stockStatus === 'in_stock') {
            $query->whereHas('activeVariants', fn ($vq) => $vq->whereRaw('stock > reserved_stock'));
        } elseif ($stockStatus === 'low_stock') {
            $query->where('stock', '>', 0)->where('stock', '<=', 5);
        }

        $sortBy = $request->input('sort_by', 'latest');
        match ($sortBy) {
            'price_asc' => $query->orderBy('price', 'asc'),
            'price_desc' => $query->orderBy('price', 'desc'),
            'stock_asc' => $query->orderBy('stock', 'asc'),
            'stock_desc' => $query->orderBy('stock', 'desc'),
            default => $query->orderBy('id_product', 'desc'),
        };

        $perPage = (int) $request->input('per_page', self::DEFAULT_PER_PAGE);
        $products = $query->paginate($perPage);

        // Ringkasan inventori nyata dari database (bukan statistik dummy)
        $totalProducts = Product::count();
        $activeProducts = Product::where('is_available', true)->count();
        $inactiveProducts = $totalProducts - $activeProducts;
        $outOfStockProducts = Product::where('is_available', true)
            ->whereDoesntHave('activeVariants', fn ($vq) => $vq->whereRaw('stock > reserved_stock'))
            ->count();

        $formatted = $products->getCollection()
            ->map(fn (Product $product) => (new ProductResource($product, true))->resolve($request))
            ->values();

        return response()->json([
            'success' => true,
            'message' => 'Daftar produk admin berhasil dimuat.',
            'data' => $formatted,
            'summary' => [
                'total_products' => $totalProducts,
                'active_products' => $activeProducts,
                'inactive_products' => $inactiveProducts,
                'out_of_stock_products' => $outOfStockProducts,
            ],
            'meta' => [
                'current_page' => $products->currentPage(),
                'last_page' => $products->lastPage(),
                'per_page' => $products->perPage(),
                'total' => $products->total(),
            ],
        ]);
    }

    /**
     * Detail lengkap produk (termasuk semua varian dan riwayat penyesuaian stok terakhir).
     */
    public function show(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $product = Product::with([
            'category',
            'variants',
            'stockAdjustments' => fn ($q) => $q->with(['variant', 'adjustedByUser'])->limit(15),
        ])->withCount('orderItems')->find((int) $id);

        if (!$product) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail produk admin berhasil diambil.',
            'data' => (new ProductResource($product, true))->resolve($request),
        ]);
    }

    /**
     * Buat produk baru beserta varian awalnya secara transaksional.
     */
    public function store(StoreProductRequest $request): JsonResponse
    {
        $userId = $request->user()?->id_user;

        $product = DB::transaction(function () use ($request, $userId) {
            $variantsPayload = $request->input('variants');
            if (!is_array($variantsPayload) || empty($variantsPayload)) {
                $defaultSize = $this->firstNonEmptyCsv($request->input('sizes'), 'One Size');
                $defaultColor = $this->firstNonEmptyCsv($request->input('colors'), 'Default');
                $variantsPayload = [[
                    'sku' => null,
                    'size' => $defaultSize,
                    'color' => $defaultColor,
                    'stock' => (int) $request->input('stock', 0),
                    'is_active' => true,
                ]];
            }

            $sizesCsv = $this->extractCsvFromVariants($variantsPayload, 'size', 'One Size');
            $colorsCsv = $this->extractCsvFromVariants($variantsPayload, 'color', 'Default');
            $normalizedImage = $this->normalizeImageUrlForStorage($request->input('image_url'));

            $product = Product::create([
                'id_category' => (int) $request->input('id_category'),
                'product_name' => trim((string) $request->input('product_name')),
                'price' => (int) $request->input('price'),
                'original_price' => $request->filled('original_price')
                    ? (int) $request->input('original_price')
                    : null,
                'stock' => 0,
                'sizes' => $sizesCsv,
                'colors' => $colorsCsv,
                'description' => trim((string) ($request->input('description') ?? '')),
                'image_url' => $normalizedImage,
                'is_available' => $request->boolean('is_available', true),
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            foreach ($variantsPayload as $index => $vData) {
                $size = trim((string) $vData['size']);
                $color = trim((string) $vData['color']);
                $stock = (int) $vData['stock'];
                $sku = trim((string) ($vData['sku'] ?? ''));
                if ($sku === '') {
                    $sku = $this->generateUniqueSku($product->id_product, $size, $color, $index);
                }

                $variant = ProductVariant::create([
                    'id_product' => $product->id_product,
                    'sku' => $sku,
                    'size' => $size,
                    'color' => $color,
                    'stock' => $stock,
                    'reserved_stock' => 0,
                    'is_active' => array_key_exists('is_active', $vData) ? (bool) $vData['is_active'] : true,
                ]);

                if ($stock > 0) {
                    StockAdjustment::create([
                        'id_product' => $product->id_product,
                        'id_variant' => $variant->id_variant,
                        'adjusted_by' => $userId,
                        'previous_stock' => 0,
                        'new_stock' => $stock,
                        'delta' => $stock,
                        'reason' => 'Stok awal saat pembuatan produk',
                        'created_at' => now(),
                    ]);
                }
            }

            $product->syncAggregateStock();

            return $product;
        });

        $product->load(['category', 'variants'])->loadCount('orderItems');

        return response()->json([
            'success' => true,
            'message' => 'Produk berhasil ditambahkan.',
            'data' => (new ProductResource($product, true))->resolve($request),
        ], 201);
    }

    /**
     * Perbarui produk dan variannya dengan perlindungan reservasi stok dan penghapusan foto lama setelah commit.
     */
    public function update(UpdateProductRequest $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $product = Product::find((int) $id);
        if (!$product) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $userId = $request->user()?->id_user;
        $oldImagePath = $this->extractManagedMediaFilename($product->image_url);
        $newImageNormalized = $request->has('image_url')
            ? $this->normalizeImageUrlForStorage($request->input('image_url'))
            : $product->image_url;
        $newImagePath = $this->extractManagedMediaFilename($newImageNormalized);

        try {
            DB::transaction(function () use ($request, $product, $userId, $newImageNormalized) {
                $updates = ['updated_at' => now()];

                if ($request->has('id_category')) {
                    $updates['id_category'] = (int) $request->input('id_category');
                }
                if ($request->has('product_name')) {
                    $updates['product_name'] = trim((string) $request->input('product_name'));
                }
                if ($request->has('price')) {
                    $updates['price'] = (int) $request->input('price');
                }
                if ($request->has('original_price')) {
                    $updates['original_price'] = $request->filled('original_price')
                        ? (int) $request->input('original_price')
                        : null;
                }
                if ($request->has('description')) {
                    $updates['description'] = trim((string) ($request->input('description') ?? ''));
                }
                if ($request->has('image_url')) {
                    $updates['image_url'] = $newImageNormalized;
                }
                if ($request->has('is_available')) {
                    $updates['is_available'] = $request->boolean('is_available');
                }

                $product->update($updates);

                if ($request->has('variants') && is_array($request->input('variants'))) {
                    $existingVariants = ProductVariant::where('id_product', $product->id_product)
                        ->lockForUpdate()
                        ->get()
                        ->keyBy('id_variant');

                    $incoming = $request->input('variants');
                    $keptIds = [];

                    foreach ($incoming as $index => $vData) {
                        $variantId = isset($vData['id_variant']) ? (int) $vData['id_variant'] : null;
                        $size = trim((string) $vData['size']);
                        $color = trim((string) $vData['color']);
                        $newStock = (int) $vData['stock'];
                        $isActive = array_key_exists('is_active', $vData) ? (bool) $vData['is_active'] : true;
                        $sku = trim((string) ($vData['sku'] ?? ''));

                        if ($variantId !== null && $existingVariants->has($variantId)) {
                            $variant = $existingVariants->get($variantId);

                            if ($newStock < (int) $variant->reserved_stock) {
                                throw new \DomainException(
                                    "Stok varian {$variant->color} / {$variant->size} tidak boleh lebih kecil dari stok tereservasi ({$variant->reserved_stock})."
                                );
                            }

                            $previousStock = (int) $variant->stock;
                            $variant->update([
                                'sku' => $sku !== '' ? $sku : $variant->sku,
                                'size' => $size,
                                'color' => $color,
                                'stock' => $newStock,
                                'is_active' => $isActive,
                            ]);

                            if ($newStock !== $previousStock) {
                                StockAdjustment::create([
                                    'id_product' => $product->id_product,
                                    'id_variant' => $variant->id_variant,
                                    'adjusted_by' => $userId,
                                    'previous_stock' => $previousStock,
                                    'new_stock' => $newStock,
                                    'delta' => $newStock - $previousStock,
                                    'reason' => 'Pembaruan stok melalui edit produk',
                                    'created_at' => now(),
                                ]);
                            }

                            $keptIds[] = $variant->id_variant;
                        } else {
                            if ($sku === '') {
                                $sku = $this->generateUniqueSku($product->id_product, $size, $color, $index);
                            }

                            $created = ProductVariant::create([
                                'id_product' => $product->id_product,
                                'sku' => $sku,
                                'size' => $size,
                                'color' => $color,
                                'stock' => $newStock,
                                'reserved_stock' => 0,
                                'is_active' => $isActive,
                            ]);

                            if ($newStock > 0) {
                                StockAdjustment::create([
                                    'id_product' => $product->id_product,
                                    'id_variant' => $created->id_variant,
                                    'adjusted_by' => $userId,
                                    'previous_stock' => 0,
                                    'new_stock' => $newStock,
                                    'delta' => $newStock,
                                    'reason' => 'Penambahan varian baru pada edit produk',
                                    'created_at' => now(),
                                ]);
                            }

                            $keptIds[] = $created->id_variant;
                        }
                    }

                    // Tangani varian yang tidak lagi dikirim dalam payload
                    foreach ($existingVariants as $existingId => $existingVariant) {
                        if (in_array($existingId, $keptIds, true)) {
                            continue;
                        }

                        if ((int) $existingVariant->reserved_stock > 0) {
                            throw new \DomainException(
                                "Varian {$existingVariant->color} / {$existingVariant->size} masih memiliki reservasi aktif ({$existingVariant->reserved_stock}) dan tidak dapat dihapus."
                            );
                        }

                        if ($existingVariant->orderItems()->exists()) {
                            // Pertahankan referensi historis transaksi dengan soft deactivation
                            $existingVariant->update(['is_active' => false]);
                        } else {
                            $existingVariant->delete();
                        }
                    }

                    $product->syncAggregateStock();
                }
            });
        } catch (\DomainException $e) {
            return response()->json([
                'success' => false,
                'error_code' => 'inventory_constraint_violation',
                'message' => $e->getMessage(),
            ], 422);
        }

        // Hapus file foto lama HANYA setelah transaksi database berhasil commit
        if ($oldImagePath !== null && $oldImagePath !== $newImagePath) {
            $this->deleteManagedMediaIfUnused($oldImagePath);
        }

        $product->refresh()->load(['category', 'variants'])->loadCount('orderItems');

        return response()->json([
            'success' => true,
            'message' => 'Produk berhasil diperbarui.',
            'data' => (new ProductResource($product, true))->resolve($request),
        ]);
    }

    /**
     * Aktifkan atau nonaktifkan produk secara aman tanpa menghapus varian, foto, atau riwayat transaksi.
     */
    public function updateStatus(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $validator = Validator::make($request->all(), [
            'is_available' => ['required', 'boolean'],
        ], [
            'is_available.required' => 'Status ketersediaan produk wajib diisi.',
            'is_available.boolean' => 'Status ketersediaan harus bernilai true atau false.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validasi status gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $product = Product::find((int) $id);
        if (!$product) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $isAvailable = (bool) $request->input('is_available');
        $product->update([
            'is_available' => $isAvailable,
            'updated_at' => now(),
        ]);

        $product->load(['category', 'variants'])->loadCount('orderItems');

        return response()->json([
            'success' => true,
            'message' => $isAvailable
                ? 'Produk berhasil diaktifkan kembali di katalog.'
                : 'Produk berhasil dinonaktifkan dan disembunyikan dari katalog Customer.',
            'data' => (new ProductResource($product, true))->resolve($request),
        ]);
    }

    /**
     * Penonaktifan aman produk.
     * Menolak penghapusan destruktif jika produk memiliki riwayat order_items atau reservasi stok aktif.
     */
    public function destroy(Request $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $product = Product::with('variants')->find((int) $id);
        if (!$product) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $hasOrderHistory = $product->orderItems()->exists();
        $hasActiveReservation = $product->variants->sum('reserved_stock') > 0;

        if ($hasOrderHistory || $hasActiveReservation) {
            return response()->json([
                'success' => false,
                'error_code' => 'product_has_history',
                'message' => 'Produk tidak dapat dihapus secara permanen karena memiliki riwayat transaksi atau reservasi stok aktif. Gunakan fitur nonaktifkan produk.',
                'data' => [
                    'id_product' => (int) $product->id_product,
                    'has_order_history' => $hasOrderHistory,
                    'has_active_reservation' => $hasActiveReservation,
                ],
            ], 409);
        }

        // Penonaktifan non-destruktif sebagai perilaku aman default (foto & varian tetap terjaga)
        $product->update([
            'is_available' => false,
            'updated_at' => now(),
        ]);

        $product->load(['category', 'variants'])->loadCount('orderItems');

        return response()->json([
            'success' => true,
            'message' => 'Produk berhasil dinonaktifkan secara aman.',
            'action' => 'deactivated',
            'data' => (new ProductResource($product, true))->resolve($request),
        ]);
    }

    /**
     * Upload foto produk standalone (mengembalikan path & URL aman untuk disimpan pada form Tambah/Edit Produk).
     */
    public function uploadImage(UploadProductImageRequest $request): JsonResponse
    {
        $file = $request->file('image');
        $validationError = $this->validateRealImageFile($file);
        if ($validationError !== null) {
            return response()->json([
                'success' => false,
                'message' => $validationError,
                'errors' => ['image' => [$validationError]],
            ], 422);
        }

        $stored = $this->storeSafeProductImage($file);
        $relativeUrl = '/api/v1/media/products/' . $stored['filename'];

        return response()->json([
            'success' => true,
            'message' => 'Foto produk berhasil diunggah.',
            'data' => [
                'filename' => $stored['filename'],
                'path' => $relativeUrl,
                'image_url' => ProductResource::resolveImageUrl($relativeUrl, $request),
                'mime_type' => $stored['mime_type'],
                'size_bytes' => $stored['size_bytes'],
            ],
        ], 201);
    }

    /**
     * Upload dan langsung tautkan foto ke produk tertentu.
     * File lama hanya dihapus setelah pembaruan database berhasil.
     */
    public function uploadProductImage(UploadProductImageRequest $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $product = Product::find((int) $id);
        if (!$product) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan.',
            ], 404);
        }

        $file = $request->file('image');
        $validationError = $this->validateRealImageFile($file);
        if ($validationError !== null) {
            return response()->json([
                'success' => false,
                'message' => $validationError,
                'errors' => ['image' => [$validationError]],
            ], 422);
        }

        $stored = $this->storeSafeProductImage($file);
        $relativeUrl = '/api/v1/media/products/' . $stored['filename'];
        $oldFilename = $this->extractManagedMediaFilename($product->image_url);

        try {
            DB::transaction(function () use ($product, $relativeUrl) {
                $product->update([
                    'image_url' => $relativeUrl,
                    'updated_at' => now(),
                ]);
            });
        } catch (\Throwable $e) {
            // Hapus file baru jika DB gagal agar tidak meninggalkan file yatim
            Storage::disk('public')->delete('products/' . $stored['filename']);
            throw $e;
        }

        if ($oldFilename !== null && $oldFilename !== $stored['filename']) {
            $this->deleteManagedMediaIfUnused($oldFilename);
        }

        $product->refresh()->load(['category', 'variants'])->loadCount('orderItems');

        return response()->json([
            'success' => true,
            'message' => 'Foto produk berhasil diperbarui.',
            'data' => (new ProductResource($product, true))->resolve($request),
        ]);
    }

    /**
     * Penyesuaian stok varian secara transaksional dengan row locking, optimistic concurrency check,
     * proteksi reserved_stock, dan pencatatan audit stock_adjustments.
     */
    public function adjustStock(AdjustVariantStockRequest $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Varian produk tidak ditemukan.',
            ], 404);
        }

        $userId = $request->user()?->id_user;

        $result = DB::transaction(function () use ($request, $id, $userId) {
            $variant = ProductVariant::where('id_variant', (int) $id)
                ->lockForUpdate()
                ->first();

            if (!$variant) {
                return ['status' => 404, 'payload' => [
                    'success' => false,
                    'message' => 'Varian produk tidak ditemukan.',
                ]];
            }

            $currentStock = (int) $variant->stock;
            $reservedStock = (int) $variant->reserved_stock;

            if ($request->filled('expected_stock') && (int) $request->input('expected_stock') !== $currentStock) {
                return ['status' => 409, 'payload' => [
                    'success' => false,
                    'error_code' => 'stock_conflict',
                    'message' => 'Stok varian telah berubah oleh pembaruan lain. Muat ulang data stok terbaru sebelum menyimpan.',
                    'data' => [
                        'id_variant' => (int) $variant->id_variant,
                        'current_stock' => $currentStock,
                        'reserved_stock' => $reservedStock,
                        'available_stock' => $variant->available_stock,
                    ],
                ]];
            }

            $newStock = $request->input('new_stock') !== null
                ? (int) $request->input('new_stock')
                : $currentStock + (int) $request->input('delta');

            if ($newStock < 0) {
                return ['status' => 422, 'payload' => [
                    'success' => false,
                    'error_code' => 'negative_stock',
                    'message' => 'Stok fisik tidak boleh kurang dari 0.',
                    'errors' => ['new_stock' => ['Stok fisik tidak boleh negatif.']],
                ]];
            }

            if ($newStock < $reservedStock) {
                return ['status' => 422, 'payload' => [
                    'success' => false,
                    'error_code' => 'below_reserved_stock',
                    'message' => "Stok fisik ({$newStock}) tidak boleh lebih rendah daripada stok yang sedang direservasi ({$reservedStock}).",
                    'errors' => ['new_stock' => ["Stok minimal adalah {$reservedStock} sesuai reservasi aktif."]],
                ]];
            }

            $variant->update(['stock' => $newStock]);

            $adjustment = StockAdjustment::create([
                'id_product' => $variant->id_product,
                'id_variant' => $variant->id_variant,
                'adjusted_by' => $userId,
                'previous_stock' => $currentStock,
                'new_stock' => $newStock,
                'delta' => $newStock - $currentStock,
                'reason' => trim((string) $request->input('reason')),
                'created_at' => now(),
            ]);

            $product = Product::find($variant->id_product);
            $product?->syncAggregateStock();

            $variant->refresh();
            $adjustment->load(['variant', 'adjustedByUser']);

            return ['status' => 200, 'variant' => $variant, 'adjustment' => $adjustment, 'product_stock' => $product?->stock ?? $newStock];
        });

        if ($result['status'] !== 200) {
            return response()->json($result['payload'], $result['status']);
        }

        return response()->json([
            'success' => true,
            'message' => 'Stok varian berhasil disesuaikan.',
            'data' => [
                'variant' => (new ProductVariantResource($result['variant']))->resolve($request),
                'adjustment' => (new StockAdjustmentResource($result['adjustment']))->resolve($request),
                'product_stock' => (int) $result['product_stock'],
            ],
        ]);
    }

    /**
     * Validasi mendalam file gambar: periksa MIME asli (finfo_buffer) dan struktur dimensi (getimagesizefromstring).
     */
    private function validateRealImageFile(UploadedFile $file): ?string
    {
        $bytes = @file_get_contents($file->getPathname());
        if ($bytes === false || $bytes === '') {
            return 'File unggahan tidak dapat dibaca atau kosong.';
        }

        $finfo = finfo_open(FILEINFO_MIME_TYPE);
        $detectedMime = $finfo ? finfo_buffer($finfo, $bytes) : null;
        if ($finfo) {
            finfo_close($finfo);
        }

        if (!is_string($detectedMime) || !array_key_exists($detectedMime, self::ALLOWED_MIME_TO_EXT)) {
            return 'Tipe konten file tidak valid. Hanya gambar JPEG, PNG, dan WebP yang diizinkan.';
        }

        $imageInfo = @getimagesizefromstring($bytes);
        if ($imageInfo === false || !in_array($imageInfo[2] ?? null, self::ALLOWED_IMAGE_TYPES, true)) {
            return 'File bukan gambar valid atau rusak.';
        }

        $width = (int) ($imageInfo[0] ?? 0);
        $height = (int) ($imageInfo[1] ?? 0);
        if ($width < 1 || $height < 1 || $width > 8000 || $height > 8000) {
            return 'Dimensi gambar harus antara 1x1 hingga 8000x8000 piksel.';
        }

        return null;
    }

    private function storeSafeProductImage(UploadedFile $file): array
    {
        $bytes = (string) @file_get_contents($file->getPathname());
        $finfo = finfo_open(FILEINFO_MIME_TYPE);
        $detectedMime = $finfo ? (string) finfo_buffer($finfo, $bytes) : 'image/jpeg';
        if ($finfo) {
            finfo_close($finfo);
        }

        $ext = self::ALLOWED_MIME_TO_EXT[$detectedMime] ?? 'jpg';
        $filename = 'prod_' . Str::uuid()->toString() . '.' . $ext;
        Storage::disk('public')->put('products/' . $filename, $bytes);

        return [
            'filename' => $filename,
            'mime_type' => $detectedMime,
            'size_bytes' => strlen($bytes),
        ];
    }

    private function normalizeImageUrlForStorage(?string $url): string
    {
        $trimmed = trim((string) ($url ?? ''));
        if ($trimmed === '') {
            return '';
        }

        if (preg_match('#(/api/v1/media/products/[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp))$#i', $trimmed, $matches)) {
            return $matches[1];
        }

        return $trimmed;
    }

    private function extractManagedMediaFilename(?string $url): ?string
    {
        $trimmed = trim((string) ($url ?? ''));
        if (preg_match('#/api/v1/media/products/([A-Za-z0-9_-]+\.(jpg|jpeg|png|webp))$#i', $trimmed, $matches)) {
            return $matches[1];
        }

        return null;
    }

    private function deleteManagedMediaIfUnused(string $filename): void
    {
        $stillUsed = Product::where('image_url', 'like', '%/api/v1/media/products/' . $filename)->exists();
        if (!$stillUsed) {
            Storage::disk('public')->delete('products/' . $filename);
        }
    }

    private function firstNonEmptyCsv(?string $csv, string $fallback): string
    {
        $parts = array_values(array_filter(array_map('trim', explode(',', (string) ($csv ?? '')))));
        return $parts[0] ?? $fallback;
    }

    private function extractCsvFromVariants(array $variants, string $field, string $fallback): string
    {
        $values = [];
        foreach ($variants as $v) {
            $val = trim((string) ($v[$field] ?? ''));
            if ($val !== '' && !in_array($val, $values, true)) {
                $values[] = $val;
            }
        }

        return mb_substr(empty($values) ? $fallback : implode(', ', $values), 0, 100);
    }

    private function generateUniqueSku(int $productId, string $size, string $color, int $index): string
    {
        $sizeSlug = strtoupper(preg_replace('/[^A-Za-z0-9]/', '', $size) ?: 'OS');
        $colorSlug = strtoupper(substr(preg_replace('/[^A-Za-z0-9]/', '', $color) ?: 'DEF', 0, 4));
        $base = sprintf('VLR-P%d-%s-%s', $productId, substr($sizeSlug, 0, 4), $colorSlug);

        $candidate = $base;
        $attempt = $index + 1;
        while (ProductVariant::where('sku', $candidate)->exists()) {
            $candidate = $base . '-' . strtoupper(Str::random(3)) . $attempt;
            $attempt++;
        }

        return substr($candidate, 0, 64);
    }
}
