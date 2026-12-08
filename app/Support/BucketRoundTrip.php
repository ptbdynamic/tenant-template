<?php

namespace App\Support;

use Illuminate\Support\Facades\Storage;
use Throwable;

/**
 * Writes an object to the tenant's bucket and reads it back, for the home
 * page. The platform gives the app its bucket and a key that reaches only
 * that bucket as the Secret "objects" (AWS_* for the s3 disk).
 */
final class BucketRoundTrip
{
    public const PATH = 'demo/hello.txt';

    /**
     * @return array{ok: bool, bucket: ?string, message: string}
     */
    public static function run(): array
    {
        $bucket = config('filesystems.disks.s3.bucket');

        if (blank($bucket)) {
            return [
                'ok' => false,
                'bucket' => null,
                'message' => 'Not set: the platform delivers the bucket as the Secret objects.',
            ];
        }

        $written = 'Hello from the tenant bucket, written at '.now()->toIso8601String().'.';

        try {
            $disk = Storage::disk('s3');
            $stored = $disk->put(self::PATH, $written);
            $read = $stored ? $disk->get(self::PATH) : null;
        } catch (Throwable $e) {
            report($e);
            $stored = false;
            $read = null;
        }

        if ($read !== $written) {
            return [
                'ok' => false,
                'bucket' => $bucket,
                'message' => 'Object round trip failed: '.($stored ? 'the object read back differs.' : 'the write was refused or the bucket is unreachable.'),
            ];
        }

        return [
            'ok' => true,
            'bucket' => $bucket,
            'message' => 'Object round trip: ok. Wrote '.self::PATH.' and read back "'.$read.'"',
        ];
    }
}
