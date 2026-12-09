<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class CategoryResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $data = [
            'id_category' => (int) $this->id_category,
            'category_name' => (string) $this->category_name,
            'icon_url' => (string) ($this->icon_url ?? ''),
            'description' => (string) ($this->description ?? ''),
        ];

        if (isset($this->products_count)) {
            $data['products_count'] = (int) $this->products_count;
        }

        return $data;
    }
}
