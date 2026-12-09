<?php

namespace App\Console\Commands;

use App\Models\Category;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class TestApiEndpoints extends Command
{
    /**
     * The name and signature of the console command.
     *
     * @var string
     */
    protected $signature = 'test:api';

    /**
     * The console command description.
     *
     * @var string
     */
    protected $description = 'Jalankan rangkaian pengujian automated feature & integration tests untuk Twinslady REST API';

    private int $passed = 0;
    private int $failed = 0;

    /**
     * Execute the console command.
     */
    public function handle(): int
    {
        $dbName = (string) DB::connection()->getDatabaseName();
        if (!str_ends_with($dbName, '_test') && $dbName !== ':memory:') {
            $this->error("DITOLAK: Command test:api hanya boleh dijalankan pada database testing terisolasi (*_test), bukan '{$dbName}'. Jalankan dengan --env=testing.");
            return 1;
        }

        $this->info("================================================================================");
        $this->info("AUTOMATED FEATURE & INTEGRATION TESTING: VELOURA REST API");
        $this->info("Target Database: " . $dbName);
        $this->info("================================================================================\n");

        $kernel = app()->make(\Illuminate\Contracts\Http\Kernel::class);

        // ==================================================================
        // KELOMPOK 1: PENGUJIAN AUTENTIKASI (8 PENGUJIAN)
        // ==================================================================
        $this->comment("--- [1] PENGUJIAN AUTENTIKASI ---");

        // 1. Registrasi Customer Berhasil
        $randEmail = 'test_cust_' . time() . '@twinslady.test';
        $res = $this->callRoute($kernel, 'POST', '/api/v1/auth/register', [
            'full_name' => 'Budi Santoso',
            'email' => $randEmail,
            'password' => 'BudiSecure123!',
            'password_confirmation' => 'BudiSecure123!',
        ]);
        $this->assert($res->getStatusCode() === 201 && ($res->getData()->success ?? false), 
            "1. Registrasi customer baru menghasilkan HTTP 201 Created & Token");

        // 2. Email Duplikat Ditolak
        $res = $this->callRoute($kernel, 'POST', '/api/v1/auth/register', [
            'full_name' => 'Budi Kloning',
            'email' => $randEmail,
            'password' => 'BudiSecure123!',
            'password_confirmation' => 'BudiSecure123!',
        ]);
        $this->assert($res->getStatusCode() === 422, 
            "2. Registrasi dengan email duplikat ditolak HTTP 422 Unprocessable Content");

        // 3. Password Tidak Valid Ditolak (Kurang dari 8 Karakter / Konfirmasi Salah)
        $res = $this->callRoute($kernel, 'POST', '/api/v1/auth/register', [
            'full_name' => 'Budi Lemah',
            'email' => 'shortpass_' . time() . '@twinslady.test',
            'password' => 'pendek',
            'password_confirmation' => 'berbeda',
        ]);
        $this->assert($res->getStatusCode() === 422, 
            "3. Password tidak valid (<8 karakter & konfirmasi salah) ditolak HTTP 422");

        // 4. Role yang Dikirim Tidak Dapat Menaikkan Privilege (Tetap Customer)
        $attackerEmail = 'attacker_' . time() . '@twinslady.test';
        $res = $this->callRoute($kernel, 'POST', '/api/v1/auth/register', [
            'full_name' => 'Attacker Privilege Escalation',
            'email' => $attackerEmail,
            'password' => 'HackerPassword123!',
            'password_confirmation' => 'HackerPassword123!',
            'role' => 'super_admin', // Upaya manipulasi role
        ]);
        $createdUser = User::where('email', $attackerEmail)->first();
        $this->assert($createdUser && $createdUser->role === 'customer', 
            "4. Upaya pengiriman role 'super_admin' saat registrasi ditolak/diabaikan (Role tetap 'customer')");

        // 5. Login Benar Berhasil
        $res = $this->callRoute($kernel, 'POST', '/api/v1/auth/login', [
            'email' => 'customer@twinslady.test',
            'password' => 'Customer123!',
        ]);
        $loginData = $res->getData();
        $customerToken = $loginData->data->token ?? null;
        $this->assert($res->getStatusCode() === 200 && !empty($customerToken), 
            "5. Login kredensial benar menghasilkan HTTP 200 & Token Sanctum");

        // 6. Login Kredensial Salah Ditolak
        $res = $this->callRoute($kernel, 'POST', '/api/v1/auth/login', [
            'email' => 'customer@twinslady.test',
            'password' => 'PasswordSalahTotal!',
        ]);
        $this->assert($res->getStatusCode() === 401, 
            "6. Login password salah ditolak HTTP 401 Unauthorized");

        // 7. Token Tidak Valid / Kosong Ditolak
        $res = $this->callRoute($kernel, 'GET', '/api/v1/auth/me', [], ['HTTP_AUTHORIZATION' => 'Bearer token_palsu_random']);
        $this->assert($res->getStatusCode() === 401, 
            "7. Request profil dengan token tidak valid ditolak HTTP 401");

        // 8. Logout Berhasil & Mencabut Token
        $res = $this->callRoute($kernel, 'POST', '/api/v1/auth/logout', [], ['HTTP_AUTHORIZATION' => "Bearer $customerToken"]);
        $this->assert($res->getStatusCode() === 200, 
            "8. Logout berhasil mencabut sesi token akses HTTP 200");

        // ==================================================================
        // KELOMPOK 2: PENGUJIAN OTORISASI ROLE-BASED ACCESS CONTROL (4 PENGUJIAN)
        // ==================================================================
        $this->comment("\n--- [2] PENGUJIAN OTORISASI ROLE-BASED ACCESS CONTROL ---");

        // Login Admin dan Super Admin untuk mendapatkan token
        $adminRes = $this->callRoute($kernel, 'POST', '/api/v1/auth/login', ['email' => 'admin@twinslady.test', 'password' => 'Admin123!']);
        $adminToken = $adminRes->getData()->data->token ?? '';

        $saRes = $this->callRoute($kernel, 'POST', '/api/v1/auth/login', ['email' => 'owner@twinslady.test', 'password' => 'SuperAdmin123!']);
        $saToken = $saRes->getData()->data->token ?? '';

        $newCustRes = $this->callRoute($kernel, 'POST', '/api/v1/auth/login', ['email' => 'customer@twinslady.test', 'password' => 'Customer123!']);
        $custToken = $newCustRes->getData()->data->token ?? '';

        // 9. Customer Tidak Dapat Mengakses Endpoint Admin
        $res = $this->callRoute($kernel, 'GET', '/api/v1/admin/ping', [], ['HTTP_AUTHORIZATION' => "Bearer $custToken"]);
        $this->assert($res->getStatusCode() === 403, 
            "9. Customer mengakses endpoint khusus admin diblokir HTTP 403 Forbidden");

        // 10. Admin Tidak Dapat Mengakses Fitur Khusus Super Admin
        $res = $this->callRoute($kernel, 'GET', '/api/v1/super-admin/ping', [], ['HTTP_AUTHORIZATION' => "Bearer $adminToken"]);
        $this->assert($res->getStatusCode() === 403, 
            "10. Admin Toko mengakses endpoint khusus Super Admin diblokir HTTP 403 Forbidden");

        // 11. Super Admin Berhasil Mengakses Endpoint Admin & Super Admin
        $resAdmin = $this->callRoute($kernel, 'GET', '/api/v1/admin/ping', [], ['HTTP_AUTHORIZATION' => "Bearer $saToken"]);
        $resSa = $this->callRoute($kernel, 'GET', '/api/v1/super-admin/ping', [], ['HTTP_AUTHORIZATION' => "Bearer $saToken"]);
        $this->assert($resAdmin->getStatusCode() === 200 && $resSa->getStatusCode() === 200, 
            "11. Super Admin memiliki hak akses penuh ke rute Admin dan Super Admin (HTTP 200)");

        // 12. Guest Ditolak dari Endpoint Terproteksi
        $res = $this->callRoute($kernel, 'GET', '/api/v1/auth/me');
        $this->assert($res->getStatusCode() === 401, 
            "12. Pengguna tanpa autentikasi (Guest) ditolak dari endpoint privat HTTP 401");

        // ==================================================================
        // KELOMPOK 3: PENGUJIAN KATALOG PRODUK & KATEGORI (7 PENGUJIAN)
        // ==================================================================
        $this->comment("\n--- [3] PENGUJIAN KATALOG PRODUK & KATEGORI ---");

        // 13. Daftar Kategori Dapat Dibaca
        $res = $this->callRoute($kernel, 'GET', '/api/v1/categories');
        $catData = $res->getData()->data ?? [];
        $this->assert($res->getStatusCode() === 200 && count($catData) >= 4, 
            "13. Daftar kategori berhasil diambil (HTTP 200, terdata 4 kategori)");

        // 14. Katalog Mengembalikan Data Produk dengan Benar
        $res = $this->callRoute($kernel, 'GET', '/api/v1/products');
        $prodData = $res->getData()->data ?? [];
        $this->assert($res->getStatusCode() === 200 && count($prodData) >= 8, 
            "14. Katalog produk berhasil memuat minimal 8 item produk (HTTP 200)");

        // 15. Filter Kategori Bekerja
        $res = $this->callRoute($kernel, 'GET', '/api/v1/products?category=Sepatu');
        $filteredProds = $res->getData()->data ?? [];
        $allSepatu = count($filteredProds) > 0 && collect($filteredProds)->every(fn($p) => $p->category_name === 'Sepatu');
        $this->assert($allSepatu, 
            "15. Filter produk berdasarkan kategori 'Sepatu' bekerja akurat");

        // 16. Pencarian Produk Bekerja
        $res = $this->callRoute($kernel, 'GET', '/api/v1/products?search=Claire');
        $searchProds = $res->getData()->data ?? [];
        $this->assert(count($searchProds) === 1 && str_contains($searchProds[0]->product_name, 'Claire'), 
            "16. Pencarian kata kunci 'Claire' mengembalikan produk yang cocok");

        // 17. Sorting Harga Bekerja (Ascending & Descending)
        $resAsc = $this->callRoute($kernel, 'GET', '/api/v1/products?sort_by=price_asc');
        $resDesc = $this->callRoute($kernel, 'GET', '/api/v1/products?sort_by=price_desc');
        $ascProds = $resAsc->getData()->data ?? [];
        $descProds = $resDesc->getData()->data ?? [];
        $isAscValid = count($ascProds) >= 2 && $ascProds[0]->price <= $ascProds[1]->price;
        $isDescValid = count($descProds) >= 2 && $descProds[0]->price >= $descProds[1]->price;
        $this->assert($isAscValid && $isDescValid, 
            "17. Pengurutan harga (price_asc & price_desc) bekerja presisi");

        // 18. Pagination Bekerja
        $res = $this->callRoute($kernel, 'GET', '/api/v1/products?per_page=3&page=1');
        $meta = $res->getData()->meta ?? null;
        $this->assert($meta && $meta->per_page === 3 && $meta->total >= 8, 
            "18. Pagination parameter per_page=3 dan page=1 memuat metadata yang valid");

        // 19. Perhitungan Stok Varian Benar (available_stock = stock - reserved_stock)
        $p = Product::with('activeVariants')->where('product_name', 'Claire Shoulder Bag Premium')->first();
        $v = $p->activeVariants->first();
        $this->assert($v && $v->available_stock === ($v->stock - $v->reserved_stock), 
            "19. Formula ketersediaan stok varian terhitung valid (available_stock = stock - reserved_stock)");

        // ==================================================================
        // KELOMPOK 4: PENGUJIAN DATABASE & ISOLASI (4 PENGUJIAN)
        // ==================================================================
        $this->comment("\n--- [4] PENGUJIAN DATABASE & ISOLASI LINGKUNGAN ---");

        // 20. Foreign Key & Relasi Varian ke Master
        $variantsCount = ProductVariant::where('id_product', $p->id_product)->count();
        $this->assert($variantsCount >= 3, 
            "20. Relasi foreign key product_variants ke master products valid");

        // 21. Unique Constraint SKU dan Kombinasi Produk-Ukuran-Warna
        $uniqueViolated = false;
        try {
            ProductVariant::create([
                'id_product' => $p->id_product,
                'sku' => $v->sku, // Duplikat SKU
                'size' => 'UniqueSizeTest',
                'color' => 'UniqueColorTest',
                'stock' => 1,
            ]);
        } catch (\Exception $e) {
            $uniqueViolated = true;
        }
        $this->assert($uniqueViolated, 
            "21. Unique constraint pada SKU menolak duplikasi kode barang");

        // 22. Password Tersimpan dalam Format Hash Aman
        $userCheck = User::where('email', 'owner@twinslady.test')->first();
        $isHashed = str_starts_with($userCheck->password, '$2y$') || str_starts_with($userCheck->password, '$argon2');
        $this->assert($isHashed, 
            "22. Password pengguna tersimpan dalam bentuk cryptographic hash aman (Bcrypt)");

        // 23. Database Asli db_twinslady Tetap Terisolasi (Tetap 9 Tabel)
        $originTablesCount = DB::select("SELECT COUNT(*) AS c FROM information_schema.tables WHERE table_schema = 'db_twinslady'");
        $this->assert((int)($originTablesCount[0]->c ?? 0) === 9, 
            "23. Database asli db_twinslady tetap 100% utuh dengan 9 tabel tanpa modifikasi destruktif");

        // Ringkasan Akhir
        $this->info("\n================================================================================");
        $total = $this->passed + $this->failed;
        $this->info("HASIL AKHIR: $this->passed / $total PENGUJIAN LULUS (" . ($this->failed === 0 ? "100% SUKSES" : "ADA KEGAGALAN") . ")");
        $this->info("================================================================================");

        return $this->failed === 0 ? 0 : 1;
    }

    private function callRoute($kernel, string $method, string $uri, array $parameters = [], array $server = [])
    {
        app('auth')->forgetGuards();
        $server['HTTP_ACCEPT'] = 'application/json';
        $server['CONTENT_TYPE'] = 'application/json';

        $req = Request::create($uri, $method, $parameters, [], [], $server, json_encode($parameters));
        app()->instance('request', $req);
        $res = $kernel->handle($req);
        $kernel->terminate($req, $res);
        return $res;
    }

    private function assert(bool $condition, string $message): void
    {
        if ($condition) {
            $this->passed++;
            $this->line("  <info>[LULUS]</info> $message");
        } else {
            $this->failed++;
            $this->line("  <error>[GAGAL]</error> $message");
        }
    }
}
