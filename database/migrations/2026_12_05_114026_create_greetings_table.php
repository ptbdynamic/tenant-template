<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * The row the home page shows: proof that the app reads its own database.
 * Inserted here, so the platform's migration hook (an Argo CD PreSync Job)
 * is the only step a new environment needs.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('greetings', function (Blueprint $table) {
            $table->id();
            $table->string('message');
            $table->timestamps();
        });

        DB::table('greetings')->insert([
            'message' => 'Hello from the tenant database.',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    public function down(): void
    {
        Schema::dropIfExists('greetings');
    }
};
