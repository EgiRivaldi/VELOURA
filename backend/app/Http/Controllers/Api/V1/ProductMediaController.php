<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

class ProductMediaController extends Controller
{
    private const MIME_MAP = [
        'jpg' => 'image/jpeg',
        'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
    ];

    /**
     * Sajikan foto produk terunggah secara aman dari storage/app/public/products.
     * Menghindari ketergantungan symlink Windows dan tidak pernah mengekspos direktori backend lain.
     */
    public function show(string $filename): BinaryFileResponse|JsonResponse
    {
        if (!preg_match('/^[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)$/i', $filename)) {
            return response()->json([
                'success' => false,
                'message' => 'File gambar tidak ditemukan.',
            ], 404);
        }

        $relativePath = 'products/' . $filename;
        $disk = Storage::disk('public');

        if (!$disk->exists($relativePath)) {
            return response()->json([
                'success' => false,
                'message' => 'File gambar tidak ditemukan.',
            ], 404);
        }

        $ext = strtolower(pathinfo($filename, PATHINFO_EXTENSION));
        $mimeType = self::MIME_MAP[$ext] ?? 'application/octet-stream';

        return response()->file($disk->path($relativePath), [
            'Content-Type' => $mimeType,
            'X-Content-Type-Options' => 'nosniff',
            'Cache-Control' => 'public, max-age=86400',
        ]);
    }
}
