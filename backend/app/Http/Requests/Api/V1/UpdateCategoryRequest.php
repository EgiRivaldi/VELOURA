<?php

namespace App\Http\Requests\Api\V1;

use App\Models\Category;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Validator;

class UpdateCategoryRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'category_name' => ['sometimes', 'required', 'string', 'min:2', 'max:100'],
            'icon_url' => ['nullable', 'string', 'max:255'],
            'description' => ['nullable', 'string', 'max:1000'],
        ];
    }

    public function messages(): array
    {
        return [
            'category_name.required' => 'Nama kategori wajib diisi.',
            'category_name.min' => 'Nama kategori minimal 2 karakter.',
        ];
    }

    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $validator) {
            $categoryId = (int) $this->route('id');
            $name = trim((string) $this->input('category_name', ''));
            if (
                $name !== ''
                && Category::whereRaw('LOWER(category_name) = ?', [mb_strtolower($name)])
                    ->where('id_category', '!=', $categoryId)
                    ->exists()
            ) {
                $validator->errors()->add('category_name', 'Nama kategori sudah digunakan.');
            }
        });
    }
}
