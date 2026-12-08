<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class HelloTest extends TestCase
{
    use RefreshDatabase;

    public function test_home_shows_the_database_row_and_the_secret(): void
    {
        config(['demo.secret_message' => 'from the secret store']);

        $this->get('/')
            ->assertOk()
            ->assertSee('Hello from the tenant database.')
            ->assertSee('from the secret store');
    }

    public function test_home_writes_and_reads_an_object_in_the_bucket(): void
    {
        config(['filesystems.disks.s3.bucket' => 'k8s-ptbdynamic-t-acme-production']);
        Storage::fake('s3');

        $this->get('/')
            ->assertOk()
            ->assertSee('Object round trip: ok.')
            ->assertSee('k8s-ptbdynamic-t-acme-production');

        Storage::disk('s3')->assertExists('demo/hello.txt');
    }

    public function test_home_says_when_there_is_no_bucket(): void
    {
        config(['filesystems.disks.s3.bucket' => null]);

        $this->get('/')
            ->assertOk()
            ->assertSee('Not set: the platform delivers the bucket as the Secret objects.');
    }

    public function test_home_says_when_there_is_no_cache(): void
    {
        config(['database.redis.default.username' => null]);

        $this->get('/')
            ->assertOk()
            ->assertSee('Not set: the platform delivers the cache as the Secret cache.');
    }

    public function test_home_says_when_the_cache_is_unreachable(): void
    {
        config([
            'database.redis.default.username' => 'acme-production',
            'database.redis.cache.host' => '127.0.0.1',
            'database.redis.cache.port' => 1,
            'database.redis.cache.max_retries' => 0,
        ]);

        $this->get('/')
            ->assertOk()
            ->assertSee('Cache round trip failed');
    }

    public function test_health_route_answers(): void
    {
        $this->get('/up')->assertOk();
    }
}
