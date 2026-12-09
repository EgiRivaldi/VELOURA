<?php

namespace App\Http\Requests\Api\V1;

use App\Models\ProductVariant;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Validator;

class StoreProductRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'id_category' => ['required', 'integer', 'exists:categories,id_category'],
            'product_name' => ['required', 'string', 'min:2', 'max:150'],
            'price' => ['required', 'integer', 'min:0', 'max:1000000000'],
            'original_price' => ['nullable', 'integer', 'gt:price', 'max:1000000000'],
            'stock' => ['nullable', 'integer', 'min:0', 'max:1000000'],
            'sizes' => ['nullable', 'string', 'max:100'],
            'colors' => ['nullable', 'string', 'max:100'],
            'description' => ['nullable', 'string', 'max:5000'],
            'image_url' => ['nullable', 'string', 'max:500', 'regex:/^(\/api\/v1\/media\/products\/[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)|https?:\/\/.+|assets\/.+)$/i'],
            'is_available' => ['nullable', 'boolean'],
            'variants' => ['nullable', 'array', 'min:1', 'max:100'],
            'variants.*.sku' => ['nullable', 'string', 'max:64'],
            'variants.*.size' => ['required_with:variants', 'string', 'min:1', 'max:32'],
            'variants.*.color' => ['required_with:variants', 'string', 'min:1', 'max:50'],
            'variants.*.stock' => ['required_with:variants', 'integer', 'min:0', 'max:1000000'],
            'variants.*.is_active' => ['nullable', 'boolean'],
        ];
    }

    public function messages(): array
    {
        return [
            'id_category.required' => 'Kategori produk wajib dipilih.',
            'id_category.exists' => 'Kategori yang dipilih tidak ditemukan.',
            'product_name.required' => 'Nama produk wajib diisi.',
            'product_name.min' => 'Nama produk minimal 2 karakter.',
            'price.required' => 'Harga jual wajib diisi.',
            'price.integer' => 'Harga jual harus berupa bilangan bulat rupiah.',
            'price.min' => 'Harga jual tidak boleh negatif.',
            'original_price.integer' => 'Harga coret harus berupa bilangan bulat rupiah.',
            'original_price.gt' => 'Harga coret (harga sebelum diskon) harus lebih tinggi daripada harga jual.',
            'stock.integer' => 'Stok harus berupa bilangan bulat.',
            'stock.min' => 'Stok tidak boleh negatif.',
            'image_url.regex' => 'Format URL foto produk tidak valid.',
            'variants.*.size.required_with' => 'Ukuran varian wajib diisi.',
            'variants.*.color.required_with' => 'Warna varian wajib diisi.',
            'variants.*.stock.required_with' => 'Stok varian wajib diisi.',
            'variants.*.stock.integer' => 'Stok varian harus berupa bilangan bulat.',
            'variants.*.stock.min' => 'Stok varian tidak boleh negatif.',
        ];
    }

    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $validator) {
            $variants = $this->input('variants');
            if (!is_array($variants)) {
                return;
            }

            $seenPairs = [];
            $seenSkus = [];

            foreach ($variants as $index => $variant) {
                $size = mb_strtolower(trim((string) ($variant['size'] ?? '')));
                $color = mb_strtolower(trim((string) ($variant['color'] ?? '')));
                $pairKey = $size . '|' . $color;

                if ($size !== '' && $color !== '') {
                    if (isset($seenPairs[$pairKey])) {
                        $validator->errors()->add(
                            "variants.{$index}.size",
                            'Kombinasi ukuran dan warna varian tidak boleh duplikat.'
                        );
                    }
                    $seenPairs[$pairKey] = true;
                }

                $sku = trim((string) ($variant['sku'] ?? ''));
                if ($sku !== '') {
                    $skuLower = mb_strtolower($sku);
                    if (isset($seenSkus[$skuLower])) {
                        $validator->errors()->add(
                            "variants.{$index}.sku",
                            "SKU '{$sku}' terduplikasi dalam daftar varian."
                        );
                    }
                    $seenSkus[$skuLower] = true;

                    if (ProductVariant::where('sku', $sku)->exists()) {
                        $validator->errors()->add(
                            "variants.{$index}.sku",
                            "SKU '{$sku}' sudah digunakan oleh varian lain."
                        );
                    }
                }
            }
        });
    }
}
