<?php

return [
    /*
     * A value from the tenant's secret: OpenBao tenants/<tenant>/app, key
     * DEMO_SECRET_MESSAGE, delivered by the platform as the Secret "app".
     * Shown on the home page; it is a demo value, not a credential.
     */
    'secret_message' => env('DEMO_SECRET_MESSAGE'),
];
