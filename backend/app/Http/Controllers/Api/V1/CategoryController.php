<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Category;
use Illuminate\Http\JsonResponse;

class CategoryController extends Controller
{
    /**
     * Dapatkan Seluruh Daftar Kategori
     */
    public function index(): JsonResponse
    {
        $categories = Category::all();

        return response()->json([
            'success' => true,
            'message' => 'Daftar kategori berhasil diambil.',
            'data' => $categories->map(function ($cat) {
                return [
                    'id_category' => $cat->id_category,
                    'category_name' => $cat->category_name,
                    'icon_url' => $cat->icon_url ?? '',
                    'description' => $cat->description ?? '',
                ];
            }),
        ]);
    }

    /**
     * Dapatkan Detail Satu Kategori
     */
    public function show($id): JsonResponse
    {
        if (!ctype_digit((string) $id)) {
            return response()->json([
                'success' => false,
                'message' => 'Kategori tidak ditemukan.',
            ], 404);
        }

        $category = Category::withCount([
            'products' => function ($query) {
                $query->where('is_available', true);
            },
        ])->find((int) $id);

        if (!$category) {
            return response()->json([
                'success' => false,
                'message' => 'Kategori tidak ditemukan.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail kategori berhasil diambil.',
            'data' => [
                'id_category' => $category->id_category,
                'category_name' => $category->category_name,
                'icon_url' => $category->icon_url ?? '',
                'description' => $category->description ?? '',
                'products_count' => $category->products_count,
            ],
        ]);
    }
}

