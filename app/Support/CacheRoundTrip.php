<?php

namespace App\Support;

use Illuminate\Support\Facades\Cache;
use Throwable;

/**
 * Writes a key through Laravel's cache and reads it back, for the home page,
 * and takes and releases a lock. The platform gives the app a Valkey user
 * that reaches only keys under its prefix as the Secret "cache" (REDIS_*):
 * the cache store is on the evicting instance (REDIS_HOST), locks on the
 * durable one (the "durable" connection, REDIS_DURABLE_HOST).
 */
final class CacheRoundTrip
{
    public const KEY = 'demo:hello';

    /**
     * @return array{ok: bool, message: string}
     */
    public static function run(): array
    {
        if (blank(config('database.redis.default.username'))) {
            return [
                'ok' => false,
                'message' => 'Not set: the platform delivers the cache as the Secret cache.',
            ];
        }

        $written = 'Hello from the cache, written at '.now()->toIso8601String().'.';

        try {
            $store = Cache::store('redis');
            $stored = $store->put(self::KEY, $written, 300);
            $read = $stored ? $store->get(self::KEY) : null;
        } catch (Throwable $e) {
            report($e);

            return [
                'ok' => false,
                'message' => 'Cache round trip failed: the cache is unreachable or refused the key.',
            ];
        }

        if ($read !== $written) {
            return [
                'ok' => false,
                'message' => 'Cache round trip failed: the value read back differs.',
            ];
        }

        try {
            $lock = $store->lock('demo:lock', 10);
            $locked = $lock->get();
            $released = $locked && $lock->release();
        } catch (Throwable $e) {
            report($e);
            $locked = $released = false;
        }

        return [
            'ok' => true,
            'message' => 'Cache round trip: ok. Wrote '.self::KEY.' and read back "'.$read.'" '
                .($released ? 'Lock taken and released.' : 'The lock failed.'),
        ];
    }
}
