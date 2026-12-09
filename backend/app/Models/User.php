<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    use HasApiTokens, HasFactory, Notifiable;

    protected $table = 'users';
    protected $primaryKey = 'id_user';
    public $timestamps = false;

    /**
     * The attributes that are mass assignable.
     *
     * @var array<int, string>
     */
    protected $fillable = [
        'full_name',
        'username',
        'email',
        'email_verified_at',
        'phone_number',
        'password',
        'remember_token',
        'role',
        'is_active',
        'must_change_password',
        'deactivated_at',
        'deactivated_by',
        'profile_photo',
        'auth_provider',
        'provider_uid',
        'instagram_url',
        'tiktok_url',
        'facebook_url',
        'bio',
        'created_by',
        'created_at',
    ];

    /**
     * The attributes that should be hidden for serialization.
     *
     * @var array<int, string>
     */
    protected $hidden = [
        'password',
        'remember_token',
    ];

    /**
     * The attributes that should be cast.
     *
     * @var array<string, string>
     */
    protected $casts = [
        'is_active' => 'boolean',
        'must_change_password' => 'boolean',
        'deactivated_at' => 'datetime',
        'deactivated_by' => 'integer',
        'email_verified_at' => 'datetime',
        'created_at' => 'datetime',
    ];

    public function getFirebaseUidAttribute(): ?string
    {
        return $this->provider_uid;
    }

    public function isCustomer(): bool
    {
        return $this->role === 'customer';
    }

    public function isAdmin(): bool
    {
        return $this->role === 'admin';
    }

    public function isSuperAdmin(): bool
    {
        return $this->role === 'super_admin';
    }

    public function hasRole(string|array $roles): bool
    {
        if (is_array($roles)) {
            return in_array($this->role, $roles, true);
        }

        return $this->role === $roles;
    }
}
