<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class UploadProductImageRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'image' => [
                'required',
                'file',
                'max:5120',
                'mimes:jpg,jpeg,png,webp',
                'mimetypes:image/jpeg,image/png,image/webp',
            ],
        ];
    }

    public function messages(): array
    {
        return [
            'image.required' => 'File foto produk wajib diunggah.',
            'image.file' => 'Upload harus berupa file gambar yang valid.',
            'image.max' => 'Ukuran foto produk maksimal 5 MB.',
            'image.mimes' => 'Format foto harus JPEG, PNG, atau WebP.',
            'image.mimetypes' => 'Tipe file tidak diizinkan. Hanya JPEG, PNG, dan WebP yang diperbolehkan.',
        ];
    }
}
