<?php

namespace App\Http\Requests\Api\V1;

use App\Models\ProductVariant;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Validator;

class UpdateProductRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'id_category' => ['sometimes', 'required', 'integer', 'exists:categories,id_category'],
            'product_name' => ['sometimes', 'required', 'string', 'min:2', 'max:150'],
            'price' => ['sometimes', 'required', 'integer', 'min:0', 'max:1000000000'],
            'original_price' => ['nullable', 'integer', 'max:1000000000'],
            'description' => ['nullable', 'string', 'max:5000'],
            'image_url' => ['nullable', 'string', 'max:500', 'regex:/^(\/api\/v1\/media\/products\/[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)|https?:\/\/.+|assets\/.+)$/i'],
            'is_available' => ['sometimes', 'boolean'],
            'variants' => ['sometimes', 'array', 'min:1', 'max:100'],
            'variants.*.id_variant' => ['nullable', 'integer', 'min:1'],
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
            'id_category.exists' => 'Kategori yang dipilih tidak ditemukan.',
            'product_name.required' => 'Nama produk wajib diisi.',
            'price.integer' => 'Harga jual harus berupa bilangan bulat rupiah.',
            'price.min' => 'Harga jual tidak boleh negatif.',
            'original_price.integer' => 'Harga coret harus berupa bilangan bulat rupiah.',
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
            $productId = (int) $this->route('id');

            // Validasi original_price > effective price
            if ($this->filled('original_price')) {
                $effectivePrice = $this->has('price')
                    ? (int) $this->input('price')
                    : (int) optional(\App\Models\Product::find($productId))->price;
                if ((int) $this->input('original_price') <= $effectivePrice) {
                    $validator->errors()->add(
                        'original_price',
                        'Harga coret (harga sebelum diskon) harus lebih tinggi daripada harga jual.'
                    );
                }
            }

            $variants = $this->input('variants');
            if (!is_array($variants)) {
                return;
            }

            $seenPairs = [];
            $seenSkus = [];

            foreach ($variants as $index => $variant) {
                $variantId = isset($variant['id_variant']) ? (int) $variant['id_variant'] : null;

                if ($variantId !== null) {
                    $belongs = ProductVariant::where('id_variant', $variantId)
                        ->where('id_product', $productId)
                        ->exists();
                    if (!$belongs) {
                        $validator->errors()->add(
                            "variants.{$index}.id_variant",
                            'Varian tidak ditemukan pada produk ini.'
                        );
                    }
                }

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

                    $skuQuery = ProductVariant::where('sku', $sku);
                    if ($variantId !== null) {
                        $skuQuery->where('id_variant', '!=', $variantId);
                    }
                    if ($skuQuery->exists()) {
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
