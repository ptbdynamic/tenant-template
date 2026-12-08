<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Hello, platform</title>
    <style>
        body { font-family: system-ui, sans-serif; max-width: 40rem; margin: 4rem auto; padding: 0 1rem; color: #1b1b18; background: #fdfdfc; }
        dt { font-weight: 600; margin-top: 1rem; }
        dd { margin: .25rem 0 0; }
        @media (prefers-color-scheme: dark) { body { color: #ededec; background: #0a0a0a; } }
    </style>
</head>
<body>
    <h1>Hello, platform</h1>
    <dl>
        <dt>From the database ({{ $database }})</dt>
        <dd>{{ $greeting ?? 'No row yet: migrations have not run.' }}</dd>
        <dt>From the secret</dt>
        <dd>{{ $secretMessage ?? 'Not set: write DEMO_SECRET_MESSAGE at OpenBao tenants/<tenant>/app.' }}</dd>
        <dt>From the bucket{{ $objects['bucket'] ? ' ('.$objects['bucket'].')' : '' }}</dt>
        <dd>{{ $objects['message'] }}</dd>
        <dt>From the cache</dt>
        <dd>{{ $cache['message'] }}</dd>
        <dt>Build</dt>
        <dd>Rolled out by a commit, with no hand step.</dd>
    </dl>
</body>
</html>
