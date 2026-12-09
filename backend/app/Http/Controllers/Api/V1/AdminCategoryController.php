<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\StoreCategoryRequest;
use App\Http\Requests\Api\V1\UpdateCategoryRequest;
use App\Http\Resources\Api\V1\CategoryResource;
use App\Models\Category;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminCategoryController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $categories = Category::withCount('products')
            ->orderBy('id_category', 'asc')
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Daftar kategori admin berhasil diambil.',
            'data' => CategoryResource::collection($categories)->resolve($request),
        ]);
    }

    public function store(StoreCategoryRequest $request): JsonResponse
    {
        $category = Category::create([
            'category_name' => trim((string) $request->input('category_name')),
            'icon_url' => trim((string) ($request->input('icon_url') ?? '')),
            'description' => trim((string) ($request->input('description') ?? '')),
        ]);

        $category->loadCount('products');

        return response()->json([
            'success' => true,
            'message' => 'Kategori baru berhasil ditambahkan.',
            'data' => (new CategoryResource($category))->resolve($request),
        ], 201);
    }

    public function update(UpdateCategoryRequest $request, $id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Kategori tidak ditemukan.',
            ], 404);
        }

        $category = Category::find((int) $id);
        if (!$category) {
            return response()->json([
                'success' => false,
                'message' => 'Kategori tidak ditemukan.',
            ], 404);
        }

        $updates = [];
        if ($request->has('category_name')) {
            $updates['category_name'] = trim((string) $request->input('category_name'));
        }
        if ($request->has('icon_url')) {
            $updates['icon_url'] = trim((string) ($request->input('icon_url') ?? ''));
        }
        if ($request->has('description')) {
            $updates['description'] = trim((string) ($request->input('description') ?? ''));
        }

        if (!empty($updates)) {
            $category->update($updates);
        }

        $category->loadCount('products');

        return response()->json([
            'success' => true,
            'message' => 'Kategori berhasil diperbarui.',
            'data' => (new CategoryResource($category))->resolve($request),
        ]);
    }

    public function destroy($id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Kategori tidak ditemukan.',
            ], 404);
        }

        $category = Category::withCount('products')->find((int) $id);
        if (!$category) {
            return response()->json([
                'success' => false,
                'message' => 'Kategori tidak ditemukan.',
            ], 404);
        }

        if ($category->products_count > 0) {
            return response()->json([
                'success' => false,
                'error_code' => 'category_in_use',
                'message' => 'Kategori masih memiliki produk terkait dan tidak dapat dihapus.',
            ], 409);
        }

        $category->delete();

        return response()->json([
            'success' => true,
            'message' => 'Kategori berhasil dihapus.',
        ]);
    }
}
