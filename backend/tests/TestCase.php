<?php

namespace Tests;

use App\Contracts\PushGateway;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Tests\Fakes\FakePushGateway;

abstract class TestCase extends BaseTestCase
{
    /** Pengirim FCM palsu: semua tes tidak pernah menghubungi Firebase. */
    protected FakePushGateway $push;

    protected function setUp(): void
    {
        parent::setUp();

        $this->push = new FakePushGateway;
        $this->app->instance(PushGateway::class, $this->push);
    }
}
