<?php
declare(strict_types=1);

// Copy to local.php outside public/. Never commit the completed private file.
return [
    'PLANIVRO_APP_KEY' => 'BASE64_ENCODED_RANDOM_32_BYTE_KEY',
    'PLANIVRO_DB_DSN' => 'mysql:host=localhost;dbname=planivro;charset=utf8mb4',
    'PLANIVRO_DB_USER' => 'planivro',
    'PLANIVRO_DB_PASSWORD' => 'REPLACE_WITH_DATABASE_PASSWORD',
    'PLANIVRO_ENV' => 'production',
    'PLANIVRO_APP_URL' => 'https://example.com',
    'PLANIVRO_API_BASE_PATH' => '/v1',
    'PLANIVRO_MAIL_FROM' => 'no-reply@example.com',
    'PLANIVRO_SMTP_HOST' => '',
    'PLANIVRO_SMTP_PASSWORD' => '',
    'PLANIVRO_MAIL_DELIVERY_VERIFIED' => '0',
    'PLANIVRO_REGISTRATION_ENABLED' => '0',
    'PLANIVRO_OWNER_MFA_REQUIRED' => '0',
];
