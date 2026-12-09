<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Validator;

class AdjustVariantStockRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'new_stock' => ['nullable', 'integer', 'min:0', 'max:1000000'],
            'delta' => ['nullable', 'integer', 'min:-1000000', 'max:1000000'],
            'expected_stock' => ['nullable', 'integer', 'min:0', 'max:1000000'],
            'reason' => ['required', 'string', 'min:3', 'max:255'],
        ];
    }

    public function messages(): array
    {
        return [
            'new_stock.integer' => 'Jumlah stok baru harus berupa bilangan bulat.',
            'new_stock.min' => 'Jumlah stok fisik tidak boleh negatif.',
            'delta.integer' => 'Selisih perubahan stok harus berupa bilangan bulat.',
            'expected_stock.integer' => 'Expected stock harus berupa bilangan bulat.',
            'reason.required' => 'Alasan penyesuaian stok wajib diisi.',
            'reason.min' => 'Alasan penyesuaian stok minimal 3 karakter.',
        ];
    }

    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $validator) {
            if ($this->input('new_stock') === null && $this->input('delta') === null) {
                $validator->errors()->add(
                    'new_stock',
                    'Harus menyertakan jumlah stok baru (new_stock) atau perubahan stok (delta).'
                );
            }
        });
    }
}
