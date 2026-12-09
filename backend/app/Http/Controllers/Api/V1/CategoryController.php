<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\CategoryResource;
use App\Models\Category;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CategoryController extends Controller
{
    /**
     * Dapatkan Seluruh Daftar Kategori
     */
    public function index(Request $request): JsonResponse
    {
        $categories = Category::withCount([
            'products' => function ($query) {
                $query->where('is_available', true);
            },
        ])->orderBy('id_category', 'asc')->get();

        return response()->json([
            'success' => true,
            'message' => 'Daftar kategori berhasil diambil.',
            'data' => CategoryResource::collection($categories)->resolve($request),
        ]);
    }

    /**
     * Dapatkan Detail Satu Kategori
     */
    public function show(Request $request, $id): JsonResponse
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
            'data' => (new CategoryResource($category))->resolve($request),
        ]);
    }
}
